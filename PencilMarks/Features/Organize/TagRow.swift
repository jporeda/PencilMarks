// The line of tags over a list of puzzles, whose last button opens the sheet with all of them.

import SwiftUI

/// One line that never slides: the tags used most here, only as many as fit
/// whole, then "More Tags", which opens the sheet. Tapping a tag filters. The
/// line is the same until the page is left: a tag made meanwhile is only in the sheet.
struct TagRow: View {
    let library: LibraryContents
    /// The series whose page it is on; nil for every puzzle.
    let seriesID: UUID?
    @Binding var chosen: Set<UUID>
    /// Called as the sheet opens.
    let onOpen: () -> Void
    /// Gets the last thing done in the sheet once it closes, for the page's Undo bar.
    let onDone: (OrganizeUndo) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    /// The tags there were when the line was first shown, the most used first.
    @State private var first: [LibraryTag] = []
    @State private var isShowingAll = false
    @State private var undo: OrganizeUndo?

    var body: some View {
        // A stack, so the sheet stays when its last tag is deleted.
        ZStack {
            if !library.tags.isEmpty { line }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: library.tags.isEmpty, initial: true) { first = firstTags }
        .sheet(isPresented: $isShowingAll, onDismiss: closed) {
            TagsSheet(library: library, seriesID: seriesID, chosen: $chosen, undo: $undo)
        }
    }

    @ViewBuilder private var line: some View {
        let known = Dictionary(uniqueKeysWithValues: library.tags.map { ($0.id, $0) })
        let tags = firstTags.compactMap { known[$0.id] }
        if typeSize.isAccessibilitySize {
            moreTags(after: [])
        } else {
            ViewThatFits(in: .horizontal) {
                // More would never fit, so the rest aren't tried.
                ForEach((0...min(tags.count, 8)).reversed(), id: \.self) { count in
                    HStack(spacing: 8) {
                        ForEach(tags.prefix(count)) { tag in
                            Bubble(title: tag.title, mark: chosen.contains(tag.id) ? .all : .none, minHeight: 36) {
                                chosen.formSymmetricDifference([tag.id])
                            }
                        }
                        moreTags(after: tags.prefix(count))
                    }
                    // Alone it can be as wide as the line, and then its words wrap.
                    .fixedSize(horizontal: count > 0, vertical: true)
                    // Room for the badges, which stand out a little.
                    .padding(.trailing, 5)
                }
            }
        }
    }

    /// The button to the sheet, which stands for the tags that have no bubble of their own.
    private func moreTags(after shown: ArraySlice<LibraryTag>) -> some View {
        let shownIDs = Set(shown.map(\.id))
        let chosenOthers = library.tags.filter { chosen.contains($0.id) && !shownIDs.contains($0.id) }.map(\.title)
        // The names of the first tags, so what is made, renamed or deleted since changes no width.
        let wording = MoreTagsWording(others: firstTags.filter { !shownIDs.contains($0.id) }.map(\.title))
        return Bubble(title: wording.title(chosen: chosenOthers), symbol: "tag", mark: chosenOthers.isEmpty ? .none : .all,
                      isButton: true, minHeight: 36, otherTitles: wording.possibleTitles,
                      spokenTitle: MoreTagsWording.plain, spokenValue: OrganizeWording.list(chosenOthers)) {
            onOpen()
            isShowingAll = true
        }
    }

    private var firstTags: [LibraryTag] {
        first.isEmpty ? library.mostUsedTags(in: seriesID).map(\.tag) : first
    }

    private func closed() {
        if let undo { onDone(undo) }
        undo = nil
    }
}

/// What the button after the tags says. It is as wide as the widest of
/// that from the start, so choosing a tag moves nothing.
struct MoreTagsWording {
    static let plain = "More Tags"
    /// A longer name would take the room of the tags before it.
    private static let longestName = 20

    /// The names it can say.
    private let names: Set<String>

    /// For the tags without a bubble when the line was first shown.
    init(others: [String]) { names = Set(others.filter { $0.count <= Self.longestName }) }

    /// Everything it can come to say.
    var possibleTitles: [String] { (names + [Self.plain, "99 Others"]).sorted() }

    /// Names the chosen tag that has no bubble. When it has no room for the
    /// name, or several are chosen, it says how many.
    func title(chosen: [String]) -> String {
        guard let first = chosen.first else { return Self.plain }
        if chosen.count == 1 { return names.contains(first) ? first : "1 Other" }
        return "\(chosen.count) Others"
    }
}
