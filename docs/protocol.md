# BLE Protocol — NC-17 Connect Appcon GT

All values are little-endian. Integer fields are 16-bit (2 bytes per word). The protocol was reverse-engineered from the discontinued NC-17 vendor app; field names below are inferred from observed behaviour.

## Service

| UUID | Description |
|------|-------------|
| `02FF807E-4061-11E3-91EA-CE3F5508ACD9` | Custom telemetry service |

## Characteristic: Battery (`battUUID`)

UUID: `4D18361D-8BBF-401F-AF6D-3F5983C794C1`

Read-only, polled every 1 s.

| Word (offset) | Type | Unit | Field |
|---------------|------|------|-------|
| w0 (bytes 0–1) | uint16 LE | mV | Battery terminal voltage — divide by 1000 for V |
| w1 (bytes 2–3) | **int16** LE | mA | Battery current — **positive = charging**, negative = discharge |
| w2 (bytes 4–5) | uint16 LE | % | State of charge (0–100) |
| w3+ | unknown | — | Not yet decoded |

**Charging threshold:** the app considers the battery to be charging when the current reading exceeds +50 mA (filters BLE idle noise).

## Characteristic: Harvest / USB (`harvUUID`)

UUID: `5B0F15BB-1B3E-468A-9BDE-2AF899DFA512`

Read-only, polled every 1 s.

| Word (offset) | Type | Unit | Field |
|---------------|------|------|-------|
| w0 (bytes 0–1) | unknown | — | Not yet decoded |
| w1 (bytes 2–3) | unknown | — | Not yet decoded |
| w2 (bytes 4–5) | uint16 LE | mV | USB rail voltage — divide by 1000 for V |
| w3 (bytes 6–7) | uint16 LE | mA | USB output current to connected load |
| w4+ | unknown | — | Not yet decoded — likely dynamo charge current / power |

## Notes

- The peripheral advertises as `APPCON3000` (Bluetooth device name).
- Polling via plain **Read** on both characteristics; the device does not appear to support notifications.
- Words w0–w1 of the harvest characteristic and w3+ of the battery characteristic have not yet been decoded. The CSV export captures all words; contributions welcome.
