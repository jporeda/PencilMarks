// Tests for the rules behind the clues panel and results table, and that the
// Clues views' ways of editing a puzzle keep what was typed.

import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct CluesDraftTests {
    private let clue = Clue(text: "Ada was not in the garden.", note: "old note")

    @Test func emptiedClueTextKeepsTheOriginal() {
        var edit = ClueEdit(clue: clue, part: .text)
        edit.draft = "A"
        #expect(edit.valueToSave == "A")
        edit.draft = "  \n "
        #expect(edit.valueToSave == clue.text)
    }

    @Test func clueTextIsOneLineButANoteMayBeSeveralOrEmpty() {
        var text = ClueEdit(clue: clue, part: .text)
        text.draft = "one\ntwo "
        #expect(text.valueToSave == "one two")
        var note = ClueEdit(clue: clue, part: .note)
        #expect(note.draft == "old note")
        note.draft = "one\ntwo\n"
        #expect(note.valueToSave == "one\ntwo")
        note.draft = ""
        #expect(note.valueToSave.isEmpty)
    }

    @Test func newClueFieldSplitsOnlySeveralLines() {
        #expect(ClueDrafts.newClues(from: "  \n").isEmpty)
        #expect(ClueDrafts.newClues(from: "3: the hour Ben left\n") == ["3: the hour Ben left"])
        #expect(ClueDrafts.newClues(from: "1. First\n2. Second\nstill second") == ["First", "Second still second"])
    }

    @Test func progressCountsDoneClues() {
        #expect(ClueDrafts.progress(of: []) == "0 of 0 done")
        #expect(ClueDrafts.progress(of: [Clue(text: "a", isDone: true), Clue(text: "b")]) == "1 of 2 done")
    }
}

@MainActor
struct CluesResultsTests {
    private let definition = GridDefinition(categories: [
        PuzzleCategory(name: "Suspect", items: ["Ada", "Ben", "Cleo"]),
        PuzzleCategory(name: "Room", items: ["Library", "Kitchen", "Garden"]),
        PuzzleCategory(name: "Time", items: ["Noon", "Dusk", "Midnight"])
    ])

    private func square(_ row: Int, _ category: Int, _ item: Int) -> CellAddress {
        CellAddress(ItemRef(category: 0, item: row), ItemRef(category: category, item: item))
    }

    private func summary(_ marks: [CellAddress: CellMark], help: HelpSettings = .none) -> ResultsSummary {
        ResultsSummary(definition: definition,
                       evaluation: GridInference.evaluate(definition: definition, marks: marks, help: help))
    }

    @Test func rowReadsMatchesAndUnsettledSquares() {
        let result = summary([square(0, 1, 0): .yes])
        #expect(result.rows.map(\.name) == ["Ada", "Ben", "Cleo"])
        #expect(result.rows[0].spoken == "Ada: Room Library, Time not settled")
        #expect(!result.hasHelpMatches)
    }

    @Test func twoDotsInOneRowAreNotSettled() {
        let result = summary([square(0, 1, 0): .yes, square(0, 1, 1): .yes])
        #expect(result.rows[0].cells[0].value == nil)
    }

    @Test func matchFromHelpIsMarked() {
        let room = ItemRef(category: 1, item: 0)
        let time = ItemRef(category: 2, item: 2)
        let marks: [CellAddress: CellMark] = [square(0, 1, 0): .yes, CellAddress(room, time): .yes]
        let result = summary(marks, help: HelpSettings(carryMatches: true))
        #expect(result.rows[0].cells[1].value == "Midnight")
        #expect(result.rows[0].cells[1].isFromHelp)
        #expect(!result.rows[0].cells[0].isFromHelp)
        #expect(result.rows[0].spoken.hasSuffix("Time Midnight (added by help)"))
    }
}

/// Puts each view on screen at awkward sizes, so a crash or layout trap shows up.
@MainActor
struct CluesViewSmokeTests {
    @Test(arguments: [false, true])
    func viewsLayOutNarrowAtLargestText(hasClues: Bool) throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let long = "Twentycharactersname"
        let categories = (0..<6).map { category in
            PuzzleCategory(name: long, items: (0..<3).map { "\(category)\($0) " + String(long.prefix(17)) })
        }
        let draft = PuzzleDraft(title: "Big", categories: categories,
                                clueTexts: hasClues ? ["A clue that is long enough to wrap onto several lines."] : [])
        let record = try PuzzleStore(context: context).createGridPuzzle(from: draft)
        let session = try GridPuzzleSession(record: record, context: context)
        if let id = session.clues.first?.id {
            session.setClueNote("A note", id: id)
            session.setClueHighlighted(true, id: id)
            session.setClueDone(true, id: id)
        }
        let views: [AnyView] = [AnyView(CluesPanel(session: session)), AnyView(ResultsTable(session: session)),
                                AnyView(NotesEditor(session: session)), AnyView(HelpSettingsView(session: session))]
        for view in views {
            let host = UIHostingController(rootView: view.dynamicTypeSize(.accessibility5))
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 340))
            window.rootViewController = host
            window.isHidden = false
            host.view.layoutIfNeeded()
            #expect(host.view.bounds.width == 320)
            window.isHidden = true
        }
        #expect(session.clues.count == (hasClues ? 1 : 0))
    }
}
