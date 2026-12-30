// The page that sets which properties a category has.

import SwiftUI

/// What Undo needs after suggestions were removed.
private struct SuggestionRemoval {
    let text: String
    let before: RemovedSuggestions
}

/// Adds, orders and archives a category's properties, and opens each one's
/// page. It is pushed, so it needs a navigation stack around it.
struct PropertiesPage: View {
    let editor: ListEditor

    @State private var entry = AddingEntry()
    @State private var opened: ItemProperty?
    @State private var isCombining = false
    @State private var isOrdering = false
    @State private var failure: String?
    @AppStorage(SavedSetting.removedSuggestions) private var removed = RemovedSuggestions()
    /// The suggestions just removed, for Undo.
    @State private var removal: SuggestionRemoval?
    @FocusState private var isTyping: Bool
    /// The archived property waiting for the person to confirm its deletion.
    @State private var deleting: ItemProperty?
    /// The category and the removed suggestions as they were, for Cancel.
    @State private var before: SeriesList?
    @State private var removedBefore: RemovedSuggestions?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    init(editor: ListEditor) {
        self.editor = editor
        _before = State(initialValue: editor.list)
    }

    var body: some View {
        Form {
            if let list = editor.list {
                propertiesSection(list)
                archiveSection(list)
                suggestionsSection(list)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { undoBar }
        .navigationTitle("Properties")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $opened) { property in
            PropertyPage(editor: editor, property: property) { opened = nil }
        }
        .navigationDestination(isPresented: $isOrdering) { PropertyOrderPage(editor: editor) }
        .navigationDestination(isPresented: $isCombining) {
            if let list = editor.list {
                CombinePropertiesPage(list: list, onCombine: combine) { isCombining = false }
            }
        }
        .alert("Delete “\(deleting?.name ?? "")” forever?", isPresented: isAskingToDelete, presenting: deleting) { property in
            Button("Delete Forever", role: .destructive) { deleteForever(property) }
            Button("Cancel", role: .cancel) {}
        } message: { property in
            Text("Everything filled in for it goes too, and puzzles no longer show it.")
        }
        .modifier(SaveOrCancel(hasChanges: hasChanges, onCancel: cancel, onSave: save))
        .onAppear { if removedBefore == nil { removedBefore = removed } }
        // Undo on this page is then for what the property's page archived.
        .onChange(of: editor.propertyUndo) { _, undo in if undo != nil { removal = nil } }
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
            if list.properties.count > 1 {
                Button("Change Order", systemImage: "arrow.up.arrow.down") {
                    isTyping = false
                    isOrdering = true
                }
                Button("Combine Two Properties", systemImage: "arrow.triangle.merge") {
                    isTyping = false
                    isCombining = true
                }
            }
        } header: {
            Text("Properties of \(list.name)").textCase(nil)
        } footer: {
            Text("You can put the unit in the name, such as Height (cm).")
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
                        if let count { Text(count).foregroundStyle(PageColor.quietText).fixedSize() }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(property.name).fixedSize(horizontal: false, vertical: true)
                        if let count {
                            Text("\(count) filled in").quietText()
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
            Button("Archive", systemImage: "archivebox") { archive(property) }
        }
    }

    @ViewBuilder
    private func actions(_ property: ItemProperty, at index: Int, count: Int) -> some View {
        if index > 0 { Button("Move Up", systemImage: "arrow.up") { move(from: index, to: index - 1) } }
        if index < count - 1 { Button("Move Down", systemImage: "arrow.down") { move(from: index, to: index + 1) } }
        Button("Archive", systemImage: "archivebox") { archive(property) }
    }

    @ViewBuilder
    private func suggestionsSection(_ list: SeriesList) -> some View {
        let names = PropertySuggestions.names(for: list, removed: removed)
        if !names.isEmpty {
            Section {
                ForEach(names, id: \.self) { suggestion($0, of: list) }
                if names.count > 1 {
                    Button("Remove All Suggestions", systemImage: "xmark") { remove(names, of: list) }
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
                Text("One you remove isn't suggested again, in any series.")
            }
        }
        if removed.hasAny(forCategory: list.name) {
            Section {
                Button("Bring Back Removed Suggestions", systemImage: "arrow.uturn.backward") {
                    removal = nil
                    removed.bringBack(forCategory: list.name)
                    announce("Suggestions are back")
                }
            }
        }
    }

    @ViewBuilder
    private func archiveSection(_ list: SeriesList) -> some View {
        if !list.archivedProperties.isEmpty {
            Section {
                ForEach(list.archivedProperties) { archived in
                    let property = archived.property
                    VStack(alignment: .leading, spacing: 4) {
                        Text(property.name).fixedSize(horizontal: false, vertical: true)
                        let layout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 24))
                        layout {
                            Button("Bring Back") { bringBack(property) }
                                .frame(minHeight: 44)
                                .accessibilityLabel("Bring back \(property.name)")
                            Button("Delete Forever", role: .destructive) { deleting = property }
                                .foregroundStyle(PageColor.problem)
                                .frame(minHeight: 44)
                                .accessibilityLabel("Delete \(property.name) forever")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            } header: {
                Text("Archived").textCase(nil)
            } footer: {
                Text("Puzzles made before a property was archived still show it.")
            }
        }
    }

    private func suggestion(_ name: String, of list: SeriesList) -> some View {
        HStack(spacing: 8) {
            Button {
                failure = editor.addProperty(name)
                announce(failure ?? "Added \(name)")
            } label: {
                suggestionLabel(name)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Add \(name)")
            Button { remove([name], of: list) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(PageColor.quietText)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Remove suggestion \(name)")
        }
        // Two buttons in one row, each answering only to its own part.
        .buttonStyle(.borderless)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Remove", systemImage: "xmark", role: .destructive) { remove([name], of: list) }
        }
    }

    /// At the largest text sizes a `Label` in a list wraps its words under its icon and cuts them.
    @ViewBuilder
    private func suggestionLabel(_ name: String) -> some View {
        if typeSize.isAccessibilitySize {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "plus").font(.title3).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                Text(name).frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            Label(name, systemImage: "plus")
        }
    }

    /// Takes back the last archiving, Add All or removed suggestion.
    @ViewBuilder private var undoBar: some View {
        if let text = removal?.text ?? editor.propertyUndo?.text, !isTyping {
            UndoBar(message: text) {
                if let removal {
                    removed = removal.before
                    self.removal = nil
                } else {
                    failure = editor.undoProperties()
                }
            }
            .id(text)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    // MARK: Save and Cancel

    private var hasChanges: Bool {
        editor.hasChangedProperties(since: before) || !entry.isEmpty || removedBefore.map { $0 != removed } ?? false
    }

    private func cancel() {
        failure = editor.putBackProperties(of: before)
        guard failure == nil else { return }
        entry = AddingEntry()
        if let removedBefore { removed = removedBefore }
        dismiss()
    }

    /// Stays when a name still in the field can't be added, and says why.
    private func save() {
        if !entry.isEmpty { add(staysOpen: false) }
        guard entry.isEmpty else { return }
        editor.forgetUndo()
        dismiss()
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
        removal = nil
        failure = editor.addProperties(names, offersUndo: true).problem
        announce(failure ?? editor.propertyUndo?.text)
    }

    private func move(from index: Int, to place: Int) {
        failure = editor.changeList { try $0.moveProperty(from: index, to: place) }
        announce(failure ?? "Moved. Now \(place + 1) of \(editor.list?.properties.count ?? 0).")
    }

    private func remove(_ names: [String], of list: SeriesList) {
        isTyping = false
        editor.forgetUndo()
        let text = names.count == 1 ? "Removed the suggestion \(names[0])" : "Removed \(names.count) suggestions"
        removal = SuggestionRemoval(text: text, before: removed)
        removed.remove(names, forCategory: list.name)
        announce(text)
    }

    private func archive(_ property: ItemProperty) {
        isTyping = false
        removal = nil
        failure = editor.archiveProperty(property)
        announce(failure ?? "Archived \(property.name)")
    }

    private func combine(_ combination: PropertyCombination) -> String? {
        let problem = editor.combineProperties(combination)
        if problem == nil {
            removal = nil
            announce(editor.propertyUndo?.text)
        }
        return problem
    }

    private func bringBack(_ property: ItemProperty) {
        removal = nil
        failure = editor.bringBackProperty(property.id)
        announce(failure ?? "\(property.name) is back")
    }

    private func deleteForever(_ property: ItemProperty) {
        removal = nil
        failure = editor.deleteForever(property.id)
        announce(failure ?? "Deleted \(property.name)")
    }

    private var isAskingToDelete: Binding<Bool> {
        Binding { deleting != nil } set: { if !$0 { deleting = nil } }
    }

    private func announce(_ words: String?) {
        if let words { AccessibilityNotification.Announcement(words).post() }
    }
}
