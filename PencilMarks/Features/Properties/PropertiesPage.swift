// The page that sets which properties a category has.

import SwiftUI

/// Adds, orders and deletes a category's properties, and opens each one's
/// page. It is pushed, so it needs a navigation stack around it.
struct PropertiesPage: View {
    let editor: ListEditor

    @State private var entry = AddingEntry()
    @State private var opened: ItemProperty?
    @State private var failure: String?
    @FocusState private var isTyping: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Form {
            if let list = editor.list {
                propertiesSection(list)
                suggestionsSection(PropertySuggestions.names(for: list))
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { undoBar }
        .navigationTitle("Properties")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $opened) { property in
            PropertyPage(editor: editor, property: property) { opened = nil }
        }
        .onChange(of: entry) { Task { entry.fieldWasRedrawn() } }
        // A good name still in the field is kept.
        .onDisappear { if !entry.isEmpty { add(staysOpen: false) } }
    }

    private func propertiesSection(_ list: SeriesList) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    TextField("New property", text: editedText, axis: .vertical)
                        .focused($isTyping)
                        .submitLabel(.next)
                        .textInputAutocapitalization(.sentences)
                        .autocorrectionDisabled()
                        .onSubmit { add() }
                        .accessibilityLabel("New property")
                    Button("Add") { add() }
                        .buttonStyle(.borderless)
                        .fontWeight(.semibold)
                        .fixedSize()
                        .frame(minWidth: 44, minHeight: 44)
                        .disabled(entry.isEmpty)
                        .accessibilityLabel("Add property")
                }
                if let problem = entry.problem ?? failure { SeriesProblemLabel(problem: problem) }
            }
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            ForEach(Array(list.properties.enumerated()), id: \.element.id) { index, property in
                row(property, at: index, in: list)
            }
            .onMove { source, place in
                guard let from = source.first else { return }
                move(from: from, to: place > from ? place - 1 : place)
            }
        } header: {
            Text("Properties of \(list.name)").textCase(nil)
        } footer: {
            Text("You can put the unit in the name, such as Height (cm). Everything is saved as you go.")
        }
    }

    private func row(_ property: ItemProperty, at index: Int, in list: SeriesList) -> some View {
        let count = list.filledText(of: property.id)
        return Button { opened = property } label: {
            HStack(spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        Text(property.name).fixedSize()
                        Spacer(minLength: 0)
                        if let count { Text(count).foregroundStyle(Color.primary.opacity(0.7)).fixedSize() }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(property.name).fixedSize(horizontal: false, vertical: true)
                        if let count {
                            Text("\(count) filled in").font(.subheadline).foregroundStyle(Color.primary.opacity(0.7))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .multilineTextAlignment(.leading)
                RowChevron()
            }
            .frame(minHeight: 32)
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityLabel(property.name)
        .accessibilityValue(count.map { "\($0) filled in" } ?? "")
        .accessibilityHint("Changes the property and fills it in")
        .accessibilityActions { actions(property, at: index, count: list.properties.count) }
        .contextMenu { actions(property, at: index, count: list.properties.count) }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash", role: .destructive) { delete(property) }
        }
    }

    @ViewBuilder
    private func actions(_ property: ItemProperty, at index: Int, count: Int) -> some View {
        if index > 0 { Button("Move Up", systemImage: "arrow.up") { move(from: index, to: index - 1) } }
        if index < count - 1 { Button("Move Down", systemImage: "arrow.down") { move(from: index, to: index + 1) } }
        Button("Delete", systemImage: "trash", role: .destructive) { delete(property) }
    }

    @ViewBuilder
    private func suggestionsSection(_ names: [String]) -> some View {
        if !names.isEmpty {
            Section {
                ForEach(names, id: \.self) { name in
                    Button {
                        failure = editor.addProperty(name)
                        announce(failure ?? "Added \(name)")
                    } label: {
                        Label(name, systemImage: "plus").fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityLabel("Add \(name)")
                }
            } header: {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    Text("Suggestions").frame(maxWidth: .infinity, alignment: .leading)
                    if names.count > 1 {
                        Button("Add All") { addAll(names) }
                            .font(.body.weight(.semibold))
                            .frame(minHeight: 44)
                            .accessibilityLabel("Add all \(names.count) suggested properties")
                    }
                }
                .textCase(nil)
            } footer: {
                Text("Only names. You fill in the values yourself.")
            }
        }
    }

    @ViewBuilder private var undoBar: some View {
        if let undo = editor.propertyUndo, !isTyping {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 16))
            layout {
                Text(undo.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Undo") { failure = editor.undoProperties() }
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.regularMaterial)
        }
    }

    // MARK: Changes

    private var editedText: Binding<String> {
        Binding { entry.text } set: { new in
            switch entry.edit(to: new) {
            case .typed: break
            case .pressedReturn: add()
            case .pasted(let names):
                entry.take(editor.addProperties(names))
                announce(entry.problem ?? entry.paste?.text)
            }
        }
    }

    private func add(staysOpen: Bool = true) {
        failure = nil
        let name = entry.add(suggesting: .suggested(for: entry.text)) { name, _ in editor.addProperty(name) }
        announce(name.map { "Added \($0)" } ?? entry.problem)
        if staysOpen { isTyping = true }
    }

    private func addAll(_ names: [String]) {
        isTyping = false
        failure = editor.addProperties(names, offersUndo: true).problem
        announce(failure ?? editor.propertyUndo?.text)
    }

    private func move(from index: Int, to place: Int) {
        failure = editor.changeList { try $0.moveProperty(from: index, to: place) }
        announce(failure ?? "Moved. Now \(place + 1) of \(editor.list?.properties.count ?? 0).")
    }

    private func delete(_ property: ItemProperty) {
        isTyping = false
        failure = editor.deleteProperty(property.id)
        announce(failure ?? "Deleted \(property.name)")
    }

    private func announce(_ words: String?) {
        if let words { AccessibilityNotification.Announcement(words).post() }
    }
}
