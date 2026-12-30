// Checking an open puzzle and giving hints, only when the person asks. The
// answer is worked out off the main thread and never saved.

import Foundation

extension GridPuzzleSession {
    /// Why this puzzle can't be checked; nil when it can.
    var checkBlocker: CheckBlocker? {
        CheckBlocker.blocker(made: made, clues: clues, definition: definition)
    }

    /// Checks the person's marks. A full grid that is right moves the
    /// puzzle to Finished. Nothing comes of it when the person cancels, or
    /// changes a mark or a clue, before it is done.
    func checkMarks() async {
        guard checkBlocker == nil else { return }
        guard let (key, result, _) = await lookAtMarks(findingHint: false) else { return }
        guard key != nil, let result else {
            showCheck(.failed)
            return
        }
        showCheck(.done(result))
        if result.verdict == .solved, !isFinished { setFinished(true) }
    }

    /// Looks for a hint. Marks that are wrong, or that disagree with each
    /// other when there is no clue data, are told instead.
    func askForHint() async {
        let isCheckable = checkBlocker == nil
        guard let (key, result, found) = await lookAtMarks(findingHint: true) else { return }
        showCheck(.none)
        if isCheckable, key == nil {
            showCheck(.failed)
        } else if let result, !result.wrong.isEmpty {
            showCheck(.done(result))
            showHint(.wrongMarks(result))
        } else {
            showHint(found)
        }
    }

    /// Stops waiting for a check or a hint; what it finds is dropped.
    func cancelCheck() {
        if check == .checking { forgetCheck() }
    }

    /// Works the answer out if need be and compares, away from the main
    /// thread. Nil when the result came too late to count.
    private func lookAtMarks(findingHint: Bool) async -> (AnswerKey?, CheckResult?, HintState)? {
        let run = startCheck()
        let input = CheckInput(definition: definition, marks: work.marks, evaluation: evaluation,
                               clues: clues, made: checkBlocker == nil ? made ?? [] : [])
        let known = answerKey
        let found = await Task.detached(priority: .userInitiated) { () -> (AnswerKey?, CheckResult?, HintState) in
            let key = input.made.isEmpty ? nil
                : known ?? AnswerKey(clues: input.made.map(\.clue), definition: input.definition)
            let result = key.map { MarkCheck.result(for: input, key: $0) }
            return (key, result, findingHint ? Self.hint(for: input) : .none)
        }.value
        // The made clues never change while the puzzle is open.
        if let key = found.0 { answerKey = key }
        guard run == checkRun else { return nil }
        guard !Task.isCancelled else {
            forgetCheck()
            return nil
        }
        return found
    }

    nonisolated private static func hint(for input: CheckInput) -> HintState {
        let disagreeing = GridReading.disagreement(in: input.evaluation, definition: input.definition)
        guard disagreeing.isEmpty else { return .disagree(disagreeing) }
        return HintFinder(input: input).find().map(HintState.found) ?? .nothing
    }

    // MARK: Showing what was found

    /// Marks squares red and opens the first one's section.
    func show(_ squares: [CellAddress]) {
        flag(squares)
        if let first = squares.first { open(first) }
    }

    /// The last step of a check: the first wrong mark.
    func showWrongMark() {
        guard case let .done(result) = check, let first = result.wrong.first else { return }
        show([first])
        say(PuzzleStatus(PuzzleWording(definition: definition).state(first, work.mark(at: first))))
    }

    /// Shows every wrong match of a full grid and offers to clear them.
    func showWrongMatches() {
        guard case let .done(result) = check, !result.wrongMatches.isEmpty else { return }
        show(result.wrongMatches)
        say(PuzzleStatus(PuzzleWording.wrongMatches(result.wrongMatches.count), offer: .clearWrongMatches))
    }

    /// Makes the hint's marks, as one change.
    func useHint() {
        asOneSave {
            guard canChange(), case let .found(hint) = hint, let first = hint.squares.first else { return }
            changeWork { $0.setMarks(hint.mark, at: hint.squares, as: hint.squares.count == 1 ? .mark : .crossOut) }
            open(first)
            if hint.squares.count == 1 {
                reportMark(first)
            } else {
                reportCrossed(hint.squares.count)
            }
        }
    }

    /// Where the person's own marks may tell them more.
    var placesToLook: PlacesToLook {
        PlacesToLook(definition: definition, evaluation: evaluation, clues: clues)
    }
}
