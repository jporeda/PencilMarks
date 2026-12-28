// A small library for the tests of folders, tags, the Archive and search.

import Foundation
import SwiftData
@testable import PencilMarks

/// A store with the series Manor: folders One and Two, tags Hard and Cozy,
/// and "Manor 1" to "Manor 5". 1 and 2 are in One, 3 in Two, 4 and 5 in none.
/// Hard is on 1 and 3, Cozy on 3. "Alone" is in no series.
@MainActor
final class OrganizedLibrary {
    let container: ModelContainer
    let manor: SeriesRecord
    let one: UUID
    let two: UUID
    let hard: UUID
    let cozy: UUID
    let puzzles: [PuzzleRecord]
    let alone: PuzzleRecord
    var store: PuzzleStore { PuzzleStore(context: container.mainContext) }

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        let store = PuzzleStore(context: container.mainContext)
        let series = try store.createSeries(named: "Manor")
        let one = try store.makeFolder(named: "One", in: series.id).id
        let two = try store.makeFolder(named: "Two", in: series.id).id
        puzzles = try (1...5).map { number in
            let folder = number <= 2 ? one : number == 3 ? two : nil
            let record = try store.createGridPuzzle(from: Self.draft("Manor \(number)"), in: series, folderID: folder)
            record.updatedAt = Date(timeIntervalSince1970: Double(number) * 1000)
            record.createdAt = record.updatedAt
            return record
        }
        alone = try store.createGridPuzzle(from: Self.draft("Alone"))
        hard = try store.makeTag(named: "Hard", on: [puzzles[0].id, puzzles[2].id]).id
        cozy = try store.makeTag(named: "Cozy", on: [puzzles[2].id]).id
        manor = series
        self.one = one
        self.two = two
    }

    static func draft(_ title: String, clues: [String] = ["A clue"]) -> PuzzleDraft {
        PuzzleDraft(title: title, categories: [
            PuzzleCategory(name: "People", items: ["Ada", "Ben", "Cy"]),
            PuzzleCategory(name: "Places", items: ["Attic", "Garden", "Cellar"]),
            PuzzleCategory(name: "Things", items: ["Key", "Rope", "Lamp"])
        ], clueTexts: clues)
    }

    /// The ids of "Manor 1" and so on.
    func ids(_ numbers: Int...) -> Set<UUID> { Set(numbers.map { puzzles[$0 - 1].id }) }

    /// What is saved, read by a context of its own.
    func saved() throws -> LibraryContents { try PuzzleStore(context: ModelContext(container)).libraryContents() }

    func page(_ choices: SeriesPageChoices = .init()) throws -> SeriesPage? { SeriesPage(of: manor.id, in: try saved(), choices: choices) }
}

extension SeriesPage {
    /// The page in words: each folder with its puzzles, then the loose ones.
    var outline: [String] {
        func titles(_ items: [PuzzleListItem]) -> String { items.map(\.puzzle.title).joined(separator: ", ") }
        return switch layout {
        case .folders(let groups, let loose):
            groups.map { "\($0.folder.title): " + titles($0.puzzles.inProgress + $0.puzzles.finished) }
                + ["Loose: " + titles(loose.inProgress + loose.finished)]
        case .sections(let group): ["In Progress: " + titles(group.inProgress), "Finished: " + titles(group.finished)]
        case .oneList(let heading, let items): [heading, titles(items)]
        }
    }
}
