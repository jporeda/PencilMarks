// How far the whole grid has slid, and which square stays at its top left when its size changes.

import CoreGraphics

/// Kept while one section shows, to come back to.
@MainActor
final class WholeGridScroll {
    let state = BoardScrollState()
    /// The layout the squares have slid for.
    private var layout: LabeledGridLayout?
    /// The square at the top left when the layout last changed, and how far that slid the
    /// squares. The way round through all labels ends where it began.
    private var kept: (first: CGPoint, offset: CGPoint)?

    /// How far the squares have slid. Right after a change of the layout it is how far they will slide for it.
    func offset(in layout: LabeledGridLayout, view: CGSize) -> CGPoint {
        guard let old = self.layout, old != layout else { return state.offset }
        return place(in: layout, view: view, after: old).offset
    }

    /// Goes to another layout, with the same square at the top left. Returns where the squares have to slide to.
    func change(to layout: LabeledGridLayout, view: CGSize) -> CGPoint {
        defer { self.layout = layout }
        guard let old = self.layout, old != layout else { return state.offset }
        let next = place(in: layout, view: view, after: old)
        kept = next
        state.place(at: next.offset)
        return next.offset
    }

    /// Before the whole grid comes back: to where it was, or to the open section when little of that was in view.
    func comeBack(to section: GridBlock, in layout: LabeledGridLayout, view: CGSize, of definition: GridDefinition) {
        _ = change(to: layout, view: view)
        guard let frame = layout.geometry(of: definition).frame(of: section) else { return }
        let offset = LabeledGridLayout.offset(returningTo: frame, in: view, of: layout.squares, from: state.offset)
        state.place(at: layout.slides(in: view) ? layout.wholeSquares(offset) : .zero)
    }

    private func place(in layout: LabeledGridLayout, view: CGSize, after old: LabeledGridLayout) -> (first: CGPoint, offset: CGPoint) {
        let first = kept.flatMap { $0.offset == state.offset ? $0.first : nil } ?? old.firstSquare(at: state.offset)
        return (first, layout.slides(in: view) ? layout.wholeSquares(layout.offset(ofFirst: first, view: view)) : .zero)
    }
}
