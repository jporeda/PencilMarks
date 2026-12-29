// The rows of the guided photo import's puzzle page: one for each category
// there is or may come, one for the clues and one for the statements. Pure rules.

import Foundation

/// One row of the puzzle page, with what it says and does.
struct GuidedPuzzleRow: Hashable, Identifiable, Sendable {
    /// What is drawn before the words.
    enum Mark: Hashable, Sendable {
        /// In the puzzle, with nothing wrong.
        case done
        /// In the puzzle, with something to fix.
        case wrong
        /// The step that comes next, with its number.
        case now(Int)
        /// A step after that.
        case later(Int)
        /// A photo for this step is being read.
        case reading(Int)
        case cluesNow
        case cluesLater
    }

    /// A small button at the end of the row.
    struct Pill: Hashable, Sendable {
        let title: String
        let action: GuidedAction
    }

    let id: String
    let mark: Mark
    let title: String
    var detail = ""
    /// Said in red under the detail: "1 more needed".
    var warning: String?
    var pill: Pill?
    /// What a tap on the row does; nil for a row that only tells.
    var action: GuidedAction?
    /// What VoiceOver says for the row.
    let spoken: String

    /// Whether the row is the step that comes next, which is shown on a tinted ground.
    var isNow: Bool {
        switch mark {
        case .now, .reading, .cluesNow: true
        case .done, .wrong, .later, .cluesLater: false
        }
    }
}

extension GuidedImport {
    /// The puzzle page's rows: the categories in their order, the ones that may still come
    /// up to the three a puzzle needs, the clues and the statements.
    func puzzleRows(lists: [SeriesList]) -> [GuidedPuzzleRow] {
        var rows = categories.enumerated().map { index, category in row(for: category, number: index + 1) }
        var number = categories.count + 1
        let range = GridDefinition.categoryCountRange
        let step = nextStep(lists: lists)
        let photos = waiting.count { $0.purpose == .category }
        if photos > 0 {
            rows.append(.init(id: "reading", mark: .reading(number), title: "Category \(number)",
                              detail: photos == 1 ? "Reading the photo" : "Reading \(photos) photos",
                              spoken: "Category \(number), reading the photo"))
            number += 1
        } else if let asked = categoryAskedFor, checking.isEmpty {
            rows.append(.init(id: "next", mark: .now(asked), title: "Is there a category \(asked)?",
                              pill: .init(title: "No, Go to Clues", action: .goToClues), spoken: "Category \(asked), next. Is there a category \(asked)?"))
            number += 1
        } else if checking.isEmpty, number <= range.upperBound, step == .photo(category: number) {
            rows.append(.init(id: "next", mark: .now(number), title: "Category \(number)",
                              detail: number == 1 ? "People, places, things and so on" : "", spoken: "Category \(number), next"))
            number += 1
        }
        if number <= range.lowerBound {
            rows += (number...range.lowerBound).map { .init(id: "later \($0)", mark: .later($0), title: "Category \($0)", spoken: "Category \($0), later") }
        }
        return rows + [cluesRow, statementsRow]
    }

    private func row(for category: GuidedCategory, number: Int) -> GuidedPuzzleRow {
        let label = label(for: category.id)
        guard category.isIn else {
            let place: GuidedPlace = category.openQuestion == nil ? .category(category.id) : .question(category.id)
            // Left for after the clues and the statements, it isn't what comes next.
            let isNext = clues.state == .notYet || clues.isDecided && clues.isStatementsDecided
            return .init(id: category.id.uuidString, mark: isNext ? .now(number) : .later(number), title: label, detail: "To check",
                         action: .open(place), spoken: "\(label), to check")
        }
        let names = category.tickedNames
        let warning = countProblem(for: category.id)?.rowText ?? problem(with: category.id)
        let count = OrganizeWording.count(names.count, "item")
        let spoken = ([label, warning == nil ? "done" : "needs a look", count] + names + [warning].compactMap { $0 }).joined(separator: ", ")
        return .init(id: category.id.uuidString, mark: warning == nil ? .done : .wrong, title: label,
                     detail: names.joined(separator: ", "), warning: warning, action: .open(.category(category.id)), spoken: spoken)
    }

    private var cluesRow: GuidedPuzzleRow {
        // Statements have a row of their own.
        let own = clues.texts.filter { Clue.statementWords(of: $0) == nil }, texts = own.isEmpty ? clues.texts : own
        let count = texts.count
        let stale = staleNames
        let warning = stale.first.map { stale.count == 1 ? $0.text : "\($0.text), and \(stale.count - 1) more" }
        let counted = ClueCount.words(texts)
        if count > 0 {
            let isDone = clues.isDecided
            return .init(id: "clues", mark: isDone ? .done : .cluesNow, title: "Clues", detail: isDone ? counted : "\(counted), to check",
                         warning: warning, action: .open(.clues),
                         spoken: (["Clues", isDone ? "done" : "to check", counted] + [warning].compactMap { $0 }).joined(separator: ", "))
        }
        switch clues.state {
        case .notYet:
            return .init(id: "clues", mark: .cluesLater, title: "Clues", detail: "After the last category",
                         pill: canGoToClues && checking.isEmpty && categoryAskedFor == nil ? .init(title: "Go to Clues", action: .goToClues) : nil,
                         spoken: "Clues, after the last category")
        case .asked:
            return .init(id: "clues", mark: .cluesNow, title: "Clues", detail: "Can be added later",
                         pill: .init(title: "Skip Clues", action: .skipClues), spoken: "Clues, next. They can be added later.")
        case .used, .skipped:
            return .init(id: "clues", mark: .done, title: "Clues", detail: "None. They can be added later.",
                         action: .open(.clues), spoken: "Clues, none. They can be added later.")
        }
    }

    private var statementsRow: GuidedPuzzleRow {
        let texts = clues.texts.filter { Clue.statementWords(of: $0) != nil }
        if !texts.isEmpty {
            let isDone = clues.isDecided, counted = ClueCount.words(texts)
            return .init(id: "statements", mark: isDone ? .done : .cluesLater, title: "Statements", detail: isDone ? counted : "\(counted), to check",
                         action: .open(.clues), spoken: "Statements, \(isDone ? "done" : "to check"), \(counted)")
        }
        if clues.skipsStatements == true {
            return .init(id: "statements", mark: .done, title: "Statements", detail: "None. They can be added later.",
                         action: .open(.clues), spoken: "Statements, none. They can be added later.")
        }
        guard clues.isDecided else {
            return .init(id: "statements", mark: .cluesLater, title: "Statements", detail: "After the clues", spoken: "Statements, after the clues")
        }
        return .init(id: "statements", mark: .cluesNow, title: "Statements", detail: "If the puzzle has any",
                     pill: .init(title: "No Statements", action: .skipStatements), spoken: "Statements, next, if the puzzle has any")
    }
}
