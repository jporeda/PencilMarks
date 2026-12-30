// Reads and writes comma-separated text, the table format spreadsheets open.

import Foundation

/// Something wrong with a file being imported, worded for the person.
struct CSVProblem: LocalizedError, Hashable, Sendable {
    var message: String
    var errorDescription: String? { message }

    init(_ message: String, file: String? = nil, row: Int? = nil) {
        let place = [file, row.map { "row \($0)" }].compactMap { $0 }.joined(separator: ", ")
        self.message = place.isEmpty ? message : "\(place): \(message)"
    }
}

/// One row of a table and where it is in the file.
struct CSVRow: Hashable, Sendable {
    /// Counts from 1, as a spreadsheet does.
    let number: Int
    let cells: [String]

    /// A cell without spaces around it; empty when the row has no such cell.
    subscript(column: Int) -> String { cells.indices.contains(column) ? cells[column].trimmed : "" }

    var isBlank: Bool { cells.allSatisfy(\.trimmed.isEmpty) }
}

/// Turns tables into the text of a CSV file and back.
enum CSVText {
    /// A file's contents for a table. Starts with a byte order mark, without
    /// which Excel reads accented letters wrongly.
    static func data(_ rows: [[String]]) -> Data {
        Data(("\u{FEFF}" + text(rows)).utf8)
    }

    static func text(_ rows: [[String]]) -> String {
        rows.map { $0.map(quoted).joined(separator: ",") + "\r\n" }.joined()
    }

    private static func quoted(_ cell: String) -> String {
        // By scalars: "\r\n" is a single character, which would hide a line break.
        let needsQuotes = cell.unicodeScalars.contains { ",;\t\"\r\n".unicodeScalars.contains($0) }
            || cell.first?.isWhitespace == true || cell.last?.isWhitespace == true
        return needsQuotes ? "\"" + cell.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : cell
    }

    /// The words of a file: UTF-8 or UTF-16, or else the older encoding that
    /// Excel on Windows saves plain CSV in.
    static func text(of data: Data) -> String? {
        let start = data.prefix(2)
        if start == Data([0xFF, 0xFE]) || start == Data([0xFE, 0xFF]) { return String(data: data, encoding: .utf16) }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252)
    }

    /// The table in a text. Cells may be parted by commas, semicolons or
    /// tabs, whichever its first line has most of. Blank rows are left out.
    static func rows(in text: String) -> [CSVRow] {
        var scalars = Array(text.unicodeScalars)
        if scalars.first == "\u{FEFF}" { scalars.removeFirst() }
        let separator = separator(of: scalars)
        var rows: [CSVRow] = []
        var cells: [String] = []
        var cell = String.UnicodeScalarView()
        var isQuoted = false
        var number = 1
        func endCell() {
            cells.append(String(cell))
            cell = .init()
        }
        func endRow() {
            endCell()
            let row = CSVRow(number: number, cells: cells)
            if !row.isBlank { rows.append(row) }
            cells = []
            number += 1
        }
        var index = 0
        while index < scalars.count {
            let scalar = scalars[index]
            let next = index + 1 < scalars.count ? scalars[index + 1] : nil
            index += 1
            if isQuoted {
                if scalar != "\"" {
                    cell.append(scalar)
                } else if next == "\"" {
                    cell.append(scalar)
                    index += 1
                } else {
                    isQuoted = false
                }
            } else if scalar == "\"", cell.isEmpty {
                isQuoted = true
            } else if scalar == separator {
                endCell()
            } else if scalar == "\r" || scalar == "\n" {
                if scalar == "\r", next == "\n" { index += 1 }
                endRow()
            } else {
                cell.append(scalar)
            }
        }
        if !cell.isEmpty || !cells.isEmpty { endRow() }
        return rows
    }

    private static func separator(of scalars: [Unicode.Scalar]) -> Unicode.Scalar {
        var counts: [Unicode.Scalar: Int] = [:]
        var isQuoted = false
        for scalar in scalars {
            if scalar == "\"" { isQuoted.toggle() }
            if isQuoted { continue }
            if scalar == "\n" || scalar == "\r" { break }
            if [",", ";", "\t"].contains(scalar) { counts[scalar, default: 0] += 1 }
        }
        let comma: Unicode.Scalar = ","
        return counts.max { ($0.value, $0.key == comma ? 1 : 0) < ($1.value, $1.key == comma ? 1 : 0) }?.key ?? comma
    }
}
