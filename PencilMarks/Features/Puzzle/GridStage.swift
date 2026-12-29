// Where the grid's picture is behind the puzzle's column, and what it moves for.

import SwiftUI

/// Draws the grid under what takes its touches, in the place that the column leaves for it. By itself, so that
/// sliding the squares redraws this and nothing around it.
struct GridStage: View {
    /// What is switched on beside the grid, in both views.
    struct Shows: Hashable {
        var labels: WholeGridLabels
        var sectionIcons: Bool
        var sectionTitles: Bool
    }

    /// What the picture moves for. Anything else, such as going to another section or sliding, shows at once.
    private struct Change: Equatable {
        var shown: GridEvent.Shown
        var angles: NameAngles
    }

    let session: GridPuzzleSession
    let icons: PuzzleIcons
    /// The open section, or the whole of the smallest grids.
    let board: BoardLayout
    /// The height of the controls under the grid.
    let controls: CGFloat
    /// Nil while one section shows.
    let whole: WholeGridRoom?
    let shows: Shows
    /// What was chosen for the names' angles.
    let angles: NameAngles
    let choice: SectionChoice
    let wholeScroll: WholeGridScroll
    let sectionScroll: BoardScrollState
    let touch: BoardTouch
    let nextUndo: UndoPreview

    /// How the picture looks and looked.
    @State private var looks = GridLookCache()
    @State private var last = LastChange<Change>()
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.followsFinger) private var followsFinger

    var body: some View {
        GeometryReader { proxy in
            let pose = pose(in: proxy.size), shown = looks.showing(pose.look), rest = pose.moment(in: shown)
            let isChoosing = choice.isOn && whole != nil
            let state = GridEvent.Shown(isWhole: whole != nil, isChoosing: isChoosing, shows: shows)
            let change = Change(shown: state, angles: reducesMotion ? .best : angles)
            ZStack {
                GridPicture(session: session, icons: icons, looks: shown, moment: rest, rest: rest, openSides: pose.openSides,
                            outlinesOpen: whole?.hasArrows == true, lit: isChoosing ? choice.pressed.map { [$0.rowCategory, $0.columnCategory] } ?? [] : [],
                            touch: touch, nextUndo: nextUndo)
                    // With Reduce Motion one picture fades into the next.
                    .id(reducesMotion ? state.hashValue : 0)
                    .transition(.opacity)
            }
            .animation(followsFinger ? nil : animation(for: change), value: change)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func animation(for change: Change) -> Animation? {
        let change = last.leading(to: change), event = GridEvent(from: change.old.shown, to: change.new.shown)
        return reducesMotion ? event.fadesInstead : event.moves
    }

    /// Where the grid is at rest: over what is under it in the column.
    private func pose(in size: CGSize) -> GridPose {
        let gap = PuzzleRoom.gap, controls = controls + gap * 2, definition = session.definition
        guard let whole else {
            return GridPose(section: board, offset: sectionScroll.offset, bottom: size.height - controls, width: size.width, of: definition)
        }
        let under: CGFloat = switch whole.place {
        case .all: gap
        case let .panel(panel): panel.size.height + gap * 2
        case .corner, .stackedCorner, .row: controls
        case .strip: whole.button.height + gap + controls
        }
        let layout = whole.grid(isChoosing: choice.isOn, of: definition), bottom = size.height - under
        if layout != whole.grid { return GridPose(whole: layout, view: layout.squares, first: .zero, bottom: bottom, width: size.width, of: definition) }
        let view = layout.view(in: whole.most), offset = wholeScroll.offset(in: layout, view: view)
        return GridPose(whole: layout, view: view, first: CGPoint(x: offset.x / layout.square, y: offset.y / layout.row), bottom: bottom, width: size.width, of: definition)
    }
}

extension WholeGridRoom {
    /// The grid as it shows. While a section is chosen a grid that slides has every section in view, in the same room.
    func grid(isChoosing: Bool, of definition: GridDefinition) -> LabeledGridLayout {
        let view = grid.view(in: most)
        guard isChoosing, grid.slides(in: view) else { return grid }
        return .everySection(of: definition, page: CGSize(width: grid.left + view.width, height: grid.head + view.height), hasTitles: grid.labels.contains(.titles))
    }
}
