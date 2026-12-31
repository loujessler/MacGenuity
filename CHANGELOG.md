# Changelog

All notable changes to MacGenuity are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.1] — 2026-12-31

- Right-click or Control-click the menu bar icon to quit MacGenuity. A regular click still opens the device panel.
- Adjust mouse wheel speed from 0.5× to 3× in Settings → General → Mouse wheel. The slider works with or without smoothing and leaves trackpad gestures unchanged.

## [1.2.0] — 2026-12-31

- Keep the last known mouse battery percentage in the menu bar for up to two hours after the last reading while the mouse sleeps.
- Add independent smooth scrolling and reverse direction controls for mouse wheels in Settings → General, powered by [SmoothWheel](https://github.com/AntonMazur/SmoothWheel). Both are opt-in and leave trackpad gestures unchanged.

## [1.1.6] — 2026-12-16

- Recover readable settings from partially damaged collections and preserve the original data before saving changes.
- Keep identified Pulsefire Haste Wireless profiles together across USB and wireless use. Wait for the selected mouse after wake and keep previews separate from saved lighting.
- Retry interrupted SoloCast mute reads, coalesce volume changes and confirm the selected CoreAudio channel.
- Check QuadCast 2 S controller compatibility before sending frames, report interrupted effects and support keyboard painting.
- Keep device serials and home paths out of normal logs. Update Sparkle to 2.11.0 and restrict updates to app bundles.

## [1.1.5] — 2026-12-02

- The selected language, device refresh interval and low-battery threshold in Settings now use dark text in light mode and light text in dark mode. The Settings and More buttons in the menu bar panel follow the same colours.

## [1.1.4] — 2026-12-02

- Choose a light, dark or system appearance in Settings → General. The choice applies immediately and is restored at launch.
- The Settings tab highlight slides between sections, including after device refreshes, and follows Reduce Motion. The device list divider stays below the toolbar.
- Device rows use a single focus outline on macOS 14 and later. Secondary settings buttons, including the lighting effect and hex colour controls, use white text on a dark background in both appearances.

## [1.1.3] — 2026-12-02

- Restored the native macOS 27 appearance of the Devices, General and About tabs and the menu bar panel seen in the SoloCast test build.

## [1.1.2] — 2026-12-01

- The menu reconnects to the selected mouse after macOS wakes, including when its USB receiver takes a few seconds to return. A sleeping mouse stays visible alongside connected microphones.
- Diagnostics groups each HID interface’s identifiers and report sizes and adapts the packet controls to the window width and app language.

## [1.1.1] — 2026-12-01

- Choose the app language in Settings → General. Select System default to follow macOS again, or relaunch from the same pane to apply a change immediately.

## [1.1.0] — 2026-11-30

- The menu, Settings, Diagnostics, notifications and permission prompts follow the macOS app language. MacGenuity and its README are available in English, German, French, Brazilian Portuguese and Russian.

## [1.0.8] — 2026-11-29

- Mouse settings open faster, including while a microphone is being polled. Collapsed sections preserve draft DPI, lighting and button settings without laying out their controls.

## [1.0.7] — 2026-11-29

- Unified the app icon and menu bar mark with an original MacGenuity monogram. The compact battery ring is easier to read in both appearances.
- Reorganised the menu around the connected mouse, its connection and live readings, with separate microphone controls and labeled actions.
- Updated Settings, Diagnostics and the Input Monitoring help with consistent panels, clearer labels and better contrast in light and dark mode.
- Settings shows one row for a Pulsefire Haste Wireless and labels its active connection. MacGenuity uses the mouse's internal identifier to distinguish different mice of the same model.

## [1.0.6] — 2026-11-29 (local build)

- Settings shows one row for a Pulsefire Haste Wireless and labels its current connection. MacGenuity checks the mouse's internal identifier to distinguish different mice of the same model.

## [1.0.5] — 2026-11-29

- The menu bar shows battery percentage inside a compact ring. A small bolt marks charging, and the percentage can be hidden in Settings.
- The original Pulsefire Haste Wireless switches to the USB cable when the corresponding receiver is still plugged in. Settings labels the cable and wireless receiver separately.

## [1.0.4] — 2026-11-24

- Fixed a SoloCast mute mismatch that could make Google Meet report a muted system input while the microphone was transmitting. On the HP SoloCast `03F0:078B` revision `4112`, the menu and Settings use the microphone’s USB mute control. Other SoloCast revisions use the touch sensor.
- If macOS already reports the SoloCast muted, choose **Unmute in macOS** in the menu or device settings to clear that input’s system mute. MacGenuity reads the result back. Startup, polling and reconnecting leave mute unchanged.

## [1.0.3] — 2026-11-23

- Removed the onboard keyboard macros that could pause pointer movement on the original Pulsefire Haste Wireless. Its native rear and front buttons send Mouse4 and Mouse5.
- Profiles from 1.0.1 and 1.0.2 still open. To replace a legacy shortcut already stored on a mouse, choose **Mouse → Back** or **Mouse → Forward** for that side button in **Settings → Devices → Buttons** and click **Apply**.

## [1.0.2] — 2026-11-23 (local build)

- The original Pulsefire Haste Wireless can store Back (⌘[) and Forward (⌘]) on its side buttons for use across macOS apps. Each press sends a single keyboard chord followed by its release. Select the shortcuts in Settings → Devices → Buttons, or choose Mouse → Back and Forward to restore Mouse4 and Mouse5.

## [1.0.1] — 2026-11-23 (source tag)

- Added onboard macOS Back (⌘[) and Forward (⌘]) shortcuts for the two side buttons of the original Pulsefire Haste Wireless. Choose them in Settings → Devices → Buttons for Safari history navigation. They work across applications with MacGenuity closed. The Mouse menu still offers the original Mouse4 and Mouse5 assignments for games.
- The stable update was held after a report of a pause in pointer movement after pressing a side button.

## [1.0.0] — 2026-11-23

- The redesigned menu shows battery, active DPI and wheel colour with red and brushed-metal detailing from the app icon. The original Haste Wireless reads its onboard settings when the menu opens. Battery history, trend, firmware and USB identifiers now live in Settings → Devices.
- Fixed Static, Breathing, Spectrum and Trigger fade on the original Pulsefire Haste Wireless. Brightness and colour intensity now scale the onboard animation frames. The USB receiver acknowledges each update. Tested on a physical mouse by reading the frames back at multiple intensities.
- Corrected Haste Wireless DPI steps, active-slot numbering and side-button mappings. Selecting DPI preserves the existing wheel animation. A sleeping mouse is identified through its receiver.
- Lighting, DPI and Buttons open faster. Colour pickers and button-assignment options are built when needed.
- Added battery monitoring for the Pulsefire Haste 2 Wireless receiver. The new profile has protocol tests and awaits physical verification. Added a device support table and native interface preview to the README.
- This universal release supports macOS 13 and later. Versions 0.4.0 and later can install it through the signed Sparkle update feed.

## [0.4.2] — 2026-11-22

- Pulsefire Haste Wireless uses the receiver's vendor-defined control interface. A denied Input Monitoring grant no longer blocks a receiver that macOS allows the app to open. Device discovery observes attachments without opening every mouse and keyboard interface.
- MacGenuity checks the connected device at startup and on reconnection. It asks for Input Monitoring when a protected interface requires it. When macOS has already recorded a denial, the app shows its own recovery window with System Settings and relaunch actions. SoloCast audio and notification permissions remain independent.
- Relaunch now waits for the previous process to exit before reopening the same app. Reset Access & Relaunch resets only this app’s Input Monitoring entry, proceeds only if the reset succeeds, and reports failures.
- Identical USB receivers can be selected independently. Reconnecting a receiver restores its saved settings, and connecting a second one leaves the active mouse selected.
- Applying DPI or button changes preserves pending lighting edits. Button remapping sends only edited assignments, and the DPI editor keeps at least one level enabled.
- Battery history and low-battery alerts are tracked per receiver. The graph uses the time of each reading, and the menu distinguishes an unavailable reading from an empty battery.
- The colour picker validates the entire hex value. Device controls have clearer accessibility labels, Diagnostics shows the result of each command, and QuadCast 2 S lighting controls wait for an unambiguous microphone connection.
- Public builds remain ad-hoc signed. For devices that actually need Input Monitoring, macOS may require a new grant after an update. Enable the installed copy in System Settings and relaunch.

## [0.4.1] — 2026-11-22

- Settings opens on Devices and shows the connected mouse's controls. The technical Profiles tab and the driver badge in the menu bar have been removed. DPI levels and saved lighting presets remain available.
- Connecting or unplugging a HyperX receiver triggers device discovery immediately. A connected SoloCast or another detection-only HID device no longer takes the mouse's place. Viewing microphone settings leaves mouse controls connected.
- Discovery and the HID connection use the same interface ranking, including a stable tie-break for composite receivers. When different supported mouse models are attached, the current mouse stays selected until it is disconnected or another mouse is chosen.
- The device pane now shows connection progress, permission actions or an unavailable state instead of asking the user to reselect a driver.

## [0.4.0] — 2026-11-22

- Check for a new stable version from the menu bar or Settings → General. Sparkle downloads the update from GitHub Releases and handles installation and relaunch.
- Automatic checking and installation are enabled by default. Both preferences can be changed in General. Automatic updates normally install on quit.
- The app verifies the Ed25519 signature of the update feed and downloaded disk image before extraction. Stable tag builds publish the signed feed and universal DMG together after tests pass on Intel and Apple Silicon.
- To enable updating from 0.3.2 or earlier, quit MacGenuity and install this DMG in Applications once. The macOS application signature remains ad-hoc and Input Monitoring may need approval after an upgrade.

## [0.3.2] — 2026-10-13

### Changed
- Startup now requests Input Monitoring and notification authorization independently of menu-bar view rendering. Permission requests do not wait for a full HID probe; already granted permissions are not requested again. macOS controls whether a previously denied request can display another prompt.
- About displays only the public semantic version (`0.3.2`), without the internal build number, and links to the release history.
- The Devices sidebar is contained inside its tab with a resizable divider. It no longer changes the window-level navigation layout or shifts the top settings tabs.
- Releases ship as a compressed DMG containing `MacGenuity.app` and an Applications shortcut for drag-and-drop installation.
- DMG packaging checks the source signature, image checksum, mounted app signature, version and Applications shortcut. CI publishes the verified universal DMG.

### Verification and limitations
- Added startup permission regression checks for granted, unknown and denied HID access, including absence of a blocking probe during authorization.
- Local build and DMG creation/mount/signature checks pass. Public versions follow `major.minor.patch`; the internal bundle build number remains available to macOS only.
- The app remains ad-hoc signed and non-notarized. DMG packaging does not remove Gatekeeper or Input Monitoring requirements.

## [0.3.1] — 2026-10-13

Lighting persistence and settings interaction fixes for Pulsefire mice.

### Fixed
- Live lighting now updates the current per-device state and automatically saves the settled selection after 500 ms. Preview frames do not send commits; explicit Apply and the debounced save send the profile's existing commit packet after the lighting command.
- DPI colour feedback restores the latest Live selection instead of an older applied effect. Temporary DPI flashes remain uncommitted.
- New edits and device changes invalidate pending saves. Cancelled lighting commands are rejected before transport access, and failed previews are not recorded as applied.
- A newly launched copy activates the first running MacGenuity and exits before starting HID access, preventing two new app instances from sending competing lighting commands. Older versions cannot enforce this guard themselves.
- HID discovery runs on the device-service actor instead of synchronously on the UI actor.
- Native builds no longer return a failure exit status merely because an icon temporary directory has already been removed.

### Interface
- Lighting, DPI and Buttons use full-width disclosure buttons with immediate layout changes. Editors are created on first use; collapsing retains their unsaved edits.
- Settings are resizable, with more space for device controls and consistent bordered panels, spacing and larger colour swatches.
- Live preview explicitly explains automatic saving. Speed appears only for animated effects; colour intensity and experimental direct streaming live under Advanced.
- Shorter DPI and button guidance, and accessible colour swatch labels.

### Verification and limitations
- Added regression coverage for Live autosave, coalescing, DPI restoration, cancellation on device selection and failed-preview persistence.
- Physical colour retention and measured disclosure latency still require a device/UI acceptance check. macOS window automation timed out during this pass, and HID access for the newly signed build was not confirmed.
- Ad-hoc signed, not notarized. Updating can require granting Input Monitoring again. No new third-party dependencies; macOS 13+ remains supported.

## [0.3.0] — 2026-10-13

Reliability and release audit focused on SoloCast and the original Pulsefire Haste Wireless, retaining the compact menu and per-device settings layout. Includes the previously merged QuadCast 2 S work.

### Added
- Full QuadCast 2 S LampArray discovery: 108 individually addressable RGBI lamps, live 12 × 9 cylindrical geometry, and device-declared ~30 FPS rate limiting.
- Static colour plus seven geometry-aware host effects with editable eight-colour palettes, path, direction, speed, repeats, trail, softness, and brightness controls.
- Interactive 108-cell lighting painter and a persisted 32-frame animation editor with loop / ping-pong and hold / cross-fade playback.
- Atomic 108-lamp frame streaming through fourteen Lamp Multi Update reports, clean cancellation, and automatic firmware-animation recovery after stream failures.
- One-click return to the firmware animation and complete per-microphone effect-state persistence.
- Hardware-free protocol and renderer regression suite covering captured descriptors, frame batching, every effect, preference migration, and persistence.
- Expanded verified QuadCast 2 S packet, geometry, timing, and transport notes in `docs/quadcast-2s-protocol.md`.

### Fixed
- Haste now wins profile resolution over the generic mouse driver. Its DPI batch delegates to the complete NGENUITY-style bitmap/value/colour/active-slot sequence instead of enabling every slot and selecting the final one.
- Single-level writes address DPI slot 5 correctly instead of overwriting slot 4. DPI state is normalized to five bounded slots, with at least one enabled and an enabled active slot.
- A valid 0% battery report is accepted. Failed refreshes and permission loss clear stale battery/profile state.
- Sidebar enumeration and transport selection rank HID interfaces consistently. Disconnecting a selected device no longer redirects pending control writes to another device.
- Device changes, explicit lighting edits and shutdown cancel delayed DPI colour restoration and direct-colour keepalive. An older suspended DPI action cannot overwrite a newer lighting edit.
- Device state is published before editor hydration. Live preview includes brightness, speed and effect changes, preserves the stored LED target, skips initial hydration, and cancels queued frames when an editor closes.
- Deleting multiple lighting presets no longer shifts indices and crashes or removes the wrong preset.
- SoloCast mute/volume changes refresh only audio state instead of queuing full mouse HID probes. Controls reflect CoreAudio write capabilities, and default-input changes are observed immediately.
- SoloCast no longer shows irrelevant RGB-controller or hardware-gain-dial guidance. A microphone-only menu no longer reports that no mouse is connected.
- Monitoring starts with the menu-bar label, without requiring the user to open the dropdown first.
- Unsupported HID report types can reach the feature-report fallback; permission errors are propagated correctly. Device-removal callbacks no longer retain the HID service indefinitely.
- Concurrent log entries receive synchronized IDs. Oversized diagnostics commands are rejected instead of silently truncated; signed hex bytes are rejected.
- QuadCast 2 S lighting operations invalidate older suspended operations when switching effects or returning control to firmware.
- Permission reset waits asynchronously and handles launch failures without blocking the UI.
- The optional installer verifies and stages the bundle before replacing an existing installation, with rollback on replacement failure.
- Donation-page links use DOM text and HTTPS validation instead of remote HTML interpolation; failed clipboard/fetch operations show accurate status.

### Build and verification
- Added hardware-free mouse protocol, profile matching, persistence/state normalization and view-model regression tests in `Tests/Regression/run.sh`.
- Added GitHub Actions checks on Apple Silicon and Intel with pinned checkout, read-only permissions, both test suites and universal-bundle validation.
- Builds treat compiler warnings as errors and use an installed macOS 26 SDK when a Command Line Tools installation lacks the SwiftUI macro plugin required by its newer SDK. Explicit `SDKROOT` remains supported.
- Build temporary icon/entitlement files are cleaned up on failure.
- No third-party application dependencies were added. Version is 0.3.0, build 5; minimum deployment target remains macOS 13.
- Local protocol/view-model, QuadCast 2 S and installer rollback tests pass. Native and universal builds pass bundle/signature validation; the release archive is produced by the Intel GitHub Actions runner.

### Known Issues
- Physical-device acceptance remains incomplete: the connected original Haste Wireless was identified as VID `03F0`, PID `028E`, but end-to-end control on the new build was blocked by unconfirmed Input Monitoring access. No SoloCast was connected during this audit. Hardware-free tests do not replace these checks.
- This release is ad-hoc signed, not Developer ID signed or notarized. Gatekeeper approval is still required; the optional installer removes quarantine only from its staged MacGenuity bundle.
- Hardware-specific features without verified protocols remain unavailable: mouse polling-rate configuration, macros, firmware updates and full NGENUITY feature parity. Experimental mouse effects remain explicitly marked.
- Identical mice with the same VID/PID still share selection and persisted settings; independent control of multiple identical units is not implemented.
- QuadCast 2 S polar-pattern state and controls are intentionally unavailable. A candidate status-report mapping did not reliably match the physical selector, so the app omits the feature rather than displaying unverified state.

## [0.2.1] — 2026-05-12

A maintenance release that adds universal-binary packaging and documents
Gatekeeper / icon-cache pitfalls users hit on the 0.2.0 GitHub zip.

### Added
- **Universal (fat) binary build.** `HYPERX_UNIVERSAL=1 ./build.sh` compiles the project for `arm64` and `x86_64` separately and merges the slices via `lipo`. Required for a single release zip that runs on both Apple Silicon and Intel Macs.
- **Centralised `trap EXIT` cleanup** in `build.sh`. The previous code had two competing `trap EXIT` handlers that silently overrode each other; tempfiles from one would leak whenever the other path ran.

### Documentation
- New **"Distributing to other Macs (quarantine + notarization)"** section in README. Walks both users (`xattr -dr com.apple.quarantine ...`) and releasers (full Developer ID + `notarytool` + `stapler` pipeline) through the "the app is damaged" Gatekeeper dialog.
- New **Troubleshooting** section covering stale Launch Services / Icon Services caches after a bundle-identifier change. Documents the `lsregister -f` + `iconservices.store` reset + `killall Dock/Finder/SystemUIServer` recipe.
- README "Build" / "Distribution build" sections rewritten to call out universal-binary packaging and note that Apple Development certs cannot distribute apps to other Macs — only Developer ID certs (Apple Developer Program membership required) can.

### Known Issues
- Public 0.2.x GitHub builds are NOT notarized. Users see the "damaged app" dialog and have to run `xattr -dr com.apple.quarantine /Applications/MacGenuity.app` once after install. Fixed permanently when a notarized build with a Developer ID cert is published.

---

## [0.2.0] — 2026-05-12

A large feature release: per-device settings sidebar, button remapping, microphone controls with push-based state sync, and the QuadCast / SoloCast / DuoCast family is now recognised.

### Added
- **Per-device settings sidebar** (BetterDisplay-style). The Settings window's **Devices** tab lists every attached HyperX peripheral on the left; the detail pane on the right shows only the controls that device actually supports — lighting and DPI for mice, audio properties for microphones.
- **Button remapping** via the NGenuity2 `0xD4` packet. Middle / side / DPI buttons can be re-bound to mouse functions, media keys, or DPI cycle. State is persisted per-device and committed to the mouse with a final `DE 03 00` packet so it survives a reboot.
- **HyperX QuadCast / QuadCast S / QuadCast 2 / QuadCast 2S / DuoCast / SoloCast detection.** Dedicated `QuadCastProfile` claims them by VID/PID (Kingston `0x0951` and HP `0x03F0`) and product name. Prevents the mouse driver from accidentally probing them with Pulsefire packets.
- **Microphone mute and volume controls.** Toggle a switch in the menu-bar tray or in Settings → Devices; volume slider in the detail pane writes back via CoreAudio's `kAudioDevicePropertyMute` / `kAudioDevicePropertyVolumeScalar`.
- **CoreAudio property listeners.** Physical tap-to-mute on a QuadCast / SoloCast now flips the in-app toggle within ~50 ms — no waiting for the next poll tick. Listeners are installed on the device-list selector plus per-device on Mute / Volume, both `Main` and legacy element-1 channels.
- **Custom branded menu-bar icon** loaded from `Resources/MenuBarIcon.pdf` (preferred) or `MenuBarIcon.png`. Falls back to a programmatically-drawn `HyperXMark` template if no asset is shipped.
- **Custom app (Dock) icon** support: drop a single `Resources/AppIcon.png` (1024 × 1024) and `build.sh` auto-compiles all the required `.iconset` sizes through `sips` + `iconutil`. `Resources/AppIcon.icns` is copied as-is if you'd rather ship a pre-built icon set.
- **First-launch TCC prompt.** `requestAccessIfNeeded` is invoked at startup so macOS shows the Input Monitoring dialog immediately instead of leaving the app silently denied forever.
- **One-click Relaunch button** in the permission section. macOS pins Input Monitoring grants to a binary's cdhash and a running process can't see a fresh grant until it restarts; one button quits-and-reopens.
- **Apple Development cert auto-detection** in `build.sh`. With a stable signing identity in your keychain, cdhash stops changing between rebuilds and Input Monitoring permission survives all subsequent builds.
- **`HYPERX_ALLOW_DEBUG` env override** in `build.sh` to force the `com.apple.security.get-task-allow` entitlement on/off regardless of the detected signing identity.

### Changed
- Lighting and DPI editors moved out of top-level tabs into the device they belong to. There's no longer a global "Lighting" or "DPI" view that's stuck on whichever device the user picked last.
- Lighting / DPI / Buttons sections in the device detail pane are now collapsed by default (`DisclosureGroup`). A freshly-opened device shows a clean list of features rather than dumping every control on screen at once.
- "Live update" — streaming colour to the device while sliders move — is enabled by default. The editor is now its own preview.
- Menu-bar tray icon switched from the generic `computermouse` SF Symbol to a HyperX-style monochrome mark drawn as a template NSImage. Adapts automatically to dark / light menu bars.
- `DefaultHyperXProfile.match()` opts out of devices whose product name contains "cast" / "cloud" / "headset" / "alloy". Without this, a SoloCast (VID `0x03F0`) would score 0.6 against the mouse profile and start receiving Pulsefire packets it didn't understand.
- `HyperXDeviceService.probe()` gracefully skips empty packet lists. Profiles like QuadCast that declare the `.info` capability but have no actual HID command to send no longer surface a misleading `readTimeout` error.
- `build.sh` auto-detects signing identity in priority order: `HYPERX_SIGN_IDENTITY` env → `"MacGenuity Dev"` → first available `"Apple Development:"` cert → ad-hoc fallback. Pass `HYPERX_SIGN_IDENTITY="-"` to force ad-hoc.
- `CFBundleIdentifier` changed from `com.local.macgenuity` to `io.github.loujessler.macgenuity` for public distribution.
- `NSInputMonitoringUsageDescription` rewritten to cover lighting, DPI, and button remapping in addition to battery.
- Version bumped to `0.2.0` (build `3`).

### Fixed
- **Stale battery glyph after device switch.** Unplugging a Pulsefire while a QuadCast remained attached used to leave the mouse's battery percentage stuck in the menu bar forever. `refresh()` now clears cached `info` / `battery` / `lastUpdate` whenever the active fingerprint changes or the new profile lacks the `.battery` capability.
- **Error triangle when only a microphone is attached.** SoloCast was being matched by `DefaultHyperXProfile`, which then tried to talk Pulsefire to it and reported `HIDError.deviceNotFound`. Fixed at both the profile-match layer (opt-out for audio devices) and the menu-bar icon layer (no triangle when at least one HyperX device is connected).
- **Tray icon "jump" between Live / Muted states.** The toggle label was 4 vs 5 characters wide; the switch now sits at a fixed `minWidth: 90`.
- **App crash if `donations.json` is missing or malformed.** `DonationConfig.init` no longer calls `fatalError` — falls back to an empty config and logs a warning. The About pane skips rows whose address didn't load.
- **Menu-bar icon disappearing for large source PNGs.** Custom PDFs / PNGs are now baked into a 22 pt-tall bitmap NSImage so a 1536 × 1024 source no longer blows up the menu-bar slot.
- **lldb / debugger attach blocked by hardened runtime.** Dev builds (Apple Development / "MacGenuity Dev" identity) now ship with the `com.apple.security.get-task-allow` entitlement. Automatically stripped for Developer ID signs to remain notarization-eligible.

### Improved
- Permission-section help text rewritten to explain the real root cause (cdhash binding) and walk the user through removing the stale TCC entry instead of suggesting an unrelated workaround.
- Microphone toggle logic flipped to a "switch = is mic live?" model in both the tray and Settings — matches expected macOS UX (ON = active, OFF = muted).
- `build.sh` resource copy uses an explicit whitelist (`MenuBarIcon.pdf|png|@2x.png`, `AppIcon.icns|png`). Only named files end up in the bundle; experiment files left in `Resources/` won't accidentally ship.
- Temporary entitlements plist created via `mktemp` and cleaned up through `trap EXIT`.

### Removed
- Top-level Settings tabs `Lighting` and `DPI` (their controls now live inside each device).
- The `mouse.slash` SF Symbol fallback and the menu's "Recheck" permission button (both superseded by the `HyperXMark` template image and the new "Relaunch" button).

### Known Issues
- TCC permission still requires one manual cycle on first install: grant in System Settings → click Relaunch in the tray. The OS deliberately doesn't propagate TCC grants into a running process.
- **QuadCast RGB lighting and polar-pattern selection are NOT implemented yet.** The profile declares only `.info` capability; community protocol notes are documented in `QuadCastProfile.swift` and link to [Ors1mer/QuadcastRGB](https://github.com/Ors1mer/QuadcastRGB) and [j-muell/QuadcastRGB2S](https://github.com/j-muell/QuadcastRGB2S).
- Ad-hoc signing (no Apple Development cert in keychain) still regenerates cdhash per build, forcing a re-grant of Input Monitoring after every rebuild. Use a stable Apple Development or self-signed identity to avoid this — see README.

### Build / Packaging
- Custom build script: `./build.sh` produces `build/MacGenuity.app`.
- Architecture auto-detected from `uname -m` (`arm64` or `x86_64`).
- Signing identity auto-detected: `HYPERX_SIGN_IDENTITY` env → `"MacGenuity Dev"` → first `"Apple Development:"` cert → ad-hoc.
- Pass `HYPERX_SIGN_IDENTITY="-"` to force ad-hoc, or `HYPERX_ALLOW_DEBUG=0` to strip the debug entitlement.

### Notes for Release
- For a public distribution build, set `HYPERX_SIGN_IDENTITY="Developer ID Application: <name> (<TEAM_ID>)"` and `HYPERX_ALLOW_DEBUG=0`. Then run `xcrun notarytool submit` against the resulting `.app`.

---

## [0.1.0] — Initial release

The first tagged release of MacGenuity. Pure-Swift, dependency-free macOS menu-bar utility for HyperX devices.

### Added
- Mouse battery monitoring in the menu bar (percent + charging state) with configurable poll interval.
- Battery-history sparkline and trend indicator.
- HyperX microphone enumeration via CoreAudio.
- Interactive lighting editor: RGB picker with coloured-track sliders, hex input, live preview, recent-colours strip, named presets.
- DPI editor with per-profile colour indicator and 50 – 16 000 DPI range, NGenuity-style batch apply.
- Pulsefire-family lighting & DPI protocol support (`DefaultHyperXProfile`, `PulsefireHasteProfile`).
- Score-based `ProfileRegistry` for community-extensible device profiles.
- Diagnostics window: live log tail, candidate list, raw-packet sender.
- Low-battery system notification (throttled, opt-in).
- Launch-at-login via `SMAppService`.
- Structured file logging with 5 MB rotation, mirrored to `os_log`.
