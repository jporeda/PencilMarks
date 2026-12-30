// The page of one property: its name, and its value for every item of the
// category, one below the other.

import SwiftUI

/// Renames or archives a property, and fills it in for many items quickly.
/// Return, and Next above the keyboard, go to the next item.
struct PropertyPage: View {
    let editor: ListEditor
    let property: ItemProperty
    /// Goes back to the list of properties.
    let onClose: () -> Void

    @State private var name: String
    @State private var problem: String?
    /// Set by Archive and Cancel, after which a name in the field is not saved.
    @State private var dropsName = false
    /// The category as it was, for Cancel.
    @State private var before: SeriesList?
    @FocusState private var isNaming: Bool
    @FocusState private var focus: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(editor: ListEditor, property: ItemProperty, onClose: @escaping () -> Void) {
        self.editor = editor
        self.property = property
        self.onClose = onClose
        _name = State(initialValue: property.name)
        _before = State(initialValue: editor.list)
    }

    var body: some View {
        ScrollViewReader { scroller in
            Form {
                nameSection
                if let list = editor.list { valuesSection(list, scroller) }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focus) { _, id in
                if let id { withAnimation(Timing.Properties.scrollsToValue) { scroller.scrollTo(id, anchor: .center) } }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let focus { nextBar(after: focus, scroller) }
            }
        }
        .navigationTitle("Property")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(SaveOrCancel(hasChanges: hasChanges, canSave: nameProblem == nil, onCancel: cancel, onSave: save))
        .onChange(of: isNaming) { _, typing in if !typing { commitName() } }
        .onDisappear(perform: commitName)
    }

    private var saved: ItemProperty? { editor.list?.properties.first { $0.id == property.id } }

    private var nameSection: some View {
        Section {
            SeriesNameField(name: "Property name", text: $name, onReturn: { isNaming = false })
                .focused($isNaming)
            if !dropsName, let wrong = nameProblem {
                SeriesProblemLabel(problem: wrong)
                if let saved { Button("Keep \(saved.name)") { name = saved.name } }
            }
            Button("Archive Property", systemImage: "archivebox", action: archive)
        } header: {
            Text("Name")
        } footer: {
            Text("Archiving keeps what is filled in. Puzzles you have now still show it.")
        }
    }

    private func valuesSection(_ list: SeriesList, _ scroller: ScrollViewProxy) -> some View {
        Section {
            if list.items.isEmpty { Text("\(list.name) has no items yet.") }
            if let problem { SeriesProblemLabel(problem: problem) }
            ForEach(list.items, id: \.self) { item in
                ValueRow(label: item, item: item, property: saved ?? property,
                         value: list.value(of: property.id, for: item),
                         focusID: item, focus: $focus,
                         onChange: { problem = editor.setValue($0, of: property.id, for: item) },
                         onReturn: { goOn(from: item, scroller) })
                    .padding(.vertical, typeSize.isAccessibilitySize ? 10 : 4)
                    .id(item)
            }
        } header: {
            if let count = list.filledText(of: property.id) {
                Text("\(count) filled in").textCase(nil)
            }
        }
    }

    private func nextBar(after item: String, _ scroller: ScrollViewProxy) -> some View {
        let next = self.item(after: item)
        return Button { goOn(from: item, scroller) } label: {
            Text(next.map { "Next: \($0)" } ?? "Next")
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
                .contentShape(.rect)
        }
        .disabled(next == nil)
        // The rows need the room above the keyboard more.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 20)
        .background(.regularMaterial)
    }

    // MARK: Going on

    private func item(after item: String) -> String? {
        guard let items = editor.list?.items, let index = items.firstIndex(of: item) else { return nil }
        return items.indices.contains(index + 1) ? items[index + 1] : nil
    }

    /// Puts the cursor in the next item's box, or closes the keyboard after the last.
    private func goOn(from item: String, _ scroller: ScrollViewProxy) {
        let next = self.item(after: item)
        // A row that is not on screen yet can't take the cursor.
        if let next { scroller.scrollTo(next, anchor: .center) }
        focus = next
    }

    // MARK: Changes

    private var hasChanges: Bool {
        editor.hasChangedProperties(since: before) || name.trimmed != (saved ?? property).name
    }

    private func cancel() {
        problem = editor.putBackProperties(of: before)
        guard problem == nil else { return }
        dropsName = true
        onClose()
    }

    private func save() {
        commitName()
        if problem == nil { onClose() }
    }

    private var nameProblem: String? {
        editor.list?.problemWithProperty(named: name, replacing: property.id)?.errorDescription
    }

    private func commitName() {
        guard !dropsName, nameProblem == nil, let saved, saved.name != name.trimmed else { return }
        problem = editor.changeList { try $0.renameProperty(property.id, to: name) }
    }

    private func archive() {
        problem = editor.archiveProperty(saved ?? property)
        guard problem == nil else { return }
        dropsName = true
        AccessibilityNotification.Announcement("Archived \(property.name)").post()
        onClose()
    }
}
