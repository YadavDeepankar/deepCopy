import SwiftUI

struct ClipboardItemRow: View {
    let item: ClipboardItem
    let isHovered: Bool
    let onSelect: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 10) {
                contentPreview
                Spacer(minLength: 0)
                if isHovered {
                    actions
                } else {
                    timestamp
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isHovered ? Color.primary.opacity(0.08) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Click to copy to clipboard")
    }

    // MARK: - Content Preview

    private var contentPreview: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.preview)
                .font(.system(size: 12))
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .foregroundStyle(.primary)

            if !isHovered {
                itemMeta
            }
        }
    }

    private var itemMeta: some View {
        HStack(spacing: 4) {
            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(.orange)
            }
            Text("\(item.content.count) chars")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: - Timestamp

    private var timestamp: some View {
        Text(item.relativeTimestamp)
            .font(.system(size: 10))
            .foregroundStyle(.tertiary)
            .fixedSize()
    }

    // MARK: - Actions

    private var actions: some View {
        HStack(spacing: 6) {
            actionButton(
                icon: item.isPinned ? "pin.slash.fill" : "pin",
                color: .orange,
                help: item.isPinned ? "Unpin" : "Pin",
                action: onPin
            )
            actionButton(
                icon: "trash",
                color: .red,
                help: "Delete",
                action: onDelete
            )
        }
        .fixedSize()
    }

    private func actionButton(
        icon: String,
        color: Color,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(color.opacity(0.7))
                .frame(width: 24, height: 24)
                .background(color.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
