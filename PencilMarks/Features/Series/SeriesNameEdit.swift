// The edits to a series that ask the person for one name: what each is
// called, the text it starts with, and how it changes the series.

import Foundation

/// One edit that needs a name typed: naming a new series, or renaming one.
enum SeriesNameEdit: Identifiable, Hashable {
    /// Naming a series that is not saved yet; `SeriesEditor.create` saves it.
    case newSeries
    case renameSeries

    var id: Self { self }

    /// The heading shown while typing.
    var title: String {
        switch self {
        case .newSeries: "New Series"
        case .renameSeries: "Rename Series"
        }
    }

    /// What the text field is called, shown while it is empty and read by VoiceOver.
    var fieldName: String {
        switch self {
        case .newSeries, .renameSeries: "Series name"
        }
    }

    /// A line of explanation under the field, where one helps.
    var hint: String? {
        switch self {
        case .newSeries: "Next you add its categories, such as People, Places or Things."
        case .renameSeries: "Only the series' name changes. Its puzzles and categories stay as they are."
        }
    }

    /// The text the field starts with: the name being changed, or nothing
    /// for a new one or when what it names has gone.
    func startingText(in series: PuzzleSeries) -> String {
        switch self {
        case .renameSeries:
            return series.name
        case .newSeries:
            return ""
        }
    }

    /// Makes the edit with the typed name. Throws a `SeriesProblem` and
    /// leaves the series alone when the name is refused.
    func apply(_ text: String, to series: inout PuzzleSeries) throws {
        switch self {
        case .newSeries, .renameSeries: try series.rename(to: text)
        }
    }
}
