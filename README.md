# AppconGT

An iOS/iPadOS companion app for the **NC-17 Connect Appcon GT** (dynamo hub USB power manager). Connects via Bluetooth Low Energy and displays live battery and USB telemetry — a replacement for the discontinued vendor app.

## What it does

- Auto-connects to the Appcon GT as soon as Bluetooth is on
- Displays battery voltage, state of charge, charge/discharge current, USB rail voltage, and USB output current
- Shows a charging indicator when the dynamo is delivering power
- Built-in diagnostics view with raw characteristic words for protocol exploration
- CSV export of the full sample log for offline analysis

## Hardware

The app looks for a BLE peripheral advertising the name **`APPCON3000`**. This is the NC-17 Connect Appcon GT dynamo hub power manager. The BLE protocol was reverse-engineered from the discontinued vendor app; see [docs/protocol.md](docs/protocol.md) for the full field mapping.

## Requirements

- Xcode 26 or later
- iOS 26 or later (iPhone or iPad)
- Bluetooth permission (`NSBluetoothAlwaysUsageDescription` in Info.plist)

## Building

1. Clone the repo and open `AppconGT.xcodeproj` in Xcode.
2. Select your device or simulator as the run destination.
3. Build and run (`⌘R`).

No external dependencies — the project uses only system frameworks (`CoreBluetooth`, `SwiftUI`).

## Usage

Launch the app and make sure Bluetooth is enabled. The app scans continuously and connects automatically when an Appcon GT comes into range. Tap **Disconnect** to stop polling; tap **Connect** to resume scanning.

The **Diagnostics** section (tap to expand) shows the raw decoded words from both BLE characteristics and a rolling log of the last 40 samples. Use **Export CSV** to share the full log for further analysis (e.g. mapping the unknown words to dynamo charge current or power).

## License

MIT — see [LICENSE](LICENSE).
