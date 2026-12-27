// The matches a person has marked so far: one row per item of the first
// category. Tapping a place goes to its square or section.

import SwiftUI

/// Shows the matches of an open puzzle. It is a table when every name fits,
/// on up to two lines, and one block per name when not (many categories or
/// large text), so names are never cut off.
struct MatchesTable: View {
    let session: GridPuzzleSession
    /// Called after a square or section was opened, to go back to the grid.
    let onOpen: () -> Void

    var body: some View {
        let summary = ResultsSummary(definition: session.definition, evaluation: session.evaluation)
        let list = MatchesList(definition: session.definition, evaluation: session.evaluation)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(list.sentence).quietText()
                ViewThatFits(in: .horizontal) {
                    MatchesColumns(summary: summary, usesTwoLines: false, open: open)
                    MatchesColumns(summary: summary, usesTwoLines: true, open: open)
                    MatchesStack(summary: summary, open: open)
                }
                if !list.notPlaced.isEmpty { notPlaced(list.notPlaced) }
                if summary.hasHelpMatches {
                    Text("Matches in lighter italic text were added by help.").quietText()
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(PageColor.card)
    }

    private func notPlaced(_ squares: [CellAddress]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Not placed yet")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(squares, id: \.self) { square in
                Button {
                    session.open(square)
                    onOpen()
                } label: {
                    Text(session.definition.pairName(square))
                        .foregroundStyle(PageColor.link)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Goes to its square")
            }
        }
    }

    /// Opens a match's square, or the section where a missing match would go.
    private func open(_ cell: ResultsSummary.Cell, column: Int) {
        if let square = cell.square {
            session.open(square)
        } else {
            session.open(GridBlock(rowCategory: 0, columnCategory: column + 1))
        }
        onOpen()
    }
}

/// What tapping a place in the table does.
typealias OpenMatch = (_ cell: ResultsSummary.Cell, _ column: Int) -> Void

/// The side-by-side layout.
struct MatchesColumns: View {
    let summary: ResultsSummary
    let usesTwoLines: Bool
    let open: OpenMatch

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 0) {
            GridRow {
                heading(summary.rowTitle)
                ForEach(Array((summary.rows.first?.cells ?? []).enumerated()), id: \.offset) { _, cell in
                    heading(cell.category)
                }
            }
            widths
            ForEach(summary.rows) { row in
                Divider().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    Text(fitted(row.name)).bold().fixedSize()
                        .accessibilityAddTraits(.isHeader)
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { column, cell in
                        MatchButton(rowName: row.name, cell: cell, text: cell.value.map(fitted)) {
                            open(cell, column)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        // As wide as its column, which `widths` sizes. A cell
                        // that asks for more makes the table wider than the page.
                        .gridCellUnsizedAxes(.horizontal)
                    }
                }
                .frame(minHeight: 44)
            }
        }
        .font(.subheadline)
    }

    /// A row with no height that holds every name a column could show, so
    /// columns don't change width as matches are made.
    private var widths: some View {
        GridRow {
            Color.clear.frame(width: 1)
            ForEach(Array((summary.rows.first?.cells ?? []).enumerated()), id: \.offset) { _, cell in
                ZStack {
                    ForEach(Array(cell.choices.enumerated()), id: \.offset) { _, choice in
                        // Help's matches are italic and the person's own are not. Either can be wider.
                        Text(fitted(choice)).italic().fixedSize()
                        Text(fitted(choice)).fixedSize()
                    }
                }
            }
        }
        .hidden()
        .frame(height: 0)
        .accessibilityHidden(true)
    }

    private func heading(_ text: String) -> some View {
        Text(fitted(text)).fontWeight(.semibold).foregroundStyle(PageColor.quietText).fixedSize()
            .padding(.bottom, 6)
    }

    private func fitted(_ name: String) -> String {
        usesTwoLines ? TwoLineName.split(name) : name
    }
}

/// The narrow layout: each name with its matches underneath.
private struct MatchesStack: View {
    let summary: ResultsSummary
    let open: OpenMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(summary.rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { column, cell in
                        Text(cell.category).quietText().accessibilityHidden(true)
                        MatchButton(rowName: row.name, cell: cell, text: cell.value) { open(cell, column) }
                    }
                    Divider()
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// One matched name, or a thin line where there is no match yet. Matches
/// added by help look lighter.
private struct MatchButton: View {
    let rowName: String
    let cell: ResultsSummary.Cell
    /// The matched name as it is laid out.
    let text: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let text {
                    Text(text)
                        .italic(cell.isFromHelp)
                        .foregroundStyle(cell.isFromHelp ? PageColor.quietText : .primary)
                        .multilineTextAlignment(.leading)
                } else {
                    PageColor.quietText.opacity(0.5).frame(width: 34, height: 1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(rowName), \(cell.category)")
        .accessibilityValue(spoken)
        .accessibilityHint(cell.value == nil ? "Goes to this section of the grid" : "Goes to its square")
    }

    private var spoken: String {
        guard let value = cell.value else { return "no match yet" }
        return cell.isFromHelp ? "\(value), added by help" : value
    }
}
