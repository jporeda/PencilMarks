// The logic grid itself: the staircase of squares a person marks. Shows
// the whole grid where its squares can be a tappable size, and otherwise
// a small overview that opens one block (called a "section" on screen) at
// a time at full size.

import SwiftUI

/// Shows a logic grid and lets the person mark its squares.
struct GridBoardView: View {
    let session: GridPuzzleSession

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The block opened at full size on a narrow screen; nil shows the overview.
    @State private var openBlock: GridBlock?
    /// The square undo or redo last changed, to be brought into view.
    @State private var reveal: BoardRevealRequest?

    /// The largest text size the names around the squares grow to. Past
    /// it the names leave too little of the screen for the squares.
    private static let largestNameSize = DynamicTypeSize.accessibility1
    /// The largest text size of the bar and hint above the board.
    private static let largestBarSize = DynamicTypeSize.accessibility3
    /// Space kept clear around the board on a wide and a narrow screen.
    /// Narrow screens keep less, so the squares can be larger.
    private static let marginRegular: CGFloat = 8
    private static let marginCompact: CGFloat = 4
    /// The largest square drawn on any screen.
    private static let maxCell: CGFloat = 44
    /// The smallest square a person is asked to tap on a wide and a narrow screen.
    private static let minCellRegular: CGFloat = 30
    private static let minCellCompact: CGFloat = 36

    var body: some View {
        let isCompact = horizontalSizeClass == .compact
        let fonts = BoardFonts(dynamicTypeSize: min(dynamicTypeSize, Self.largestNameSize), isCompact: isCompact)
        let margin = isCompact ? Self.marginCompact : Self.marginRegular
        GeometryReader { proxy in
            let space = Self.space(in: proxy.size, margin: margin)
            let whole = BoardLayoutSolver.solve(wholeGridRequest(space: space, fonts: fonts, isCompact: isCompact))
            if !isCompact || whole.fits(in: space) {
                markableBoard(whole, fonts: fonts, margin: margin)
            } else if let block = openBlock, session.definition.blocks.contains(block) {
                openBlockBoard(block, fonts: fonts, margin: margin)
            } else {
                overview(fonts: fonts, margin: margin)
            }
        }
        .background(Color(uiColor: .secondarySystemBackground))
        .onChange(of: session.work) { old, new in
            guard let address = BoardReveal.squareChangedByUndoOrRedo(from: old, to: new) else { return }
            showSquare(at: address)
        }
    }

    /// Brings a square that undo or redo changed into view: opens its
    /// block when another block is open, and asks the board to scroll to it.
    private func showSquare(at address: CellAddress) {
        reveal = BoardRevealRequest(address: address, serial: (reveal?.serial ?? 0) + 1)
        let categories: Set<Int> = [address.a.category, address.b.category]
        guard let open = openBlock,
              let block = session.definition.blocks.first(where: { Set([$0.rowCategory, $0.columnCategory]) == categories }),
              block != open else { return }
        openBlock = block
    }

    /// Opens a block the person chose (nil for the overview). Forgets the
    /// last undone square, so the newly shown board starts unscrolled.
    private func open(_ block: GridBlock?) {
        reveal = nil
        openBlock = block
    }

    /// The room a board has inside a space, once the margin around it is taken off.
    private static func space(in size: CGSize, margin: CGFloat) -> CGSize {
        CGSize(width: max(0, size.width - margin * 2), height: max(0, size.height - margin * 2))
    }

    // MARK: The three ways the board is shown

    /// A board whose squares are marked by tapping them, scrolling under
    /// its names when it is larger than the space it has.
    private func markableBoard(_ geometry: BoardGeometry, fonts: BoardFonts, margin: CGFloat) -> some View {
        BoardScroller(session: session, geometry: geometry, fonts: fonts, margin: margin, reveal: reveal,
                      onTap: { session.cycleMark(at: $0.address) }) {
            BoardAccessibilityLayer(session: session, geometry: geometry)
        }
    }

    /// One block at full size under a bar that names it.
    private func openBlockBoard(_ block: GridBlock, fonts: BoardFonts, margin: CGFloat) -> some View {
        let definition = session.definition
        let blocks = definition.blocks
        let index = blocks.firstIndex(of: block) ?? 0
        return VStack(spacing: 0) {
            BoardFocusBar(rowCategory: categoryName(block.rowCategory),
                          columnCategory: categoryName(block.columnCategory),
                          position: BoardDescriptions.sectionPosition(index: index, count: blocks.count),
                          onOverview: { open(nil) },
                          onPrevious: { open(blocks[(index + blocks.count - 1) % blocks.count]) },
                          onNext: { open(blocks[(index + 1) % blocks.count]) })
                .dynamicTypeSize(...Self.largestBarSize)
            GeometryReader { proxy in
                markableBoard(BoardLayoutSolver.solve(BoardLayoutRequest(
                    definition: definition, rowCategories: [block.rowCategory],
                    columnCategories: [block.columnCategory], labelUnit: .item,
                    showsCategoryHeaders: false, available: Self.space(in: proxy.size, margin: margin),
                    minCell: Self.minCellCompact, maxCell: Self.maxCell,
                    labelText: fonts.labelMeasurer, headerText: fonts.headerMeasurer)), fonts: fonts, margin: margin)
                    // A newly opened block starts unscrolled.
                    .id(block)
            }
        }
    }

    /// The whole staircase drawn small; tapping a block opens it.
    private func overview(fonts: BoardFonts, margin: CGFloat) -> some View {
        let definition = session.definition
        return VStack(spacing: 0) {
            Text("Tap a section to open it")
                .font(.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .padding(.horizontal, 12)
                .dynamicTypeSize(...Self.largestBarSize)
            GeometryReader { proxy in
                let geometry = BoardLayoutSolver.solve(BoardLayoutRequest(
                    definition: definition, rowCategories: definition.rowCategories,
                    columnCategories: definition.columnCategories, labelUnit: .category,
                    showsCategoryHeaders: false, available: Self.space(in: proxy.size, margin: margin),
                    minCell: 6, maxCell: 22,
                    labelText: fonts.headerMeasurer, headerText: fonts.headerMeasurer))
                BoardScroller(session: session, geometry: geometry, fonts: fonts, margin: margin, reveal: reveal,
                              onTap: { open($0.block) }) {
                    BoardOverviewAccessibilityLayer(definition: definition, geometry: geometry) { open($0) }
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
