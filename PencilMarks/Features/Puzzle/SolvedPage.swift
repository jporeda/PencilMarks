// What a solved puzzle shows: the whole answer, and what comes next.

import SwiftUI

/// "Solved!", the whole answer, and the way to another puzzle.
struct SolvedPage: View {
    let session: GridPuzzleSession
    let result: CheckResult
    let seriesName: String?
    let onNewPuzzle: () -> Void
    /// Leaves the puzzle.
    let onLeave: () -> Void
    /// Goes back to the grid.
    let onClose: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 12) {
            back
            heading
            ScrollView {
                VStack(spacing: 16) {
                    if let detail = result.detail { Text(detail).multilineTextAlignment(.center) }
                    if let note = result.addedCluesNote { Text(note).quietText().multilineTextAlignment(.center) }
                    SolvedTable(summary: ResultsSummary(definition: session.definition, evaluation: session.evaluation))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button(seriesName.map { "New Puzzle in \($0)" } ?? "New Puzzle", action: onNewPuzzle)
                .buttonStyle(PageButtonStyle(kind: .solid))
            Button(action: onClose) {
                Text("Look at My Grid")
                    .fontWeight(.semibold)
                    .foregroundStyle(PageColor.link)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .accessibilityAction(.escape, onClose)
    }

    private var back: some View {
        HStack(spacing: 12) {
            Button(action: onLeave) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(PageColor.card, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            .accessibilityHint("Leaves the puzzle")
            Text(session.title)
                .bold()
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.top, 6)
    }

    private var heading: some View {
        let isLarge = typeSize.isAccessibilitySize
        let stack = isLarge ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 12))
        return stack {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: isLarge ? 44 : 76))
                .foregroundStyle(.white, Color(red: 0.13, green: 0.48, blue: 0.23))
                .accessibilityHidden(true)
            Text(result.headline)
                .font(.largeTitle.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Every match of a solved puzzle: a table when each name fits on two
/// lines, or one name after another.
struct SolvedTable: View {
    let summary: ResultsSummary

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0
    private static let gap: CGFloat = 10

    var body: some View {
        let size = 15 * PuzzleText.scale(typeSize)
        Group {
            if let columns = Self.columns(for: summary, width: width, gap: Self.gap,
                                          text: BoardFonts.measurer(size: size)) {
                table(columns).font(.system(size: size))
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .pageCard()
    }

    /// The width of each column, sharing out what is left over; nil when
    /// they don't fit side by side.
    static func columns(for summary: ResultsSummary, width: CGFloat, gap: CGFloat,
                        text: BoardTextMeasurer) -> [CGFloat]? {
        let cells = summary.rows.first?.cells ?? []
        let needs = ([summary.rowChoices + [summary.rowTitle]] + cells.map { $0.choices + [$0.category] })
            .map { BoardTextFitting.minimalWidth(for: $0, lines: 2, text: text) + 1 }
        let spare = width - needs.reduce(0, +) - gap * CGFloat(needs.count - 1)
        guard spare >= 0, !needs.isEmpty else { return nil }
        return needs.map { $0 + spare / CGFloat(needs.count) }
    }

    private func table(_ columns: [CGFloat]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            line([summary.rowTitle] + (summary.rows.first?.cells.map(\.category) ?? []), columns, isHeading: true)
                .accessibilityHidden(true)
            ForEach(summary.rows) { row in
                Divider()
                line([row.name] + row.cells.map { $0.value ?? "" }, columns, isHeading: false)
                    .accessibilityElement()
                    .accessibilityLabel(row.spoken)
            }
        }
    }

    private func line(_ names: [String], _ columns: [CGFloat], isHeading: Bool) -> some View {
        HStack(alignment: .center, spacing: Self.gap) {
            ForEach(Array(zip(names, columns).enumerated()), id: \.offset) { index, cell in
                Text(cell.0)
                    .fontWeight(isHeading ? .semibold : index == 0 ? .bold : .regular)
                    .foregroundStyle(isHeading ? PageColor.quietText : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: cell.1, alignment: .leading)
            }
        }
        .padding(.vertical, 8)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(summary.rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).bold()
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in Text(cell.value ?? "") }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement()
                .accessibilityLabel(row.spoken)
                if row.id != summary.rows.last?.id { Divider() }
            }
        }
    }
}
