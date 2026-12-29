// The list of a puzzle's clues on the All Clues page, where they are
// ticked off, edited, moved, deleted and added.

import SwiftUI

/// Every clue in number order.
struct ClueList: View {
    let session: GridPuzzleSession
    /// What the open field is for typing; nil while there is none.
    @Binding var typing: Clue.Kind?
    var focus: FocusState<ClueListField?>.Binding
    let onPaste: () -> Void
    let onImport: () -> Void
    /// Called after a clue was chosen, to go back to the grid.
    let onRead: () -> Void
    /// Opens the page about a name found with "Find a Name".
    let onName: (ItemRef) -> Void

    @State private var hidesDone = false
    @State private var newClue = ""
    @State private var edit: ClueEdit?
    @State private var isChoosingName = false

    /// Where a new clue is scrolled to. A list counts the part of it under
    /// the keyboard as its own, so its bottom would be out of sight.
    private static let aboveKeyboard = UnitPoint(x: 0.5, y: 0.2)

    private var entries: [NumberedClue] {
        NumberedClue.list(session.clues, onlyIDs: nil, hidingDone: hidesDone)
    }

    /// Clues are dragged only when all of them show; between hidden ones
    /// there is no telling where a clue would land.
    private var dragAction: ((IndexSet, Int) -> Void)? {
        guard !hidesDone, session.lock == nil else { return nil }
        return { session.moveClues(fromOffsets: $0, toOffset: $1) }
    }

    /// Swiping a clue away, unless the puzzle can only be looked at.
    private var deleteAction: ((IndexSet) -> Void)? {
        session.lock == nil ? { deleteRows(at: $0) } : nil
    }

    var body: some View {
        Group {
            if session.clues.isEmpty && typing == nil {
                CluesEmptyView(onType: { typing = .clue }, onPaste: onPaste, onImport: onImport,
                               isLocked: session.lock != nil)
            } else {
                list
            }
        }
        .onChange(of: focus.wrappedValue) { old, new in focusMoved(from: old, to: new) }
        .onDisappear(perform: commitNewClue)
        .sheet(isPresented: $isChoosingName) {
            FindNameSheet(definition: session.definition) { onName($0) }
        }
    }

    private var list: some View {
        ScrollViewReader { proxy in
            List {
                topButtons.listRowBackground(PageColor.page).listRowSeparator(.hidden)
                ForEach(entries) { entry in
                    ClueListRow(session: session, entry: entry, edit: $edit, focus: focus,
                                onRead: { read(entry.id) }, onDelete: { delete(entry.id) })
                }
                .onDelete(perform: deleteAction)
                .onMove(perform: dragAction)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                // To the top, so that a clue taller than the page shows from its first line.
                if let id = session.place.clueID, id != session.clues.first?.id {
                    proxy.scrollTo(id, anchor: .top)
                }
            }
            .onChange(of: session.clues.map(\.id)) { old, new in
                // Not always the last of the list: statements come after the clues.
                guard typing != nil, let last = new.last(where: { !old.contains($0) }) else { return }
                // Once the list has the new row; before that it can't be scrolled to.
                Task { withAnimation(Timing.AllClues.scrollsToNewClue) { proxy.scrollTo(last, anchor: Self.aboveKeyboard) } }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let typing { newField(typing) }
            }
        }
    }

    // MARK: Above the clues

    @ViewBuilder
    private var topButtons: some View {
        if !session.clues.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { findAndHide(isWide: false) }
                VStack(spacing: 8) { findAndHide(isWide: true) }
            }
        }
    }

    @ViewBuilder
    private func findAndHide(isWide: Bool) -> some View {
        Button("Find a Name", systemImage: "magnifyingglass") { isChoosingName = true }
            .buttonStyle(PageButtonStyle(kind: .white, isWide: isWide))
        if !isWide { Spacer(minLength: 0) }
        if session.doneClueCount > 0 {
            // Short, so that it stays on one line beside the other.
            Button("\(hidesDone ? "Show" : "Hide") Done (\(session.doneClueCount))") { hidesDone.toggle() }
                .buttonStyle(PageButtonStyle(kind: .white, isWide: isWide))
                .accessibilityLabel("\(hidesDone ? "Show" : "Hide") Done Clues (\(session.doneClueCount))")
        }
    }

    /// Under the list, not in it: a field in the list loses the keyboard
    /// when the clue it added pushes it down.
    private func newField(_ kind: Clue.Kind) -> some View {
        HStack(alignment: .bottom) {
            TextField("Type a \(kind.name.lowercased())", text: $newClue, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .focused(focus, equals: .newClue)
                .frame(minHeight: 44)
                .accessibilityLabel("New \(kind.name.lowercased())")
                .onChange(of: newClue) { old, value in
                    // Return types a line break in a wrapping field: take it as "add".
                    let (added, rest) = ClueDrafts.taking(value, was: old, kind: kind)
                    // What can't be added stays in the field.
                    guard rest != value, session.canChange() else { return }
                    newClue = rest
                    session.addClues(added)
                }
                .onSubmit {
                    commitNewClue()
                    focus.wrappedValue = .newClue
                }
                .onAppear { focus.wrappedValue = .newClue }
            Button("Add", action: commitNewClue)
                .buttonStyle(PageButtonStyle(kind: .solid, isWide: false))
                .fixedSize()
                .accessibilityLabel("Add \(kind.name)")
        }
        .changesPuzzle(session)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(PageColor.page)
    }

    // MARK: Changes

    private func commitNewClue() {
        // What can't be added stays in the field, not lost.
        guard session.canChange() else { return }
        let added = ClueDrafts.newClues(from: newClue, kind: typing ?? .clue)
        newClue = ""
        session.addClues(added)
    }

    private func focusMoved(from old: ClueListField?, to new: ClueListField?) {
        switch old {
        case .newClue:
            commitNewClue()
            typing = nil
        case let .editing(id, part):
            // Every change is already saved; this only closes the editor.
            if new != old, edit?.id == id, edit?.part == part { edit = nil }
        case nil:
            break
        }
    }

    private func read(_ id: Clue.ID) {
        session.read(id)
        onRead()
    }

    private func delete(_ id: Clue.ID) {
        if edit?.id == id { edit = nil }
        session.deleteClue(id: id)
        if let text = session.status?.text { PageAnnouncement.say(text) }
    }

    private func deleteRows(at offsets: IndexSet) {
        for id in offsets.map({ entries[$0].id }) { delete(id) }
    }
}

/// Every name in the puzzle by category, to choose whose clues to see.
struct FindNameSheet: View {
    let definition: GridDefinition
    let onChoose: (ItemRef) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(definition.categories.enumerated()), id: \.offset) { category, list in
                    Section {
                        ForEach(Array(list.items.enumerated()), id: \.offset) { item, name in
                            Button {
                                onChoose(ItemRef(category: category, item: item))
                                dismiss()
                            } label: {
                                Text(name)
                                    .foregroundStyle(PageColor.link)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                            }
                        }
                    } header: {
                        Text(list.name).foregroundStyle(PageColor.quietText).textCase(nil)
                    }
                }
            }
            .navigationTitle("Find a Name")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
