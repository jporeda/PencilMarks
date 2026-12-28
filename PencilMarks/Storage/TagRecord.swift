// The saved form of one tag.

import Foundation
import SwiftData

/// One tag, shared by the whole app. Puzzles point at it through
/// `PuzzleRecord.tagIDs`. All editing goes through `PuzzleStore`.
@Model
final class TagRecord {
    var id: UUID = UUID()
    var title: String = ""
    var createdAt: Date = Date()

    init(_ tag: LibraryTag) {
        id = tag.id
        title = tag.title
        createdAt = tag.createdAt
    }
}
