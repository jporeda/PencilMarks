// Checking on request, hints and places to look, against the design's
// drawn grids and against made puzzles of every size.

import Foundation
import Testing
@testable import PencilMarks

private func cell(_ ca: Int, _ ia: Int, _ cb: Int, _ ib: Int) -> CellAddress { TestGrid.cell(ca, ia, cb, ib) }

struct MarkCheckTests {
    private func result(_ drawing: String) throws -> CheckResult {
        let input = Manor.input(drawing)
        let key = try #require(AnswerKey(clues: input.made.map(\.clue), definition: input.definition))
        return MarkCheck.result(for: input, key: key)
    }

    @Test func oneSlipIsToldInSteps() throws {
        let result = try result(Manor.stuck)
        #expect(result.verdict == .someWrong)
        #expect(result.headline == "1 of your 47 marks doesn't fit the clues.")
        #expect(result.sectionLine == "It's in Cakes and Rooms.")
        #expect(result.wrong == [cell(1, 4, 3, 4)])
    }

    @Test func aFullGridNamesAClueThatDoesNotFit() throws {
        let result = try result(Manor.fullWrong)
        #expect(result.verdict == .notSolved)
        #expect(result.headline == "Not quite yet")
        #expect(result.misfit?.text == "Clue 10 doesn't fit: you have Hall with Ginger.")
        #expect(result.showWrongMatchesTitle == "Show the 6 Wrong Matches")
    }

    @Test func aRightFullGridIsSolved() throws {
        let result = try result(Manor.solved)
        #expect(result.verdict == .solved)
        #expect(result.detail == "All 30 matches fit the 12 clues.")
        #expect(result.wrong.isEmpty && result.misfit == nil)
    }

    @Test func anEmptyGridAndRightMarksAreTold() throws {
        #expect(try result("").headline == "You haven't marked anything yet.")
        #expect(try result("..x..").headline == "Your 1 mark fits the clues.")
        #expect(try result("O....").verdict == .allFit)
        #expect(try result("xx...").headline == "1 of your 2 marks doesn't fit the clues.")
    }

    /// Every kind of clue, on full grids made from random answers: named as
    /// not fitting exactly when the tests' own checker says one is untrue.
    @Test(arguments: UInt64(1)...40)
    func theMisfitAgreesWithAnIndependentChecker(seed: UInt64) throws {
        var dice = ClueDice(categories: 4, items: 4, seed: seed)
        let definition = TestGrid.definition(categories: 4, items: 4)
        let answer = dice.answer(), right = dice.answer()
        let clues = (0..<7).map { dice.clue(kind: $0) }
        var marks: [CellAddress: CellMark] = [:]
        for square in TestGrid.allCells(categories: 4, items: 4) {
            let row = answer[square.a.category].firstIndex(of: square.a.item)
            marks[square] = row == answer[square.b.category].firstIndex(of: square.b.item) ? .yes : .no
        }
        let list = clues.map { _ in Clue(text: "t") }
        let input = CheckInput(definition: definition, marks: marks,
                               evaluation: GridInference.evaluate(definition: definition, marks: marks, help: .none),
                               clues: list, made: zip(list, clues).map { MadeClue(id: $0.id, clue: $1, text: "t") })
        let result = MarkCheck.result(for: input, key: AnswerKey(solution: GridSolution(items: right)))
        guard answer != right else { return }
        let expected = clues.firstIndex { !TestChecker.holds($0, answer) }.map { list[$0].id }
        #expect(result.misfit?.clueID == expected)
    }
}

@MainActor
struct SessionCheckTests {
    private func result(_ session: GridPuzzleSession) throws -> CheckResult {
        guard case let .done(result) = session.check else { throw PuzzleStoreError(message: "\(session.check)") }
        return result
    }

    @Test func aRightGridMovesToFinishedAndAWrongOneDoesNot() async throws {
        let right = try OpenPuzzle(drawing: Manor.solved)
        let session = try right.open()
        await session.checkMarks()
        #expect(try result(session).verdict == .solved)
        #expect(session.isFinished && right.record.isFinished)
        session.choose(.clear)
        session.tap(cell(0, 0, 1, 0))
        #expect(session.isFinished, "a later change does not move it back")

        let wrong = try OpenPuzzle(drawing: Manor.fullWrong).open()
        await wrong.checkMarks()
        #expect(!wrong.isFinished)
    }

    @Test func clearingTheWrongMatchesLeavesOnlyRightMarks() async throws {
        let session = try OpenPuzzle(drawing: Manor.fullWrong).open()
        let before = session.work.marks
        await session.checkMarks()
        session.showWrongMatches()
        #expect(session.flagged.count == 6)
        #expect(session.status == PuzzleStatus("6 wrong matches, marked red.", offer: .clearWrongMatches))
        session.accept(.clearWrongMatches)
        #expect(session.status?.text == "Removed 6 matches and 6 crosses. Undo brings them back.")
        #expect(session.work.marks.count == 138)
        #expect(session.flagged.isEmpty && session.check == .none)
        let right = Manor.marks(Manor.solved)
        #expect(session.work.marks.allSatisfy { right[$0.key] == $0.value })
        session.undo()
        #expect(session.work.marks == before)
        #expect(session.status?.text == "Undone. 6 matches and 6 crosses are back.")
    }

