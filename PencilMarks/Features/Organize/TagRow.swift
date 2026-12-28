// The line of tags over a list of puzzles, whose last button opens the sheet with all of them.

import SwiftUI

/// One line that never slides: the tags used most here, only as many as fit
/// whole, then "All Tags", which opens the sheet. Tapping a tag filters. The
/// tags keep their places while the page is open, chosen or not.
struct TagRow: View {
    let library: LibraryContents
    /// The series whose page it is on; nil for every puzzle.
    let seriesID: UUID?
    @Binding var chosen: Set<UUID>
    /// Gets the last thing done in the sheet once it closes, for the page's Undo bar.
    let onDone: (OrganizeUndo) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var order = KeptTagOrder()
    @State private var isShowingAll = false
    @State private var undo: OrganizeUndo?

    var body: some View {
        // A stack, so the sheet stays when its last tag is deleted.
        ZStack {
            if !library.tags.isEmpty { line }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: library.tags.map(\.id), initial: true) { order = currentOrder }
        .sheet(isPresented: $isShowingAll, onDismiss: closed) {
            TagsSheet(library: library, seriesID: seriesID, chosen: $chosen, undo: $undo)
        }
    }

    @ViewBuilder private var line: some View {
        let tags = currentOrder.sorted(library.tags)
        if typeSize.isAccessibilitySize {
            allTags(tags)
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
                        allTags(Array(tags.dropFirst(count)))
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
    private func allTags(_ others: [LibraryTag]) -> some View {
        let chosenOthers = others.filter { chosen.contains($0.id) }.map(\.title)
        return Bubble(title: AllTagsWording.title(chosen: chosenOthers), symbol: "tag", mark: chosenOthers.isEmpty ? .none : .all,
                      isButton: true, minHeight: 36, otherTitles: AllTagsWording.possibleTitles(for: others.map(\.title)),
                      spokenTitle: AllTagsWording.plain, spokenValue: OrganizeWording.list(chosenOthers)) { isShowingAll = true }
    }

    /// The most used first, then any made since.
    private var currentOrder: KeptTagOrder {
        var order = order
        if order.ids.isEmpty { order.follow(library.mostUsedTags(in: seriesID).map(\.tag)) }
        order.follow(library.tags)
        return order
    }

    private func closed() {
        if let undo { onDone(undo) }
        undo = nil
    }
}

/// What the button after the tags says.
enum AllTagsWording {
    static let plain = "All Tags"
    /// A longer name would take the room of the tags before it.
    private static let longestName = 20

    /// Names the chosen tag that has no bubble in the row, or says how many there are.
    static func title(chosen: [String]) -> String {
        guard let first = chosen.first else { return plain }
        if chosen.count == 1, first.count <= longestName { return first }
        return chosen.count == 1 ? "1 Other" : "\(chosen.count) Others"
    }

    /// Everything it can come to say of these tags. It is as wide as the
    /// widest from the start, so choosing one moves nothing.
    static func possibleTitles(for others: [String]) -> [String] {
        Set(others.filter { $0.count <= longestName } + [plain] + (others.count > 1 ? ["\(others.count) Others"] : [])).sorted()
    }
}
