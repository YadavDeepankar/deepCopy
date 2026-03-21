import AppKit
import Combine
import Foundation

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
        skipNextChange = true
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.content, forType: .string)
        lastChangeCount = pasteboard.changeCount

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
