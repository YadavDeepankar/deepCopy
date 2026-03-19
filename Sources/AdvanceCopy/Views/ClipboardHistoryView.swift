import SwiftUI

struct ClipboardHistoryView: View {
    @EnvironmentObject var clipboardManager: ClipboardManager
    @State private var searchText = ""
    @State private var hoveredItemId: UUID?

    private var filteredItems: [ClipboardItem] {
        if searchText.isEmpty {
            return clipboardManager.items
        }
        return clipboardManager.items.filter {
            $0.content.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var pinnedItems: [ClipboardItem] {
        filteredItems.filter { $0.isPinned }
    }

    private var unpinnedItems: [ClipboardItem] {
        filteredItems.filter { !$0.isPinned }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            searchBar
            Divider()
            itemsList
        }
        .frame(width: 360, height: 460)
        .background(.ultraThinMaterial)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Image(systemName: "doc.on.clipboard")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("Clipboard History")
                .font(.headline)
            Spacer()
            Button(action: { clipboardManager.clearHistory() }) {
                Text("Clear")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Clear unpinned items")
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    // MARK: - Search

    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.tertiary)
                .font(.caption)
            TextField("Search clipboard history...", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
        }
        .padding(8)
        .background(Color.primary.opacity(0.04))
        .cornerRadius(8)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    // MARK: - Items List

    private var itemsList: some View {
        Group {
            if filteredItems.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        if !pinnedItems.isEmpty {
                            sectionHeader("Pinned")
                            ForEach(pinnedItems) { item in
                                ClipboardItemRow(
                                    item: item,
                                    isHovered: hoveredItemId == item.id,
                                    onSelect: { clipboardManager.copyToClipboard(item) },
                                    onPin: { clipboardManager.togglePin(item) },
                                    onDelete: { clipboardManager.deleteItem(item) }
                                )
                                .onHover { isHovered in
                                    hoveredItemId = isHovered ? item.id : nil
                                }
                            }
                        }

                        if !unpinnedItems.isEmpty {
                            if !pinnedItems.isEmpty {
                                sectionHeader("Recent")
                            }
                            ForEach(unpinnedItems) { item in
                                ClipboardItemRow(
                                    item: item,
                                    isHovered: hoveredItemId == item.id,
                                    onSelect: { clipboardManager.copyToClipboard(item) },
                                    onPin: { clipboardManager.togglePin(item) },
                                    onDelete: { clipboardManager.deleteItem(item) }
                                )
                                .onHover { isHovered in
                                    hoveredItemId = isHovered ? item.id : nil
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
            }
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "clipboard")
                .font(.system(size: 36))
                .foregroundStyle(.quaternary)
            Text(searchText.isEmpty ? "No clipboard history yet" : "No matching items")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(searchText.isEmpty ? "Copy something to get started" : "Try a different search term")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
