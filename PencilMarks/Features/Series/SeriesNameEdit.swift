// The edits to a series that ask the person for one name: what each is
// called, the text it starts with, and how it changes the series.

import Foundation

/// One edit that needs a name typed: renaming the series, a list or a
/// name, or adding a list or a name.
enum SeriesNameEdit: Identifiable, Hashable {
    case renameSeries
    case addList
    case renameList(SeriesList.ID)
    case addItem(list: SeriesList.ID)
    case renameItem(list: SeriesList.ID, index: Int)

    var id: Self { self }

    /// The heading shown while typing.
    var title: String {
        switch self {
        case .renameSeries: "Rename Series"
        case .addList: "New List"
        case .renameList: "Rename List"
        case .addItem: "Add Names"
        case .renameItem: "Change Name"
        }
    }

    /// What the text field is called, shown while it is empty and read by VoiceOver.
    var fieldName: String {
        switch self {
        case .renameSeries: "Series name"
        case .addList, .renameList: "List name"
        case .addItem, .renameItem: "Name"
        }
    }

    /// A line of explanation under the field, where one helps.
    var hint: String? {
        switch self {
        case .addList: "A list is a group of names to choose from, such as People or Places."
        case .renameSeries: "Only the series' name changes. Its puzzles and lists stay as they are."
        case .renameList, .renameItem: "Puzzles you have already saved keep the names they have."
        case .addItem: "Press Return to add the name and type another. Tap Done when you have finished."
        }
    }

    /// True for the edit whose sheet stays open to take one name after another.
    var addsSeveral: Bool {
        if case .addItem = self { return true }
        return false
    }

    /// True for the edit that can also remove what it names.
    var canRemove: Bool {
        if case .renameItem = self { return true }
        return false
    }

    /// The text the field starts with: the name being changed, or nothing
    /// for a new one or when what it names has gone.
    func startingText(in series: PuzzleSeries) -> String {
        switch self {
        case .renameSeries:
            return series.name
        case .addList, .addItem:
            return ""
        case .renameList(let id):
            return series.lists.first { $0.id == id }?.name ?? ""
        case .renameItem(let id, let index):
            guard let list = series.lists.first(where: { $0.id == id }),
                  list.items.indices.contains(index) else { return "" }
            return list.items[index]
        }
    }

    /// Makes the edit with the typed name. Throws a `SeriesProblem` and
    /// leaves the series alone when the name is refused.
    func apply(_ text: String, to series: inout PuzzleSeries) throws {
        switch self {
        case .renameSeries: try series.rename(to: text)
        case .addList: try series.addList(named: text)
        case .renameList(let id): try series.renameList(id, to: text)
        case .addItem(let id): try series.addItem(text, to: id)
        case .renameItem(let id, let index): try series.renameItem(at: index, in: id, to: text)
        }
    }

    /// Removes what the edit names. Only `renameItem` can.
    func remove(from series: inout PuzzleSeries) throws {
        guard case .renameItem(let id, let index) = self else { throw SeriesProblem.notFound }
        try series.removeItem(at: index, in: id)
    }
}

/// Keeps a typed name on one line even though its field can wrap.
enum SeriesNameText {
    /// Removes line breaks from an edited name. `pressedReturn` is true
    /// when a line break is the only change or the edit ends with one,
    /// which is how a wrapping field reports the Return key. Line breaks
    /// inside the text (a pasted name) become spaces.
    static func singleLine(_ new: String, was old: String) -> (text: String, pressedReturn: Bool) {
        guard new.contains(where: \.isNewline) else { return (new, false) }
        if new.components(separatedBy: .newlines).joined() == old { return (old, true) }
        let text = new.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return (text, new.last?.isNewline == true)
    }
}
