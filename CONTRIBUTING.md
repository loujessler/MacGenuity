# Contributing

Thanks for considering a contribution. The most valuable thing the project needs is **device-profile coverage** — every HyperX product family that has its own protocol quirks deserves its own profile.

This document covers the practical bits. The architecture itself is documented in [README.md](README.md), and the profile-authoring guide lives at [MacGenuity/Infrastructure/HID/Profiles/PROFILES.md](MacGenuity/Infrastructure/HID/Profiles/PROFILES.md).

## What we accept

| Kind | Notes |
| --- | --- |
| New device profiles | Highest priority. See [PROFILES.md](MacGenuity/Infrastructure/HID/Profiles/PROFILES.md). |
| Protocol fixes | Welcome — include a short note on how you confirmed the new packet shape. |
| UI / UX improvements | Welcome. Keep the menu compact. |
| New features | Open an issue first to discuss scope. |
| Refactors | Smaller is better. Don't bundle refactors with features. |

## Local setup

```bash
git clone <repo>
cd MacGenuity
./build.sh
open build/MacGenuity.app
```

Requires Xcode Command Line Tools only (`xcode-select --install`). No `Package.swift`, no Xcode project — every Swift file under `MacGenuity/` gets compiled by `build.sh`.

To request Input Monitoring again, use **Reset Access & Relaunch** in the permission window. It resets the Input Monitoring entry for this bundle identifier, which can affect other copies using the same identifier. For a local build, the equivalent command reads the identifier from the built app.

```bash
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' build/MacGenuity.app/Contents/Info.plist)" &&
    test -n "$bundle_id" && tccutil reset ListenEvent "$bundle_id"
```

For development without re-granting on every rebuild, see the **TCC and code signing** section in `README.md` (create a self-signed `MacGenuity Dev` cert in Keychain Access — `build.sh` picks it up automatically).

## Coding conventions

- **Layering.** UI never imports `IOKit` or `CoreAudio`. System APIs live in `Infrastructure/`. Models in `Domain/` are pure values. The view model orchestrates services through protocols.
- **Concurrency.** UI is `@MainActor`. HID I/O lives inside the `HyperXDeviceService` actor and is serialized. Don't introduce parallel HID writes.
- **Errors.** Throw a typed error from `Domain/Errors.swift`, not a stringly-typed one. Add a new case there if needed.
- **Logging.** Use `FileLogger.shared.{debug,info,warning,error}(.channel, "...")`. Don't `print`. Pick the right channel — log lines are filtered by channel in the diagnostics window.
- **No emoji** in code or commit messages unless the user asks.
- **No comments restating WHAT the code does.** Comments explain non-obvious WHY. Name things well instead.
- **No force unwraps** outside test fixtures.

## Submitting

1. Fork the repo, branch off `main`.
2. Make your change.
3. Run `./build.sh`. The build must produce zero warnings.
4. Test manually with your device (and ideally with the device pulled mid-poll — the app should not crash and should resume after replug).
5. Push and open a PR. In the description, include:
   - The device involved (VID/PID, product name).
   - What you tested.
   - A screenshot of **Menu → Diagnostics** showing the resolved profile, if relevant.

## Adding a device profile (5-line summary)

1. Copy `MacGenuity/Infrastructure/HID/Profiles/DefaultHyperXProfile.swift` to `MyDeviceProfile.swift` in the same directory. Keep only capabilities verified for your device.
2. Adjust packet bytes for your device.
3. Return a score above 0.95 only for a verified model and control interface.
4. Add `MyDeviceProfile()` in `ProfileRegistry.profiles`.
5. Open a PR.

The full guide: [MacGenuity/Infrastructure/HID/Profiles/PROFILES.md](MacGenuity/Infrastructure/HID/Profiles/PROFILES.md).

## Code of conduct

Be civil. Disagree about technical things, not about people.

## License

By contributing, you agree to license your contribution under the [MIT License](LICENSE).
