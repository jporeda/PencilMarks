// The page of one property: its name, and its value for every item of the
// category, one below the other.

import SwiftUI

/// Renames or deletes a property, and fills it in for many items quickly.
/// Return goes to the next item.
struct PropertyPage: View {
    let editor: ListEditor
    let property: ItemProperty
    /// Goes back to the list of properties.
    let onClose: () -> Void

    @State private var name: String
    @State private var choices: ValueChoices?
    @State private var problem: String?
    /// Set once the property is deleted, after which a name in the field is not saved.
    @State private var isDeleted = false
    @FocusState private var isNaming: Bool
    @FocusState private var focus: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(editor: ListEditor, property: ItemProperty, onClose: @escaping () -> Void) {
        self.editor = editor
        self.property = property
        self.onClose = onClose
        _name = State(initialValue: property.name)
        _choices = State(initialValue: editor.list.map { ValueChoices(property: property, in: $0) })
    }

    var body: some View {
        ScrollViewReader { scroller in
            Form {
                nameSection
                if let list = editor.list { valuesSection(list) }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focus) { _, id in
                if let id { withAnimation { scroller.scrollTo(id, anchor: .center) } }
            }
        }
        .navigationTitle("Property")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: isNaming) { _, typing in if !typing { commitName() } }
        .onDisappear(perform: commitName)
    }

    private var saved: ItemProperty? { editor.list?.properties.first { $0.id == property.id } }

    private var nameSection: some View {
        Section {
            SeriesNameField(name: "Property name", text: $name, onReturn: { isNaming = false })
                .focused($isNaming)
            if !isDeleted, let wrong = nameProblem {
                SeriesProblemLabel(problem: wrong)
                if let saved { Button("Keep \(saved.name)") { name = saved.name } }
            }
            SeriesDestructiveButton(title: "Delete Property", systemImage: "trash", action: delete)
        } header: {
            Text("Name")
        }
    }

    private func valuesSection(_ list: SeriesList) -> some View {
        Section {
            if list.items.isEmpty { Text("\(list.name) has no items yet.") }
            if let problem { SeriesProblemLabel(problem: problem) }
            ForEach(Array(list.items.enumerated()), id: \.element) { index, item in
                ValueRow(label: item, item: item, property: saved ?? property,
                         value: list.value(of: property.id, for: item),
                         choices: Binding { choices ?? ValueChoices(property: property, in: list) } set: { choices = $0 },
                         focusID: item, focus: $focus,
                         onChange: { problem = editor.setValue($0, of: property.id, for: item) },
                         onReturn: { focus = list.items.indices.contains(index + 1) ? list.items[index + 1] : nil })
                    .padding(.vertical, typeSize.isAccessibilitySize ? 10 : 4)
                    .id(item)
            }
        } header: {
            if let count = list.filledText(of: property.id) {
                Text("\(count) filled in. Saved as you go.").textCase(nil)
            }
        }
    }

    // MARK: Changes

    private var nameProblem: String? {
        editor.list?.problemWithProperty(named: name, replacing: property.id)?.errorDescription
    }

    private func commitName() {
        guard !isDeleted, nameProblem == nil, let saved, saved.name != name.trimmed else { return }
        problem = editor.changeList { try $0.renameProperty(property.id, to: name) }
    }

    private func delete() {
        problem = editor.deleteProperty(property.id)
        guard problem == nil else { return }
        isDeleted = true
        AccessibilityNotification.Announcement("Deleted \(property.name)").post()
        onClose()
    }
}
