// The line of tags over a list of puzzles, and the sheet with all of them.

import SwiftUI

/// One line that never slides: the tags used most here, only as many as fit
/// whole, then "All Tags", which opens the sheet. Tapping a tag filters.
struct TagRow: View {
    let library: LibraryContents
    /// The series whose page it is on; nil for every puzzle.
    let seriesID: UUID?
    @Binding var chosen: Set<UUID>
    /// Gets the last thing done in the sheet once it closes, for the page's Undo bar.
    let onDone: (OrganizeUndo) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    /// The order while the row is on screen, so no tag moves under the finger.
    @State private var order: [UUID] = []
    @State private var isShowingAll = false
    @State private var undo: OrganizeUndo?

    var body: some View {
        // A stack, so the sheet stays when its last tag is deleted.
        ZStack {
            if !library.tags.isEmpty { line }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear(perform: sort)
        .sheet(isPresented: $isShowingAll, onDismiss: closed) {
            TagsSheet(library: library, seriesID: seriesID, chosen: $chosen, undo: $undo)
        }
    }

    @ViewBuilder private var line: some View {
        if typeSize.isAccessibilitySize {
            allTags
        } else {
            let tags = tagsInOrder
            ViewThatFits(in: .horizontal) {
                ForEach((0...tags.count).reversed(), id: \.self) { count in
                    HStack(spacing: 8) {
                        ForEach(tags.prefix(count)) { tag in
                            Bubble(title: tag.title, mark: chosen.contains(tag.id) ? .all : .none, minHeight: 36) { toggle(tag.id) }
                        }
                        allTags
                    }
                    .fixedSize()
                    // Room for the badges, which stand out a little.
                    .padding(.trailing, 5)
                }
            }
        }
    }

    private var allTags: some View {
        Bubble(title: "All Tags", symbol: "tag", isButton: true, minHeight: 36) { isShowingAll = true }
    }

    /// More would never fit, so the rest aren't tried.
    private var tagsInOrder: [LibraryTag] {
        TagRowOrder.shown(order.isEmpty ? TagRowOrder.make(library, in: seriesID, chosen: chosen) : order, in: library)
    }

    private func sort() { order = TagRowOrder.make(library, in: seriesID, chosen: chosen) }

    private func toggle(_ id: UUID) {
        // Kept as it is seen now, for a row that has not appeared yet.
        if order.isEmpty { sort() }
        chosen.formSymmetricDifference([id])
    }

    private func closed() {
        sort()
        if let undo { onDone(undo) }
        undo = nil
    }
}

/// Which tags the row shows first.
enum TagRowOrder {
    static let limit = 8

    /// The chosen tags, then those used most.
    static func make(_ library: LibraryContents, in seriesID: UUID?, chosen: Set<UUID>) -> [UUID] {
        let ids = library.mostUsedTags(in: seriesID).map(\.id)
        return ids.filter(chosen.contains) + ids.filter { !chosen.contains($0) }
    }

    /// An earlier order applied to the tags there are now: new ones last, deleted ones left out.
    static func shown(_ order: [UUID], in library: LibraryContents) -> [LibraryTag] {
        let known = Set(order)
        return Array((order.compactMap(library.tag) + library.tags.filter { !known.contains($0.id) }).prefix(limit))
    }
}
