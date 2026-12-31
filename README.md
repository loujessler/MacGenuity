<p align="center">
  <img src="MacGenuity/Resources/AppIcon.png" width="104" height="104" alt="">
</p>
<h1 align="center">MacGenuity</h1>
<p align="center"><strong>English</strong> · <a href="README.de.md" lang="de">Deutsch</a> · <a href="README.fr.md" lang="fr">Français</a> · <a href="README.pt-BR.md" lang="pt-BR">Português (Brasil)</a> · <a href="README.ru.md" lang="ru">Русский</a></p>
<p align="center"><strong>HyperX controls in your Mac’s menu bar.</strong></p>
<p align="center">Check your mouse battery, DPI and lighting at a glance. Manage your microphone and configure supported devices in Settings.</p>
<p align="center">
  <a href="https://github.com/loujessler/MacGenuity/releases/latest"><img src="https://img.shields.io/badge/Download_for_macOS-A71933?style=for-the-badge&amp;logo=apple&amp;logoColor=white" alt="Download MacGenuity for macOS"></a>
</p>
<p align="center">macOS 13+ · Apple Silicon and Intel</p>
<p align="center">
  <a href="#get-started">Get started</a> ·
  <a href="#compatible-devices">Compatible devices</a> ·
  <a href="CHANGELOG.md">Release notes</a>
</p>

![MacGenuity in dark and light mode, showing a Pulsefire Haste Wireless charging over USB and a muted SoloCast.](docs/menu-preview.png)

<p align="center"><sub>MacGenuity 1.1.2</sub></p>

## What you can do

