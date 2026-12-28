// The sections of the whole grid as buttons, while one is chosen to zoom in on.

import SwiftUI

/// Lies over the whole grid, with a button on every section. A grid that
/// slides is drawn again, small enough for all of them to be in view.
struct SectionChooser: View {
    let session: GridPuzzleSession
    /// The grid's own sizes, or those with every section in view.
    let layout: LabeledGridLayout
    /// The grid is drawn here too, and not only its buttons.
    let isRedrawn: Bool
    /// Names or icons are beside the grid.
    let hasNames: Bool
    /// The titles are buttons, which are off now.
    let hasTitleButtons: Bool
    let choice: SectionChoice
    let onOpen: (GridBlock) -> Void

    @State private var isInPlace = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let geometry = layout.geometry(of: session.definition)
        let targets = SectionTargets(geometry: geometry, squares: CGPoint(x: layout.left, y: layout.head),
                                     titleBand: layout.titleBand, hasNames: hasNames, hasTitleButtons: hasTitleButtons)
        let marked = marked(in: geometry)
        let isLarge = !isRedrawn || reduceMotion || isInPlace
        GeometryReader { proxy in
            let origin = proxy.frame(in: .named(SectionChoice.space)).origin
            ZStack(alignment: .topLeading) {
                if isRedrawn { grid(geometry) }
                ForEach(geometry.blocks, id: \.self) { section in
                    if let frame = targets.button(of: section) {
                        SectionTile(section: section, names: names(of: section), size: frame.size, choice: choice)
                            .offset(x: frame.minX, y: frame.minY)
                            .accessibilityElement()
                            .accessibilityLabel("\(session.definition.sectionName(section)), \(marked[section] ?? 0) of "
                                + "\(geometry.itemCount * geometry.itemCount) squares marked")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { open(section, at: nil) }
                    }
                }
            }
            .scaleEffect(isLarge ? 1 : 1.6, anchor: .topLeading)
            .opacity(isLarge ? 1 : 0.3)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(tap(targets, origin: origin))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Choose a section")
        .onAppear { withAnimation(.easeOut(duration: 0.2)) { isInPlace = true } }
    }

    /// One gesture for all, so that a tap just beside a section counts too.
    private func tap(_ targets: SectionTargets, origin: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                var pressed: GridBlock?
                if !SectionTargets.isDrag(from: value.startLocation, to: value.location),
                   case let .section(section) = targets.target(at: value.startLocation) { pressed = section }
                if choice.pressed != pressed { choice.pressed = pressed }
            }
            .onEnded { value in
                choice.pressed = nil
                guard choice.isOn, !SectionTargets.isDrag(from: value.startLocation, to: value.location) else { return }
                let point = CGPoint(x: origin.x + value.location.x, y: origin.y + value.location.y)
                switch targets.target(at: value.startLocation) {
                case let .section(section): open(section, at: point)
                case .name: choice.cancel(at: point)
                case .nothing: choice.miss()
                }
            }
    }

    private func open(_ section: GridBlock, at point: CGPoint?) {
        choice.choose(at: point)
        onOpen(section)
    }

    private func grid(_ geometry: BoardGeometry) -> some View {
        let picture = BoardPicture(evaluation: session.evaluation, outlined: nil, flagged: session.flagged)
        return ZStack(alignment: .topLeading) {
            ForEach([BoardNames.Edge.top, .side], id: \.self) { edge in
                LabeledGridBand(session: session, edge: edge, labels: .none, icons: [:], letters: [:], layout: layout,
                                length: edge == .top ? layout.squares.width : layout.squares.height, scroll: BoardScrollState(),
                                touch: BoardTouch(), lit: choice.pressed.map { [$0.rowCategory, $0.columnCategory] } ?? [], onName: { _ in }, onTitle: { _ in })
                    .offset(x: edge == .top ? layout.left : 0, y: edge == .side ? layout.head : 0)
            }
            Canvas { context, _ in
                context.translateBy(x: BoardSquares.bleed, y: BoardSquares.bleed)
                BoardPainter.draw(geometry, picture, in: &context)
            }
            .padding(-BoardSquares.bleed)
            .frame(width: geometry.size.width, height: geometry.size.height)
            .offset(x: layout.left, y: layout.head)
        }
        .accessibilityHidden(true)
    }

    private func names(of section: GridBlock) -> [String] {
        [section.rowCategory, section.columnCategory].map { session.definition.categories[$0].name }
    }

    /// How many squares of each section show a mark.
    private func marked(in geometry: BoardGeometry) -> [GridBlock: Int] {
        var count: [GridBlock: Int] = [:]
        for (square, mark) in session.evaluation.cells where mark.mark != .blank {
            if let section = geometry.hit(for: square)?.block { count[section, default: 0] += 1 }
        }
        return count
    }
}

/// One section as a button with its two categories.
struct SectionTile: View {
    let section: GridBlock
    let names: [String]
    let size: CGSize
    let choice: SectionChoice

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11)
        let words = SectionWords(names, tile: size.width)
        VStack(spacing: 1) {
            ForEach(names.indices, id: \.self) { index in
                Text(names[index]).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(Font(words.font))
        .multilineTextAlignment(.center)
        .foregroundStyle(PageColor.shownText)
        .padding(.horizontal, SectionWords.padding)
        .padding(.vertical, 4)
        .background(PageColor.card, in: .rect(cornerRadius: 9))
        .frame(width: size.width, height: size.height)
        .background {
            shape.fill(PageColor.link.opacity(choice.pressed == section ? 0.75 : 0.16))
                .phaseAnimator([false, true, false, true, false], trigger: choice.misses) { tint, isBright in
                    tint.overlay { shape.fill(PageColor.link.opacity(isBright ? 0.5 : 0)) }
                } animation: { _ in .linear(duration: 0.17) }
        }
        .overlay { shape.strokeBorder(PageColor.link, lineWidth: 3) }
    }
}

/// The letters of a section's two names: as large as every word of them allows on one
/// line, over the tile's edge if need be, and narrow ones only where the usual are too small to read.
struct SectionWords {
    let font: UIFont
    /// The room for the words.
    let width: CGFloat

    /// The space at each side of the words, on their card.
    static let padding: CGFloat = 3
    /// The least that shows of the tile at each side of the card.
    private static let around: CGFloat = 2
    private static let largest: CGFloat = 13
    private static let least: CGFloat = 11
    private static let leastNarrow: CGFloat = 8

    init(_ names: [String], tile: CGFloat) {
        let room = tile - (Self.padding + Self.around) * 2
        let words = names.flatMap(BoardTextFitting.words)
        func first(_ width: UIFont.Width, from size: CGFloat, to least: CGFloat) -> UIFont? {
            stride(from: size, through: least, by: -0.5).lazy.map { .systemFont(ofSize: $0, weight: .bold, width: width) }
                .first { font in words.allSatisfy { ($0 as NSString).size(withAttributes: [.font: font]).width <= room } }
        }
        self.width = room
        font = first(.standard, from: Self.largest, to: Self.least)
            ?? first(.condensed, from: Self.least + 1, to: Self.leastNarrow)
            ?? .systemFont(ofSize: Self.leastNarrow, weight: .bold, width: .condensed)
    }
}
