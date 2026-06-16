import SwiftUI

/// Raw-data diagnostics: live decoded words for both characteristics plus a
/// scrolling log and CSV export, for decoding the remaining fields (e.g. dynamo
/// charge current/power while riding).
struct DiagnosticsView: View {
    @ObservedObject var ble: BluetoothManager
    @State private var exportURL: URL?

    private var latest: (batt: BluetoothManager.LogEntry?, harv: BluetoothManager.LogEntry?) {
        (ble.log.last { $0.source == "batt" }, ble.log.last { $0.source == "harv" })
    }

    var body: some View {
        DisclosureGroup("Diagnostics (\(ble.log.count) samples)") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Logging", isOn: $ble.logging)

                if let h = latest.harv { wordRow("harv", h.words) }
                if let b = latest.batt { wordRow("batt", b.words) }

                HStack {
                    Button("Clear", role: .destructive) { ble.clearLog() }
                    Spacer()
                    if let url = exportURL {
                        ShareLink("Export CSV", item: url)
                    } else {
                        Button("Export CSV") { exportURL = ble.exportCSV() }
                            .disabled(ble.log.isEmpty)
                    }
                }
                .buttonStyle(.bordered)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(ble.log.suffix(40).reversed()) { e in
                            Text("\(e.source)  \(e.hex)")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(height: 140)
            }
            .padding(.top, 6)
            // Rebuild the share file as new data arrives.
            .onChange(of: ble.log.count) { exportURL = nil }
        }
        .padding(.horizontal)
    }

    private func wordRow(_ label: String, _ words: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption.bold())
            Text(words.enumerated()
                .map { "w\($0.offset):\($0.element)" }
                .joined(separator: "  "))
                .font(.system(.caption2, design: .monospaced))
        }
    }
}
