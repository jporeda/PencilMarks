// What the card over the Help page says and offers at each step. A hint
// and a check both tell a little at a time, so the person can stop early.

import Foundation

/// What a card is about.
enum HelpCardSubject: Equatable, Identifiable {
    case hint(GridHint)
    case check(CheckResult)
    /// Two of the person's own marks can't both be true.
    case disagree([CellAddress])
    /// Something to read, with nothing to do about it.
    case message(String)

    var id: String {
        switch self {
        case .hint: "hint"
        case .check: "check"
        case .disagree: "disagree"
        case .message: "message"
        }
    }

    /// The card for a finished hint. `check` says when working out the
    /// answer failed; nil when there is nothing to show.
    init?(_ hint: HintState, check: CheckState) {
        switch hint {
        case .none:
            guard case .failed = check else { return nil }
            self.init(check)
        case let .found(hint): self = .hint(hint)
        case let .wrongMarks(result): self = .check(result)
        case let .disagree(squares): self = .disagree(squares)
        case .nothing: self = .message(hint.text ?? "")
        }
    }

    /// The card for a finished check. Nil when there is nothing to show on
    /// a card: no check, or a solved puzzle, which has a screen of its own.
    init?(_ check: CheckState) {
        switch check {
        case .none, .checking: return nil
        case let .done(result):
            guard result.verdict != .solved else { return nil }
            self = .check(result)
        case .failed: self = .message(CheckState.failedText)
        }
    }
}

/// What a card's button does.
enum HelpCardAction: Equatable {
    /// Tells one step more, on the same card.
    case nextStep
    case showWrongMark
    case showWrongMatches
    case show([CellAddress])
    /// Makes the hint's mark.
    case useHint
    /// Goes to the section the hint is about, and to its clue.
    case openHint(GridHint)
    case backToGrid
}

/// The words and buttons of a card at one step.
struct HelpCardContent: Equatable {
    struct CardButton: Equatable {
        var title: String
        /// Small words under the button.
        var caption: String?
        var action: HelpCardAction
    }

    var heading: String
    /// A bold line under the heading.
    var boldLine: String?
    var lines: [String] = []
    /// A clue to show in full.
    var clueID: Clue.ID?
    /// The first is the main one.
    var buttons: [CardButton]

    private static let lookForIt = CardButton(title: "I'll Look for It", action: .backToGrid)
    private static let close = CardButton(title: "Back to Grid", action: .backToGrid)

    init(_ subject: HelpCardSubject, step: Int) {
        switch subject {
        case let .hint(hint): self = Self(hint: hint, step: step)
        case let .check(result): self = Self(check: result, step: step)
        case let .disagree(squares):
            self = Self(heading: HintState.disagree(squares).text ?? "", lines: ["Nothing has been changed."],
                        buttons: [CardButton(title: "Show Them", action: .show(squares)), Self.lookForIt])
        case let .message(text):
            self = Self(heading: text, buttons: [Self.close])
        }
    }

    private init(heading: String, lines: [String] = [], buttons: [CardButton]) {
        self.heading = heading
        self.lines = lines
        self.buttons = buttons
    }

    private init(hint: GridHint, step: Int) {
        let shown = min(max(step, 1), 3)
        heading = "Hint, step \(shown) of 3"
        lines = [hint.step1, hint.step2, hint.step3].prefix(shown).enumerated().map { "\($0.offset + 1). \($0.element)" }
        switch shown {
        case 1:
            buttons = [CardButton(title: "Tell Me More", action: .nextStep),
                       CardButton(title: "I'll Look for It", action: .openHint(hint))]
        case 2:
            buttons = [CardButton(title: "Show Me the Mark", caption: "This doesn't mark it for you.", action: .nextStep),
                       CardButton(title: "I'll Look for It", action: .openHint(hint))]
        default:
            buttons = [CardButton(title: "Mark It for Me", action: .useHint),
                       CardButton(title: "I'll Do It", action: .openHint(hint))]
        }
    }

    private init(check result: CheckResult, step: Int) {
        heading = result.headline
        switch result.verdict {
        case .nothingMarked, .allFit, .solved:
            boldLine = result.detail
            buttons = [Self.close]
        case .someWrong where step < 2:
            lines = ["Nothing has been changed."]
            buttons = [CardButton(title: "Which Section?", action: .nextStep), Self.lookForIt]
        case .someWrong:
            lines = [result.sectionLine].compactMap { $0 }
            buttons = [CardButton(title: "Show the Mark", caption: "This may give away a match.", action: .showWrongMark),
                       Self.lookForIt]
        case .notSolved:
            boldLine = result.detail
            lines = [result.misfit?.text].compactMap { $0 }
            clueID = result.misfit?.clueID
            buttons = [CardButton(title: result.showWrongMatchesTitle,
                                  caption: "One slip can make several matches wrong.", action: .showWrongMatches),
                       Self.lookForIt]
        }
        if let note = result.addedCluesNote { lines.append(note) }
    }
}
