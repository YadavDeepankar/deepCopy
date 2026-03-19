import AppKit
import Combine
import Foundation

// #region agent log
private let kDebugLogPath = "/Users/deepankar/workspace/github.com/YadavDeepankar/advanceCopy/.cursor/debug-b34ca4.log"
private func debugLogCM(_ message: String, _ data: [String: String] = [:], hypothesisId: String = "", location: String = "") {
    let ts = Int(Date().timeIntervalSince1970 * 1000)
    var obj: [String: Any] = ["sessionId": "b34ca4", "timestamp": ts, "location": location, "message": message, "hypothesisId": hypothesisId]
    if !data.isEmpty { obj["data"] = data }
    if let json = try? JSONSerialization.data(withJSONObject: obj), let line = String(data: json, encoding: .utf8) {
        let h = FileHandle(forWritingAtPath: kDebugLogPath) ?? { FileManager.default.createFile(atPath: kDebugLogPath, contents: nil); return FileHandle(forWritingAtPath: kDebugLogPath)! }()
        h.seekToEndOfFile(); h.write((line + "\n").data(using: .utf8)!); h.closeFile()
    }
}
// #endregion

final class ClipboardManager: ObservableObject {
    @Published var items: [ClipboardItem] = []

    private let maxItems = 20
    private let storageKey = "clipboardHistory"
    private var lastChangeCount: Int
    private var timer: Timer?
    private var skipNextChange = false

    init() {
        lastChangeCount = NSPasteboard.general.changeCount
        loadItems()
        startMonitoring()
    }

    deinit {
        timer?.invalidate()
    }

    // MARK: - Monitoring

    func startMonitoring() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkClipboard()
        }
    }

    private func checkClipboard() {
        let pasteboard = NSPasteboard.general
        let currentCount = pasteboard.changeCount

        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if skipNextChange {
            skipNextChange = false
            return
        }

        guard let content = pasteboard.string(forType: .string),
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }

        let item = ClipboardItem(content: content)
        addItem(item)
    }

    // MARK: - CRUD

    func addItem(_ item: ClipboardItem) {
        items.removeAll { $0.content == item.content && !$0.isPinned }

        let pinnedItems = items.filter { $0.isPinned }
        var unpinnedItems = items.filter { !$0.isPinned }

        unpinnedItems.insert(item, at: 0)

        let unpinnedLimit = maxItems - pinnedItems.count
        if unpinnedItems.count > unpinnedLimit {
            unpinnedItems = Array(unpinnedItems.prefix(unpinnedLimit))
        }

        items = pinnedItems + unpinnedItems
        saveItems()
    }

    var onPasteRequested: (() -> Void)?

    func copyToClipboard(_ item: ClipboardItem) {
        let pasteboard = NSPasteboard.general

        // #region agent log
        let contentBefore = pasteboard.string(forType: .string) ?? "<nil>"
        let countBefore = pasteboard.changeCount
        debugLogCM("copyToClipboard:entry", [
            "itemContentPrefix": String(item.content.prefix(50)),
            "pasteboardBefore": String(contentBefore.prefix(50)),
            "changeCountBefore": "\(countBefore)",
            "skipNextChangeBefore": "\(skipNextChange)"
        ], hypothesisId: "H11", location: "ClipboardManager.swift:copyToClipboard")
        // #endregion

        skipNextChange = true
        pasteboard.clearContents()
        let setResult = pasteboard.setString(item.content, forType: .string)
        lastChangeCount = pasteboard.changeCount

        // #region agent log
        let contentAfter = pasteboard.string(forType: .string) ?? "<nil>"
        debugLogCM("copyToClipboard:afterWrite", [
            "setStringResult": "\(setResult)",
            "pasteboardAfter": String(contentAfter.prefix(50)),
            "changeCountAfter": "\(lastChangeCount)",
            "contentMatches": "\(contentAfter == item.content)"
        ], hypothesisId: "H11", location: "ClipboardManager.swift:copyToClipboard")
        // #endregion

        onPasteRequested?()
    }

    func togglePin(_ item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isPinned.toggle()

        let pinnedItems = items.filter { $0.isPinned }
        let unpinnedItems = items.filter { !$0.isPinned }
        items = pinnedItems + unpinnedItems
        saveItems()
    }

    func deleteItem(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
        saveItems()
    }

    func clearHistory() {
        let pinned = items.filter { $0.isPinned }
        items = pinned
        saveItems()
    }

    // MARK: - Persistence

    private func saveItems() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadItems() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([ClipboardItem].self, from: data) else {
            return
        }
        items = saved
    }
}
