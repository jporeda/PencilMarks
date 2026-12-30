// The matches a person has marked so far: one row per item of one category,
// and a column for every other. Tapping a place goes to its square or section.

import SwiftUI

/// Shows the matches of an open puzzle as a table that fills the room it gets. Names wrap and get smaller to fit, and
/// are never cut off. At the accessibility text sizes it is one block per name.
struct MatchesTable: View {
    let session: GridPuzzleSession
    /// The category whose items are the rows.
    var lead = 0
    /// Called after a square or section was opened, to go back to the grid.
    let onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var cache = MatchesLayoutCache()
    /// The height of what is under the table.
    @State private var under: CGFloat = 0
    private static let margin: CGFloat = 8
    private static let gap: CGFloat = 8

    var body: some View {
        let summary = ResultsSummary(definition: session.definition, evaluation: session.evaluation, lead: lead)
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if typeSize.isAccessibilitySize {
                        MatchesStack(summary: summary, open: open)
                    } else {
                        MatchesColumns(summary: summary, layout: cache.layout(summary.columns, room: room(in: proxy.size)), open: open)
                    }
                    helpNote(summary).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { under = $0 }
                }
                .padding(.horizontal, Self.margin)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// The room for the table, down to the note under it.
    private func room(in page: CGSize) -> CGSize {
        CGSize(width: max(0, page.width - Self.margin * 2),
               height: max(0, page.height - under - 1).rounded(.down))
    }

    @ViewBuilder
    private func helpNote(_ summary: ResultsSummary) -> some View {
        if summary.hasHelpMatches {
            Text("Matches in lighter italic text were added by help.").quietText()
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Self.gap)
                .padding(.horizontal, Self.margin)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            // Measured too, so that the table takes the room again when help is switched off.
            Color.clear.frame(height: 0)
        }
    }

    /// Opens a match's square, or the section where a missing match would go.
    private func open(_ cell: ResultsSummary.Cell) {
        if let square = cell.square { session.open(square) } else if let section = cell.section { session.open(section) }
        onOpen()
    }
}

/// What tapping a place in the table does.
typealias OpenMatch = (_ cell: ResultsSummary.Cell) -> Void

/// The table itself. When its columns slide, the names at the left stay.
struct MatchesColumns: View {
    let summary: ResultsSummary
    let layout: MatchesLayout
    let open: OpenMatch

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Corner.card)
        Group {
            if layout.slides {
                ScrollView(.horizontal) { table }
                    .scrollIndicatorsFlash(onAppear: true)
                    // Over the same names in the rows, which slide away. VoiceOver reads those, each before its matches.
                    .overlay(alignment: .topLeading) { heldNames.allowsHitTesting(false).accessibilityHidden(true) }
            } else {
                table
            }
        }
        .background(PageColor.card)
        .clipShape(shape)
        .overlay { shape.strokeBorder(PageColor.tableLine, lineWidth: 1).allowsHitTesting(false) }
    }

    private var table: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                heading(summary.rowTitle, isFirst: true)
                ForEach(Array((summary.rows.first?.cells ?? []).enumerated()), id: \.offset) { _, cell in
                    heading(cell.category)
                }
            }
            ForEach(summary.rows) { row in
                HStack(spacing: 0) {
                    name(row.name)
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                        match(cell, of: row.name)
                    }
                }
                .overlay(alignment: .top) { line.frame(height: 1) }
            }
        }
    }

    private func match(_ cell: ResultsSummary.Cell, of name: String) -> some View {
        MatchButton(rowName: name, cell: cell, text: cell.value.map { layout.lines(of: $0) },
                    font: cell.value.map { font(.regular, of: $0) }, height: layout.place.height, beside: MatchesLayout.beside) { open(cell) }
            .frame(width: layout.place.width, height: layout.place.height)
            .overlay(alignment: .leading) { line.frame(width: 1) }
    }

    private var heldNames: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(summary.rowTitle, isFirst: true)
            ForEach(summary.rows) { row in
                name(row.name).overlay(alignment: .top) { line.frame(height: 1) }
            }
        }
        .overlay(alignment: .trailing) { line.frame(width: 1) }
    }

    private var line: some View { PageColor.tableLine.accessibilityHidden(true).allowsHitTesting(false) }

    private func heading(_ text: String, isFirst: Bool = false) -> some View {
        Text(layout.lines(of: text))
            .font(font(.semibold, of: text))
            .foregroundStyle(PageColor.quietText)
            .fixedSize()
            .padding(.horizontal, MatchesLayout.beside)
            .frame(width: layout.place.width, height: layout.place.height, alignment: .leading)
            .background(PageColor.tableHead)
            .overlay(alignment: .leading) { if !isFirst { line.frame(width: 1) } }
            .accessibilityLabel(text)
    }

    private func name(_ name: String) -> some View {
        Text(layout.lines(of: name))
            .font(font(.bold, of: name))
            .fixedSize()
            .padding(.horizontal, MatchesLayout.beside)
            .frame(width: layout.place.width, height: layout.place.height, alignment: .leading)
            .background(PageColor.tableHead)
            .accessibilityLabel(name)
            .accessibilityAddTraits(.isHeader)
    }

    private func font(_ weight: UIFont.Weight, of name: String) -> Font {
        Font(MatchesFont.font(size: layout.letters(of: name), isNarrow: layout.isNarrow, weight: weight))
    }
}

/// The layout of the accessibility text sizes: each name with its matches underneath.
private struct MatchesStack: View {
    let summary: ResultsSummary
    let open: OpenMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(summary.rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                        Text(cell.category).quietText().accessibilityHidden(true)
                        MatchButton(rowName: row.name, cell: cell, text: cell.value) { open(cell) }
                    }
                    Divider()
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(8)
        .background(PageColor.card)
    }
}

/// One matched name, or a thin line where there is no match yet. Matches
/// added by help look lighter.
private struct MatchButton: View {
    let rowName: String
    let cell: ResultsSummary.Cell
    /// The matched name as it is laid out.
    let text: String?
    var font: Font?
    /// All of it takes the tap, with the space beside the name.
    var height: CGFloat = 44
    var beside: CGFloat = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let text {
                    Text(text)
                        .font(font)
                        .italic(cell.isFromHelp)
                        .foregroundStyle(cell.isFromHelp ? PageColor.quietText : .primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: font != nil, vertical: true)
                } else {
                    PageColor.noMatch.frame(maxWidth: 34).frame(height: 1)
                }
            }
            .padding(.horizontal, beside)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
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
