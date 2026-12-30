// What a search asks for and what it finds, ready for a screen to show.

import Foundation

/// The words, tags and series of one search.
struct SearchQuery: Hashable, Sendable {
    var text = ""
    /// Only puzzles with all of these tags.
    var tagIDs: [UUID] = []
    /// Only this series, or nil for everything.
    var seriesID: UUID?

    /// Nothing to look for yet.
    var isEmpty: Bool { text.trimmed.isEmpty && tagIDs.isEmpty }
}

/// Why a puzzle was found, which also says what its row opens. In the order
/// reasons are looked for and puzzles are listed.
enum SearchReason: Hashable, Sendable {
    case title
    case tag(UUID)
    /// Opens the puzzle's notes.
    case notes
    /// The person's note on one clue; opens the puzzle at the clue.
    case clueNote(Clue.ID)
    /// Opens the puzzle at the clue.
    case clue(Clue.ID)
    case itemName
}

/// One row found: a series, a folder or a puzzle.
struct SearchResult: Identifiable, Hashable, Sendable {
    let id: UUID
    let title: MarkedText
    /// Why a puzzle was found; nil for a series or folder, and when only tags were asked for.
    var reason: SearchReason?
    /// The reason in words, such as "Clue 4: Cy did not carry the Lantern."
    /// Nil when the title says it all.
    var reasonLine: MarkedText?
    /// The clue that was found as well as a note, or the note found as well as the name or a tag.
    var secondLine: MarkedText?
    /// Where it is: "Manor, Chapter Two", with ". Archived" when it is. Nil when there is nothing to say.
    let place: String?
    let isArchived: Bool
    /// The series to open for a folder, and the one a puzzle is in.
    var seriesID: UUID?
}

/// Everything one search found.
struct SearchResults: Hashable, Sendable {
    /// What was asked, to drop results that come too late.
    let query: SearchQuery
    var series: [SearchResult] = []
    var folders: [SearchResult] = []
    var puzzles: [SearchResult] = []
    /// The names of the tags asked for.
    var tagTitles: [String] = []

    var isEmpty: Bool { series.isEmpty && folders.isEmpty && puzzles.isEmpty }

    /// Heading of the list of all puzzles: "9 puzzles for “lantern”",
    /// "2 puzzles tagged Hard" or "13 puzzles, 2 archived, for “lantern” tagged Hard".
    var puzzlesHeading: String {
        let archived = puzzles.count(where: \.isArchived)
        let count = OrganizeWording.count(puzzles.count, "puzzle")
        if archived == 0 { return count + asked }
        return count + (archived == puzzles.count ? ", archived" : ", \(archived) archived") + (asked.isEmpty ? "" : ",") + asked
    }

    /// "Nothing for “lantrn”".
    var nothingFound: String { "Nothing\(asked)" }

    private var asked: String {
        (query.text.trimmed.isEmpty ? "" : " for “\(query.text.trimmed)”")
            + OrganizeWording.tagged(tagTitles)
    }
}
