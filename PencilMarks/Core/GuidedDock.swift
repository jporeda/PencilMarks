// The three buttons and the message at the bottom of each page of the
// guided photo import: what they say, whether they can be used, and what
// they do. Pure rules, so every state can be tested without a screen.

import Foundation

/// Where Next on a category's page goes once the category is in the puzzle.
enum GuidedFollow: Hashable, Sendable {
    /// The camera, for the next category.
    case camera
    /// The list of the series' categories.
    case saved
    case clues
    case puzzle
    /// The next photo that waits to be checked.
    case nextPhoto
}

/// Something a button of the guided import does. The screen carries it out.
enum GuidedAction: Hashable, Sendable {
    case camera(GuidedPhotoPurpose)
    case choosePhoto(GuidedPhotoPurpose)
    case stop
    case open(GuidedPlace)
    /// The list of the series' categories, or typing one when the series has none.
    case useSaved
    case goToClues
    case skipClues
    case useClues
    case skipStatements
    case typeStatements
    /// "Back to 4 Each".
    case useCountBefore
    case next(GuidedCategory.ID, then: GuidedFollow)
    case untickAll(GuidedCategory.ID)
    /// Asks for the name of an item to add.
    case newItem(GuidedCategory.ID)
    case useLastPuzzle
    case save(opens: Bool)
    case startOver
    case tryAgain
    case close
    case useForClues(GuidedUnknownPage.ID)
    case useAsCategory(GuidedUnknownPage.ID)
    /// Forgets a page that was neither, and takes another photo in its place.
    case photoInstead(of: GuidedUnknownPage.ID, fromCamera: Bool)
}

/// One button of the dock. One that can't be used stays, dimmed, and says why.
struct GuidedDockButton: Hashable, Sendable {
    var title: String
    /// An SF Symbol's name, or nil for none.
    var symbol: String?
    var action: GuidedAction
    var isOn = true
    /// Why it can't be used, for VoiceOver; nil while it can.
    var reason: String?

    /// The same button, dimmed, with the reason.
    func off(_ reason: String) -> GuidedDockButton {
        var button = self
        button.isOn = false
        button.reason = reason
        return button
    }

    /// Dimmed with the reason when there is one.
    func off(if reason: String?) -> GuidedDockButton { reason.map(off) ?? self }
}

/// What the screens know besides the unfinished puzzle.
struct GuidedFacts: Sendable {
    var work: GuidedImport
    /// The series' categories as they are now.
    var lists: [SeriesList] = []
    var series = ""
    /// Why the camera can't be used, in a few words; nil when it can.
    var cameraOff: String?
    /// What a photo that gave nothing to check was for.
    var readProblem: GuidedPhotoPurpose?
    /// "The Lantern Supper was saved in Chapter Two.", right after Save and Next Puzzle.
    var saved: String?

    func list(for category: GuidedCategory) -> SeriesList? {
        lists.first { $0.name.nameKey == category.name.nameKey }
    }
}

/// The message and the three buttons at the bottom of a page. Always three, in the same
/// places, so nothing moves from one page or state to the next.
struct GuidedDock: Hashable, Sendable {
    var message: String
    /// The message says what stops going on.
    var isProblem = false
    var main: GuidedDockButton
    var first: GuidedDockButton
    var second: GuidedDockButton

    /// The dock of the page that is open. The pages with a keyboard have none, and the
    /// boxes over a page leave that page's dock.
    static func make(for place: GuidedPlace, _ facts: GuidedFacts) -> GuidedDock {
        switch place {
        case .puzzle, .question: puzzle(facts)
        case .category(let id), .editItem(let id, _): category(id, facts)
        case .differences(let id): differences(id, facts)
        case .clues, .editClue, .cluesText: clues(facts)
        case .saved: saved(facts)
        case .unknownPage(let id): unknownPage(id, facts)
        }
    }

    /// For an unfinished puzzle that can't be read.
    static let unreadable = GuidedDock(message: "Nothing is removed until you tap Start Over.",
                                       main: .init(title: "Close", action: .close),
                                       first: .init(title: "Start Over", action: .startOver),
                                       second: .init(title: "Try Again", action: .tryAgain))

    // MARK: Buttons many pages have

    private static func takePhoto(_ title: String, _ purpose: GuidedPhotoPurpose, _ facts: GuidedFacts) -> GuidedDockButton {
        GuidedDockButton(title: title, symbol: "camera", action: .camera(purpose)).off(if: facts.cameraOff)
    }

    private static func choosePhoto(_ purpose: GuidedPhotoPurpose) -> GuidedDockButton {
        .init(title: "Choose Photo", symbol: "photo", action: .choosePhoto(purpose))
    }

