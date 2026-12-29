// What the puzzle screen has worked out about its room, so that it isn't worked out again for every drawing.

import SwiftUI

/// Remembers the last fit, since measuring every name is slow and the
/// answer changes only with the names, the text size and the room.
@MainActor
final class PuzzleRoomCache {
    private var last: (request: PuzzleRoomRequest, room: PuzzleRoom)?

    func room(for request: PuzzleRoomRequest) -> PuzzleRoom {
        if let last, last.request == request { return last.room }
        let room = upright(for: request).leaning(request.angles)
        last = (request, room)
        return room
    }

    private var lastUpright: PuzzleRoom.Upright?

    /// The same for every angle, which saves most of the work while one is chosen.
    private func upright(for request: PuzzleRoomRequest) -> PuzzleRoom.Upright {
        var plain = request
        plain.angles = .best
        if let lastUpright, lastUpright.request == plain { return lastUpright }
        let upright = PuzzleRoom.Upright(plain, measurer: BoardFonts.measurer(size:))
        lastUpright = upright
        return upright
    }

    private var lastClues: (request: ClueBoxHeight, height: CGFloat)?

    /// The height that shows the largest clue.
    func clueHeight(for request: ClueBoxHeight) -> CGFloat {
        if let lastClues, lastClues.request == request { return lastClues.height }
        let height = request.largest
        lastClues = (request, height)
        return height
    }

    private var lastWhole: (request: PuzzleRoomRequest, rooms: [WholeGridLabels: WholeGridRoom])?

    /// The room for the whole grid with these labels. All combinations are kept, so that changing them is quick.
    /// While a finger chooses the names' angles, only what shows is worked out where that is enough.
    func wholeGrid(for request: PuzzleRoomRequest, labels: WholeGridLabels, followsFinger: Bool = false) -> WholeGridRoom {
        if let lastWhole, let room = lastWhole.rooms[labels] {
            if lastWhole.request == request { return room }
            if followsFinger, let quick = room.leaning(for: request) { return quick }
        }
        // How one section's names lean makes no difference to it.
        let rooms = WholeGridRoom.each(request: request, room: upright(for: request).room)
        lastWhole = (request, rooms)
        // There is one for each combination.
        return rooms[labels]!
    }

    /// The room of the screen as it was last drawn.
    var lastRoom: PuzzleRoom? { last?.room }

    /// The whole grid in it.
    func wholeGrid(labels: WholeGridLabels) -> WholeGridRoom? {
        last.map { wholeGrid(for: $0.request, labels: labels) }
    }

    /// The angles there is room for, in the whole grid as it shows or, without one, in a section.
    func limits(for request: PuzzleRoomRequest, whole: WholeGridRoom?, section: GridBlock) -> NameAngleLimits {
        let definition = request.definition
        guard let whole else {
            let upright = upright(for: request), isWhole = upright.room.isWholeGrid
            return NameAngleLimits(asked: request.angles) { angles in
                let board = upright.leaning(angles).board
                return (isWhole ? board : board.showing(section, of: definition)).angles
            }
        }
        return NameAngleLimits(asked: request.angles) { angles in
            LabeledGridLayout(definition: definition, labels: whole.grid.labels, page: whole.most, textScale: request.textScale,
                              angles: angles, sideAngle: whole.grid.sideLean?.degrees).angles
        }
    }
}