    @Test(arguments: everyHelpSetting)
    func clearingWorksWithEveryKindOfHelp(help: HelpSettings) async throws {
        let session = try OpenPuzzle(drawing: Manor.fullWrong).open()
        session.setHelp(help)
        await session.checkMarks()
        session.showWrongMatches()
        session.clearWrongMatches()
        let right = Manor.marks(Manor.solved)
        #expect(session.evaluation.cells.allSatisfy { right[$0.key] == $0.value.mark })
        #expect(session.work.undoStack.last?.action == .clearWrongMatches)
    }

    // `Task.immediate` runs up to the check's own wait, so nothing is left to timing.
    @available(iOS 26, *)
    @Test func aMarkMadeDuringACheckDropsItsResult() async throws {
        let session = try OpenPuzzle(drawing: Manor.stuck).open()
        let check = Task.immediate { await session.checkMarks() }
        #expect(session.check == .checking)
        session.tap(cell(0, 1, 2, 0))
        await check.value
        #expect(session.check == .none)
    }

    // `Task.immediate` runs up to the check's own wait, so nothing is left to timing.
    @available(iOS 26, *)
    @Test func aCancelledCheckLeavesNothing() async throws {
        let session = try OpenPuzzle(drawing: Manor.solved).open()
        let check = Task.immediate { await session.checkMarks() }
        #expect(session.check == .checking)
        session.cancelCheck()
        #expect(session.check == .none)
        await check.value
        #expect(session.check == .none && !session.isFinished)
        let left = Task.immediate { await session.checkMarks() }
        #expect(session.check == .checking)
        left.cancel()
        await left.value
        #expect(session.check == .none && !session.isFinished)
    }

    @Test func onlyChangedWordsStopChecking() async throws {
        let puzzle = try OpenPuzzle(drawing: Manor.stuck)
        let session = try puzzle.open()
        let words = session.clues[4].text, id = session.clues[4].id
        session.setClueText("  \(words) ", id: id)
        #expect(session.checkBlocker == nil)
        session.setClueText("Dot goes with Hall.", id: id)
        #expect(session.checkBlocker == .changedWords)
        await session.checkMarks()
        #expect(session.check == .none)
        session.setClueText(words, id: id)
        #expect(session.checkBlocker == nil)
        session.deleteClue(id: id)
        session.moveClues(fromOffsets: [0], toOffset: 5)
        session.addClue(text: "My own clue about Ben.")
        #expect(session.checkBlocker == nil)
        await session.checkMarks()
        #expect(try result(session).headline == "1 of your 47 marks doesn't fit the clues.")
        #expect(try result(session).addedCluesNote == "Clues you added aren't checked.")
        #expect(try puzzle.open().checkBlocker == nil)
    }

    @Test func aDeletedClueIsNeverTheOneNamed() async throws {
        let session = try OpenPuzzle(drawing: Manor.fullWrong).open()
        session.deleteClue(id: session.clues[9].id)
        await session.checkMarks()
        #expect(try result(session).verdict == .notSolved)
        #expect(try result(session).misfit == nil, "only the deleted clue doesn't fit")
        #expect(try result(session).wrongMatches.count == 6)
    }

    @Test func theReasonSaysWhereThePuzzleCameFrom() throws {
        let typed = try OpenPuzzle(isMade: false)
        #expect(try typed.open().checkBlocker == .plainText)
        typed.record.madeCluesData = nil
        #expect(try typed.open().checkBlocker == .madeEarlier, "saved before; its clues read like a series'")
        let store = PuzzleStore(context: typed.container.mainContext)
        let made = try PuzzleGenerator.generate(MakePuzzleForm().request(seed: 3))
        let themed = try store.createMadePuzzle(from: made)
        #expect(try GridPuzzleSession(record: themed, context: store.context).checkBlocker == nil)
        themed.madeCluesData = nil
        #expect(try GridPuzzleSession(record: themed, context: store.context).checkBlocker == .madeEarlier)
        let sample = try store.addSamplePuzzle()
        sample.madeCluesData = nil
        #expect(try GridPuzzleSession(record: sample, context: store.context).checkBlocker == .plainText)
    }

