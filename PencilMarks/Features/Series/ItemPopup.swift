// The box for one item of a category, its name and its icon, and the rows
// that open it.

import SwiftUI

/// Changes or deletes one item. It opens with the cursor in the name, on
/// the icons, or, when the category has properties, on what is filled in.
/// Save, and Return in the name, save everything and close. Next goes through
/// the properties, then saves and goes on to the next item.
struct ItemPopup: View {
    @State private var request: ItemPopupRequest
    /// Saves the item with a name. Returns what is wrong with it, or nil when it was saved.
    let onSave: (String, String, ItemIcon, [ItemProperty.ID: String]) -> String?
    /// The item after the one at a place, as saved now; nil after the last.
    let onNext: (Int) -> ItemPopupRequest?
    /// Nil where the item can't be deleted, as in a puzzle.
    let onDelete: ((String) -> Void)?
    let onClose: () -> Void
    /// A sentence over the name.
    let note: String?
    /// The value to type in first.
    private let opensAt: ItemProperty.ID?

    @State private var entry: ItemEntry
    @State private var isChoosingIcon: Bool
    @State private var isSearching = false
    @FocusState private var isTyping: Bool
    @FocusState private var value: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(request: ItemPopupRequest, onSave: @escaping (String, String, ItemIcon, [ItemProperty.ID: String]) -> String?,
         onNext: @escaping (Int) -> ItemPopupRequest?, onDelete: ((String) -> Void)?, onClose: @escaping () -> Void,
         note: String? = nil, opensAt: ItemProperty.ID? = nil) {
        self.note = note
        self.opensAt = opensAt
        _request = State(initialValue: request)
        self.onSave = onSave
        self.onNext = onNext
        self.onDelete = onDelete
        self.onClose = onClose
        _entry = State(initialValue: ItemEntry(request))
        _isChoosingIcon = State(initialValue: request.startsOnIcon)
    }

    var body: some View {
        ScrollViewReader { scroller in
            box.onChange(of: value) { _, id in if let id { scroller.showRow(id) } }
        }
        .onAppear {
            isTyping = !request.startsOnIcon && properties.isEmpty
            if let opensAt { value = opensAt.uuidString }
        }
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
            SeriesBoxButton(title: "Cancel", isOfThree: hasNext, action: onClose)
            if hasNext {
                SeriesBoxButton(title: "Next", isOfThree: true, action: goOn)
                    .disabled(nextName == nil || entry.text.trimmed.isEmpty)
                    .accessibilityLabel(nextName.map { "Next: \($0)" } ?? "Next")
            }
            SeriesBoxButton(title: "Save", isMain: true, isOfThree: hasNext, action: save).disabled(entry.text.trimmed.isEmpty)
        }
    }

    @ViewBuilder private var heading: some View {
        if !(isSearching && typeSize.isAccessibilitySize) {
            Text("Edit Item").font(.headline).accessibilityAddTraits(.isHeader)
            if let note, !isSearching { Text(note).font(.subheadline).foregroundStyle(PageColor.quietText).fixedSize(horizontal: false, vertical: true) }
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
                    let index = request.index
                    ForEach(properties) { property in
                        ValueRow(label: property.name, item: request.name, property: property,
                                 value: entry.values[property.id] ?? request.list.value(of: property.id, for: request.name),
                                 focusID: property.key, focus: $value,
                                 onChange: { entry.values[property.id] = $0 },
                                 onReturn: {
                                     // One press of Return can be reported twice.
                                     if request.index == index, value == property.key { goOn() }
                                 })
                            .id(property.key)
                    }
                }
                deleteButton
            }
        }
    }

    private var properties: [ItemProperty] { request.list.properties }
    private var hasNext: Bool { !properties.isEmpty && !isChoosingIcon }

    @ViewBuilder private var deleteButton: some View {
        if let onDelete {
            SeriesDestructiveButton(title: "Delete Item", systemImage: "trash") {
                onClose()
                onDelete(request.name)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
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

    /// The property after the one being typed in, or the first when none is.
    private var nextProperty: ItemProperty? {
        guard let typedIn = properties.first(where: { $0.key == value }) else { return properties.first }
        return typedIn.next(in: properties)
    }

    private var nextItem: String? {
        request.list.items.indices.contains(request.index + 1) ? request.list.items[request.index + 1] : nil
    }

    /// What Next goes to.
    private var nextName: String? { nextProperty?.name ?? nextItem }

    /// Goes to the next property; after the last, saves and goes to the next
    /// item, or closes the keyboard when there is none.
    private func goOn() {
        if let nextProperty {
            value = nextProperty.key
            return
        }
        guard nextItem != nil else {
            value = nil
            return
        }
        let index = request.index
        entry.submit { onSave(request.name, $0, $1, $2) }
        if let problem = entry.problem {
            AccessibilityNotification.Announcement(problem).post()
        } else if let next = onNext(index) {
            request = next
            entry = ItemEntry(next)
            // The rows stay for the next item, and so does the keyboard.
            value = next.list.properties.first?.key
        } else {
            onClose()
        }
    }

    private func save() {
        entry.submit { onSave(request.name, $0, $1, $2) }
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
