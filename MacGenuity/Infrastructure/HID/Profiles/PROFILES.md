# Adding a device profile

A *profile* describes one HyperX product family: how to identify it, which features it supports, and how to encode its specific HID packets. The app picks the best-scoring profile from `ProfileRegistry` on every device discovery, so adding support for a new device is a self-contained task.

## TL;DR

1. Capture packets sent by the official software for your device.
2. Copy `DefaultHyperXProfile.swift` to `MyDeviceProfile.swift` and adjust packet bytes.
3. Tighten the `match(_:)` function so it returns a confidence > 0.95 only for *your* device.
4. Register your profile in `ProfileRegistry.profiles`.
5. Open a PR.

## What a profile must implement

A profile is an immutable Sendable class conforming to [`DeviceProfile`](../../../Domain/DeviceProfile.swift). The protocol is small:

| Method | Purpose |
| --- | --- |
| `identifier` / `displayName` / `author` | Strings shown in logs and the diagnostics window |
| `capabilities` | `OptionSet` advertising which features the device supports |
| `match(_:)` | Returns a `Double` in `[0, 1]` — confidence that this profile owns the given device |
| `infoRequests()` / `parseInfo(_:)` | Hardware-info request packets and parser |
| `batteryRequests()` / `parseBattery(_:)` | Battery request packets and parser |
| `lightingPackets(...)` | Build LED packets |
| `dpiPackets(...)` | Build DPI packets |
| `hasteSetupPacket()` / `hasteDirectFrame(_:)` | Optional — direct per-frame color updates |

`DefaultHyperXProfile` is a working reference implementation for NGenuity2-style mice (Pulsefire family). Most contributors only need to override `match(_:)`, the request bytes, and the parsers.

## Capturing packets from your device

You need to know the byte sequences your device speaks. Three options:

### A. The diagnostics window (recommended for additions)

If your device already shows up in the candidates list (the app sees it as HyperX-shaped and pulls a fingerprint), open **Menu → Diagnostics**:

- The window lists every HyperX-shaped HID interface with its full fingerprint (VID/PID, usage page, report sizes).
- The "Send raw" panel lets you paste a hex packet (e.g. `D2 20 00 08 FF 00 00 ...`) and inspect the response.
- Filter by level shows messages already collected. The packet panel targets the active, supported mouse only. The candidate list is for inspection. Normal builds start at Info and do not collect full packet dumps. Copy the explicit response from the panel and remove any personal identifiers before sharing.

Use this to verify packets you've collected from another source, or to probe the device's response to small variations of known packets.

### B. USB packet capture (necessary for new commands)

For commands not yet documented anywhere, capture the USB traffic from the official software:

- **macOS** supports the local regression suites below. For a Windows VM, capture inside the guest with the USB device passed through.
- **Windows**: USBPcap + Wireshark.
- **Linux**: `usbmon` + Wireshark.

Filter to `usb.transfer_type == 0x02` (interrupt) or `usb.transfer_type == 0x00` (control) on your device's bus/port. Match request → response pairs.

### C. Reuse community work

Several open-source projects have reverse-engineered HyperX protocols:

- [hyperx-pulsefire-haste](https://github.com/scarjit/hyperx-pulsefire-haste-control) — Haste-family commands
- [openrgb](https://gitlab.com/CalcProgrammer1/OpenRGB) — broad RGB device support including HyperX
- [solaar-style](https://github.com/pwr-Solaar/Solaar) — patterns for HID device control

If you base a profile on one of these, credit them in the `author` string.

## Writing `match(_:)`

The registry calls `match(_:)` against every detected candidate and picks the highest scorer. Conventions:

- `0.0` — opt out completely.

The generic profile requires a recognized Pulsefire model plus 64-byte feature reports or a 64-byte input/output pair. Its additive score includes 0.6 for a known vendor and is capped at 0.95. A family score of 0.7 can lose to the generic driver. Reserve 1.0 for a verified model, usage and report layout. Test the actual winner and the input-only interfaces of a composite receiver.

## Testing your profile

Run `bash Tests/Regression/run.sh` and `bash Tests/QuadCast2S/run.sh` from the repository root. Add captured replies, expected packets, truncated data and selection cases to the appropriate suite. These tests use no hardware.

Then check the advertised capabilities on the target device.

- [ ] Build and launch with your device plugged in.
- [ ] **Menu → Diagnostics** confirms the resolved profile is yours (the badge shows `identifier`).
- [ ] `infoRequests()` produces a non-empty `MouseInfo`.
- [ ] `batteryRequests()` produces a battery percent in 0–100.
- [ ] `lightingPackets(...)` actually changes the LEDs.
- [ ] `dpiPackets(...)` switches profiles and updates the on-mouse indicator.
- [ ] Pull the dongle while the app is running — status flips to `disconnected`, no crash, no `WARN` in the log.
- [ ] Plug it back in — auto-recovers within one polling interval.

## Capabilities

Advertise only what your profile implements. The UI hides controls for features the active profile doesn't support. For a battery-only headset:

```swift
let capabilities: DeviceCapabilities = [.info, .battery]
```

## Submitting

Open a PR with:

- `MyDeviceProfile.swift` under this folder
- The `MyDeviceProfile()` line in `ProfileRegistry.profiles`
- A short note in your PR description: device name, VID/PID, where you got the protocol from, what you tested

Include a screenshot of **Menu → Diagnostics** showing the device matched if you can.
