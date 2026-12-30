// The box where the properties of an item are filled in, and which can go
// on to the next item.

import SwiftUI

/// Return and Next go through the properties and then to the next item.
/// Every change is saved as it is made; Cancel puts back what was there.
struct PropertyFillBox: View {
    let editor: ListEditor
    /// A sentence under the item's name.
    var note: String?
    /// The property that was tapped to open the box.
    var opensAt: ItemProperty.ID?
    let onDone: () -> Void

    @State private var walk: FillWalk
    @State private var problem: String?
    @State private var isAskingToDiscard = false
    /// The category as it was, for Cancel.
    @State private var before: SeriesList?
    /// Changes to start an item afresh, at its first row. While typing goes
    /// on from one item to the next the rows stay, and so does the keyboard.
    @State private var start = 0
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
        _before = State(initialValue: editor.list)
    }

    var body: some View {
        SeriesBox(isTyping: focus != nil) {
            VStack(alignment: .leading, spacing: 12) {
                if !typeSize.isAccessibilitySize { heading } else if focus != nil { shortHeading }
                ScrollViewReader { scroller in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            if typeSize.isAccessibilitySize, focus == nil { heading }
                            if let list = editor.list { rows(list) }
                        }
                        .padding(.bottom, 4)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .id(start)
                    .onAppear { placeCursor(scroller) }
                    .onChange(of: focus) { _, id in
                        if let id { scroller.showRow(id, after: Timing.Properties.fillRowWaits, with: Timing.Properties.scrollsToFillRow) }
                    }
                }
            }
        } buttons: {
            SeriesBoxButton(title: "Cancel", isOfThree: true) {
                if editor.hasChangedProperties(since: before) { isAskingToDiscard = true } else { onDone() }
            }
            if walk.items.count > 1 || (editor.list?.properties.count ?? 0) > 1 {
                SeriesBoxButton(title: "Next", isOfThree: true, action: goOn)
                    .disabled(nextName == nil)
                    .accessibilityLabel(nextName.map { "Next: \($0)" } ?? "Next")
            }
            SeriesBoxButton(title: "Save", isMain: true, isOfThree: true, action: onDone)
        }
        .modifier(DiscardAlert(isAsking: $isAskingToDiscard, onDiscard: discard))
    }

    /// Whose properties these are while typing at the largest text sizes,
    /// small enough to leave the row its room above the keyboard.
    private var shortHeading: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text([walk.item, walk.text].compactMap(\.self).joined(separator: ", "))
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let note { Text(note).font(.subheadline).fixedSize(horizontal: false, vertical: true) }
            if let problem { SeriesProblemLabel(problem: problem) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(walk.item)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isHeadingFocused)
            if let text = walk.text { Text(text).font(.subheadline) }
            if let note { Text(note).quietText() }
            if let problem { SeriesProblemLabel(problem: problem) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rows(_ list: SeriesList) -> some View {
        let item = walk.item
        return ForEach(list.properties) { property in
            ValueRow(label: property.name, item: walk.item, property: property,
                     value: list.value(of: property.id, for: walk.item),
                     focusID: property.key, focus: $focus,
                     onChange: { problem = editor.setValue($0, of: property.id, for: walk.item) },
                     onReturn: {
                         // One press of Return can be reported twice.
                         if walk.item == item, focus == property.key { goOn() }
                     })
                .id(property.key)
        }
    }

    // MARK: Moving on

    private var typedIn: ItemProperty? { editor.list?.properties.first { $0.key == focus } }

    private var nextProperty: ItemProperty? {
        guard let list = editor.list else { return nil }
        return typedIn?.next(in: list.properties)
    }

    /// What Next goes to: the property after the one being typed in, or the next item.
    private var nextName: String? { nextProperty?.name ?? walk.next }

    /// Goes to the next property, or to the next item, or closes the keyboard after the last.
    private func goOn() {
        if let nextProperty {
            focus = nextProperty.key
            return
        }
        guard walk.next != nil else {
            focus = nil
            return
        }
        let isTyping = typedIn != nil
        walk.advance()
        if isTyping {
            focus = editor.list?.properties.first?.key
        } else {
            start += 1
            Task { isHeadingFocused = true }
        }
    }

    private func discard() {
        problem = editor.putBackProperties(of: before)
        if problem == nil { onDone() }
    }

    /// Puts the cursor where typing comes next: in the property that was
    /// tapped, or else the first with nothing filled in.
    private func placeCursor(_ scroller: ScrollViewProxy) {
        guard let list = editor.list else { return }
        if let opensAt { scroller.scrollTo(opensAt.uuidString, anchor: .center) }
        let first = opensAt.flatMap { id in list.properties.first { $0.id == id } }
            ?? list.properties.first { list.value(of: $0.id, for: walk.item) == nil }
        guard let first else { return }
        Task { focus = first.key }
    }
}
