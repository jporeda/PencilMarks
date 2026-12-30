// The controls at the bottom of the puzzle screen, in reach of a thumb: two
// rows of buttons, with the arrows to the other sections at the right.

import SwiftUI

/// Two rows of buttons, with the arrows in all of the right half beside one section. A puzzle
/// played whole has no arrows. On the whole grid at larger text sizes Zoom is among them. One place in
/// the first row is empty, and keeps its size, where there is no large pad of arrows.
struct ControlPanel: View {
    enum Kind { case section, wholePuzzle, wholeGrid }

    let session: GridPuzzleSession
    let height: CGFloat
    let kind: Kind
    let nextUndo: UndoPreview
    @Binding var tab: PuzzleTab
    let onMatches: () -> Void
    /// The section's category names; nil for a whole grid, which always has them.
    let titles: TitlesButton.Titles?
    /// Goes from the whole grid to the open section.
    let onZoom: () -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        GeometryReader { proxy in
            let place = ControlPanelMetrics.place(width: proxy.size.width, columns: kind == .wholePuzzle ? 4 : 6)
            HStack(spacing: ControlPanelMetrics.gap) {
                VStack(spacing: ControlPanelMetrics.gap) {
                    HStack(spacing: ControlPanelMetrics.gap) {
                        PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
                        MatchesButton(action: onMatches)
                        PartButton(part: .notes, symbol: "note.text", tab: $tab)
                        if kind == .wholePuzzle { Color.clear.accessibilityHidden(true) }
                    }
                    .disabled(isOff)
                    // Undo stays on while it waits for its second tap.
                    HStack(spacing: ControlPanelMetrics.gap) { marking }
                }
                if kind != .wholePuzzle { arrows.disabled(isOff).frame(width: place * 3 + ControlPanelMetrics.gap * 2) }
            }
            .environment(\.smallWords, SmallWords(words: words, width: place))
        }
        .frame(height: height)
        .padding(.horizontal, ControlPanelMetrics.margin)
    }

    private var words: [String] {
        PuzzleTab.allCases.map(\.rawValue) + [MatchesButton.word, "Highlight", "Undo"] + (kind == .section ? ["Titles"] : ["Everything"])
    }

    /// What marks the grid and what shows in it. Every tap on one section goes from blank to cross to match, so
    /// only the others choose what taps do.
    @ViewBuilder
    private var marking: some View {
        if kind == .section {
            HighlightButton(session: session, isLarge: false).disabled(isOff)
            UndoButton(session: session, nextUndo: nextUndo)
            if let titles { TitlesButton(titles: titles).disabled(isOff) }
        } else {
            ToolMenu(session: session, isLarge: false).disabled(isOff)
            UndoButton(session: session, nextUndo: nextUndo)
            HighlightButton(session: session, isLarge: false).disabled(isOff)
        }
    }

    @ViewBuilder
    private var arrows: some View {
        if kind == .section {
            GeometryReader { proxy in
                let pad = ArrowPlaces(proxy.size)
                ZStack(alignment: .topLeading) {
                    ForEach(SectionDirection.allCases, id: \.self) { direction in
                        let frame = pad.frame(of: direction)
                        arrow(direction).frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
                    }
                }
            }
        } else {
            Grid(horizontalSpacing: ControlPanelMetrics.gap, verticalSpacing: ControlPanelMetrics.gap) {
                GridRow {
                    Color.clear.accessibilityHidden(true)
                    arrow(.up)
                    ZoomButton(session: session, action: onZoom)
                }
                GridRow { ForEach([SectionDirection.left, .down, .right], id: \.self, content: arrow) }
            }
        }
    }

    private func arrow(_ direction: SectionDirection) -> some View {
        SectionArrow(direction: direction, definition: session.definition, from: session.place.section, onMove: session.open)
    }
}

/// The arrows fill a box: left and right are as high as it is, and up and down share the wider middle. Pure maths.
struct ArrowPlaces {
    /// How much wider up and down are than left and right.
    private static let middle: CGFloat = 1.5
    private let size: CGSize

    init(_ size: CGSize) { self.size = size }

    func frame(of direction: SectionDirection) -> CGRect {
        let gap = ControlPanelMetrics.gap, side = max(0, (size.width - gap * 2) / (2 + Self.middle)), half = max(0, (size.height - gap) / 2)
        return switch direction {
        case .left: CGRect(x: 0, y: 0, width: side, height: size.height)
        case .right: CGRect(x: size.width - side, y: 0, width: side, height: size.height)
        case .up: CGRect(x: side + gap, y: 0, width: side * Self.middle, height: half)
        case .down: CGRect(x: side + gap, y: half + gap, width: side * Self.middle, height: half)
        }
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

/// Opens the page with the table of matches. It looks like the buttons beside it, and is never lit.
struct MatchesButton: View {
    static let word = "Matches"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ControlLabel(title: Self.word, symbol: "tablecells", isLarge: false)
                .foregroundStyle(PageColor.link)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(ControlButtonStyle())
        .accessibilityHint("Opens the table of matches")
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
