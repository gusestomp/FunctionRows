## Download

Grab the **DMG below** — universal binary (Apple Silicon + Intel), macOS 14+.

## Install

1. Open the DMG and drag **FunctionRows** to **Applications**.
2. **First launch:** macOS will warn that the app is from an unidentified
   developer (releases are ad-hoc signed — see below). Either:
   - Right-click the app in Finder → **Open** → click **Open** in the dialog, or
   - Open it once, then go to **System Settings → Privacy & Security** and
     click **Open Anyway**.
3. Optional: enable **Launch at login** in the app's menu.

## Why the first-launch warning?

FunctionRows is open source and releases are ad-hoc signed, not notarized with
a paid Apple Developer ID. The build is reproducible from this repository —
see the Actions tab for the exact CI that produced the DMG. If you prefer,
`make build` produces an identical app from source.

## Verifying what you run

The app never phones home, has no analytics, and needs no accessibility or
input-monitoring permissions. Everything it does is in this repository.
