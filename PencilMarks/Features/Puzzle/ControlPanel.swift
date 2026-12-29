// The controls at the bottom of the puzzle screen, in reach of a thumb: two
// rows of buttons, with the arrows to the other sections at the right.

import SwiftUI

/// The buttons and the arrows in two rows, which is the largest they can be.
/// The arrows are placed like those of a keyboard; a puzzle played whole has
/// none, and nothing to zoom out to. What is used least is in the grid's corner. One
/// place in each row is empty, and keeps its size, until the owner gives it a use.
struct ControlPanel: View {
    let session: GridPuzzleSession
    let height: CGFloat
    let isWholeGrid: Bool
    /// The whole grid shows in place of one section, so Zoom goes back to the open one.
    let isZoomShown: Bool
    /// Highlight is here where the grid's corner has no room for it.
    let hasHighlight: Bool
    let undone: UndoNotice
    @Binding var tab: PuzzleTab
    /// The section's category names; nil for a whole grid, which always has them.
    let titles: TitlesButton.Titles?
    /// Goes to the whole grid, or from it to the open section.
    let onWholeGrid: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let columns = isWholeGrid ? 4 : 6
            let place = ControlPanelMetrics.place(width: proxy.size.width, columns: columns)
            VStack(spacing: ControlPanelMetrics.gap) {
                HStack(spacing: ControlPanelMetrics.gap) {
                    Group {
                        PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
                        PartButton(part: .matches, symbol: "tablecells", tab: $tab)
                        PartButton(part: .notes, symbol: "note.text", tab: $tab)
                        empty
                        if !isWholeGrid {
                            arrow(.up)
                            if isZoomShown { ZoomButton(session: session, action: onWholeGrid) } else { wholeGrid }
                        }
                    }
                    .frame(width: place)
                }
                HStack(spacing: ControlPanelMetrics.gap) {
                    marking.frame(width: isWholeGrid ? proxy.size.width : place * 3 + ControlPanelMetrics.gap * 2)
                    if !isWholeGrid { ForEach([SectionDirection.left, .down, .right], id: \.self) { arrow($0).frame(width: place) } }
                }
            }
            .environment(\.smallWords, SmallWords(buttons: WholeGridCorner.Control.allCases.map { ($0, place) }))
        }
        .frame(height: height)
        .padding(.horizontal, ControlPanelMetrics.margin)
    }

    /// What marks the grid and what shows in it, sharing the row beside the arrows.
    private var marking: some View {
        GeometryReader { proxy in
            let count = 2 + (titles == nil ? 0 : 1) + (hasHighlight ? 1 : 0) + (isWholeGrid ? 1 : 0)
            let place = ControlPanelMetrics.place(width: proxy.size.width, columns: count)
            let words = SmallWords(buttons: [.labels, .undo, .highlight].map { ($0, place) }, leastRead: 0)
            let size = CGSize(width: place, height: proxy.size.height)
            ZStack(alignment: .topLeading) {
                RowSlot(index: 0, count: count, size: size, words: .own(.tool, width: place)) {
                    ToolMenu(session: session, isLarge: false)
                }
                // With sections it is in their bar.
                if isWholeGrid {
                    RowSlot(index: 1, count: count, size: size, words: words) { UndoButton(session: session, undone: undone) }
                }
                if let titles {
                    RowSlot(index: count - (hasHighlight ? 2 : 1), count: count, size: size, words: words) { TitlesButton(titles: titles) }
                }
                if hasHighlight {
                    RowSlot(index: count - 1, count: count, size: size, words: words) { HighlightButton(session: session, isLarge: false) }
                }
            }
        }
    }

    /// A place without a button.
    private var empty: some View { Color.clear.accessibilityHidden(true) }

    private func arrow(_ direction: SectionDirection) -> some View {
        SectionArrow(direction: direction, definition: session.definition, from: session.place.section, onMove: session.open)
    }

    private var wholeGrid: some View {
        Button(action: onWholeGrid) {
            ControlLabel(title: "Whole Grid", symbol: "square.grid.3x3", isLarge: false)
                .foregroundStyle(PageColor.link)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(ControlButtonStyle())
        .accessibilityHint("Shows every section")
    }
}

/// One of the places beside the arrows. The buttons there move when Highlight comes from the grid's corner or goes there.
private struct RowSlot<Content: View>: View {
    let index: Int
    /// How many places there are.
    let count: Int
    let size: CGSize
    let words: SmallWords
    @ViewBuilder let content: () -> Content

    var body: some View {
        MovingSlot(CGRect(origin: CGPoint(x: (size.width + ControlPanelMetrics.gap) * CGFloat(index), y: 0), size: size), words: words) { _ in content() }
            .modifier(MovesWithGrid(value: count))
            .fadesWithGrid()
    }
}

/// Shows or hides the names of a section's two categories at its edges.
struct TitlesButton: View {
    struct Titles {
        let areShown: Bool
        /// False when they are wanted but would make the squares slide.
        let haveRoom: Bool
        let onToggle: () -> Void
    }

    let titles: Titles

    var body: some View {
        Button(action: titles.onToggle) {
            ControlLabel(title: "Titles", symbol: "textformat", isLarge: false)
                .foregroundStyle(titles.areShown ? PageColor.shownText : titles.haveRoom ? PageColor.link : PageColor.quietText)
                .controlBackground(titles.areShown ? PageColor.shown : PageColor.card, isLarge: false)
        }
        .buttonStyle(ControlButtonStyle())
        .disabled(!titles.haveRoom)
        .accessibilityLabel("Category Titles")
        .accessibilityInputLabels(["Titles", "Category Titles"])
        .accessibilityAddTraits(titles.areShown ? .isSelected : [])
        .accessibilityHint(titles.haveRoom ? "Shows or hides the categories beside the grid" : "There is no room for them beside this grid")
    }
}

/// Goes from the whole grid to the open section, where larger text leaves no room to choose one.
struct ZoomButton: View {
    let session: GridPuzzleSession
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ControlLabel(title: "Zoom", symbol: "plus.magnifyingglass", isLarge: false)
                .foregroundStyle(PageColor.link)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(ControlButtonStyle())
        .accessibilityLabel("Zoom in on \(session.definition.sectionName(session.place.section))")
        .accessibilityInputLabels(["Zoom"])
        .accessibilityHint("Shows only this section")
    }
}

/// Shows a part in the box at the top. The one that shows is pale blue;
/// solid blue is for what taps do.
struct PartButton: View {
    let part: PuzzleTab
    let symbol: String
    @Binding var tab: PuzzleTab

    var body: some View {
        let isShown = tab == part
        Button { tab = part } label: {
            ControlLabel(title: part.rawValue, symbol: symbol, isLarge: false)
                .foregroundStyle(isShown ? PageColor.shownText : PageColor.link)
                .controlBackground(isShown ? PageColor.shown : PageColor.card, isLarge: false)
        }
        .buttonStyle(ControlButtonStyle())
        .accessibilityAddTraits(isShown ? .isSelected : [])
        .accessibilityHint("Shows them above the grid")
    }
}

/// The spaces in the panel.
enum ControlPanelMetrics {
    static let gap: CGFloat = 4
    static let margin: CGFloat = 8

    /// The width of one button, with so many in a row.
    static func place(width: CGFloat, columns: Int) -> CGFloat {
        max(0, (width - gap * CGFloat(columns - 1)) / CGFloat(columns))
    }
}
