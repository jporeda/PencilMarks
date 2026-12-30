// One row of the Archive, with Bring Back, or Undo once it is back.

import SwiftUI

/// A name with where it is from, or where it went. Both states are laid out
/// from the start and one is hidden, so the row never changes height.
struct ArchiveRow: View {
    let item: ArchiveRowItem
    /// Brought back by itself on this page, so it can go back.
    let canUndo: Bool
    /// Nil when not selecting.
    let isSelected: Bool?
    let onOpen: () -> Void
    let onBringBack: () -> Void
    let onUndo: () -> Void
    let onDelete: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    words
                    if isSelected == nil {
                        Divider()
                        bringBack
                        Divider()
                        more
                    }
                }
            } else {
                HStack(spacing: 4) {
                    words
                    if isSelected == nil {
                        bringBack.fixedSize()
                        more
                    }
                }
            }
        }
        .modifier(SelectableRowTaps(isSelecting: isSelected != nil))
    }

    /// The name and where it is from, with the circle while selecting: all one button.
    private var words: some View {
        Button(action: onOpen) {
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.entry.title).font(.headline).foregroundStyle(Color.primary)
                    ZStack(alignment: .topLeading) {
                        Text(item.entry.detail).opacity(item.isBack ? 0 : 1).accessibilityHidden(item.isBack)
                        Text(item.entry.backText).opacity(item.isBack ? 1 : 0).accessibilityHidden(!item.isBack)
                    }
                    .quietText()
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                circle
            }
            .contentShape(.rect)
        }
        .accessibilityLabel("\(item.entry.title), \(kindWord)\(item.isBack ? item.entry.backText : item.entry.detail)")
        .accessibilityAddTraits(isSelected == true ? .isSelected : [])
        .accessibilityActions {
            if isSelected == nil {
                if !item.isBack {
                    Button("Bring Back", action: onBringBack)
                    Button("Delete Forever", action: onDelete)
                } else if canUndo {
                    Button("Undo", action: onUndo)
                }
            }
        }
    }

    private var kindWord: String { item.entry.kind == .folder ? "folder, " : "" }

    @ViewBuilder private var circle: some View {
        if let isSelected { SelectionCircle(mark: isSelected ? .all : .none).frame(minWidth: 44, minHeight: 44).opacity(item.isBack ? 0 : 1) }
    }

    /// Bring Back, then Undo in the same place and of the same size.
    private var bringBack: some View {
        Button(action: item.isBack ? onUndo : onBringBack) {
            ZStack {
                label("Bring Back").opacity(item.isBack ? 0 : 1)
                label("Undo").opacity(item.isBack && canUndo ? 1 : 0)
            }
            .contentShape(.rect)
        }
        .disabled(item.isBack && !canUndo)
        .accessibilityHidden(item.isBack && !canUndo)
        .accessibilityLabel(item.isBack ? "Undo" : "Bring Back")
        .accessibilityHint(item.entry.title)
    }

    @ViewBuilder private func label(_ words: String) -> some View {
        if typeSize.isAccessibilitySize {
            WideRowButtonLabel(title: words)
        } else {
            Text(words)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PageColor.link)
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .frame(maxWidth: .infinity)
                .background(PageColor.archiveButton, in: Capsule())
                .frame(minHeight: 44)
        }
    }

    private var more: some View {
        Menu {
            Button("Open", systemImage: "arrow.up.forward.square", action: onOpen)
            if !item.isBack {
                Divider()
                Button("Delete Forever", systemImage: "trash", role: .destructive, action: onDelete)
            }
        } label: {
            MoreButtonLabel()
        }
        .accessibilityLabel("More for \(item.entry.title)")
    }
}
