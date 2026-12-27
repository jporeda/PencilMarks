// The sentences the puzzle screen's status row says about marks.

import Foundation

/// Words changes to the grid.
struct PuzzleWording {
    let definition: GridDefinition

    static let firstUse = "Tap a square to cross it out. Choose Match when two go together."
    static let slideTip = "Tip: slide along a row to cross out several."
    static let full = "Every row has a match."
    static let fillsCrosses = "Crosses now fill in by themselves in this puzzle."
    static let restarted = "Puzzle restarted."

    /// Said when a tool is chosen.
    static func chosen(_ tool: MarkTool) -> String {
        switch tool {
        case .cross: "Tap squares to cross them out."
        case .match: "Your next tap makes a match."
        case .clear: "Your next tap clears a square."
        }
    }

    static func crossedOut(_ count: Int) -> String { "Crossed out \(squares(count))." }

    static func removed(matches: Int, crosses: Int) -> String {
        "Removed \(counted(matches: matches, crosses: crosses)). Undo brings \(matches + crosses == 1 ? "it" : "them") back."
    }

    static func wrongMatches(_ count: Int) -> String {
        count == 1 ? "1 wrong match, marked red." : "\(count) wrong matches, marked red."
    }

    /// "Dot and Library: cross"
    func state(_ square: CellAddress, _ mark: CellMark) -> String {
        "\(definition.pairName(square)): \(mark.word)"
    }

    func matched(_ square: CellAddress) -> String {
        state(square, .yes) + ". Taps make crosses again."
    }

    func cleared(_ square: CellAddress) -> String { "\(definition.pairName(square)) cleared." }

    /// A tap that changes nothing.
    func already(_ square: CellAddress, _ mark: CellMark) -> String {
        "\(definition.pairName(square)) is already \(Self.named(mark))."
    }

    /// Cross on a match: only Clear takes a match away.
    func isMatch(_ square: CellAddress) -> String {
        "\(definition.pairName(square)) is a match. Choose Clear to take it away."
    }

    /// Clear on a mark that help made.
    func madeByHelp(_ square: CellAddress) -> String {
        "The app filled in \(definition.pairName(square)). You can switch that off in Help."
    }

    /// Said of a match beside other matches, and the name to offer to keep.
    func tooMany(_ match: CellAddress, others: [CellAddress]) -> (text: String, keep: String) {
        let sharesA = others.contains { $0.a == match.a }
        let sharesB = others.contains { $0.b == match.b }
        let (item, other) = sharesA ? (match.a, match.b) : (match.b, match.a)
        let count = others.filter { sharesA ? $0.a == item : $0.b == item }.count + 1
        let text = "\(definition.name(of: item)) now has \(OrderedScale.word(for: count)) matches in "
            + "\(definition.categories[other.category].name)."
        return (text, sharesA && sharesB ? definition.pairName(match) : definition.name(of: other))
    }

    func undone(_ change: GridChange) -> String {
        switch change.action {
        case .restart: return "Undone. Your marks and clues are back."
        case .crossOut:
            return "Undone. " + Self.areGone(crosses: change.net.count)
        case .clearWrongMatches:
            let (matches, crosses) = Self.takenAway(change.net)
            return "Undone. " + Self.areBack(matches: matches, crosses: crosses)
        case .mark:
            let net = change.net
            guard let first = net.first else { return "Undone." }
            let reversed = net.dropFirst().map { MarkChange(address: $0.address, from: $0.to, to: $0.from) }
            return "Undone. \(definition.pairName(first.address)) is \(Self.named(first.from)) again."
                + Self.rest(reversed)
        }
    }

    func redone(_ change: GridChange) -> String {
        let net = change.net
        switch change.action {
        case .restart: return "Redone. " + Self.restarted
        case .crossOut: return "Redone. " + Self.crossedOut(net.count)
        case .clearWrongMatches:
            let (matches, crosses) = Self.takenAway(net)
            return "Redone. " + Self.removed(matches: matches, crosses: crosses)
        case .mark:
            guard let first = net.first else { return "Redone." }
            return "Redone. \(state(first.address, first.to))." + Self.rest(Array(net.dropFirst()))
        }
    }

    // MARK: Parts

    /// The squares that changed along with the first one.
    private static func rest(_ changes: [MarkChange]) -> String {
        let newMatches = changes.filter { $0.to == .yes }.count
        let newCrosses = changes.filter { $0.to == .no }.count
        var text = ""
        if newMatches + newCrosses > 0 { text += " " + areBack(matches: newMatches, crosses: newCrosses) }
        // A square that turned from one mark into the other is only told as new.
        let (matches, crosses) = takenAway(changes.filter { $0.to == .blank })
        if matches + crosses > 0 { text += " " + areGone(matches: matches, crosses: crosses) }
        return text
    }

    /// How many matches and crosses the changes took away.
    private static func takenAway(_ changes: [MarkChange]) -> (matches: Int, crosses: Int) {
        (changes.filter { $0.from == .yes }.count, changes.filter { $0.from == .no }.count)
    }

    private static func areBack(matches: Int, crosses: Int) -> String {
        "\(counted(matches: matches, crosses: crosses)) \(matches + crosses == 1 ? "is" : "are") back."
    }

    private static func areGone(matches: Int = 0, crosses: Int) -> String {
        "\(counted(matches: matches, crosses: crosses)) \(matches + crosses == 1 ? "is" : "are") gone."
    }

    /// "6 matches and 6 crosses", without a kind there are none of.
    private static func counted(matches: Int, crosses: Int) -> String {
        [matches > 0 ? "\(matches) \(matches == 1 ? "match" : "matches")" : nil,
         crosses > 0 ? "\(crosses) \(crosses == 1 ? "cross" : "crosses")" : nil]
            .compactMap { $0 }.joined(separator: " and ")
    }

    private static func squares(_ count: Int) -> String { "\(count) \(count == 1 ? "square" : "squares")" }

    /// "a match", "a cross" or "blank".
    private static func named(_ mark: CellMark) -> String {
        mark == .blank ? mark.word : "a \(mark.word)"
    }
}

/// The sentences for coming back to a puzzle.
enum ReturnWording {
    /// "You stopped here on Thursday."; nil on the same day.
    static func stopped(_ day: Date, now: Date, calendar: Calendar, locale: Locale) -> String? {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: day),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        // The sentence is English, so the day's name must be too.
        let english = locale.language.languageCode == .english ? locale : Locale(identifier: "en_US")
        var style = Date.FormatStyle(locale: english, calendar: calendar, timeZone: calendar.timeZone)
        switch days {
        case ..<1: return nil
        case 1: return "You stopped here yesterday."
        case 2...6: style = style.weekday(.wide)
        default:
            style = style.month(.wide).day()
            if !calendar.isDate(day, equalTo: now, toGranularity: .year) { style = style.year() }
        }
        return "You stopped here on \(day.formatted(style))."
    }
}
