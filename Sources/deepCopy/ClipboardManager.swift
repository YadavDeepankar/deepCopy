import AppKit
import Combine
import Foundation

final class ClipboardManager: ObservableObject {
    @Published var items: [ClipboardItem] = []

    private let maxItems = 20
    private let storageKey = "clipboardHistory"
    private var lastChangeCount: Int
    private var timer: Timer?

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
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func checkClipboard() {
        let pasteboard = NSPasteboard.general
        let currentCount = pasteboard.changeCount

        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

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
        pasteboard.clearContents()
        guard pasteboard.setString(item.content, forType: .string) else {
            ActivityLogger.log("deepcopy_pasteboard_write_failed")
            return
        }
        // Sync immediately so the poller does not treat our write as an unknown change, and we do not
        // rely on skipNextChange (which could stay true and skip the user's next real Cmd+C).
        lastChangeCount = pasteboard.changeCount
        ActivityLogger.log("deepcopy_pasteboard_write_ok", metadata: ["pasteCallbackSet": "\(onPasteRequested != nil)"])

        // Defer paste so the pasteboard is committed before we activate another app (release builds are stricter).
        DispatchQueue.main.async { [weak self] in
            self?.onPasteRequested?()
        }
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
