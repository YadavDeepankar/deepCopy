# deepCopy

A lightweight native macOS clipboard manager that lives in your menu bar. Think of it as Windows' `Win+V` clipboard history — but for Mac.

## Download

**[⬇ Download the latest release](https://github.com/YadavDeepankar/deepCopy/releases/latest)**

1. Download `deepCopy-x.x.x.zip` from the Assets section
2. Unzip and drag **deepCopy.app** to your `/Applications` folder
3. **First launch (Gatekeeper):** Release builds are not **notarized** by Apple (that requires a paid Developer ID and a CI signing pipeline). macOS may say the app could not be verified for malware—that is the normal warning for unsigned downloads, not a specific malware finding. To open it:
   - **Preferred:** In Finder, **Control-click** (or right-click) **deepCopy.app** → **Open** → **Open** in the dialog.
   - **If that fails:** Open **System Settings** → **Privacy & Security**, scroll down, and under **Security** click **Open Anyway** next to the message about deepCopy (appears after a blocked launch attempt).
   - **Advanced (only if you trust this build):** Remove the quarantine flag Apple adds to downloaded files:  
     `xattr -dr com.apple.quarantine /Applications/deepCopy.app`  
     Then open the app normally.
4. Grant **Accessibility** when prompted (this is the only permission deepCopy needs):
   System Settings → Privacy & Security → Accessibility → enable **deepCopy**  
   (Used for `Cmd+Shift+V`, auto-paste into the previous app, and closing the panel when you click outside it.)

### Installed release works differently than a dev build?

macOS ties Accessibility to the **exact app binary** you run. A build from **Downloads / `swift run` / Xcode** is **not** the same as **`/Applications/deepCopy.app`** from the GitHub zip — you may need to **enable Accessibility again** for the copy in `/Applications`.

- In **Accessibility**, remove any **old** “deepCopy” rows, then **add** `/Applications/deepCopy.app` (or toggle off → on).
- After each **new release** zip, you may need to **re-approve** once (ad-hoc signing changes the identity).
- If the app behaves oddly after download, clear quarantine:  
  `xattr -dr com.apple.quarantine /Applications/deepCopy.app`

Use the menu bar icon → **Permissions & setup…** — it shows whether Accessibility is on and the **full path** of the running app.

## Features

- **Clipboard History** — Automatically stores the last 20 copied text items in stack order (newest first)
- **Global Shortcut** — Press `Cmd+Shift+V` to open the clipboard history panel from anywhere
- **Menu Bar Access** — Click the clipboard icon in the menu bar to view history
- **Search** — Filter through your clipboard history instantly
- **Pin Items** — Pin important items so they stay at the top and never get evicted
- **Persistence** — History survives app restarts
- **Deduplication** — Copying the same text again moves it to the top instead of creating duplicates
- **Lightweight** — Native Swift/SwiftUI app with minimal resource usage

## Requirements

- macOS 13.0 (Ventura) or later
- Swift 5.9+

## Build & Run

```bash
# Clone the repo
git clone https://github.com/YadavDeepankar/deepCopy.git
cd deepCopy

# Build
swift build

# Run
swift run deepCopy
```

For a release build:

```bash
swift build -c release

# Optionally copy to a location in your PATH
cp .build/release/deepCopy /usr/local/bin/
```

### Build installable `.app` locally

```bash
VERSION=1.0.0 bash scripts/build-app.sh
# Produces dist/deepCopy-1.0.0.zip
```

## Usage

1. **Launch** — Run the app. A clipboard icon appears in the menu bar.
2. **Copy things** — Use `Cmd+C` as you normally would. deepCopy monitors the system clipboard in the background.
3. **Open history** — Click the menu bar icon or press `Cmd+Shift+V`.
4. **Paste from history** — Click any item in the list to copy it to the clipboard and paste into the active app.
5. **Pin items** — Hover over an item and click the pin icon to keep it at the top permanently.
6. **Delete items** — Hover and click the trash icon to remove a single item, or use "Clear" to remove all unpinned items.
7. **Search** — Type in the search bar to filter items by content.

## Architecture

```
Sources/deepCopy/
├── main.swift               # App entry point (NSApplication)
├── AppDelegate.swift         # Menu bar, popover, and hotkey setup
├── ClipboardManager.swift    # Clipboard monitoring, storage, CRUD
├── ClipboardItem.swift       # Data model
└── Views/
    ├── ClipboardHistoryView.swift   # Main panel UI
    └── ClipboardItemRow.swift       # Individual item row
```

- **Clipboard Monitoring** — A timer polls `NSPasteboard.general.changeCount` every 0.5 seconds
- **Storage** — Items are persisted to `UserDefaults` as JSON
- **Global Shortcut** — Powered by the [HotKey](https://github.com/soffes/HotKey) package (Carbon API wrapper)

## Rename the GitHub repository (owner)

To use **`deepCopy`** as the repo name on GitHub:

1. On GitHub: open the repo → **Settings** → **General** → **Repository name**.
2. Change `advanceCopy` to **`deepCopy`** and click **Rename**.
3. GitHub redirects old URLs; update any bookmarks.
4. On your machine, point `origin` at the new URL:

   ```bash
   git remote set-url origin git@github.com:YadavDeepankar/deepCopy.git
   # or HTTPS:
   # git remote set-url origin https://github.com/YadavDeepankar/deepCopy.git
   ```

5. Optional: rename your local folder to match: `mv advanceCopy deepCopy` (then `cd deepCopy`).

## License

MIT
