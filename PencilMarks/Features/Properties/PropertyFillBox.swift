// The box where the properties of an item are filled in, and which can go
// on to the next item.

import SwiftUI

/// Every change is saved as it is made. With several items, Next goes to
/// the one after.
struct PropertyFillBox: View {
    let editor: ListEditor
    /// A sentence under the item's name, before "Saved as you go."
    var note: String?
    /// The property that was tapped to open the box.
    var opensAt: ItemProperty.ID?
    let onDone: () -> Void

    @State private var walk: FillWalk
    @State private var choices: [ItemProperty.ID: ValueChoices]
    @State private var problem: String?
    @FocusState private var focus: String?
    @AccessibilityFocusState private var isHeadingFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    init(editor: ListEditor, walk: FillWalk, note: String? = nil, opensAt: ItemProperty.ID? = nil,
         onDone: @escaping () -> Void) {
        self.editor = editor
        self.note = note
        self.opensAt = opensAt
        self.onDone = onDone
        _walk = State(initialValue: walk)
        _choices = State(initialValue: ValueChoices.all(in: editor.list))
    }

    var body: some View {
        SeriesBox(isTyping: focus != nil) {
            VStack(alignment: .leading, spacing: 12) {
                if !typeSize.isAccessibilitySize { heading }
                ScrollViewReader { scroller in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            if typeSize.isAccessibilitySize { heading }
                            if let list = editor.list { rows(list) }
                        }
                        .padding(.bottom, 4)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    // Each item starts at its first row.
                    .id(walk.item)
                    .onAppear { start(scroller) }
                    .onChange(of: focus) { _, id in
                        if let id { scroller.showRow(id) }
                    }
                }
            }
        } buttons: {
            // With large text there is no room for them above the keyboard.
            if !(typeSize.isAccessibilitySize && focus != nil) {
                if walk.items.count > 1 {
                    SeriesBoxButton(title: "Done", action: onDone)
                    SeriesBoxButton(title: "Next", isMain: true, action: goOn)
                        .disabled(walk.next == nil)
                        .accessibilityLabel(walk.next.map { "Next: \($0)" } ?? "Next")
                } else {
                    SeriesBoxButton(title: "Done", isMain: true, action: onDone)
                }
            }
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(walk.item)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isHeadingFocused)
            if let text = walk.text { Text(text).font(.subheadline) }
            Text([note, "Saved as you go."].compactMap { $0 }.joined(separator: " "))
                .font(.subheadline)
                .foregroundStyle(Color.primary.opacity(0.7))
            if let problem { SeriesProblemLabel(problem: problem) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rows(_ list: SeriesList) -> some View {
        ForEach(list.properties) { property in
            ValueRow(label: property.name, item: walk.item, property: property,
                     value: list.value(of: property.id, for: walk.item),
                     choices: ValueChoices.binding($choices, property, in: list),
                     focusID: property.key, focus: $focus,
                     onChange: { problem = editor.setValue($0, of: property.id, for: walk.item) },
                     onReturn: { focus = property.next(in: list.properties)?.key })
                .id(property.key)
        }
    }

    // MARK: Moving on

    private func goOn() {
        // A value still being typed is a button for the next item too.
        for property in editor.list?.properties ?? [] {
            guard let value = editor.list?.value(of: property.id, for: walk.item) else { continue }
            choices[property.id]?.note(value, for: walk.item)
        }
        focus = nil
        walk.advance()
        Task { isHeadingFocused = true }
    }

    /// Puts the cursor where typing comes next. A property with buttons to
    /// tap gets no keyboard in its way.
    private func start(_ scroller: ScrollViewProxy) {
        guard let list = editor.list else { return }
        if let opensAt { scroller.scrollTo(opensAt.uuidString, anchor: .center) }
        let first = opensAt.flatMap { id in list.properties.first { $0.id == id } }
            ?? list.properties.first { list.value(of: $0.id, for: walk.item) == nil }
        guard let first else { return }
        let hasButtons = choices[first.id]?.buttons(for: walk.item).isEmpty == false
        guard !hasButtons || (opensAt == nil && first.usesNumbers) else { return }
        Task { focus = first.key }
    }
}
