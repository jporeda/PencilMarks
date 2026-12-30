// Everything of the grid that is drawn, in both views and between them: squares, titles, names and icons.

import SwiftUI

/// The grid as it is at one moment. There is one for one section and for the whole grid, so that going from one to
/// the other is a movement and not a change of pictures. It takes no touches and says nothing: `GridBoard`,
/// `LabeledGrid` and `SectionChooser` lie over it for that, at once where everything ends up.
struct GridPicture: View, @MainActor Animatable {
    let session: GridPuzzleSession
    let icons: PuzzleIcons
    let looks: GridLooks
    var moment: GridMoment
    /// The same at rest, to know whether it moves.
    let rest: GridMoment
    let openSides: Axis.Set
    /// The open section has a blue outline.
    let outlinesOpen: Bool
    /// The categories whose titles are lit, because their section is under the finger.
    var lit: Set<Int> = []
    let touch: BoardTouch
    let nextUndo: UndoPreview

    var animatableData: GridMoment.Numbers {
        get { moment.numbers }
        set { moment.numbers = newValue }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if moment.titleShare > 0 {
                GridPictureTitles(definition: session.definition, looks: looks, moment: moment, isMoving: moment != rest, lit: lit)
                    .opacity(moment.titleShare)
            }
            if moment.nameShare > 0 || moment.iconShares.side > 0 || moment.iconShares.top > 0 {
                names(.top)
                names(.side)
            }
            squares.offset(x: moment.left, y: moment.head)
        }
        // Everything in it moves by the numbers alone.
        .transaction { $0.animation = nil }
        .offset(x: moment.origin.x, y: moment.origin.y)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func names(_ edge: NameLean.Edge) -> some View {
        GridPictureNames(session: session, edge: edge, icons: icons, looks: looks, moment: moment, touch: touch)
    }

    /// Only the squares in view are drawn, sharp at every moment.
    private var squares: some View {
        // Read here, not in the Canvas closure, so a change redraws this view.
        // While Undo waits only its red outlines show.
        let picture = BoardPicture(evaluation: session.evaluation, outlined: nextUndo.isReady ? nil : session.place.square, flagged: session.flagged)
        let geometry = moment.geometry(of: session.definition), slid = moment.slid, bleed = BoardSquares.bleed
        let view = CGSize(width: max(0, moment.view.width), height: max(0, moment.view.height))
        return ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                context.translateBy(x: bleed - slid.x, y: bleed - slid.y)
                BoardPainter.draw(geometry, picture, in: &context, visible: CGRect(origin: slid, size: view).insetBy(dx: 1, dy: 1))
            }
            .frame(width: view.width + bleed * 2, height: view.height + bleed * 2)
            .offset(x: -bleed, y: -bleed)
            ZStack(alignment: .topLeading) {
                if outlinesOpen, let frame = geometry.frame(of: session.place.section) {
                    Rectangle().stroke(PageColor.link, lineWidth: 3)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                }
                UndoPreviewOutlines(geometry: geometry, nextUndo: nextUndo)
            }
            .offset(x: -slid.x, y: -slid.y)
            if !openSides.isEmpty { HeldEdges(scrolling: openSides).stroke(.primary, lineWidth: BoardPainter.thickLine) }
        }
        .frame(width: view.width, height: view.height, alignment: .topLeading)
        .clipShape(Rectangle().inset(by: -moment.bleed))
    }
}

/// The categories' names over and beside their sections. The side's are turned and read upward.
struct GridPictureTitles: View {
    let definition: GridDefinition
    let looks: GridLooks
    let moment: GridMoment
    let isMoving: Bool
    let lit: Set<Int>

    var body: some View {
        // Two looks with as many lines are one title that changes its size.
        let isOne = looks.pair[0].title?.lines == looks.pair[1].title?.lines
        ZStack(alignment: .topLeading) {
            ForEach(isOne ? [looks.turn] : [0, 1], id: \.self) { index in
                if let look = looks.pair[index].title {
                    ForEach([NameLean.Edge.top, .side], id: \.self) { edge in
                        let categories = edge == .top ? definition.columnCategories : definition.rowCategories
                        ForEach(Array(categories.enumerated()), id: \.element) { place, category in title(category, look, at: place, edge) }
                    }
                    .opacity(isOne ? 1 : index == 1 ? moment.turn : 1 - moment.turn)
                }
            }
        }
    }

    private func title(_ category: Int, _ look: GridLook.Title, at index: Int, _ edge: NameLean.Edge) -> some View {
        let isTop = edge == .top
        let place = TitlePlace(at: index, name: definition.categories[category].name, look: look, isTop: isTop, moment: moment, count: definition.itemCount)
        return GridTitle(name: definition.categories[category].name, look: look, width: place.width, isLit: lit.contains(category))
            .equatable()
            .scaleEffect(moment.titleLetters / look.letters)
            .rotationEffect(.degrees(isTop ? 0 : -90))
            .opacity(place.opacity(isMoving: isMoving))
            .position(place.middle)
    }
}

/// Where a title is and how much of it shows. Pure maths.
struct TitlePlace {
    let middle: CGPoint
    let width: CGFloat
    private let spare: CGFloat

    init(at index: Int, name: String, look: GridLook.Title, isTop: Bool, moment: GridMoment, count: Int) {
        let part = (isTop ? moment.square.width : moment.square.height) * CGFloat(count)
        let slid = isTop ? moment.slid.x : moment.slid.y, room = isTop ? moment.view.width : moment.view.height
        width = BoardTextFitting.minimalWidth(for: [name], lines: look.lines, text: BoardFonts.measurer(size: look.letters)) + 4
        let long = min(width * moment.titleLetters / look.letters, part)
        let along = LabeledGridLayout.titleMiddle(at: index, part: part, length: long, offset: slid, room: room)
        // Its inner edge stays at the names while its room opens.
        middle = isTop ? CGPoint(x: moment.left + along, y: moment.titles.top - moment.titleHeight / 2)
            : CGPoint(x: moment.titles.side - moment.titleHeight / 2, y: moment.head + along)
        let start = part * CGFloat(index) - slid
        spare = min(start + part, room) - max(start, 0) - (long - 1)
    }

    /// A title is never cut off: it goes when its section has nearly gone. On the way it fades.
    func opacity(isMoving: Bool) -> CGFloat { isMoving ? min(1, max(0, spare / 12)) : spare >= 0 ? 1 : 0 }
}

/// A title's words, drawn once and only moved while the grid moves.
private struct GridTitle: View, Equatable {
    let name: String
    let look: GridLook.Title
    let width: CGFloat
    let isLit: Bool

    var body: some View {
        Text(name)
            .font(BoardFonts.font(size: look.letters, isBold: true))
            .lineLimit(look.lines)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.5)
            .frame(width: width, height: look.height)
            .foregroundStyle(isLit ? PageColor.card : .primary)
            .background { if isLit { RoundedRectangle(cornerRadius: Corner.gridTitle).fill(PageColor.link) } }
    }
}