    /// "Use Saved", or "Type It" when the series has no category to use.
    private static func useSaved(_ facts: GuidedFacts) -> GuidedDockButton {
        facts.lists.isEmpty ? .init(title: "Type It", symbol: "keyboard", action: .useSaved)
            : .init(title: "Use Saved", symbol: "archivebox", action: .useSaved)
    }

    private static func goToClues(_ work: GuidedImport) -> GuidedDockButton {
        let button = GuidedDockButton(title: "Go to Clues", symbol: "list.bullet", action: .goToClues)
        if work.canGoToClues { return button }
        return button.off(work.categories.isEmpty ? "The first category comes before the clues." : "Check what waits first.")
    }

    private static let readingReason = "A photo is being read."

    /// While a photo of this page is read: Stop, and the page's other buttons dimmed.
    private static func reading(_ work: GuidedImport, first: GuidedDockButton, second: GuidedDockButton) -> GuidedDock {
        GuidedDock(message: work.waiting.count > 1 ? "Reading \(work.waiting.count) photos" : "Reading the photo",
                   main: .init(title: "Stop", symbol: "xmark", action: .stop),
                   first: first.off(readingReason), second: second.off(readingReason))
    }

    // MARK: The puzzle page

    static func puzzle(_ facts: GuidedFacts) -> GuidedDock {
        let work = facts.work
        let photo = choosePhoto(.category), saved = useSaved(facts)
        if !work.waiting.isEmpty { return reading(work, first: photo, second: saved) }
        if let purpose = facts.readProblem { return afterNothingRead(purpose, facts) }
        switch work.nextStep(lists: facts.lists) {
        case .decide(let page):
            return GuidedDock(message: "What is this page?",
                              main: .init(title: "Look at the Page", symbol: "list.bullet", action: .open(.unknownPage(page))),
                              first: photo.off("Say what the page is first."), second: saved.off("Say what the page is first."))
        case .check(let id):
            let label = work.label(for: id), reason = "Check \(label) first."
            let place: GuidedPlace = work.category(id)?.openQuestion == nil ? .category(id) : .question(id)
            return GuidedDock(message: "\(label) is not in the puzzle yet.",
                              main: .init(title: "Check \(label)", symbol: "checkmark", action: .open(place)),
                              first: photo.off(reason), second: goToClues(work))
        case .fix(let id):
            let text = work.blocks(lists: facts.lists).first { if case .categories = $0.kind { true } else { false } }?.text
            let back = work.countBefore.map { GuidedDockButton(title: "Back to \($0) Each", action: .useCountBefore) }
            return GuidedDock(message: text ?? work.problem(with: id) ?? "", isProblem: true,
                              main: .init(title: "Fix \(work.label(for: id))", symbol: "pencil", action: .open(.category(id))),
                              first: back ?? photo.off("Fix \(work.label(for: id)) first."), second: goToClues(work))
        case .photo(let number):
            let message = work.isUntouched ? facts.saved : nil
            let minimum = GridDefinition.categoryCountRange.lowerBound
            return GuidedDock(message: message ?? (number <= minimum ? "Next: category \(number)" : work.clues.isDecided ? "Next: category \(number)" : "Take or choose category \(number), or go to the clues."),
                              main: takePhoto("Take Photo of Category \(number)", .category, facts), first: photo, second: saved)
        case .clues:
            let type = GuidedDockButton(title: "Type Them", symbol: "keyboard", action: .open(.cluesText))
            let count = work.clues.texts.count
            guard count > 0 else {
                return GuidedDock(message: "Next: the clues", main: takePhoto("Take Photo of the Clues", .clues, facts),
                                  first: choosePhoto(.clues), second: type)
            }
            return GuidedDock(message: ClueCount.words(work.clues.texts) + " found",
                              main: .init(title: count == 1 ? "Check the Clue" : work.clues.hasStatements ? "Check All \(count)" : "Check the \(count) Clues", symbol: "checkmark", action: .open(.clues)),
                              first: choosePhoto(.clues), second: type)
        case .statements:
            return GuidedDock(message: "Next: the statements", main: takePhoto("Take Photo of the Statements", .statements, facts),
                              first: choosePhoto(.statements), second: .init(title: "Type Them", symbol: "keyboard", action: .typeStatements))
        case .save:
            return saving(facts)
        }
    }

