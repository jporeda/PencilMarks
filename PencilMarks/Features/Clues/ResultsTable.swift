// The results table: the matches a person has settled so far, one row per
// item of the first category.

import SwiftUI

/// Shows the matches marked so far in an open puzzle. It is a table when
/// every name fits on one line, and one block per row item when not (narrow
/// screens, many categories or large text), so names are never cut off.
struct ResultsTable: View {
    let session: GridPuzzleSession

    var body: some View {
        let summary = ResultsSummary(definition: session.definition, evaluation: session.evaluation)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if session.evaluation.isFilled {
                    FilledNote(session: session)
                }
                ViewThatFits(in: .horizontal) {
                    ResultsColumns(summary: summary)
                    ResultsStack(summary: summary)
                }
                .accessibilityRepresentation {
                    VStack {
                        ForEach(summary.rows) { Text($0.spoken) }
                    }
                }
                if summary.hasHelpMatches {
                    Text("Matches in lighter italic text were added by help.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The note shown once every row and column has a match. The app does not
/// know the answer, so it says nothing about being right.
private struct FilledNote: View {
    let session: GridPuzzleSession

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Every row and column has a match.", systemImage: "square.grid.3x3.fill")
                .fixedSize(horizontal: false, vertical: true)
            if session.isFinished {
                Label("Marked as finished", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    session.setFinished(true)
                } label: {
                    Text("Mark as Finished").frame(minHeight: 30)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
    }
}

/// The side-by-side layout. Every name stays on one line.
private struct ResultsColumns: View {
    let summary: ResultsSummary

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
            GridRow {
                heading(summary.rowTitle)
                ForEach(Array((summary.rows.first?.cells ?? []).enumerated()), id: \.offset) { _, cell in
                    heading(cell.category)
                }
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            ForEach(summary.rows) { row in
                GridRow {
                    Text(row.name).bold().fixedSize()
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                        // Hidden copies of every choice keep the column from
                        // changing width as matches are made.
                        ZStack(alignment: .leading) {
                            ForEach(Array(cell.choices.enumerated()), id: \.offset) { _, choice in
                                Text(choice).italic().fixedSize().hidden()
                            }
                            MatchText(cell: cell).fixedSize()
                        }
                    }
                }
            }
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary).fixedSize()
    }
}

/// The narrow layout: each row item with its matches listed underneath.
private struct ResultsStack: View {
    let summary: ResultsSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(summary.rows) { row in
                VStack(alignment: .leading, spacing: 6) {
                    Text(row.name).font(.headline)
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(cell.category).font(.caption).foregroundStyle(.secondary)
                            MatchText(cell: cell)
                        }
                    }
                    Divider()
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// A matched name, or a quiet dash. Matches added by help look lighter.
private struct MatchText: View {
    let cell: ResultsSummary.Cell

    var body: some View {
        Text(cell.value ?? "–")
            .italic(cell.isFromHelp)
            .foregroundStyle(cell.value == nil || cell.isFromHelp ? .secondary : .primary)
    }
}
