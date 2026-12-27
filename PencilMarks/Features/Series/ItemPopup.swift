// The box for one item of a category, its name and its icon, and the rows
// that open it.

import SwiftUI

/// Changes or deletes one item. It opens with the cursor in the name, or on
/// the icons. Save and Return save and close.
struct ItemPopup: View {
    let request: ItemPopupRequest
    /// Saves the item. Returns what is wrong with it, or nil when it was saved.
    let onSave: (String, ItemIcon) -> String?
    let onDelete: () -> Void
    let onClose: () -> Void

    @State private var entry: ItemEntry
    @State private var isChoosingIcon: Bool
    @State private var isSearching = false
    @FocusState private var isTyping: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    init(request: ItemPopupRequest, onSave: @escaping (String, ItemIcon) -> String?,
         onDelete: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.request = request
        self.onSave = onSave
        self.onDelete = onDelete
        self.onClose = onClose
        _entry = State(initialValue: ItemEntry(request))
        _isChoosingIcon = State(initialValue: request.startsOnIcon)
    }

    var body: some View {
        SeriesBox(isTyping: !isChoosingIcon || isSearching) {
            if typeSize.isAccessibilitySize {
                // Everything scrolls: above the keyboard there is room for little else.
                ScrollView { VStack(alignment: .leading, spacing: 12) { heading; details } }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    heading
                    if isChoosingIcon { details } else { ScrollView { details } }
                }
            }
        } buttons: {
            SeriesBoxButton(title: "Cancel", action: onClose)
            SeriesBoxButton(title: "Save", isMain: true, action: save).disabled(entry.text.trimmed.isEmpty)
        }
        .onAppear { isTyping = !request.startsOnIcon }
        .onChange(of: isTyping) { _, typing in if typing { isChoosingIcon = false } }
    }

    @ViewBuilder private var heading: some View {
        if !(isSearching && typeSize.isAccessibilitySize) {
            Text("Edit Item").font(.headline).accessibilityAddTraits(.isHeader)
            nameLayout {
                Button(action: toggleIcons) { ItemIconImage(icon: entry.icon, name: entry.text) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Icon: \(entry.icon.spokenName(for: entry.text))")
                    .accessibilityHint(isChoosingIcon ? "Hides the icons" : "Shows icons and colors to choose from")
                SeriesNameField(name: "Item name", text: $entry.text, onReturn: save)
                    .focused($isTyping)
                    .padding(typeSize.isAccessibilitySize ? 4 : 10)
                    .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10))
            }
            if let problem = entry.problem { SeriesProblemLabel(problem: problem) }
        }
    }

    @ViewBuilder private var details: some View {
        if isChoosingIcon {
            ItemIconChooser(icon: entry.icon, name: entry.text, category: request.categoryName,
                            isSearching: $isSearching, onChoose: { entry.icon = $0 }) { deleteButton }
        } else {
            deleteButton
        }
    }

    private var deleteButton: some View {
        SeriesDestructiveButton(title: "Delete Item", systemImage: "trash") {
            onClose()
            onDelete()
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }

    /// The icon beside the name, or above it at the largest text sizes so
    /// the name has the whole width.
    private var nameLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    /// Icons take the keyboard's place, and the other way round.
    private func toggleIcons() {
        isChoosingIcon.toggle()
        isTyping = !isChoosingIcon
    }

    private func save() {
        entry.submit(onSave)
        if let problem = entry.problem {
            AccessibilityNotification.Announcement(problem).post()
        } else {
            onClose()
        }
    }
}

/// One item of a category: its icon, which opens the icons, and its name,
/// which opens the item. The name wraps and is never cut off.
struct ItemRow: View {
    let name: String
    let icon: ItemIcon
    let onOpen: () -> Void
    let onIcon: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onIcon) { ItemIconImage(icon: icon, name: name) }
                .accessibilityLabel("Icon for \(name): \(icon.spokenName(for: name))")
                .accessibilityHint("Changes the icon and its color")
            Button(action: onOpen) { SeriesEditableName(name: name, font: .body) }
                .accessibilityLabel(name)
                .accessibilityHint("Changes the item")
        }
        // Plain buttons, so each takes its own taps in a list row.
        .buttonStyle(.plain)
    }
}

/// The rows of a category's items. Tap to change one, swipe left to delete it.
struct ItemRows: View {
    let list: SeriesList
    let onOpen: (ItemPopupRequest) -> Void
    let onDelete: (Int) -> Void

    var body: some View {
        ForEach(Array(list.items.enumerated()), id: \.element) { index, item in
            ItemRow(name: item, icon: list.icon(for: item)) {
                onOpen(ItemPopupRequest(index, in: list))
            } onIcon: {
                onOpen(ItemPopupRequest(index, in: list, startsOnIcon: true))
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button("Delete", systemImage: "trash", role: .destructive) { onDelete(index) }
            }
        }
    }
}