    /// After a photo with no words, or one that couldn't be read: the same step again.
    private static func afterNothingRead(_ purpose: GuidedPhotoPurpose, _ facts: GuidedFacts) -> GuidedDock {
        let isClues = purpose.isForClues, isStatements = purpose == .statements
        let number = facts.work.categories.count + 1
        return GuidedDock(message: isStatements ? "Next: the statements" : isClues ? "Next: the clues" : "Next: category \(number)",
                          main: takePhoto("Take Photo Again", purpose, facts), first: choosePhoto(purpose),
                          second: isClues ? .init(title: "Type Them", symbol: "keyboard", action: isStatements ? .typeStatements : .open(.cluesText)) : useSaved(facts))
    }

    /// The last check: Save and Open, Add Category, Save and Next Puzzle.
    private static func saving(_ facts: GuidedFacts) -> GuidedDock {
        let work = facts.work, blocks = work.blocks(lists: facts.lists)
        let full = work.inPuzzle.count >= GridDefinition.categoryCountRange.upperBound
        let add = GuidedDockButton(title: "Add Category", action: .open(.saved))
            .off(if: full ? "A puzzle can have \(GridDefinition.categoryCountRange.upperBound) categories." : nil)
        let next = GuidedDockButton(title: "Save and Next Puzzle", action: .save(opens: false))
        if let block = blocks.first, case .differences(let id) = block.kind {
            return GuidedDock(message: block.text, isProblem: true,
                              main: .init(title: "Check Differences", symbol: "checkmark", action: .open(.differences(id))),
                              first: add, second: next.off(block.text))
        }
        let stale = work.staleNames.first.map { "\($0.text). The rest is as it was." }
        let reason = blocks.first?.text
        return GuidedDock(message: reason ?? stale ?? work.summary, isProblem: reason != nil,
                          main: GuidedDockButton(title: "Save and Open", symbol: "checkmark", action: .save(opens: true)).off(if: reason),
                          first: add, second: next.off(if: reason))
    }

    // MARK: A category's page

    static func category(_ id: GuidedCategory.ID, _ facts: GuidedFacts) -> GuidedDock {
        let work = facts.work
        guard let category = work.category(id) else { return puzzle(facts) }
        let again = GuidedDockButton(title: "Choose Photo", symbol: "photo", action: .choosePhoto(.again(id)))
        let saved = GuidedDockButton(title: "Use Saved", symbol: "archivebox", action: .open(.saved))
        let untick = GuidedDockButton(title: "Untick All", action: .untickAll(id)).off(if: category.tickedCount == 0 ? "Nothing is ticked." : nil)
        let newName = GuidedDockButton(title: "New Name", symbol: "plus", action: .newItem(id))
        if work.waiting.contains(where: { $0.purpose == .again(id) || $0.purpose == .rest(of: id) }) {
            return reading(work, first: again, second: saved)
        }
        let said = work.message(for: id, series: facts.series), isProblem = said.isProblem
        var message = said.text
        if category.origin == .saved, let count = work.countProblem(for: id) {
            message = "\(category.tickedCount) ticked, \(count.rowText)"
        } else if category.origin == .saved, !category.isIn, !isProblem {
            message = "Add puts these \(category.tickedCount) in the puzzle."
        }
        let reason = isProblem ? message : nil
        if category.isIn {
            let done = GuidedDockButton(title: "Done", symbol: "checkmark", action: .open(.puzzle))
            if category.origin == .saved { return GuidedDock(message: message, isProblem: isProblem, main: done, first: untick, second: newName) }
            return GuidedDock(message: message, isProblem: isProblem, main: done,
                              first: again.off(if: category.origin == .photo ? nil : "This category didn't come from a photo."), second: saved)
        }
        if category.origin == .saved {
            return GuidedDock(message: message, isProblem: isProblem,
                              main: GuidedDockButton(title: "Add", symbol: "checkmark", action: .next(id, then: .saved)).off(if: reason),
                              first: untick, second: newName)
        }
        let buttons = nextButtons(for: id, work)
        return GuidedDock(message: message, isProblem: isProblem, main: stopped(buttons.main, by: reason, work),
                          first: stopped(buttons.first, by: reason, work), second: stopped(buttons.second, by: reason, work))
    }

    /// A way on from a category that something stops. Going to the clues needn't wait: the category stays to be checked after them.
    private static func stopped(_ button: GuidedDockButton, by reason: String?, _ work: GuidedImport) -> GuidedDockButton {
        guard let reason else { return button }
        if case .next(_, then: .clues) = button.action, button.isOn { return goToClues(work) }
        return button.off(reason)
    }

