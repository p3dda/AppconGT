import Combine
import CoreBluetooth
import Foundation

/// Connects to an NC-17 Connect Appcon GT (APPCON3000) and polls its two custom
/// telemetry characteristics by plain Read. Protocol reverse-engineered from the
/// discontinued vendor app: all values are little-endian uint16, voltages in mV.
@MainActor
final class BluetoothManager: NSObject, ObservableObject {
    // Custom service + characteristics
    private let serviceUUID = CBUUID(string: "02FF807E-4061-11E3-91EA-CE3F5508ACD9")
    private let battUUID = CBUUID(string: "4D18361D-8BBF-401F-AF6D-3F5983C794C1")
    private let harvUUID = CBUUID(string: "5B0F15BB-1B3E-468A-9BDE-2AF899DFA512")

    @Published var status = "Idle"
    @Published var connected = false
    @Published var batteryVolts: Double?
    @Published var batteryPercent: Int?
    /// Signed battery current (mA): positive = charging into the internal battery,
    /// negative = discharge / self-consumption.
    @Published var batteryMilliamps: Int?
    @Published var railVolts: Double?
    /// USB *output* current to a connected load (e.g. a phone); not the internal charge current.
    @Published var usbOutputMilliamps: Int?
    var charging: Bool { (batteryMilliamps ?? 0) > 50 }

    /// Raw diagnostic log: one entry per characteristic read (newest first for display).
    @Published private(set) var log: [LogEntry] = []
    @Published var logging = true
    private let maxLog = 5000

    struct LogEntry: Identifiable {
        let id = UUID()
        let time: Date
        let source: String      // "batt" | "harv"
        let words: [Int]        // decoded uint16 LE
        let hex: String
    }

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var battChar: CBCharacteristic?
    private var harvChar: CBCharacteristic?
    private var pollTimer: Timer?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func startScan() {
        guard central.state == .poweredOn else { status = "Bluetooth off"; return }
        status = "Scanning…"
        central.scanForPeripherals(withServices: nil)
    }

    func disconnect() {
        pollTimer?.invalidate()
        if let p = peripheral { central.cancelPeripheralConnection(p) }
    }

    private func poll() {
        guard let p = peripheral else { return }
        if let c = battChar { p.readValue(for: c) }
        if let c = harvChar { p.readValue(for: c) }
    }

    private static func u16le(_ d: Data, _ word: Int) -> Int {
        let i = word * 2
        guard d.count >= i + 2 else { return 0 }
        return Int(d[i]) | (Int(d[i + 1]) << 8)
    }

    /// Same as `u16le` but interpreted as a signed 16-bit value (battery current is signed).
    private static func s16le(_ d: Data, _ word: Int) -> Int {
        let v = u16le(d, word)
        return v > 32767 ? v - 65536 : v
    }

    private static func allWords(_ d: Data) -> [Int] {
        (0..<(d.count / 2)).map { u16le(d, $0) }
    }

    private func record(_ source: String, _ data: Data) {
        guard logging else { return }
        let entry = LogEntry(time: Date(), source: source,
                             words: Self.allWords(data), hex: data.map { String(format: "%02x", $0) }.joined())
        log.append(entry)
        if log.count > maxLog { log.removeFirst(log.count - maxLog) }
    }

    func clearLog() { log.removeAll() }

    /// CSV with the widest possible column set so every word is captured for offline decoding.
    func exportCSV() -> URL? {
        let maxWords = log.map(\.words.count).max() ?? 0
        var csv = "timestamp,source," + (0..<maxWords).map { "w\($0)" }.joined(separator: ",") + ",hex\n"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        for e in log {
            let cols = (0..<maxWords).map { $0 < e.words.count ? String(e.words[$0]) : "" }
            csv += "\(df.string(from: e.time)),\(e.source),\(cols.joined(separator: ",")),\(e.hex)\n"
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("appcon_log_\(Int(Date().timeIntervalSince1970)).csv")
        do { try csv.write(to: url, atomically: true, encoding: .utf8); return url }
        catch { return nil }
    }
}

extension BluetoothManager: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in if central.state == .poweredOn { startScan() } }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard peripheral.name == "APPCON3000" else { return }
        Task { @MainActor in
            central.stopScan()
            self.peripheral = peripheral
            peripheral.delegate = self
            status = "Connecting…"
            central.connect(peripheral)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            connected = true
            status = "Discovering…"
            peripheral.discoverServices([serviceUUID])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                                    error: Error?) {
        Task { @MainActor in
            connected = false
            status = "Disconnected"
            pollTimer?.invalidate()
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            for s in peripheral.services ?? [] where s.uuid == serviceUUID {
                peripheral.discoverCharacteristics([battUUID, harvUUID], for: s)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService,
                                error: Error?) {
        Task { @MainActor in
            for c in service.characteristics ?? [] {
                if c.uuid == battUUID { battChar = c }
                if c.uuid == harvUUID { harvChar = c }
            }
            status = "Connected"
            pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.poll() }
            }
            poll()
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic,
                                error: Error?) {
        guard let data = characteristic.value else { return }
        Task { @MainActor in
            if characteristic.uuid == battUUID {
                batteryVolts = Double(Self.u16le(data, 0)) / 1000.0
                batteryMilliamps = Self.s16le(data, 1)   // signed: + = charging
                batteryPercent = Self.u16le(data, 2)
                record("batt", data)
            } else if characteristic.uuid == harvUUID {
                railVolts = Double(Self.u16le(data, 2)) / 1000.0   // USB rail is word 2, not word 0
                usbOutputMilliamps = Self.u16le(data, 3)           // USB-out load current
                record("harv", data)
            }
        }
    }
}
