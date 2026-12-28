// The tags of one or several puzzles, as bubbles to switch on and off.

import SwiftData
import SwiftUI

/// Every tag, then New Tag. A tick means all the puzzles have it, a dash
/// that some do. Tapping a dash gives it to all, tapping a tick removes it.
struct TagBubbles: View {
    let library: LibraryContents
    let puzzleIDs: Set<UUID>
    let onNew: () -> Void
    let onDone: (OrganizeUndo) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var errorMessage: String?

    var body: some View {
        FlowLayout(isOnePerLine: typeSize.isAccessibilitySize) {
            ForEach(library.tagShares(of: puzzleIDs)) { share in
                Bubble(title: share.tag.title, mark: share.state == .all ? .all : share.state == .some ? .some : .none,
                       spokenValue: share.state == .some ? "On \(share.count) of \(share.total)" : nil) { toggle(share) }
            }
            Bubble(title: "New Tag", symbol: "plus", isButton: true, action: onNew)
        }
        .background { ErrorAlert(message: $errorMessage) }
    }

    private func toggle(_ share: TagShare) {
        let done = Organizing.run(in: modelContext, errorMessage: $errorMessage) {
            try $0.setTag(share.id, isOn: share.state != .all, for: puzzleIDs)
        }
        if let done { onDone(done) }
    }
}

/// The sheet with the tags of the selected puzzles.
struct SelectionTagsSheet: View {
    let library: LibraryContents
    let puzzleIDs: Set<UUID>

    @State private var undo: OrganizeUndo?
    @State private var naming: NameBoxRequest?

    var body: some View {
        OrganizeSheet(title: "Tags for \(OrganizeWording.count(puzzleIDs.count, "Puzzle"))",
                      note: "Tap to change. Saved right away.", undo: $undo) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TagBubbles(library: library, puzzleIDs: puzzleIDs, onNew: { naming = .init(kind: .newTag(on: puzzleIDs)) },
                               onDone: { undo = $0 })
                    // For one puzzle the ticks say it all.
                    if puzzleIDs.count > 1 {
                        Text(library.tagShares(of: puzzleIDs).compactMap(\.sentence).joined(separator: " ")).quietText()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
        }
        .nameBox($naming) { undo = $0 }
    }
}
