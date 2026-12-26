// The logic grid itself: the staircase of squares a person marks. Shows
// the whole grid where its squares can be a tappable size, and otherwise
// a small overview that opens one block at a time at full size.

import SwiftUI

/// Shows a logic grid and lets the person mark its squares.
struct GridBoardView: View {
    let session: GridPuzzleSession

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The block opened at full size on a narrow screen; nil shows the overview.
    @State private var openBlock: GridBlock?

    /// The largest text size the names around the squares grow to. Past
    /// it the names leave too little of the screen for the squares.
    private static let largestNameSize = DynamicTypeSize.accessibility1
    /// The largest text size of the bar and hint above the board.
    private static let largestBarSize = DynamicTypeSize.accessibility3
    /// Space kept clear around the board.
    private static let margin: CGFloat = 8
    /// The largest square drawn on any screen.
    private static let maxCell: CGFloat = 44
    /// The smallest square a person is asked to tap on a wide and a narrow screen.
    private static let minCellRegular: CGFloat = 30
    private static let minCellCompact: CGFloat = 36

    var body: some View {
        let isCompact = horizontalSizeClass == .compact
        let fonts = BoardFonts(dynamicTypeSize: min(dynamicTypeSize, Self.largestNameSize), isCompact: isCompact)
        GeometryReader { proxy in
            let space = CGSize(width: max(0, proxy.size.width - Self.margin * 2),
                               height: max(0, proxy.size.height - Self.margin * 2))
            let whole = BoardLayoutSolver.solve(wholeGridRequest(space: space, fonts: fonts, isCompact: isCompact))
            if !isCompact || whole.fits(in: space) {
                markableBoard(whole, fonts: fonts)
            } else if let block = openBlock, session.definition.blocks.contains(block) {
                openBlockBoard(block, fonts: fonts)
            } else {
                overview(fonts: fonts)
            }
        }
        .background(Color(uiColor: .secondarySystemBackground))
    }

    // MARK: The three ways the board is shown

    /// A board whose squares are marked by tapping them, scrolling when it
    /// is larger than the space it has.
    private func markableBoard(_ geometry: BoardGeometry, fonts: BoardFonts) -> some View {
        BoardScroller(contentSize: geometry.contentSize, margin: Self.margin) {
            ZStack(alignment: .topLeading) {
                BoardCanvas(session: session, geometry: geometry) { session.cycleMark(at: $0.address) }
                BoardLabelsLayer(definition: session.definition, geometry: geometry, fonts: fonts).equatable()
                BoardAccessibilityLayer(session: session, geometry: geometry)
            }
        }
    }

    /// One block at full size under a bar that names it.
    private func openBlockBoard(_ block: GridBlock, fonts: BoardFonts) -> some View {
        let definition = session.definition
        let blocks = definition.blocks
        let index = blocks.firstIndex(of: block) ?? 0
        return VStack(spacing: 0) {
            BoardFocusBar(rowCategory: categoryName(block.rowCategory),
                          columnCategory: categoryName(block.columnCategory),
                          position: "\(index + 1) of \(blocks.count)",
                          onOverview: { openBlock = nil },
                          onPrevious: { openBlock = blocks[(index + blocks.count - 1) % blocks.count] },
                          onNext: { openBlock = blocks[(index + 1) % blocks.count] })
                .dynamicTypeSize(...Self.largestBarSize)
            GeometryReader { proxy in
                let space = CGSize(width: max(0, proxy.size.width - Self.margin * 2),
                                   height: max(0, proxy.size.height - Self.margin * 2))
                markableBoard(BoardLayoutSolver.solve(BoardLayoutRequest(
                    definition: definition, rowCategories: [block.rowCategory],
                    columnCategories: [block.columnCategory], labelUnit: .item,
                    showsCategoryHeaders: false, available: space,
                    minCell: Self.minCellCompact, maxCell: Self.maxCell,
                    labelText: fonts.labelMeasurer, headerText: fonts.headerMeasurer)), fonts: fonts)
            }
        }
    }

    /// The whole staircase drawn small; tapping a block opens it.
    private func overview(fonts: BoardFonts) -> some View {
        let definition = session.definition
        return VStack(spacing: 0) {
            Text("Tap a block to open it")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .padding(.horizontal, Self.margin)
                .dynamicTypeSize(...Self.largestBarSize)
            GeometryReader { proxy in
                let space = CGSize(width: max(0, proxy.size.width - Self.margin * 2),
                                   height: max(0, proxy.size.height - Self.margin * 2))
                let geometry = BoardLayoutSolver.solve(BoardLayoutRequest(
                    definition: definition, rowCategories: definition.rowCategories,
                    columnCategories: definition.columnCategories, labelUnit: .category,
                    showsCategoryHeaders: false, available: space,
                    minCell: 6, maxCell: 22,
                    labelText: fonts.headerMeasurer, headerText: fonts.headerMeasurer))
                BoardScroller(contentSize: geometry.contentSize, margin: Self.margin) {
                    ZStack(alignment: .topLeading) {
                        BoardCanvas(session: session, geometry: geometry) { openBlock = $0.block }
                        BoardLabelsLayer(definition: definition, geometry: geometry, fonts: fonts).equatable()
                        BoardOverviewAccessibilityLayer(definition: definition, geometry: geometry) { openBlock = $0 }
                    }
                }
            }
        }
    }

    // MARK: Pieces

    private func wholeGridRequest(space: CGSize, fonts: BoardFonts, isCompact: Bool) -> BoardLayoutRequest {
        let definition = session.definition
        return BoardLayoutRequest(
            definition: definition, rowCategories: definition.rowCategories,
            columnCategories: definition.columnCategories, labelUnit: .item,
            showsCategoryHeaders: true, available: space,
            minCell: isCompact ? Self.minCellCompact : Self.minCellRegular, maxCell: Self.maxCell,
            labelText: fonts.labelMeasurer, headerText: fonts.headerMeasurer)
    }

    private func categoryName(_ category: Int) -> String {
        let categories = session.definition.categories
        return categories.indices.contains(category) ? categories[category].name : ""
    }
}

/// Holds a board in the middle of the space it has, and scrolls it both
/// ways when it is larger than that space.
private struct BoardScroller<Content: View>: View {
    let contentSize: CGSize
    let margin: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView([.horizontal, .vertical]) {
                content
                    .frame(width: contentSize.width, height: contentSize.height)
                    .padding(margin)
                    .frame(minWidth: proxy.size.width, minHeight: proxy.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
            // Keep the board from showing through bars and buttons placed around it.
            .clipped()
        }
    }
}
