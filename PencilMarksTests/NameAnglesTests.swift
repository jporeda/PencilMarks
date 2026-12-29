// Tests for choosing the angles of the names: what there is room for in each puzzle, and what is kept.

import CoreGraphics
@testable import PencilMarks
import Testing

@MainActor
struct NameAnglesTests {
    private struct Case {
        let request: PuzzleRoomRequest
        let comment: Comment
    }

    private static let cases: [Case] = [(3, 5), (4, 5), (5, 4), (6, 8)].flatMap { categories, items in
        [BoardTest.nameSets[0], BoardTest.longNames].map { names in
            Case(request: PuzzleRoomRequest(definition: BoardTest.definition(categories: categories, items: items, names: names),
                                            size: CGSize(width: 390, height: 715), hasIcons: true, textScale: 1, isLargestText: false, showsTitles: true),
                 comment: "\(categories)x\(items), \(names[0])")
        }
    }

    private static func section(_ request: PuzzleRoomRequest) -> GridBlock { request.definition.blocks[0] }

    /// How the names lean in the whole grid, or in a section, when these angles are asked for.
    private static func shown(_ angles: NameAngles, in request: PuzzleRoomRequest, isWhole: Bool, cache: PuzzleRoomCache) -> NameAngles {
        var request = request
        request.angles = angles
        guard isWhole else { return cache.room(for: request).board.showing(section(request), of: request.definition).angles }
        return cache.wholeGrid(for: request, labels: [.titles, .names]).grid.angles
    }

    /// The end of each slider is an angle the names take, and all under it are too.
    @Test func theSlidersEndWhereTheNamesStopFollowing() throws {
        for one in Self.cases {
            for isWhole in [true, false] {
                let cache = PuzzleRoomCache(), now = Self.shown(.best, in: one.request, isWhole: isWhole, cache: cache)
                let whole = isWhole ? cache.wholeGrid(for: one.request, labels: [.titles, .names]) : nil
                let limits = cache.limits(for: one.request, whole: whole, section: Self.section(one.request))
                #expect((limits.top == nil) == (now.top == nil), one.comment)
                for edge in [NameLean.Edge.top, .side] {
                    guard let most = limits[edge] else { continue }
                    #expect((0...60).contains(most) && CGFloat(most) >= (now[edge] ?? 0).rounded(.down) - 1, "\(edge) \(most), \(now), \(one.comment)")
                    for degrees in Set([0, most / 3, most * 2 / 3, most]) {
                        var angles = NameAngles.best
                        angles[edge] = CGFloat(degrees)
                        let found = Self.shown(angles, in: one.request, isWhole: isWhole, cache: cache)[edge] ?? 0
                        #expect(abs(found - CGFloat(degrees)) <= 1, "\(edge) \(degrees) gives \(found), up to \(most), whole \(isWhole), \(one.comment)")
                    }
                }
            }
        }
    }

    /// What shows under the finger is what stays, or nearly: names as they were asked for and squares of about the same size.
    @Test func whatFollowsTheFingerIsNearlyWhatStays() throws {
        for one in Self.cases where one.request.definition.itemCount == 8 {
            let cache = PuzzleRoomCache()
            _ = cache.wholeGrid(for: one.request, labels: [.titles, .names])
            for angles in [NameAngles(top: 10), NameAngles(top: 45), NameAngles(side: 5), NameAngles(side: 40)] {
                var request = one.request
                request.angles = angles
                let quick = cache.wholeGrid(for: request, labels: [.titles, .names], followsFinger: true)
                let full = PuzzleRoomCache().wholeGrid(for: request, labels: [.titles, .names])
                #expect(quick.place == full.place && abs(quick.most.height - full.most.height) < 8, "\(quick.most), \(full.most), \(one.comment)")
                #expect(abs(quick.grid.square - full.grid.square) < 2 && abs(quick.grid.row - full.grid.row) < 2, "\(quick.grid.square) x \(quick.grid.row), \(full.grid.square) x \(full.grid.row), \(angles), \(one.comment)")
                if let top = angles.top { #expect(quick.grid.lean?.degrees == top && full.grid.lean?.degrees == top) }
                if let side = angles.side { #expect(quick.grid.sideLean?.degrees == side && full.grid.sideLean?.degrees == side) }
            }
        }
    }

    /// An angle chosen in another puzzle is shown as far as it fits here, and nothing changes it.
    @Test func aChosenAngleIsShownAsFarAsItFits() {
        // Names that lean as asked, up to 40 on top and 25 at the side.
        let asked = NameAngles(top: 55, side: 10)
        let limits = NameAngleLimits(asked: asked) { NameAngles(top: min($0.top ?? 30, 40), side: min($0.side ?? 20, 25)) }
        #expect(limits.top == 40 && limits.side == 25)
        #expect(limits.value(.top, asked: asked, now: NameAngles(top: 40, side: 10)) == 40)
        #expect(limits.value(.side, asked: asked, now: NameAngles(top: 40, side: 10)) == 10)
        #expect(limits.value(.side, asked: .best, now: NameAngles(top: 30, side: 20.5)) == 20, "what the names have until one is chosen")
    }

    /// One edge can't take more than leaves the other an angle that was chosen.
    @Test func theOtherEdgeKeepsItsAngle() {
        let limits = NameAngleLimits(asked: NameAngles(top: 30, side: 45)) { angles in
            let top = angles.top ?? 0
            return NameAngles(top: top, side: min(angles.side ?? 0, 90 - top))
        }
        #expect(limits.top == 45 && limits.side == 60)
        // One that wasn't chosen gives way.
        let free = NameAngleLimits(asked: .best) { angles in
            let top = angles.top ?? 30
            return NameAngles(top: top, side: min(angles.side ?? 45, 90 - top))
        }
        #expect(free.top == 60)
    }

    /// Names that fit over their columns have no angle to choose.
    @Test func levelNamesHaveNoAngle() {
        let limits = NameAngleLimits(asked: .best) { NameAngles(top: nil, side: $0.side ?? 0) }
        #expect(limits.top == nil && limits.side == 60 && limits.value(.top, asked: .best, now: .best) == 0)
    }

    /// The buttons stay clear of the sections and are all there at any angle.
    @Test func theButtonsAreClearOfTheGridAtEveryAngle() {
        for one in Self.cases {
            for angles in [NameAngles(top: 0, side: 0), NameAngles(top: 60, side: 5), NameAngles(top: 10, side: 60)] {
                var request = one.request
                request.angles = angles
                for (_, room) in WholeGridRoom.each(request: request, room: BoardTest.room(request.definition, request.size)) {
                    guard case let .all(corner) = room.place else { continue }
                    for step in 0..<room.grid.columns - 1 {
                        let left = corner.size.width - room.grid.part.width * CGFloat(step + 1), top = room.grid.part.height * CGFloat(step)
                        for frame in corner.slots.map(\.frame) where frame.minY < top + room.grid.part.height - 5 && frame.maxY > top {
                            #expect(frame.minX >= left - 0.5, "\(angles), \(one.comment)")
                        }
                    }
                }
            }
        }
    }
}
