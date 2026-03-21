# deepCopy

A lightweight native macOS clipboard manager that lives in your menu bar — similar to Windows’ **Win+V**, but for Mac.

**Latest release:** [GitHub Releases](https://github.com/YadavDeepankar/deepCopy/releases/latest) — download **`deepCopy-1.0.6.zip`** (or newer **Assets** zip; the version number in the filename matches the release tag).

---

## Why macOS asks you to “allow” things

deepCopy is **not signed with an Apple Developer ID** and **not notarized**. That is normal for this open-source project: notarization requires a paid Apple developer account and a specific signing pipeline.

Because of that:

1. **Gatekeeper** may block the first launch or show a security warning. You must **manually allow** the app (steps below).
2. **Accessibility** is never granted automatically — you must **turn it on in System Settings** for deepCopy. Without it, the global shortcut (`Cmd+Shift+V`), auto-paste into other apps, and “click outside to close” will not work.

There is no separate “malware” finding; macOS is applying default rules for **unsigned** software.

---

## Download & install

1. Open **[Releases](https://github.com/YadavDeepankar/deepCopy/releases/latest)** and download **`deepCopy-1.0.6.zip`** (or the newest **`deepCopy-x.x.x.zip`** in **Assets**).
2. Unzip and drag **`deepCopy.app`** into **`/Applications`** (replace an older copy if you are upgrading).

### First launch — allow the app (Gatekeeper)

macOS may say the app **can’t be verified** or **can’t be opened**. Use one of these:

- **Recommended:** In Finder, **Control-click** `deepCopy.app` → **Open** → confirm **Open**.
- **If it still won’t open:** **System Settings** → **Privacy & Security** → scroll to **Security** → **Open Anyway** (appears after a blocked launch attempt).
- **If you trust the file** (e.g. you built it yourself), you can remove the download quarantine flag, then open normally:
  ```bash
  xattr -dr com.apple.quarantine /Applications/deepCopy.app
  ```

### Accessibility — required (manual)

deepCopy needs **Accessibility** — there is no way around **manually** enabling it:

1. Open **System Settings** → **Privacy & Security** → **Accessibility**.
2. Turn **on** **deepCopy** (you may need to use **+** and pick `/Applications/deepCopy.app`).

Used for: **`Cmd+Shift+V`**, **pasting the chosen clip into the app you were using**, and **closing the panel when you click outside it**.

If **Open Accessibility Settings** from the app doesn’t jump to the right pane, open **Accessibility** manually from System Settings.

### After each update or reinstall

macOS ties Accessibility to the **exact app binary**. A new zip or rebuild can look like a **new app** to the system. If shortcuts or paste stop working:

1. **Quit deepCopy** (menu bar → right-click → **Quit deepCopy**).
2. In **Accessibility**, **remove** the old **deepCopy** entry (or toggle off and remove the row).
3. Copy the new **`deepCopy.app`** into **`/Applications`** again.
4. Launch deepCopy and **enable Accessibility** again for this install.

The menu bar icon → **Permissions & setup…** shows whether access is on and the **path** of the running app.

---

## How to use

1. **Run** deepCopy — a **clipboard** icon appears in the **menu bar** (no Dock icon).
2. **Copy text** as usual with **Cmd+C** anywhere. History updates in the background (text only).
3. **Open history:** click the icon **or** press **Cmd+Shift+V** (requires Accessibility).
4. **Insert a clip:** click a row — it is copied to the clipboard and the app tries to **paste into the app you were in before** (requires Accessibility). If paste doesn’t land, use **Cmd+V** in that app.
5. **Search** — filter with the search field.
6. **Pin / delete / clear** — hover a row for pin and trash; **Clear** removes unpinned items.
7. **Quit** — right-click the menu bar icon → **Quit deepCopy**.

---

## Features

- **Clipboard history** — Last **20** text clips (newest first)
- **Global shortcut** — **Cmd+Shift+V** to toggle the panel
- **Menu bar** — Click the icon to open the same panel
- **Search** — Filter history
- **Pin** — Keep items at the top
- **Persistence** — History stored locally (JSON in UserDefaults)
- **Deduplication** — Same text copied again moves to the top
- **Universal binary** — Release builds on GitHub include **Apple Silicon + Intel** (CI); local builds may be **arm64-only** if Xcode universal tooling isn’t available

---

## Requirements

- **macOS 13** (Ventura) or later  
- **Swift 5.9+** (for building from source)

---

## Build from source

```bash
git clone https://github.com/YadavDeepankar/deepCopy.git
cd deepCopy
swift build
swift run deepCopy
```

Release binary:

```bash
swift build -c release
```

### Build an installable `.app` (local)

```bash
VERSION=1.0.6 bash scripts/build-app.sh
# Output: dist/deepCopy.app and dist/deepCopy-1.0.6.zip
```

Uses **ad-hoc code signing** (`codesign -s -`). Full **universal** (arm64 + x86_64) builds need **Xcode**’s toolchain; the script falls back to a **native** release if universal build isn’t available.

---

## Project layout

```
Sources/deepCopy/
├── main.swift
├── AppDelegate.swift          # Menu bar, popover, hotkey, paste
├── ClipboardManager.swift     # Clipboard polling & history
├── ClipboardItem.swift
├── ActivityLogger.swift       # Optional file log (diagnostics; Application Support)
└── Views/
    ├── ClipboardHistoryView.swift
    └── ClipboardItemRow.swift
```

- **Global shortcut:** [HotKey](https://github.com/soffes/HotKey)  
- **Clipboard:** polls `NSPasteboard.general` (~0.5s)

---

## Keeping this README in sync with releases

When you publish a **new GitHub release** (new tag, e.g. `v1.0.7`):

1. Update the **zip filename** lines in **Download & install** (e.g. `deepCopy-1.0.7.zip`).
2. Update **`VERSION=...`** in the **Build an installable `.app`** example if you want it to match.

The **Info.plist** template in the repo may still show `1.0.0`; **release CI** injects the version from the **git tag** when building the zip.

---

## License

MIT
