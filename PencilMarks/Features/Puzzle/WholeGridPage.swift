// The page with every section of the grid. A tap on a section opens it.

import SwiftUI

/// Where the whole grid's sections and category names go. Pure maths.
struct WholeGridLayout: Equatable {
    /// The width of the category names down the side.
    var sideWidth: CGFloat
    /// The height of the category names across the top.
    var headHeight: CGFloat
    /// The side of one section.
    var part: CGFloat
    var isHeadTurned: Bool
    /// Whether squares are large enough to show the marks themselves
    /// instead of "2 of 8".
    var showsMarks: Bool

    /// The narrowest square whose mark can be made out.
    private static let leastSquare: CGFloat = 20
    private static let largestPart: CGFloat = 150

    init(definition: GridDefinition, width: CGFloat, text: BoardTextMeasurer) {
        let columns = CGFloat(max(1, definition.columnCategories.count))
        let sideNames = definition.rowCategories.map { definition.categories[$0].name }
        let headNames = definition.columnCategories.map { definition.categories[$0].name }
        sideWidth = min(width * 0.4, BoardTextFitting.minimalWidth(for: sideNames, lines: 2, text: text) + 10)
        part = max(0, min(Self.largestPart, ((width - sideWidth) / columns).rounded(.down)))
        let widestHead = headNames.map { BoardTextFitting.singleLineWidth(of: $0, text: text) }.max() ?? 0
        isHeadTurned = widestHead > part - 4
        let lines = min(2, max(1, Int((part - 4) / text.lineHeight)))
        headHeight = isHeadTurned ? BoardTextFitting.minimalWidth(for: headNames, lines: lines, text: text) + 10
            : text.lineHeight + 8
        showsMarks = part / CGFloat(max(1, definition.itemCount)) >= Self.leastSquare
    }
}

/// Every section, with its marks or how many matches it has.
struct WholeGridPage: View {
    let session: GridPuzzleSession
    let onClose: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0
    /// What Select opens: the open section until the arrows move on.
    @State private var chosen: GridBlock

    init(session: GridPuzzleSession, onClose: @escaping () -> Void) {
        self.session = session
        self.onClose = onClose
        _chosen = State(initialValue: session.place.section)
    }

    var body: some View {
        let size = min(BoardFonts.largest, 13 * PuzzleText.scale(typeSize))
        let layout = WholeGridLayout(definition: session.definition, width: width, text: BoardFonts.measurer(size: size))
        VStack(alignment: .leading, spacing: 0) {
            Text("Whole Grid")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .padding(.vertical, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(layout.showsMarks ? "Tap a part to work on it."
                        : "Numbers are matches found. Tap a part to work on it.")
                        .fixedSize(horizontal: false, vertical: true)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    if width > 0 { grid(layout, font: BoardFonts.font(size: size, isBold: true)) }
                    found
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .padding(.vertical, 4)
            }
            .scrollBounceBehavior(.basedOnSize)
            controls
            Button("Back to \(session.definition.sectionName(session.place.section))", action: onClose)
                .buttonStyle(PageButtonStyle(kind: .white))
                // Larger, the button would leave little of the grid.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .padding(.vertical, 8)
        }
        .padding(.horizontal, 16)
        .accessibilityAction(.escape, onClose)
    }

    /// Select at the left and the arrows at the right, as on the puzzle screen.
    private var controls: some View {
        HStack(spacing: 12) {
            Button { open(chosen) } label: {
                VStack(spacing: 2) {
                    Text("Select").font(.title3.bold())
                    Text(session.definition.sectionName(chosen))
                        .font(.subheadline)
                        .minimumScaleFactor(0.6)
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(PageColor.solid, in: .rect(cornerRadius: 20))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Select \(session.definition.sectionName(chosen))")
            SectionPad(definition: session.definition, from: chosen, side: Self.pad) { chosen = $0 }
        }
        .frame(height: Self.pad)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.top, 8)
    }

    private static let pad: CGFloat = 116

    private func open(_ section: GridBlock) {
        session.open(section)
        onClose()
    }

    private func grid(_ layout: WholeGridLayout, font: Font) -> some View {
        let definition = session.definition
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Color.clear.frame(width: layout.sideWidth, height: 1)
                ForEach(definition.columnCategories, id: \.self) { category in
                    head(definition.categories[category].name, layout)
                }
            }
            ForEach(definition.rowCategories, id: \.self) { row in
                HStack(spacing: 0) {
                    Text(definition.categories[row].name)
                        .multilineTextAlignment(.trailing)
                        .minimumScaleFactor(0.6)
                        .padding(.trailing, 8)
                        .frame(width: layout.sideWidth, height: layout.part, alignment: .trailing)
                        .accessibilityHidden(true)
                    ForEach(definition.columnCategories, id: \.self) { column in
                        if definition.hasBlock(rowCategory: row, columnCategory: column) {
                            part(GridBlock(rowCategory: row, columnCategory: column), layout)
                        }
                    }
                }
            }
        }
        .font(font)
    }

    private func head(_ name: String, _ layout: WholeGridLayout) -> some View {
        Text(name)
            .minimumScaleFactor(0.6)
            .frame(width: layout.isHeadTurned ? layout.headHeight - 6 : layout.part - 2,
                   height: layout.isHeadTurned ? layout.part : layout.headHeight,
                   alignment: layout.isHeadTurned ? .leading : .center)
            .rotationEffect(.degrees(layout.isHeadTurned ? -90 : 0))
            .frame(width: layout.part, height: layout.headHeight)
            .accessibilityHidden(true)
    }

    private func part(_ section: GridBlock, _ layout: WholeGridLayout) -> some View {
        let isChosen = section == chosen
        let count = session.matchCount(in: section)
        let total = session.definition.itemCount
        return Button { open(section) } label: {
            Group {
                if layout.showsMarks {
                    SectionPicture(session: session, section: section, side: layout.part)
                } else {
                    Text("\(count) of \(total)")
                        .font(.system(size: min(22, 15 * PuzzleText.scale(typeSize)), weight: count > 0 ? .bold : .regular))
                        .foregroundStyle(count > 0 ? Color.primary : PageColor.quietText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(4)
                }
            }
            .frame(width: layout.part, height: layout.part)
            .background(PageColor.card)
            .overlay { Rectangle().stroke(.primary, lineWidth: 1.5) }
            .overlay { if isChosen { Rectangle().inset(by: 1).stroke(PageColor.link, lineWidth: 4) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .zIndex(isChosen ? 1 : 0)
        .accessibilityLabel(session.definition.sectionName(section))
        .accessibilityValue("\(count) of \(total) matches found")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var found: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(session.matchesFound) of \(session.matchesNeeded) matches found").bold()
            if let index = session.clues.firstIndex(where: { $0.id == session.place.clueID }) {
                Text("Clue \(index + 1): \(session.clues[index].text)")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .pageCard()
    }
}

/// One section with its marks, too small to play.
private struct SectionPicture: View {
    let session: GridPuzzleSession
    let section: GridBlock
    let side: CGFloat

    var body: some View {
        let square = side / CGFloat(max(1, session.definition.itemCount))
        let geometry = BoardGeometry(definition: session.definition, rows: [section.rowCategory],
                                     columns: [section.columnCategory], square: CGSize(width: square, height: square))
        let picture = BoardPicture(evaluation: session.evaluation, outlined: nil, flagged: session.flagged)
        Canvas { context, _ in BoardPainter.draw(geometry, picture, in: &context) }
    }
}
