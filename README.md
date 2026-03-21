# AdvanceCopy

A lightweight native macOS clipboard manager that lives in your menu bar. Think of it as Windows' `Win+V` clipboard history — but for Mac.

## Download

**[⬇ Download the latest release](https://github.com/YadavDeepankar/advanceCopy/releases/latest)**

1. Download `AdvanceCopy-x.x.x.zip` from the Assets section
2. Unzip and drag **AdvanceCopy.app** to your `/Applications` folder
3. **First launch:** right-click the app → **Open** (required once to bypass Gatekeeper for unsigned apps)
4. Grant permissions when prompted:
   - **Accessibility** — System Settings → Privacy & Security → Accessibility → enable AdvanceCopy
   - **Automation** — System Settings → Privacy & Security → Automation → enable AdvanceCopy → System Events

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
git clone https://github.com/YadavDeepankar/advanceCopy.git
cd advanceCopy

# Build
swift build

# Run
swift run AdvanceCopy
```

For a release build:

```bash
swift build -c release

# Optionally copy to a location in your PATH
cp .build/release/AdvanceCopy /usr/local/bin/
```

## Usage

1. **Launch** — Run the app. A clipboard icon appears in the menu bar.
2. **Copy things** — Use `Cmd+C` as you normally would. AdvanceCopy monitors the system clipboard in the background.
3. **Open history** — Click the menu bar icon or press `Cmd+Shift+V`.
4. **Paste from history** — Click any item in the list to copy it to the clipboard, then `Cmd+V` to paste.
5. **Pin items** — Hover over an item and click the pin icon to keep it at the top permanently.
6. **Delete items** — Hover and click the trash icon to remove a single item, or use "Clear" to remove all unpinned items.
7. **Search** — Type in the search bar to filter items by content.

## Architecture

```
Sources/AdvanceCopy/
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

## License

MIT
