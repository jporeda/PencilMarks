// The box that asks for one name: of a new folder or tag, or a new name for one, for a puzzle or for a photo.

import SwiftData
import SwiftUI

/// What a name is asked for.
struct NameBoxRequest: Identifiable {
    enum Kind: Hashable {
        /// A folder of a series. The puzzles given go into it.
        case newFolder(series: UUID, with: Set<UUID>)
        case renameFolder(UUID)
        /// A tag, put on the puzzles given.
        case newTag(on: Set<UUID>)
        case renameTag(UUID)
        /// A puzzle, with the name it has.
        case renamePuzzle(UUID, from: String)
        /// A photo of a series, with the name it has. It can go without one.
        case namePhoto(UUID, from: String)
    }

    var id = UUID()
    var kind: Kind

    var title: String {
        switch kind {
        case .newFolder: "New Folder"
        case .renameFolder: "Rename Folder"
        case .newTag: "New Tag"
        case .renameTag: "Rename Tag"
        case .renamePuzzle: "Rename Puzzle"
        case .namePhoto(_, let old): old.isEmpty ? "Name This Photo" : "Rename Photo"
        }
    }

    var fieldName: String {
        switch kind {
        case .newFolder, .renameFolder: "Folder name"
        case .newTag, .renameTag: "Tag name"
        case .renamePuzzle: "Puzzle name"
        case .namePhoto: "Photo name"
        }
    }

    /// Said under the field while nothing is wrong.
    var hint: String? { if case .namePhoto = kind { "Leave it empty for no name." } else { nil } }

    var buttonTitle: String {
        switch kind {
        case .newFolder, .newTag: "Add"
        case .renameFolder, .renameTag, .renamePuzzle, .namePhoto: "Save"
        }
    }

    /// Tells a half-typed name for one thing from that for another.
    var draftKey: String {
        switch kind {
        case .newFolder(let series, _): "newFolder \(series)"
        case .renameFolder(let id): "renameFolder \(id)"
        case .newTag: "newTag"
        case .renameTag(let id): "renameTag \(id)"
        case .renamePuzzle(let id, _): "renamePuzzle \(id)"
        case .namePhoto(let id, _): "namePhoto \(id)"
        }
    }

    /// The name the box opens with.
    func startingText(in library: LibraryContents) -> String {
        switch kind {
        case .newFolder, .newTag: ""
        case .renameFolder(let id): library.folder(id)?.title ?? ""
        case .renameTag(let id): library.tag(id)?.title ?? ""
        case .renamePuzzle(_, let old), .namePhoto(_, let old): old
        }
    }

    /// What stops this name being used, or nil.
    func problem(with name: String, in library: LibraryContents) -> OrganizeProblem? {
        switch kind {
        case .newFolder(let series, _): library.problemWithFolder(named: name, in: series)
        case .renameFolder(let id):
            library.folder(id).map { library.problemWithFolder(named: name, in: $0.seriesID, replacing: id) } ?? .folderGone
        case .newTag: library.problemWithTag(named: name)
        case .renameTag(let id): library.tag(id) == nil ? .tagGone : library.problemWithTag(named: name, replacing: id)
        case .renamePuzzle: name.trimmed.isEmpty ? .missingPuzzleName : nil
        case .namePhoto: nil
        }
    }

    /// Saves the name. Nil when it is the name it had, and for a photo, whose name has no Undo.
    @MainActor
    func save(_ name: String, to store: PuzzleStore) throws -> OrganizeUndo? {
        switch kind {
        case .newFolder(let series, let puzzles): return try store.makeFolder(named: name, in: series, with: puzzles).undo
        case .renameFolder(let id): return try store.renameFolder(id, to: name)
        case .newTag(let puzzles): return try store.makeTag(named: name, on: puzzles).undo
        case .renameTag(let id): return try store.renameTag(id, to: name)
        case .renamePuzzle(let id, _): return try store.renamePuzzle(id, to: name)
        case .namePhoto(let id, _):
            try store.renamePhoto(id, to: name)
            return nil
        }
    }
}

extension View {
    /// Shows the box over the dimmed screen while a name is asked for.
    /// `onDone` gets what takes it back, once the name is saved.
    func nameBox(_ request: Binding<NameBoxRequest?>, onDone: @escaping (OrganizeUndo) -> Void) -> some View {
        fullScreenCover(item: request) { asked in
            NameBox(request: asked) { undo in
                request.wrappedValue = nil
                if let undo { onDone(undo) }
            }
            .presentationBackground(.clear)
        }
        // The box appears in place; a full-screen cover would slide up.
        .transaction(value: request.wrappedValue?.id) { $0.disablesAnimations = true }
    }
}

