// The full sheet for one category of a series: its name and its items,
// saved as they are typed. It adds a category or changes one.

import SwiftUI

/// A new category opens with the cursor in its name, and is saved once that
/// name is good and the person moves on. Only until then is there a Cancel.
struct CategorySheet: View {
    let onClose: () -> Void

    private let isNew: Bool
    @State private var category: CategoryEditor
    @State private var box: CategoryBox?
    @State private var isAskingToDelete = false
    @State private var showsProperties = false
    @State private var isImporting = false
    /// Whether a suggested name is still to be selected, so typing replaces it.
    @State private var selectsName: Bool
    @FocusState private var isNaming: Bool

    init(editor: SeriesEditor, series: PuzzleSeries, edit: CategoryEdit, onClose: @escaping () -> Void) {
        self.onClose = onClose
        isNew = edit.listID == nil
        _category = State(initialValue: CategoryEditor(editor: editor, series: series, category: edit.listID,
                                                       suggestion: edit.suggestion))
        _selectsName = State(initialValue: !edit.suggestion.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                propertiesSection
                itemsSection
                if category.saved != nil {
                    Section {
                        SeriesDestructiveButton(title: "Delete Category", systemImage: "trash", action: askToDelete)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { undoBar }
            .navigationTitle(isNew ? "Add Category" : "Edit Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if category.saved == nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: close) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { if category.commitName() { close() } }
                        .disabled(category.nameProblem != nil)
                }
            }
            .navigationDestination(isPresented: $showsProperties) { PropertiesPage(editor: category.list) }
            .alert("Delete the category “\(category.saved?.name ?? "")”?", isPresented: $isAskingToDelete) {
                Button("Delete", role: .destructive, action: delete)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(SeriesWording.deleteCategoryMessage)
            }
        }
        .onAppear { if isNew { isNaming = true } }
        .onChange(of: isNaming) { _, typing in if !typing { category.commitName() } }
        .onReceive(NotificationCenter.default.publisher(for: UITextView.textDidBeginEditingNotification),
                   perform: selectSuggestion)
        .modifier(KeyboardRoom())
        .fullScreenCover(item: $box) { box in
            content(of: box).presentationBackground(.clear)
        }
        .sheet(isPresented: $isImporting) {
            if let list = category.saved {
                ImportPuzzleScreen(purpose: .items(list), onFinish: { _ in typeItems() }, onItems: category.addItems,
                                   onCancel: { isImporting = false })
                    .presentationSizing(.page)
            }
        }
        // A box appears in place; a full-screen cover would slide up.
        .transaction(value: box?.id) { $0.disablesAnimations = true }
        // A stray swipe down must not lose what was typed.
        .interactiveDismissDisabled(!category.hasNothingToLose)
    }

    // MARK: Sections

    private var nameSection: some View {
        Section {
            SeriesNameField(name: "Category name", text: $category.name, onReturn: { isNaming = false })
                .focused($isNaming)
            if let problem = category.nameProblemText { SeriesProblemLabel(problem: problem) }
            if let saved = category.saved, category.nameProblem != nil {
                Button("Keep \(saved.name)", action: category.keepName)
            }
            if let failure = category.failure { SeriesProblemLabel(problem: failure) }
        } header: {
            Text("Category name")
        }
    }

    private var propertiesSection: some View {
        Section {
            Button {
                isNaming = false
                if category.commitName() { showsProperties = true }
            } label: {
                PropertiesRowLabel(list: category.saved, categoryName: category.name)
            }
            .disabled(category.nameProblem != nil)
            .accessibilityLabel("Properties")
            .accessibilityValue(PropertiesRowLabel.spoken(category.saved))
            .accessibilityHint("Chooses what can be filled in for each item")
        } header: {
            Text("Properties")
        }
    }

    private var itemsSection: some View {
        Section {
            Button("Add Item", systemImage: "plus") {
                isNaming = false
                if category.commitName() { box = .adding }
            }
            .disabled(category.nameProblem != nil)
            Button("Import or Take Photo", systemImage: "doc.viewfinder") {
                isNaming = false
                if category.commitName() { isImporting = true }
            }
            .disabled(category.nameProblem != nil)
            if let list = category.saved {
                ItemRows(list: list, onOpen: { request in
                    isNaming = false
                    box = .changing(request)
                }, onDelete: { index in if let name = category.saved?.items[index] { delete(name) } })
            }
        } header: {
            Text("Items")
        } footer: {
            footer
        }
    }

    @ViewBuilder private var footer: some View {
        if let saved = category.saved {
            VStack(alignment: .leading, spacing: 4) {
                if category.isNameSaved {
                    Label {
                        Text("Saved. Everything here is kept as you add it.")
                    } icon: {
                        Image(systemName: "checkmark.circle").foregroundStyle(.green)
                    }
                } else {
                    Text("Still saved as “\(saved.name)”.")
                }
                if !isNew { Text("Puzzles you have already saved keep the names they have.") }
            }
        } else if category.nameProblem != nil {
            Text("Name the category first. Every category needs its own name.")
        } else {
            Text("You can add items now or later.")
        }
    }

    /// The item just deleted, with Undo. A long name wraps.
    @ViewBuilder private var undoBar: some View {
        if let item = category.undoable, !isNaming {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    Text("Deleted \(item.name)")
                    Spacer(minLength: 0)
                    undoButton
                }
                .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Deleted \(item.name)").fixedSize(horizontal: false, vertical: true)
                    undoButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.regularMaterial)
        }
    }

    private var undoButton: some View {
        Button("Undo", action: category.undoDelete)
            .fontWeight(.semibold)
            .frame(minHeight: 44)
            .accessibilityHint("Puts the item back")
    }

    @ViewBuilder private func content(of box: CategoryBox) -> some View {
        switch box {
        case .adding:
            AddingBox(category: category, onClose: { self.box = nil })
        case .changing(let request):
            ItemPopup(request: request, onSave: { category.changeItem($0, to: $1, $2, values: $3) },
                      onNext: { index in
                          guard let list = category.list.list, list.items.indices.contains(index + 1) else { return nil }
                          return ItemPopupRequest(index + 1, in: list)
                      },
                      onDelete: delete(_:), onClose: { self.box = nil })
        }
    }

    // MARK: Actions

    /// For a page that couldn't be read. The box opens once the sheet is gone.
    private func typeItems() {
        isImporting = false
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            box = .adding
        }
    }

    /// Selects a suggested name when the cursor first goes in.
    private func selectSuggestion(_ note: Notification) {
        guard selectsName, let field = note.object as? UITextView else { return }
        selectsName = false
        // Once the text view has put its own cursor in.
        Task { field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument) }
    }

    private func delete(_ name: String) {
        category.deleteItem(name)
        if let item = category.undoable, category.failure == nil {
            AccessibilityNotification.Announcement("Deleted \(item.name)").post()
        }
    }

    /// A category without items or properties holds nothing to lose, so it goes at once.
    private func askToDelete() {
        isNaming = false
        if category.saved.map({ !$0.items.isEmpty || !$0.properties.isEmpty }) == true { isAskingToDelete = true } else { delete() }
    }

    private func delete() {
        if category.deleteCategory() { onClose() }
    }

    private func close() {
        category.close()
        onClose()
    }
}

/// The boxes the category sheet can show.
private enum CategoryBox: Identifiable {
    case adding
    case changing(ItemPopupRequest)

    var id: String {
        switch self {
        case .adding: "adding"
        case .changing(let request): request.id.uuidString
        }
    }
}