    /// The owner's rule: the answer is never kept.
    @Test func noAnswerIsSaved() async throws {
        let puzzle = try OpenPuzzle()
        let session = try puzzle.open()
        await session.checkMarks()
        #expect(session.answerKey != nil)
        session.tap(cell(0, 0, 1, 1))
        let made = try JSONDecoder().decode([MadeClue].self, from: #require(puzzle.record.madeCluesData))
        #expect(made.map(\.clue) == Manor.clues.map(\.clue))
        #expect(try puzzle.open().answerKey == nil)
    }

    @Test func aHintSaysWrongMarksFirst() async throws {
        let session = try OpenPuzzle(drawing: Manor.stuck).open()
        await session.askForHint()
        guard case .wrongMarks = session.hint else {
            Issue.record("\(session.hint)")
            return
        }
        #expect(session.hint.text == "1 of your 47 marks doesn't fit the clues.")
        session.showWrongMark()
        #expect(session.flagged == [cell(1, 4, 3, 4)])
        #expect(session.place.section == Manor.section(3, 1))
        #expect(session.status?.text == "Hall and Walnut: cross")
    }

    @Test func aHintIsMarkedAsOneChange() async throws {
        let session = try OpenPuzzle().open()
        await session.askForHint()
        guard case let .found(hint) = session.hint else {
            Issue.record("\(session.hint)")
            return
        }
        #expect(hint.step1 == "Look at People and Things.")
        #expect(hint.step2 == "Read clue 1 again.")
        #expect(hint.step3 == "Cy and Lantern: match")
        #expect(session.check == .none)
        session.useHint()
        #expect(session.work.marks == [cell(0, 2, 2, 2): .yes])
        #expect(session.hint == .none)
        #expect(session.status?.offer?.title == "Cross Out 8 Others")
    }

    @Test func withoutClueDataHintsComeFromTheGrid() async throws {
        let session = try OpenPuzzle(isMade: false).open()
        await session.askForHint()
        #expect(session.hint == .nothing)
        for item in 0..<4 { session.tap(cell(0, 0, 1, item)) }
        await session.askForHint()
        guard case let .found(hint) = session.hint else {
            Issue.record("\(session.hint)")
            return
        }
        #expect(hint.step2 == "In Ada's row, only one square is blank.")
        #expect(hint.step3 == "Ada and Hall: match")
        session.setMark(.yes, at: cell(0, 1, 1, 2))
        session.setMark(.yes, at: cell(0, 2, 1, 2))
        await session.askForHint()
        #expect(session.hint == .disagree([cell(0, 1, 1, 2), cell(0, 2, 1, 2)]))
        #expect(session.hint.text == "Two of your marks disagree.")
    }
}

struct HintTests {
    /// Following hints from an empty grid must reach the answer, with every
    /// hint right and in one section, on every size and level.
    @Test(arguments: generatorSweep.filter { $0.seed == 1 })
    func followingHintsSolvesEveryMadePuzzle(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let definition = GridDefinition(categories: puzzle.draft.categories)
        let key = try #require(AnswerKey(clues: puzzle.clues, definition: definition))
        let list = puzzle.draft.clueTexts.map { Clue(text: $0) }
        let made = zip(list, puzzle.clues).map { MadeClue(id: $0.id, clue: $1, text: $0.text) }
        var marks: [CellAddress: CellMark] = [:]
        // Each hint fills at least one square.
        for _ in 0...definition.blocks.count * definition.itemCount * definition.itemCount {
            let evaluation = GridInference.evaluate(definition: definition, marks: marks, help: .none)
            if evaluation.isFilled { return }
            let input = CheckInput(definition: definition, marks: marks, evaluation: evaluation, clues: list, made: made)
            let hint = try #require(HintFinder(input: input).find(), "stuck after \(marks.count) marks")
            for square in hint.squares {
                #expect(marks[square] == nil && hint.section.contains(square))
                #expect(!key.isWrong(hint.mark, at: square), "\(hint)")
                marks[square] = hint.mark
            }
        }
        Issue.record("The hints did not end")
    }

    @Test func placesToLookMatchTheDrawing() {
        var input = Manor.input(Manor.stuck)
        for index in [1, 5, 6, 9] { input.clues[index].state = .partlyDone }
        let places = PlacesToLook(definition: input.definition, evaluation: input.evaluation, clues: input.clues)
        #expect(places.oneSquareLeft.map(\.text) == ["Alexandra Montgomery, in People and Things"])
        #expect(places.oneSquareLeft.map(\.square) == [cell(0, 4, 2, 3)])
        #expect(Set(places.moreCrosses.map(\.text)) == ["Cy and Lantern: 4 more crosses", "Dot and Attic: 4 more crosses",
                                                        "Ada and Plum: 3 more crosses"])
        #expect(places.partlyDoneTitle == "4 partly done clues")
        #expect(places.partlyDoneNumbers == "2, 6, 7 and 10")
        #expect(places.firstPartlyDone == input.clues[1].id)
    }

    /// How long a check takes on the largest puzzles, in this debug build.
    @Test func aCheckOnTheLargestGridIsQuick() throws {
        var slowest = Duration.zero
        for level in PuzzleDifficulty.allCases {
            for seed in UInt64(1)...3 {
                let puzzle = try PuzzleGenerator.generate(
                    GeneratorRequest(categoryCount: 6, itemCount: 8, difficulty: level, seed: seed))
                let definition = GridDefinition(categories: puzzle.draft.categories)
                let taken = ContinuousClock().measure { _ = AnswerKey(clues: puzzle.clues, definition: definition) }
                print("MEASURE 6x8 \(level) seed \(seed): \(taken)")
                slowest = max(slowest, taken)
            }
        }
        #expect(slowest < .seconds(10))
    }
}
