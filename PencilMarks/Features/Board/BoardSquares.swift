// What takes the touches on the squares of the grid: one gesture for all of them, and an
// element for VoiceOver over each. They are drawn in the grid's picture.

import SwiftUI

/// The squares a person marks, where they are at rest.
struct BoardSquares: View {
    let session: GridPuzzleSession
    let geometry: BoardGeometry
    let touch: BoardTouch
    /// What every tap does here. Nil for what the person chose.
    let tool: MarkTool?
    /// The ways the squares scroll.
    let scrolling: Axis.Set
    let nextUndo: UndoPreview
    @Environment(\.areControlsOff) private var isOff

    /// How far the picture goes on around the squares, for the half of the thick outer
    /// lines and of the blue outline that lies outside them.
    nonisolated static let bleed: CGFloat = 2

    var body: some View {
        // Read here, not in the Canvas closure, so a change redraws this view.
        let picture = BoardPicture(evaluation: session.evaluation, outlined: session.place.square,
                                   flagged: session.flagged)
        Color.clear
        .frame(width: geometry.size.width, height: geometry.size.height)
        // No tint in a puzzle that can't be changed: lifting the finger would mark nothing.
        .overlay(alignment: .topLeading) { if session.lock == nil { PressedSquares(geometry: geometry, touch: touch) } }
        .contentShape(Rectangle())
        .gesture(SquareTouchGesture(geometry: geometry, scrolling: scrolling, canSlide: (tool ?? session.tool).canSlide,
                                    touch: touch, isOff: isOff, onDragWhileOff: nextUndo.cancel, onLift: lift))
        // iOS gives a tap to a small button near it unless the place tapped takes taps
        // itself, and it doesn't count the gesture above. Without this, taps on the
        // squares beside small names open their categories.
        .simultaneousGesture(TapGesture())
        .accessibilityHidden(true)
        // While Undo waits the squares can be read, to hear what it would change, but not marked.
        .overlay {
            if !isOff || nextUndo.isReady {
                BoardElements(session: session, geometry: geometry, picture: picture, tool: tool, isOff: session.lock != nil || nextUndo.isReady)
            }
        }
    }

    private func lift(_ outcome: BoardTouchTracker.Outcome) {
        switch outcome {
        case .none: break
        case let .tap(square): session.tap(square, with: tool)
        case let .slide(squares): session.slide(over: squares, with: tool)
        }
    }
}

/// A blue tint on the squares lifting the finger would mark.
private struct PressedSquares: View {
    let geometry: BoardGeometry
    let touch: BoardTouch

    var body: some View {
        let frames = (touch.press?.run ?? []).compactMap { geometry.hit(for: $0) }.compactMap(geometry.frame(of:))
        Path { path in frames.forEach { path.addRect($0) } }
            .fill(BoardColor.blue.opacity(0.25))
            .allowsHitTesting(false)
    }
}

/// What VoiceOver finds: each section, and in it every square, row by row.
/// Touches pass through to the picture below.
private struct BoardElements: View {
    let session: GridPuzzleSession
    let geometry: BoardGeometry
    let picture: BoardPicture
    let tool: MarkTool?
    let isOff: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(geometry.blocks, id: \.self) { block in
                if let frame = geometry.frame(of: block) {
                    SectionElements(block: block, definition: session.definition, square: geometry.square,
                                    values: values(of: block), isOff: isOff, onMark: mark)
                        .equatable()
                        .offset(x: frame.minX, y: frame.minY)
                }
            }
        }
        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    /// Marks a square as a tap does, or this once with the tool an action names.
    private func mark(_ square: CellAddress, with named: MarkTool?) {
        session.tap(square, with: named ?? tool)
    }

    private func values(of block: GridBlock) -> [[String]] {
        (0..<geometry.itemCount).map { row in
            (0..<geometry.itemCount).map { column in
                let square = block.address(rowItem: row, columnItem: column)
                return BoardDescriptions.cellValue(mark: picture.evaluation.mark(at: square),
                                                   isWrong: picture.isWrong(square))
            }
        }
    }
}

/// The elements of one section. Equal when nothing VoiceOver would say has changed.
private struct SectionElements: View, Equatable {
    let block: GridBlock
    let definition: GridDefinition
    let square: CGSize
    let values: [[String]]
    /// The squares can't be marked now: VoiceOver calls each one dimmed.
    let isOff: Bool
    let onMark: (CellAddress, MarkTool?) -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.block == rhs.block && lhs.definition == rhs.definition && lhs.values == rhs.values
            && lhs.square == rhs.square && lhs.isOff == rhs.isOff
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(values.indices, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(values[row].indices, id: \.self) { column in
                        element(row: row, column: column)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(definition.sectionName(block))
    }

    private func element(row: Int, column: Int) -> some View {
        let address = block.address(rowItem: row, columnItem: column)
        return Color.clear
            .frame(width: square.width, height: square.height)
            .accessibilityElement()
            .accessibilityLabel(BoardDescriptions.cellLabel(
                rowItem: definition.name(of: ItemRef(category: block.rowCategory, item: row)),
                columnItem: definition.name(of: ItemRef(category: block.columnCategory, item: column))))
            .accessibilityValue(values[row][column])
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onMark(address, nil) }
            .accessibilityAction(named: "Cross") { onMark(address, .cross) }
            .accessibilityAction(named: "Match") { onMark(address, .match) }
            .accessibilityAction(named: "Clear") { onMark(address, .clear) }
            .disabled(isOff)
    }
}
