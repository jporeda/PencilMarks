// The sections of the whole grid as buttons, while one is chosen to zoom in on.

import SwiftUI

/// Lies over the whole grid, with a button on every section. The picture under it shows them all, also of a grid that slides.
struct SectionChooser: View {
    let session: GridPuzzleSession
    /// The grid's own sizes, or those with every section in view.
    let layout: LabeledGridLayout
    let choice: SectionChoice
    let onOpen: (GridBlock) -> Void

    /// The grid's titles are buttons, which are off now.
    let hasTitleButtons: Bool

    var body: some View {
        let geometry = layout.geometry(of: session.definition)
        let targets = SectionTargets(geometry: geometry, squares: CGPoint(x: layout.left, y: layout.head),
                                     titleBand: layout.titleBand, hasNames: layout.labels.hasItems, hasTitleButtons: hasTitleButtons,
                                     slope: layout.lean?.slope ?? 0, sideSlope: layout.sideLean?.slope ?? 0, straight: layout.iconBand)
        let marked = marked(in: geometry)
        GeometryReader { proxy in
            let origin = proxy.frame(in: .named(SectionChoice.space)).origin
            ZStack(alignment: .topLeading) {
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
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(tap(targets, origin: origin))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Choose a section")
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
        let shape = RoundedRectangle(cornerRadius: Corner.sectionTile)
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
        .background(PageColor.card, in: .rect(cornerRadius: Corner.sectionNames))
        .frame(width: size.width, height: size.height)
        .background {
            shape.fill(choice.pressed == section ? BoardColor.pressedSection : BoardColor.section)
                .phaseAnimator([false, true, false, true, false], trigger: choice.misses) { tint, isBright in
                    tint.overlay { shape.fill(BoardColor.blinkingSection.opacity(isBright ? 1 : 0)) }
                } animation: { _ in .linear(duration: Timing.ZoomMissed.halfABlink) }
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
