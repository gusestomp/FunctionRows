# FunctionRows

<p align="center">
  <img src="docs/icon.png" width="192" alt="FunctionRows icon">
</p>

A macOS menu bar tool that applies the **"Use F1, F2, etc. keys as standard
function keys"** keyboard setting *per application*.

macOS only offers this as a global toggle (System Settings → Keyboard). With
FunctionRows you pick a system-wide default — media keys or function keys —
and the apps in your override list automatically get the opposite behavior
while they are frontmost. The menu bar icon shows the live state: a filled
F1 keycap for function-keys mode, an outline keycap for media-keys mode.

<p align="center">
  <img src="docs/popover.png" width="320" alt="FunctionRows menu bar popover">
</p>

## Download

Grab the latest DMG from [**Releases**](https://github.com/gusestomp/FunctionRows/releases)
— universal binary (Apple Silicon + Intel), macOS 14+. Drag it to
`/Applications`.

Releases are ad-hoc signed rather than notarized with a paid Apple Developer
ID, so macOS shows a one-time "unidentified developer" warning on first
launch: **right-click the app → Open → Open**, or click **Open Anyway** in
System Settings → Privacy & Security. After that it launches normally forever.
If you'd rather not deal with that, `make build` produces an identical app
from source in about a minute.

## Usage

1. Launch `FunctionRows.app` — an F1 keycap appears in the menu bar.
2. Focus the app you want to treat specially, open the menu, and click
   **"Always use … in \<app\>"** (or use the **+** button to pick any running app).
3. The segmented control sets the default mode used everywhere else.
4. The header toggle pauses/resumes switching without quitting.

Settings include **Launch at login** and **Restore previous keyboard mode on
quit** (also honored on SIGTERM/logout, so the keyboard never gets stuck in
an override mode).

On first launch the app adopts the mode your system is currently in as the
default, so it never silently reverts a choice you already made in System
Settings.

## Building

Requirements: Xcode, [xcodegen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```
make build      # generates the Xcode project and builds Release
make run        # builds and opens the app
make icon       # regenerates the app icon (Scripts/generate-icon.swift)
make e2e        # end-to-end test: drives real app switching and verifies
                # the live keyboard mode flips (activates Terminal/Finder!)
```

The generated `FunctionRows.xcodeproj` is intentionally git-ignored —
regenerate it any time with `xcodegen` or `make generate`.

### Cutting a release

Bump `CFBundleShortVersionString` in `project.yml`, commit, and push a
matching tag — the [release workflow](.github/workflows/release.yml) builds a
universal binary and publishes a DMG to Releases:

```
git tag v1.0.0 && git push origin v1.0.0
```

For daily use, copy `build/Build/Products/Release/FunctionRows.app` to
`/Applications` and enable *Launch at login* from the menu. Note the login
item points at the path you launched it from — enable it only after moving
the app to its final location.

## How it works

The System Settings toggle is backed by a live IOKit HID system parameter,
`HIDFKeyMode`, on `IOService:/IOResources/IOHIDSystem`. FunctionRows writes
that parameter through `IOHIDSetCFTypeParameter` (public IOKit API) whenever
the frontmost application changes, observed via `NSWorkspace` notifications.
No private frameworks, no accessibility/Input Monitoring permission, no
sandbox-breaking entitlements.

When you change the *default* mode in FunctionRows it is also persisted to
`com.apple.keyboard.fnState` in the global preferences domain, so System
Settings and the boot-time state stay coherent. Per-app flips are live-only
and never persisted.

Rules are stored in the app's UserDefaults
(`dev.zack.FunctionRows`): `FRDefaultMode`, `FROverrides` (bundleID → name),
`FRIsEnabled`, `FRRestoreOnQuit`.

## Notes & limitations

- The keyboard parameter is system-wide; the "per-app" behavior comes from
  flipping it quickly on focus changes. Apps never see intermediate states.
- If you change the toggle in System Settings while FunctionRows is running,
  FunctionRows will re-apply its own rules on the next app focus change.
  Pick one source of truth.
- The app is ad-hoc signed by default — fine for local use. Set
  `DEVELOPMENT_TEAM` in `project.yml` for distribution.
- Activity/log output: `log show --predicate 'subsystem == "dev.zack.FunctionRows"'`

## Prior art

[Fluor](https://github.com/Pyroh/Fluor) pioneered this mechanism. FunctionRows
is a modern, smaller SwiftUI reimplementation with a simpler rule model
(default + override list instead of per-app tri-state).

## License

MIT — see [LICENSE](LICENSE).
