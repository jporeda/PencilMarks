// One folder on a series' page: opens in place, and has "..." or, while
// selecting, a circle for all its puzzles. It is as tall either way.

import SwiftUI

/// What the person can ask for on a series' page.
enum SeriesPageAction {
    case open(puzzle: UUID)
    case more(puzzle: UUID)
    case rename(puzzle: UUID, from: String)
    case archive(puzzle: UUID)
    case delete(puzzle: UUID)
    /// A new puzzle in a folder, or in none.
    case newPuzzle(folder: UUID?)
    case renameFolder(UUID)
    case changeOrder
    case moveFolder(UUID, by: Int)
    case archiveFolder(UUID)
    case bringBackFolder(UUID)
    case deleteFolder(UUID)
    /// Every puzzle again, after a tag was chosen.
    case showAll
}

/// The folder's row. Its puzzles are rows of their own under it.
struct FolderRow: View {
    let group: FolderGroup
    let isOpen: Bool
    /// The ticked puzzles; nil when puzzles are not being selected.
    let ticked: Set<UUID>?
    /// False in an archived series, where nothing new is made.
    var takesPuzzles = true
    let onToggle: () -> Void
    let onTick: () -> Void
    let perform: (SeriesPageAction) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize { largeRow } else { row }
        }
        .buttonStyle(.plain)
        .organizeRowInsets(leading: 14)
    }

    private var row: some View {
        HStack(spacing: 4) {
            if let ticked {
                Button(action: onToggle) { arrow.frame(minHeight: 44).contentShape(.rect) }
                    .accessibilityLabel("\(isOpen ? "Close" : "Open") \(group.folder.title)")
                tickButton(ticked) {
                    HStack(spacing: 10) { folderSymbol; words }
                }
            } else {
                Button(action: onToggle) {
                    HStack(spacing: 4) {
                        arrow
                        HStack(spacing: 10) { folderSymbol; words }
                    }
                    .contentShape(.rect)
                }
                .modifier(FolderSpeech(group: group, isOpen: isOpen, detail: detail, actions: spokenActions))
                menu
            }
        }
    }

    /// Two buttons in words, since nothing else would show that it opens.
    private var largeRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let ticked {
                tickButton(ticked) { words }
            } else {
                words.modifier(FolderSpeech(group: group, isOpen: isOpen, detail: detail, actions: spokenActions))
            }
            HStack(spacing: 8) {
                Button(action: onToggle) { WideRowButtonLabel(title: isOpen ? "Close" : "Open") }
                    .accessibilityLabel("\(isOpen ? "Close" : "Open") \(group.folder.title)")
                if ticked == nil { menu }
            }
        }
    }

    private func tickButton(_ ticked: Set<UUID>, @ViewBuilder label: () -> some View) -> some View {
        let mark = PuzzleTicks.mark(of: group.puzzles.puzzleIDs, in: ticked)
        return Button(action: onTick) {
            HStack(spacing: 4) {
                label()
                // As wide as "...", so the name wraps the same.
                SelectionCircle(mark: mark).frame(minWidth: 44)
            }
            .contentShape(.rect)
        }
        .disabled(group.puzzles.count == 0)
        .accessibilityLabel("\(group.folder.title), folder, \(detail)")
        .accessibilityValue(mark == .all ? "Selected" : mark == .some ? "Partly selected" : "Not selected")
    }

    private var arrow: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(PageColor.quietText)
            .rotationEffect(.degrees(isOpen ? 90 : 0))
            .frame(width: 24)
            .accessibilityHidden(true)
    }

    private var folderSymbol: some View {
        Image(systemName: "folder").foregroundStyle(PageColor.link).accessibilityHidden(true)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(group.folder.title).font(.headline).foregroundStyle(Color.primary)
            ZStack(alignment: .topLeading) {
                // The words while selecting are fewer, and may take fewer lines.
                if ticked != nil { Text(usualDetail).hidden() }
                Text(detail)
            }
            .quietText()
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var isArchived: Bool { group.folder.archivedAt != nil }

    private var detail: String {
        if let ticked { return PuzzleTicks.detail(of: group.puzzles.puzzleIDs, in: ticked) }
        return usualDetail
    }

    private var usualDetail: String { (isArchived ? "Archived. " : "") + group.detail }

    // MARK: Choices

    private var menu: some View {
        Menu {
            ForEach(choices, id: \.title) { choice in
                Button(choice.title, systemImage: choice.symbol) { perform(choice.action) }
            }
            if !isArchived {
                Divider()
                Button("Delete Folder", systemImage: "trash", role: .destructive) { perform(.deleteFolder(group.id)) }
            }
        } label: {
            MoreButtonLabel()
        }
        .accessibilityLabel("More for \(group.folder.title)")
    }

    typealias Choice = (title: String, symbol: String, action: SeriesPageAction)

    /// Everything in the menu but Delete Folder, which stands apart.
    private var choices: [Choice] {
        let id = group.id
        let rename: Choice = ("Rename Folder", "pencil", .renameFolder(id))
        if isArchived { return [rename, ("Bring Back", "arrow.up.bin", .bringBackFolder(id))] }
        let new: [Choice] = takesPuzzles ? [("New Puzzle Here", "plus", .newPuzzle(folder: id))] : []
        return new + [rename, ("Change Order", "list.bullet", .changeOrder), ("Archive Folder", "archivebox", .archiveFolder(id))]
    }

    /// The same for VoiceOver, with one step up and down in place of the order sheet.
    private var spokenActions: [(title: String, run: () -> Void)] {
        var actions = choices.map { choice in (title: choice.title, run: { perform(choice.action) }) }
        if !isArchived {
            actions += [("Move Up", { perform(.moveFolder(group.id, by: -1)) }), ("Move Down", { perform(.moveFolder(group.id, by: 1)) }),
                        ("Delete Folder", { perform(.deleteFolder(group.id)) })]
        }
        return actions
    }
}

/// How VoiceOver reads a folder, and what it offers there.
private struct FolderSpeech: ViewModifier {
    let group: FolderGroup
    let isOpen: Bool
    let detail: String
    let actions: [(title: String, run: () -> Void)]

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(group.folder.title), folder, \(detail)")
            .accessibilityValue(isOpen ? "Open" : "Closed")
            .accessibilityAddTraits(.isButton)
            .accessibilityActions {
                ForEach(actions, id: \.title) { action in Button(action.title, action: action.run) }
            }
    }
}
