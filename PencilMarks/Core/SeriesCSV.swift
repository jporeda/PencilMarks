// A series as a table: one row for each item, with its category and a
// column for every property.

import Foundation

/// One row of a series' table.
struct SeriesCSVRow: Hashable, Sendable {
    /// Empty in a table without a Series column.
    var series: String
    var category: String
    /// Empty for a row that only names the category, or its properties.
    var item: String
    /// The filled cells, by property name in the table's order.
    var values: [Value]
    /// Where the row is, for a message.
    var number: Int

    struct Value: Hashable, Sendable {
        var property: String
        var text: String
    }
}

/// How an import changed a series, counted for the person.
struct SeriesCSVChanges: Hashable, Sendable {
    var categories = 0
    var items = 0
    var properties = 0
    /// Values filled in where there was nothing.
    var newValues = 0
    /// Values that took another's place.
    var replacedValues = 0

    /// "5 new items, 2 values replaced", or that nothing is new.
    var text: String {
        func count(_ number: Int, _ one: String, _ many: String) -> String? {
            number == 0 ? nil : "\(number) \(number == 1 ? one : many)"
        }
        let parts = [count(categories, "new category", "new categories"), count(items, "new item", "new items"),
                     count(properties, "new property", "new properties"), count(newValues, "value filled in", "values filled in"),
                     count(replacedValues, "value replaced", "values replaced")].compactMap { $0 }
        return parts.isEmpty ? "Nothing new" : parts.joined(separator: ", ")
    }
}

/// Writes a series as a table and reads the rows of one.
enum SeriesCSV {
    static let columns = ["Series", "Category", "Item"]

    /// In a category's own row: it has this column's property.
    static let propertyMark = "Property"

    static func table(of series: PuzzleSeries) -> [[String]] {
        var names: [String] = []
        for property in series.lists.flatMap(\.properties) where !names.contains(where: { $0.nameKey == property.name.nameKey }) {
            names.append(property.name)
        }
        var rows = [columns + names]
        if series.lists.isEmpty { rows.append([series.name, "", ""] + names.map { _ in "" }) }
        for list in series.lists {
            func cells(_ text: (ItemProperty) -> String?) -> [String] {
                names.map { name in list.properties.first { $0.name.nameKey == name.nameKey }.flatMap(text) ?? "" }
            }
            // The items' rows leave no trace of an empty category or a property
            // nobody has a value for, so a row of its own names what it has.
            if list.items.isEmpty || !list.properties.isEmpty {
                rows.append([series.name, list.name, ""] + cells { _ in propertyMark })
            }
            rows += list.items.map { item in
                [series.name, list.name, item] + cells { list.value(of: $0.id, for: item) }
            }
        }
        return rows
    }

    /// Whether a table's first row has the columns a series needs.
    static func isTable(_ header: CSVRow) -> Bool {
        let keys = header.cells.map(\.nameKey)
        return keys.contains("category") && keys.contains("item")
    }

    /// The rows of a table. A column is known by its name, so they may be in
    /// any order; every column but the three of `columns` is a property.
    static func rows(of table: [CSVRow]) throws -> [SeriesCSVRow] {
        guard let header = table.first, isTable(header) else { throw CSVProblem("There are no Category and Item columns.") }
        let keys = header.cells.map(\.nameKey)
        let known = columns.map(\.nameKey)
        func cell(_ name: String, _ row: CSVRow) -> String { keys.firstIndex(of: name).map { row[$0] } ?? "" }
        return try table.dropFirst().map { row in
            let values = keys.indices.compactMap { column in
                known.contains(keys[column]) || keys[column].isEmpty || row[column].isEmpty ? nil
                    : SeriesCSVRow.Value(property: header[column], text: row[column])
            }
            let result = SeriesCSVRow(series: cell("series", row), category: cell("category", row),
                                      item: cell("item", row), values: values, number: row.number)
            if result.category.isEmpty, !result.item.isEmpty || !values.isEmpty {
                throw CSVProblem("The category is missing.", row: row.number)
            }
            return result
        }
    }
}

extension PuzzleSeries {
    /// Takes in the rows of an imported table. A value in the file replaces
    /// the one here; an empty cell changes nothing, and nothing is deleted.
    mutating func take(_ rows: [SeriesCSVRow]) throws -> SeriesCSVChanges {
        var changes = SeriesCSVChanges()
        for row in rows where !row.category.isEmpty {
            let found = list(named: row.category)?.id
            if found == nil { changes.categories += 1 }
            let id = try found ?? addList(named: row.category)
            try editList(id) { list in
                if !row.item.isEmpty, list.index(ofItem: row.item) == nil {
                    try list.addItem(row.item)
                    changes.items += 1
                }
                for value in row.values {
                    var property = list.properties.first { $0.name.nameKey == value.property.nameKey }
                    if property == nil {
                        property = try list.addProperty(value.property)
                        changes.properties += 1
                    }
                    guard let property, !row.item.isEmpty else { continue }
                    let old = list.value(of: property.id, for: row.item)
                    try list.setValue(value.text, of: property.id, for: row.item)
                    guard list.value(of: property.id, for: row.item) != old else { continue }
                    if old == nil { changes.newValues += 1 } else { changes.replacedValues += 1 }
                }
            }
        }
        return changes
    }
}
