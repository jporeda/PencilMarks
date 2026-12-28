// How many lines of a clue show before it scrolls: a choice from the home
// screen's options, for every puzzle on this device.

/// The most lines the clue box makes room for.
enum ClueLines: Int, CaseIterable, Identifiable, Sendable {
    case two = 2, three, four, five, six
    /// Room for the whole of the largest clue.
    case all = 0

    /// Where the choice is remembered.
    static let key = "clueLines"
    static let usual = ClueLines.three

    var id: Int { rawValue }
    /// nil when there is no limit.
    var limit: Int? { self == .all ? nil : rawValue }
    var title: String { self == .all ? "Whole Clue" : "\(rawValue) Lines" }
}
