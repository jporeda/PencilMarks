// The icons of an open puzzle, and the cache that keeps them while it is marked.

import Foundation

/// What a puzzle's names look like as icons.
struct PuzzleIcons: Equatable {
    /// The icons the series has, and those chosen in this puzzle.
    let own: [ItemRef: ItemIcon]
    /// The same, and for other names the ones the app suggests.
    let all: [ItemRef: ItemIcon]
    /// Two letters for names whose icons look the same.
    let letters: [ItemRef: String]

    init(own: [ItemRef: ItemIcon], definition: GridDefinition) {
        self.own = own
        all = LetterColors.icons(for: definition, known: own)
        letters = IconLetters.pairs(for: definition, icons: all)
    }
}

/// Remembers the icons, since reading a series with many drawings is slow and
/// every mark draws the puzzle's screen again.
@MainActor
final class PuzzleIconCache {
    /// Everything the icons are made from.
    private struct Source: Equatable {
        let seriesID: UUID?
        let lists: Data?
        let definition: GridDefinition
        let edits: PuzzleItemEdits
    }

    private var last: (source: Source, icons: PuzzleIcons)?
    /// How often the series was read, for the tests.
    private(set) var readings = 0

    func icons(of session: GridPuzzleSession, in series: SeriesRecord?) -> PuzzleIcons {
        let source = Source(seriesID: series?.id, lists: series?.listsData, definition: session.definition, edits: session.itemEdits)
        if let last, last.source == source { return last.icons }
        readings += 1
        let icons = PuzzleIcons(own: session.icons(in: try? series?.series()), definition: session.definition)
        last = (source, icons)
        return icons
    }
}