    /// The three ways on from a category read or typed here, before anything that stops them.
    private static func nextButtons(for id: GuidedCategory.ID, _ work: GuidedImport) -> (main: GuidedDockButton, first: GuidedDockButton, second: GuidedDockButton) {
        let range = GridDefinition.categoryCountRange
        let after = work.inPuzzle.count + 1
        let camera = GuidedDockButton(title: "Next Category", symbol: "camera", action: .next(id, then: .camera))
        let fromSaved = GuidedDockButton(title: "Next from Saved", symbol: "archivebox", action: .next(id, then: .saved))
        let clues = GuidedDockButton(title: "Go to Clues", symbol: "list.bullet", action: .next(id, then: .clues))
        let full = "A puzzle can have \(range.upperBound) categories."
        if work.checking.count > 1 || !work.waiting.isEmpty || !work.unknownPages.isEmpty {
            let wait = "Check the photos that wait first."
            return (.init(title: "Next Photo", symbol: "checkmark", action: .next(id, then: .nextPhoto)), fromSaved.off(wait), clues.off(wait))
        }
        if work.clues.state != .notYet {
            return (.init(title: "Add to Puzzle", symbol: "checkmark", action: .next(id, then: .puzzle)),
                    fromSaved.off(if: after >= range.upperBound ? full : nil), clues)
        }
        if after >= range.upperBound { return (clues, fromSaved.off(full), camera.off(full)) }
        return (camera, fromSaved, clues)
    }

    // MARK: Differences

    /// The category's buttons, which wait until each difference has a choice and no two
    /// names are chosen to be the same item.
    static func differences(_ id: GuidedCategory.ID, _ facts: GuidedFacts) -> GuidedDock {
        var dock = category(id, facts)
        guard let category = facts.work.category(id) else { return dock }
        let list = facts.list(for: category)
        let open = category.differences(from: list).count(where: \.isOpen)
        let shared = category.sharedItemProblem(in: list)
        guard open > 0 || shared != nil else { return dock }
        dock.message = shared ?? (open == 1 ? "Choose one for the difference." : "Choose one for each of the \(open) differences.")
        dock.isProblem = shared != nil
        dock.main = stopped(dock.main, by: dock.message, facts.work)
        dock.first = stopped(dock.first, by: dock.message, facts.work)
        dock.second = stopped(dock.second, by: dock.message, facts.work)
        return dock
    }

    // MARK: Clues, the saved list and a page that may be either

    static func clues(_ facts: GuidedFacts) -> GuidedDock {
        let work = facts.work, count = work.clues.texts.count
        let text = GuidedDockButton(title: "Edit as Text", symbol: "keyboard", action: .open(.cluesText))
        let page = takePhoto(count == 0 ? "Take Photo" : "Next Page", .clues, facts)
        if work.waiting.contains(where: \.purpose.isForClues) { return reading(work, first: text, second: page) }
        let stale = work.staleNames.first.map { "Clue \($0.clue + 1) says \($0.name), which isn’t in the puzzle now." }
        let found = count == 0 ? "No clues yet. Take a photo of them, or type them." : ClueCount.words(work.clues.texts) + " found"
        let use = GuidedDockButton(title: count == 0 ? "Use These Clues" : count == 1 ? "Use This Clue"
                                       : work.clues.hasStatements ? "Use These \(count)" : "Use These \(count) Clues",
                                   symbol: "checkmark", action: .useClues)
        return GuidedDock(message: stale ?? found, main: use.off(if: count == 0 ? "There are no clues yet." : nil), first: text, second: page)
    }

    static func saved(_ facts: GuidedFacts) -> GuidedDock {
        let work = facts.work, count = work.inPuzzle.count
        let number = work.categories.count + 1
        let full = number > GridDefinition.categoryCountRange.upperBound
        let message = count == 0 ? "Tap a category to choose its items. Use All takes every one."
            : count == 1 ? "1 category is in the puzzle." : "\(count) categories are in the puzzle."
        let photo = full ? GuidedDockButton(title: "Take Photo", symbol: "camera", action: .camera(.category))
            .off("A puzzle can have \(GridDefinition.categoryCountRange.upperBound) categories.")
            : takePhoto("Take Photo of Category \(number)", .category, facts)
        return GuidedDock(message: message, main: photo,
                          first: .init(title: "Back to Puzzle", symbol: "chevron.backward", action: .open(.puzzle)), second: goToClues(work))
    }

    static func unknownPage(_ id: GuidedUnknownPage.ID, _ facts: GuidedFacts) -> GuidedDock {
        GuidedDock(message: "What is this page?",
                   main: .init(title: "Use It for the Clues", symbol: "list.bullet", action: .useForClues(id)),
                   first: .init(title: "It’s a Category", action: .useAsCategory(id)),
                   second: .init(title: "Choose Photo", symbol: "photo", action: .photoInstead(of: id, fromCamera: false)))
    }
}
