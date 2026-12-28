// The line of tags over a list of puzzles, whose last button opens the sheet with all of them.

import SwiftUI

/// One line that never slides: only as many tags as fit whole, then "More
/// Tags", which opens the sheet. Tapping a tag filters. The first time, the
/// tags used most here come first. That order is kept on this device, with
/// newer tags after it, so a tag is where it was on the next visit too. A tag
/// made while the page is open is only in the sheet until then.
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
    /// The order the line had on earlier visits.
    @AppStorage private var kept: KeptTagOrder
    /// The tags there were when the line was first shown, in that order.
    @State private var first: [LibraryTag] = []
    @State private var isShowingAll = false
    @State private var undo: OrganizeUndo?

    init(library: LibraryContents, seriesID: UUID?, chosen: Binding<Set<UUID>>, onOpen: @escaping () -> Void,
         onDone: @escaping (OrganizeUndo) -> Void) {
        self.library = library
        self.seriesID = seriesID
        _chosen = chosen
        self.onOpen = onOpen
        self.onDone = onDone
        _kept = AppStorage(wrappedValue: KeptTagOrder(), "tagOrder.\(seriesID?.uuidString ?? "all")")
    }

    var body: some View {
        // A stack, so the sheet stays when its last tag is deleted.
        ZStack {
            if !library.tags.isEmpty { line }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: library.tags.isEmpty, initial: true) { keepOrder() }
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

    /// The button to the sheet, marked while a tag without a bubble of its own is chosen.
    private func moreTags(after shown: ArraySlice<LibraryTag>) -> some View {
        let shownIDs = Set(shown.map(\.id))
        let chosenOthers = library.tags.filter { chosen.contains($0.id) && !shownIDs.contains($0.id) }.map(\.title)
        // It always says the same, since it always does the same. The list's heading names the chosen tags.
        return Bubble(title: "More Tags", symbol: "tag", mark: chosenOthers.isEmpty ? .none : .all, isButton: true, minHeight: 36,
                      canButtonBeMarked: true, spokenValue: OrganizeWording.list(chosenOthers)) {
            onOpen()
            isShowingAll = true
        }
    }

    private var firstTags: [LibraryTag] {
        first.isEmpty ? order().sorted(library.tags) : first
    }

    /// The kept order, with the tags that are new since at its end.
    private func order() -> KeptTagOrder {
        var order = kept
        order.drop(exceptIn: library.tags)
        order.follow(library.mostUsedTags(in: seriesID).map(\.tag))
        return order
    }

    private func keepOrder() {
        guard first.isEmpty, !library.tags.isEmpty else { return }
        first = firstTags
        kept = order()
    }

    private func closed() {
        if let undo { onDone(undo) }
        undo = nil
    }
}