/// The box itself. It has one size: room for two lines of a name and for a
/// message is kept from the start, and it stands clear of the keyboard.
struct NameBox: View {
    let request: NameBoxRequest
    /// Closes the box, with what takes the new name back if one was saved.
    let onClose: (OrganizeUndo?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var series: [SeriesRecord]
    @Query private var folders: [FolderRecord]
    @Query private var tags: [TagRecord]
    @State private var text = ""
    @State private var failure: String?
    /// Set once saved or cancelled, so a second Return does nothing.
    @State private var isClosed = false
    /// A half-typed name, kept should the system close the app meanwhile.
    @SceneStorage(SavedSetting.nameBoxDraft) private var draft = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        GeometryReader { room in
            ZStack(alignment: .top) {
                PageColor.boxDimming.ignoresSafeArea().accessibilityHidden(true)
                box
                    // On a small phone the largest text would put the buttons under the keyboard.
                    .dynamicTypeSize(...(room.size.height < 700 ? DynamicTypeSize.accessibility1 : .accessibility5))
                    .padding(.top, max(66 - room.safeAreaInsets.top, 8))
            }
        }
        .ignoresSafeArea(.keyboard)
        .onAppear(perform: start)
        .onChange(of: text) {
            // Return can come with the last letters: then this runs after the
            // name was saved, and would keep it for the next box.
            if !isClosed { draft = "\(request.draftKey)\n\(text)" }
        }
        .onChange(of: message) { _, new in
            if let new { AccessibilityNotification.Announcement(new).post() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UITextView.textDidBeginEditingNotification), perform: selectOldName)
        .accessibilityAction(.escape, cancel)
    }

    private var library: LibraryContents { LibraryContents(series: series, folders: folders, puzzles: [], tags: tags) }

    private var problem: OrganizeProblem? { request.problem(with: text, in: library) }

    /// What to say under the field. An empty name only switches the button off.
    private var message: String? {
        switch problem {
        case nil: failure
        case .missingFolderName, .missingTagName, .missingPuzzleName: nil
        case let problem?: problem.errorDescription
        }
    }

    private var box: some View {
        let isLarge = typeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: isLarge ? 8 : 10) {
            Text(request.title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                .accessibilityAddTraits(.isHeader)
            field(isLarge: isLarge)
            messageLine(isLarge: isLarge)
            HStack(spacing: 10) {
                SeriesBoxButton(title: "Cancel", action: cancel)
                SeriesBoxButton(title: request.buttonTitle, isMain: true, action: save).disabled(problem != nil)
            }
        }
        .padding(isLarge ? 16 : 20)
        .frame(maxWidth: 480)
        .background(PageColor.card, in: .rect(cornerRadius: Corner.box))
        .padding(.horizontal, 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nameBox")
        .accessibilityAddTraits(.isModal)
    }

    /// Two lines tall whatever is typed.
    private func field(isLarge: Bool) -> some View {
        HStack(spacing: 8) {
            Text("A\nA").hidden().accessibilityHidden(true)
                .frame(maxWidth: .infinity)
                .overlay {
                    SeriesNameField(name: request.fieldName, text: $text, onReturn: save)
                        .lineLimit(1...2)
                        .focused($isTyping)
                }
            if !isLarge {
                Button {
                    text = ""
                    isTyping = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(PageColor.quietText).frame(width: 32, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear the name")
                .opacity(text.isEmpty ? 0 : 1)
                .accessibilityHidden(text.isEmpty)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, isLarge ? 12 : 4)
        .padding(.vertical, isLarge ? 4 : 0)
        .background(PageColor.field, in: .rect(cornerRadius: Corner.nameBoxField))
    }

    /// Room for the message from the start: two lines, or three of the largest text.
    private func messageLine(isLarge: Bool) -> some View {
        Text(isLarge ? "A\nA\nA" : "A\nA").hidden().accessibilityHidden(true)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topLeading) {
                if let message {
                    Text(message).foregroundStyle(PageColor.problem).minimumScaleFactor(0.6)
                } else if let hint = request.hint {
                    Text(hint).fontWeight(.regular).foregroundStyle(PageColor.quietText).minimumScaleFactor(0.6)
                }
            }
            .font(.footnote.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    // MARK: Actions

    private func start() {
        let kept = draft.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        text = kept.count == 2 && kept[0] == request.draftKey ? kept[1] : request.startingText(in: library)
        isTyping = true
    }

    /// Selects the old name, so typing replaces it.
    private func selectOldName(_ note: Notification) {
        guard !text.isEmpty, text == request.startingText(in: library), let field = note.object as? UITextView else { return }
        // Once the text view has put its own cursor in.
        Task { field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument) }
    }

    /// The button, and Return.
    private func save() {
        guard !isClosed else { return }
        guard problem == nil else { return typeOn() }
        do {
            close(with: try request.save(text, to: PuzzleStore(context: modelContext)))
        } catch {
            failure = error.localizedDescription
            typeOn()
        }
    }

    /// Return closes the keyboard, also for a name that can't be used; this
    /// opens it again to change that name.
    private func typeOn() {
        Task { isTyping = true }
    }

    private func cancel() { close(with: nil) }

    private func close(with undo: OrganizeUndo?) {
        guard !isClosed else { return }
        isClosed = true
        draft = ""
        onClose(undo)
    }
}
