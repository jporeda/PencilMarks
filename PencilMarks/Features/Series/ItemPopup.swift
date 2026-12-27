// The box for one item of a category, its name and its icon, and the rows
// that open it.

import SwiftUI

/// Changes or deletes one item. It opens with the cursor in the name, on
/// the icons, or, when the category has properties, on what is filled in.
/// Save, and Return in the name, save everything and close.
struct ItemPopup: View {
    let request: ItemPopupRequest
    /// Saves the item. Returns what is wrong with it, or nil when it was saved.
    let onSave: (String, ItemIcon, [ItemProperty.ID: String]) -> String?
    let onDelete: () -> Void
    let onClose: () -> Void

    @State private var entry: ItemEntry
    @State private var isChoosingIcon: Bool
    @State private var isSearching = false
    @State private var choices: [ItemProperty.ID: ValueChoices]
    @FocusState private var isTyping: Bool
    @FocusState private var value: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(request: ItemPopupRequest, onSave: @escaping (String, ItemIcon, [ItemProperty.ID: String]) -> String?,
         onDelete: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.request = request
        self.onSave = onSave
        self.onDelete = onDelete
        self.onClose = onClose
        _entry = State(initialValue: ItemEntry(request))
        _choices = State(initialValue: ValueChoices.all(in: request.list))
        _isChoosingIcon = State(initialValue: request.startsOnIcon)
    }

    var body: some View {
        ScrollViewReader { scroller in
            box.onChange(of: value) { _, id in if let id { scroller.showRow(id) } }
        }
        .onAppear { isTyping = !request.startsOnIcon && properties.isEmpty }
        .onChange(of: isTyping) { _, typing in if typing { isChoosingIcon = false } }
    }

    private var box: some View {
        SeriesBox(isTyping: isTyping || value != nil || isSearching || (properties.isEmpty && !isChoosingIcon)) {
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
            VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 20 : 14) {
                if !properties.isEmpty {
                    Text("Properties").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(properties) { property in
                        ValueRow(label: property.name, item: request.name, property: property,
                                 value: entry.values[property.id] ?? request.list.value(of: property.id, for: request.name),
                                 choices: ValueChoices.binding($choices, property, in: request.list),
                                 focusID: property.key, focus: $value,
                                 onChange: { entry.values[property.id] = $0 },
                                 onReturn: { value = property.next(in: properties)?.key })
                            .id(property.key)
                    }
                }
                deleteButton
            }
        }
    }

    private var properties: [ItemProperty] { request.list.properties }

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
        value = nil
        isTyping = !isChoosingIcon && properties.isEmpty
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
    /// How many properties are filled in, in a category that has any.
    var detail: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    let onOpen: () -> Void
    let onIcon: () -> Void

    var body: some View {
        // Above the name at the largest text sizes, which leaves its words whole.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Button(action: onIcon) { ItemIconImage(icon: icon, name: name) }
                .accessibilityLabel("Icon for \(name): \(icon.spokenName(for: name))")
                .accessibilityHint("Changes the icon and its color")
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 2) {
                    SeriesEditableName(name: name, font: .body)
                    if let detail {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(Color.primary.opacity(0.7))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
                .accessibilityLabel(name)
                .accessibilityValue(detail ?? "")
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
            ItemRow(name: item, icon: list.icon(for: item), detail: list.filledText(for: item)) {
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
