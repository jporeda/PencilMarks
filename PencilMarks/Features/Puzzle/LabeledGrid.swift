// The whole grid under the finger, played like one section.

import SwiftUI

/// Every section, marked the same way as one, and always all in view.
///
/// It takes touches and speaks to VoiceOver, always where the grid ends up. `GridPicture` draws the grid and
/// moves there, so no touch is lost on the way.
struct LabeledGrid: View {
    let session: GridPuzzleSession
    let layout: LabeledGridLayout
    let touch: BoardTouch
    /// A section is being chosen, for which `SectionChooser` lies over this.
    let isChoosing: Bool
    let nextUndo: UndoPreview
    /// Called with a name the person tapped.
    let onName: (ItemRef) -> Void
    /// Called with a category whose title the person tapped, which they can when there are no names or icons.
    let onTitle: (Int) -> Void

    /// The squares never move under the names.
    @State private var scroll = BoardScrollState()
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        ZStack(alignment: .topLeading) {
            if layout.labels == .titles {
                LabeledGridTitleButtons(definition: session.definition, layout: layout, onTitle: onTitle)
            }
            if layout.labels.hasItems {
                names(.top).offset(x: layout.left, y: layout.titleBand)
                names(.side).offset(x: layout.titleBand, y: layout.head)
            }
            squares.offset(x: layout.left, y: layout.head)
        }
        .frame(width: layout.left + layout.squares.width, height: layout.head + layout.squares.height, alignment: .topLeading)
        .allowsHitTesting(!isChoosing)
        // Not hidden as a whole: that would make it one element, which also covers the buttons in its empty corner.
        .environment(\.areControlsOff, isChoosing || isOff)
        .onChange(of: session.place.square) { _, square in follow(square) }
    }

    private func names(_ edge: NameLean.Edge) -> some View {
        let isTop = edge == .top
        return GridNameButtons(session: session, edge: edge, categories: isTop ? session.definition.columnCategories : session.definition.rowCategories,
                               square: isTop ? layout.square : layout.row, length: isTop ? layout.squares.width : layout.squares.height, band: isTop ? layout.band.top : layout.band.side,
                               strip: NameStrip(edge: edge, lean: isTop ? layout.lean : layout.sideLean, straight: layout.iconBand),
                               scroll: scroll, onName: onName)
    }

    private var squares: some View {
        BoardSquares(session: session, geometry: layout.geometry(of: session.definition), touch: touch, tool: nil, scrolling: [], nextUndo: nextUndo)
    }

    /// Makes the section of the square last marked the open one, so that it stays open when Zoom leaves the whole grid.
    private func follow(_ square: CellAddress?) {
        guard let square, let section = session.definition.section(of: square), section != session.place.section else { return }
        session.open(section)
    }
}

/// Opens a category from anywhere along the band beside its sections, as the band is thin.
private struct LabeledGridTitleButtons: View {
    let definition: GridDefinition
    let layout: LabeledGridLayout
    let onTitle: (Int) -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        ForEach(Array(definition.columnCategories.enumerated()), id: \.element) { index, category in button(category, at: index, isTop: true) }
        ForEach(Array(definition.rowCategories.enumerated()), id: \.element) { index, category in button(category, at: index, isTop: false) }
    }

    private func button(_ category: Int, at index: Int, isTop: Bool) -> some View {
        let long = isTop ? layout.part.width : layout.part.height, start = long * CGFloat(index)
        return Button { onTitle(category) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(TitleButtonStyle())
            .disabled(isOff)
            .frame(width: isTop ? long : layout.left, height: isTop ? layout.head : long)
            .offset(x: isTop ? layout.left + start : 0, y: isTop ? 0 : layout.head + start)
            .accessibilityLabel(definition.categories[category].name)
            .accessibilityHint("Shows this category")
            .accessibilityHidden(isOff)
    }
}

/// Tints the band beside a section while its title is pressed.
private struct TitleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(BoardColor.pressedName.opacity(configuration.isPressed ? 1 : 0), in: .rect(cornerRadius: Corner.gridTitle))
    }
}
