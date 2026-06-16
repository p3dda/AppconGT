import SwiftUI

struct ContentView: View {
    @StateObject private var ble = BluetoothManager()

    var body: some View {
        VStack(spacing: 28) {
            Text("Appcon GT")
                .font(.largeTitle.bold())

            HStack(spacing: 8) {
                Circle()
                    .fill(ble.connected ? .green : .secondary)
                    .frame(width: 10, height: 10)
                Text(ble.status).foregroundStyle(.secondary)
            }

            if ble.charging {
                Label("Charging", systemImage: "bolt.fill")
                    .font(.headline)
                    .foregroundStyle(.green)
            }

            VStack(spacing: 18) {
                reading("Battery", value: ble.batteryVolts.map { String(format: "%.2f V", $0) })
                reading("Charge", value: ble.batteryPercent.map { "\($0) %" })
                reading("Battery current", value: ble.batteryMilliamps.map { String(format: "%+d mA", $0) })
                reading("USB rail", value: ble.railVolts.map { String(format: "%.2f V", $0) })
                reading("USB output", value: ble.usbOutputMilliamps.map { "\($0) mA" })
            }
            .padding()
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))

            DiagnosticsView(ble: ble)

            Spacer()

            Button(ble.connected ? "Disconnect" : "Connect") {
                ble.connected ? ble.disconnect() : ble.startScan()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private func reading(_ label: String, value: String?) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value ?? "—").font(.title3.monospacedDigit().bold())
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview { ContentView() }
