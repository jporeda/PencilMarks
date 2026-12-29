// The clues of a puzzle that is put together from photos, and the photos and
// pages that wait on the way. Pure rules, no storage or UI.

import Foundation

/// The clues read or typed so far, as one text the person can correct.
struct GuidedClues: Codable, Hashable, Sendable {
    /// How far the clue step is.
    enum State: String, Codable, Sendable {
        /// Not reached: more categories may come.
        case notYet
        /// The person went on to the clues and hasn't decided about them.
        case asked
        /// The person said to use the clues that are there.
        case used
        /// The puzzle is saved without clues, to be added later.
        case skipped
    }

    private(set) var text = ""
    var split = ClueSplit.lines
    var state = State.notYet
    /// The person said that the puzzle has no statements. Nil in a file from before statements had a step.
    var skipsStatements: Bool?

    /// The clues, told apart by `split`, and then the statements, without the page's title.
    var texts: [String] { draft.clueTexts }

    var hasStatements: Bool { texts.contains { Clue.statementWords(of: $0) != nil } }

    /// The puzzle's name when the page has an obvious heading, or "".
    var title: String { draft.title }

    /// Whether the person has decided about the clues.
    var isDecided: Bool { state == .used || state == .skipped }

    /// Whether there are statements, or the person said that there are none.
    var isStatementsDecided: Bool { hasStatements || skipsStatements == true }

    private var draft: PuzzleDraft { ImportDraftBuilder.draft(from: text, split: split) }

    /// Takes the text of a clue page, cleaned already: after what is there, or in its place.
    /// The first text says what starts a clue.
    mutating func take(_ read: String, replacing: Bool = false) {
        let wasEmpty = text.trimmed.isEmpty || replacing
        let hadClues = !PageParts(text, as: .both).clues.trimmed.isEmpty
        let read = PageContents.found(in: read) == .statements && !PageParts(read, as: .both).hasStatementsHeading
            ? Self.statementsHeading + "\n" + read : read
        // Clues go on from the clues, not from the statements after them.
        let goesOn = !wasEmpty && PageParts(text, as: .both).hasStatementsHeading && !read.components(separatedBy: .newlines)
            .contains { PageParts.heading($0.trimmed) != nil }
        text = wasEmpty ? read : text + (goesOn ? "\nCLUES\n" : "\n") + read
        if wasEmpty || !hadClues { split = .found(in: PageParts(text, as: .both).clues) }
        if state == .skipped { state = .asked }
    }

    /// Takes the text of a page of statements, cleaned already. Without a heading of its own, all of it is statements.
    mutating func takeStatements(_ read: String) {
        let hasHeading = read.components(separatedBy: .newlines).contains { PageParts.heading($0.trimmed) != nil }
        take(hasHeading ? read : Self.statementsHeading + "\n" + read)
    }

    /// Makes room for typed statements after what is there: a line that says Statements.
    mutating func addStatementsHeading() {
        guard !PageParts(text, as: .both).hasStatementsHeading else { return }
        text = (text.trimmed.isEmpty ? "" : text + "\n") + Self.statementsHeading + "\n"
    }

    private static let statementsHeading = "STATEMENTS"

    /// The whole text as the person edited it.
    mutating func setText(_ edited: String) { text = edited }

    /// Changes one clue, or removes it when `clue` is empty. The text is then
    /// written out again with a number before each clue.
    mutating func setClue(at index: Int, to clue: String) {
        var all = texts
        guard all.indices.contains(index) else { return }
        let lines = clue.components(separatedBy: .newlines).map(\.trimmed).filter { !$0.isEmpty }
        // A statement stays one, also when its "Statement:" is taken away.
        all[index] = Clue.line(lines.joined(separator: " "), kind: Clue(line: all[index]).kind)
        let heading = title
        let numbered = all.filter { !$0.isEmpty }.enumerated().map { "\($0.offset + 1). \($0.element)" }
        text = ((heading.isEmpty ? [] : [heading]) + numbered).joined(separator: "\n")
        split = .numbers
    }
}

/// What a photo was taken for.
enum GuidedPhotoPurpose: Codable, Hashable, Sendable {
    /// The next category.
    case category
    /// More items of a category whose page went over two photos.
    case rest(of: GuidedCategory.ID)
    /// The same category again; the old reading stays until this one is read.
    case again(GuidedCategory.ID)
    /// A page of clues, after those there are.
    case clues
    /// The clues again, in place of those there are.
    case cluesAgain
    /// A page of statements, after the clues.
    case statements

    /// Whether the photo is of clues or statements, and not of a category.
    var isForClues: Bool { self == .clues || self == .cluesAgain || self == .statements }
}

/// A photo that waits to be read. Its picture is in a file with its id.
struct GuidedPhoto: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    let purpose: GuidedPhotoPurpose
    /// False when it is one of several taken in a row.
    var isAlone = true
}

/// A page that looked like clues when a category was asked for, until the person says what it is.
struct GuidedUnknownPage: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    let text: String
    /// How many numbered lines it has.
    let lineCount: Int
}

/// What was read on one photo: its text, cleaned, and its cards when it has some.
struct GuidedRead: Hashable, Sendable {
    /// What kind of page it is.
    enum Kind: Hashable, Sendable {
        case category(CategoryImport)
        /// Numbered sentences or statements, and no cards.
        case clues(lineCount: Int)
        case nothing
    }

    var text: String
    var cards: PageCards?

    /// What the page is. Cards are a category; numbered lines that are mostly
    /// sentences are clues, and so are statements; any other text is a plain list of items, whose
    /// category has no name yet. `lists` are the categories the series has.
    func kind(lists: [SeriesList]) -> Kind {
        if let cards { return .category(CategoryImport(cards, lists: lists)) }
        guard !text.trimmed.isEmpty else { return .nothing }
        if PageContents.found(in: text) != .clues { return .clues(lineCount: ImportDraftBuilder.draft(from: text).clueTexts.count) }
        let numbered = ClueSplit.numbers.clues(in: text)
        if ClueSplit.found(in: text) == .numbers, numbered.count > 1,
           numbered.count(where: { $0.split(separator: " ").count > 3 }) * 2 > numbered.count {
            return .clues(lineCount: numbered.count)
        }
        return .category(asList)
    }

    /// The text as a plain list of names, one on each line.
    var asList: CategoryImport {
        CategoryImport(names: PastedNames.names(in: text) ?? [text.trimmed].filter { !$0.isEmpty }, category: "")
    }
}

/// The page of the guided import that is open, so the same one is shown after the app was closed.
enum GuidedPlace: Codable, Hashable, Sendable {
    case puzzle
    /// The open question of a category.
    case question(GuidedCategory.ID)
    case category(GuidedCategory.ID)
    case editItem(GuidedCategory.ID, GuidedCategory.ItemID)
    case differences(GuidedCategory.ID)
    case clues
    /// One clue being edited, by its place.
    case editClue(Int)
    case cluesText
    /// The list of the series' categories.
    case saved
    /// A page that may be clues or a category.
    case unknownPage(GuidedUnknownPage.ID)
}