- **See when to recharge.** The menu bar ring shows battery percentage and charging status. Settings offers low-battery alerts and up to 10 hours of battery history. When the receiver reports sleep, the ring keeps the last reading for up to two hours.
- **Tune your mouse.** On the original Pulsefire Haste Wireless, see active DPI and wheel lighting in the menu. Edit five DPI levels, save lighting presets and remap supported buttons in Settings.
- **Adjust scrolling.** In **Settings → General → Mouse wheel**, set speed from 0.5× to 3×, enable smoothing or reverse the direction. These controls use [SmoothWheel](https://github.com/AntonMazur/SmoothWheel) integration and require **Accessibility** access. They apply to all standard mouse wheels and leave trackpad gestures unchanged.
- **Manage your microphone.** See mute and default input status, adjust the input level where supported, and control hardware mute on compatible SoloCast units. The QuadCast 2 S also has a per-LED lighting editor. Use the arrow keys to select a lamp and Space to paint it.

## Get started

1. Download the universal DMG. [Latest stable release](https://github.com/loujessler/MacGenuity/releases/latest)
2. Open the DMG, drag **MacGenuity** to **Applications**, then launch it.
3. Click the MacGenuity icon or battery ring in the menu bar. Open **Settings → Devices** to configure a connected device. Right-click or Control-click the icon and choose **Quit MacGenuity** to exit.

Open **Settings → General → Language** to choose a language for MacGenuity. Select **System default** to follow macOS. Click **Relaunch to apply language** to switch now, or use the new language the next time you open the app.

Choose **Settings → General → Theme** to switch between light, dark and the current macOS appearance.

To update, choose **More → Check for Updates…** from the menu bar, or use **Settings → General → Check for Updates…**. Sparkle verifies the signed feed and download. **General** also controls automatic checks and installation. Versions earlier than 0.4.0 use a one-time DMG upgrade.

<details>
<summary>First launch and permissions</summary>

Public builds use ad-hoc signing. To verify a download, save the DMG and its `SHA256SUMS` from the same release, then run `shasum -a 256 -c SHA256SUMS` in the download folder. If Gatekeeper blocks the verified app, choose **System Settings → Privacy & Security → Open Anyway** when macOS offers it.

Grant **Input Monitoring** if MacGenuity asks for it, then relaunch. An ad-hoc update can require a fresh grant. Use **Already enabled?** in the permission window to reset a stale entry for MacGenuity. The app uses USB HID to read and configure supported peripherals, and CoreAudio to manage available microphone controls.

</details>

## Compatible devices

| Device | What MacGenuity supports |
| --- | --- |
| **Pulsefire Haste Wireless** (PF002) | Battery and charging, DPI levels, wheel lighting, button mapping and firmware. Cable and wireless receiver tested on hardware. |
| **Pulsefire Haste 2 Wireless** | Battery monitoring via its receiver. Protocol tests pass. Physical verification is pending. |
| **SoloCast** | Input level, sample rate and default input status. The tested USB revision supports a hardware mute switch. Other revisions use the touch sensor. |
| **QuadCast 2 S** | Audio controls, a 108-LED editor, spatial effects, custom animations and return to the microphone’s built-in lighting. |
| **Other Cast microphones** | CoreAudio controls and properties exposed by the device. |
| **Other Pulsefire mice** | Device-dependent support through the generic NGENUITY profile. |

<details>
<summary>Pulsefire Haste Wireless controls</summary>

MacGenuity uses the mouse’s internal ID to recognise the same device over the receiver (`03F0:028E`) and USB cable (`03F0:048E`). Settings shows one row with the active connection. Open the menu to see DPI, charging status and wheel colour. Move the mouse to wake it when the receiver reports it asleep.

Set DPI from 200 to 16,000 in steps of 100. Wheel effects include **Static**, **Breathing**, **Spectrum** and **Trigger fade**. Live preview saves changes after editing settles. The middle, side and DPI buttons can be remapped in **Settings → Devices → Buttons**.

The rear side button sends **Mouse4** and the front sends **Mouse5** by default. To restore those bindings after using the shortcuts from 1.0.1 or 1.0.2, set **Side back** to **Mouse → Back** and **Side forward** to **Mouse → Forward**, then click **Apply**.

</details>

<details>
<summary>SoloCast shows macOS muted</summary>

If a call app reports the SoloCast muted while people can hear you, look for **macOS muted** in MacGenuity. Choose **Unmute in macOS** when you want to clear the system mute for that input. Hardware mute in MacGenuity was verified on USB device `03F0:078B`, revision `4112`.

</details>

## Help

Open **More → Diagnostics…** to see detected USB interfaces, matched device profiles and filterable logs. To report a problem, include the app version, device model, connection type and the control or reading that failed. The USB vendor and product IDs are shown in **Settings → Devices → Device details** or **Diagnostics**. [Report an issue](https://github.com/loujessler/MacGenuity/issues/new)

## Build from source

Install the Xcode Command Line Tools with `xcode-select --install`, then run these commands from the repository root.

```bash
./build.sh
open build/MacGenuity.app
```

<details>
<summary>Developer notes, tests and release builds</summary>

SwiftUI views observe a main-actor `DeviceViewModel`. HID requests run on the device-service actor, and device profiles handle matching, packet encoding and reply parsing. CoreAudio listeners track microphone state. Sparkle handles updates.

```bash
bash Tests/Regression/run.sh
bash Tests/QuadCast2S/run.sh
swift Tests/Regression/DonationTests.swift
python3 -B Tests/Regression/release_test.py
python3 Tests/Regression/installer_test.py
python3 Tests/Regression/relaunch_test.py
python3 Tests/Regression/relaunch_test.py --reset
```

### TCC and code signing

Use a stable development identity to retain macOS privacy grants across builds. `build.sh` prefers `HYPERX_SIGN_IDENTITY`, a `MacGenuity Dev` identity, then an Apple Development identity. It falls back to ad-hoc signing.

To build and verify a universal DMG locally, run the commands below. `build.sh` recreates `build/` on every run.

```bash
HYPERX_UNIVERSAL=1 HYPERX_SIGN_IDENTITY=- HYPERX_ALLOW_DEBUG=0 ./build.sh
bash tools/package-dmg.sh
```

For a stable release, increment the public version and internal build number, update the changelog and tag the release commit `vX.Y.Z`. CI tests Apple Silicon and Intel builds and publishes the DMG, checksum and Ed25519-signed Sparkle feed. [Release workflow](.github/workflows/ci.yml)

Logs rotate at 5 MB and live in `~/Library/Logs/MacGenuity/MacGenuity.log`.

**Device protocol references**

- Original Haste Wireless. [USB captures](https://github.com/evan-razzaque/open-pulsefire-haste/tree/294f7f0edf6d8f4e1db668d08a85828c452c9f69/captures) · [PF002 protocol](https://raw.githubusercontent.com/okms/haste-control/472226f96dfc50ecc81f3657b615cea109651f1a/docs/PROTOCOL.md)
- Haste 2 Wireless battery reports. [Linux client](https://raw.githubusercontent.com/Tammo0987/hyperx-battery/2cac0deb57efd5979a76d89394929484d612848b/src/device.rs) · [Cross-platform client](https://raw.githubusercontent.com/vitaliishchudlo/haste2-battery-status/production/src/haste2_battery/protocol.py)
- QuadCast 2 S captured descriptors and LampArray geometry. [Protocol notes](docs/quadcast-2s-protocol.md)
- OpenRGB references for contributors exploring Alloy keyboards, Fury Ultra and Pulsefire Mat. [Alloy Origins Core](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXKeyboardController/HyperXAlloyOriginsCoreController) · [HyperX mouse mats](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXMousematController)

</details>

## About

MacGenuity is an independent open-source project released under the MIT License. Contributions are welcome, especially device profiles backed by hardware tests. [Contributing](CONTRIBUTING.md) · [Profile authoring guide](MacGenuity/Infrastructure/HID/Profiles/PROFILES.md) · [Support development](https://loujessler.github.io/MacGenuity/) · [License](LICENSE)
