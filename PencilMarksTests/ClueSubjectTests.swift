// Finding names in clues, the sections a clue is about, and clue states.

import Foundation
import Testing
@testable import PencilMarks

struct NameFinderTests {
    private let definition = GridDefinition(categories: [
        PuzzleCategory(name: "People", items: ["Rose", "Will", "Zoë"]),
        PuzzleCategory(name: "Flowers", items: ["Rose Garden", "Rose", "O'Hara"]),
        PuzzleCategory(name: "Times", items: ["3", "3:00", "Night Express"])
    ])

    private func names(_ text: String) -> [ItemRef] { NameFinder.items(in: text, of: definition) }

    @Test func theLongestNameWinsAndSharedNamesCountForBoth() {
        #expect(names("The rose garden was busy") == [ref(1, 0)])
        #expect(names("Rose was busy") == [ref(0, 0), ref(1, 1)])
        #expect(names("Rose (Flowers) was busy, Rose Garden not") == [ref(1, 1), ref(1, 0)])
    }

    @Test func namesAreWholeWordsInAnyCaseWithOrWithoutAccents() {
        #expect(names("Primrose and willow") == [])
        #expect(names("ZOE\u{2019}S friend, WILL's brother") == [ref(0, 2), ref(0, 1)])
        #expect(names("Mrs O\u{2019}Hara") == [ref(1, 2)])
    }

    @Test func numbersAreNotFoundInsideOtherNumbers() {
        #expect(names("at 3:00, not 13:00 or 3:001 or 3.5") == [ref(2, 1)])
        #expect(names("paid 3.") == [ref(2, 0)])
        #expect(names("") == [])
    }
}

struct ClueSubjectTests {
    private func subject(_ number: Int, asData: Bool) -> ClueSubject {
        let (text, clue) = Manor.clues[number - 1]
        return ClueSubject(text: text, made: asData ? clue : nil, definition: Manor.definition)
    }

    /// The words and the data must lead to the same names and sections.
    @Test(arguments: 1...12)
    func wordsAndDataAgree(number: Int) {
        let words = subject(number, asData: false), data = subject(number, asData: true)
        #expect(Set(words.items) == Set(data.items))
        #expect(Set(words.places.map(\.section)) == Set(data.places.map(\.section)))
    }

    @Test func aClueAboutThreeSectionsHasAPlaceForEachPair() {
        let clue = subject(3, asData: true)
        #expect(clue.sections.count > 1)
        #expect(clue.places.map(\.title) == ["Dot and Library", "Dot and Cherry", "Library and Cherry"])
        #expect(clue.places.map(\.section) == [Manor.section(0, 1), Manor.section(0, 3), Manor.section(3, 1)])
        #expect(subject(7, asData: true).sections.count == 1)
    }

    @Test func aComparisonIsAboutTheOrderedCategory() {
        let clue = ClueSubject(text: "", made: .before(ref(0, 1), ref(2, 2), orderedBy: 3), definition: Manor.definition)
        #expect(clue.places.map(\.title) == ["Ben and Cakes", "Lantern and Cakes", "Ben and Lantern"])
        #expect(clue.places.map { $0.square == nil } == [true, true, false])
        let direct = ClueSubject(text: "", made: .before(ref(0, 1), ref(3, 2), orderedBy: 3), definition: Manor.definition)
        #expect(direct.places.map(\.title) == ["Ben and Cherry"])
    }
}

struct ClueShortcutTests {
    private func clues(_ states: String) -> [Clue] {
        states.map { state in
            var clue = Clue(text: "t")
            clue.state = state == "d" ? .done : state == "p" ? .partlyDone : .notDone
            return clue
        }
    }

    private func title(_ states: String, reading number: Int) -> String? {
        let list = clues(states)
        return ClueShortcut.next(in: list, reading: list[number - 1].id)?.title
    }

    /// The moments of the design's story.
    @Test func itPointsAtSkippedCluesFirstThenPartlyDoneOnes() {
        #expect(title("------------", reading: 1) == nil)
        #expect(title("dpd-dp------", reading: 7) == "Go to Clue 4")
        #expect(title("dpd-dpp-----", reading: 4) == "Partly Done: 3 Clues")
        #expect(title("dpdddppd----", reading: 10) == "Go to Clue 9")
        #expect(title("p-----", reading: 2) == "Partly Done: 1 Clue")
        #expect(title("ddpd", reading: 3) == nil)
    }

    @Test func theOldFlagsReadAsStates() {
        #expect(Clue(text: "", isHighlighted: true).state == .partlyDone)
        #expect(Clue(text: "", isDone: true, isHighlighted: true).state == .done)
        var clue = Clue(text: "", isDone: true, isHighlighted: true)
        clue.state = .notDone
        #expect(!clue.isDone && !clue.isHighlighted)
    }
}

@MainActor
struct SessionClueTests {
    @Test func doneSaysSoAndCanBeTakenBackWithoutUndo() throws {
        let session = try OpenPuzzle().open()
        let id = session.clues[6].id
        session.setClueState(.done, id: id)
        #expect(session.status == PuzzleStatus("Clue 7 is done.", offer: .markNotDone(id)))
        #expect(session.doneClueCount == 1 && !session.canUndo)
        session.accept(.markNotDone(id))
        #expect(session.clues[6].state == .notDone)
        #expect(session.status?.text == "Clue 7 is not done.")
    }

    /// Above the grid; All Clues shows every clue.
    @Test func doneCluesArePassedOver() throws {
        let puzzle = try OpenPuzzle()
        let session = try puzzle.open(), ids = session.clues.map(\.id)
        session.setClueState(.done, id: ids[1])
        #expect(session.place.clueID == ids[0], "another clue stays open")
        session.stepClue(by: 1)
        #expect(session.place.clueID == ids[2])
        session.setClueState(.done, id: ids[2])
        #expect(session.place.clueID == ids[3])
        session.stepClue(by: -1)
        #expect(session.place.clueID == ids[0])
        session.read(ids[1])
        #expect(session.place.clueID == ids[1], "one asked for on All Clues shows")
        #expect(try puzzle.open().place.clueID == ids[3], "but not when the puzzle opens again")
        for id in ids { session.setClueState(.done, id: id) }
        #expect(session.place.clueID == nil)
        #expect(try puzzle.open().place.clueID == nil)
        session.setClueState(.notDone, id: ids[5])
        #expect(session.place.clueID == ids[5])
    }

    @Test func aDeletedClueCanBeBroughtBack() throws {
        let puzzle = try OpenPuzzle()
        let session = try puzzle.open()
        let clues = session.clues
        session.read(clues[6].id)
        session.deleteClue(id: clues[6].id)
        #expect(session.status == PuzzleStatus("Clue 7 deleted.", offer: .bringBackClue))
        #expect(session.place.clueID == clues[7].id)
        session.bringBackClue()
        #expect(session.clues == clues)
        #expect(session.place.clueID == clues[6].id)
        session.bringBackClue()
        #expect(session.clues.count == 12, "only once")
        for clue in clues { session.deleteClue(id: clue.id) }
        #expect(session.place.clueID == nil)
        #expect(try puzzle.open().clues.isEmpty)
    }

    @Test func cluesAreFoundByName() throws {
        let session = try OpenPuzzle(isMade: false).open()
        #expect(session.clues(about: ref(1, 4)).compactMap { session.number(of: $0.id) } == [7, 10])
        session.setClueText("Ben likes the attic.", id: session.clues[6].id)
        #expect(session.clues(about: ref(1, 4)).compactMap { session.number(of: $0.id) } == [10])
    }

    @Test func theSectionButtonGoesRoundTheCluesSectionsAndMarksNothing() throws {
        let session = try OpenPuzzle().open(), clue = session.clues[2], marks = session.work.marks
        let sections = session.sections(of: clue)
        #expect(sections == [Manor.section(0, 1), Manor.section(0, 3), Manor.section(3, 1)])
        session.read(clue.id)
        session.open(try #require(session.definition.blocks.first { !sections.contains($0) }))
        for section in sections + [sections[0]] {
            session.openNextSection(of: clue)
            #expect(session.place.section == section)
        }
        #expect(session.work.marks == marks && session.place.clueID == clue.id)
    }

    @Test func renamingKeepsAMadeCluesNames() throws {
        let session = try OpenPuzzle().open()
        var draft = PuzzleDraft(title: "Manor", definition: session.definition)
        draft.categories[1].items[4] = "Ballroom"
        session.setNames(from: draft)
        #expect(session.clues(about: ref(1, 4)).count == 2)
        #expect(session.places(in: session.clues[6]).map(\.title) == ["Ben and Cellar", "Ben and Ballroom"])
        #expect(session.checkBlocker == nil)
    }
}
