// The numbers the grid moves by: where each movement starts and ends, and what it goes through.

import CoreGraphics
@testable import PencilMarks
import SwiftUI
import Testing

@MainActor
struct GridMovementTests {
    private static let column = CGFloat(500)

    /// The puzzles of every size, with ordinary names, on a small and a usual phone.
    private static let cases = BoardTest.nameCases.filter { $0.comment.hasSuffix("names 0") }

    private func room(_ test: BoardTest.NameCase) -> PuzzleRoom { PuzzleRoom.fit(test.request, measurer: BoardFonts.measurer(size:)) }

    private func pose(_ layout: LabeledGridLayout, in most: CGSize, first: CGPoint = .zero, _ test: BoardTest.NameCase) -> GridPose {
        GridPose(whole: layout, view: layout.view(in: most), first: first, bottom: Self.column, width: test.request.size.width, of: test.request.definition)
    }

    @Test("SwiftUI goes between all of a moment's numbers, none forgotten")
    func everyNumberMoves() {
        #expect(MemoryLayout<GridMoment>.size == GridMoment.paths.count * MemoryLayout<CGFloat>.size)
        var set = GridMoment(), read = GridMoment()
        for (index, path) in GridMoment.paths.enumerated() { set[keyPath: path] = CGFloat(index + 100) }
        read.numbers = set.numbers
        #expect(read == set)
    }

    @Test("The whole grid is drawn where its squares take the taps, with any labels")
    func theWholeGridIsDrawnInItsPlace() {
        for test in Self.cases {
            for (labels, whole) in WholeGridRoom.each(request: test.request, room: room(test)) {
                let layout = whole.grid, view = layout.view(in: whole.most), moment = pose(layout, in: whole.most, test).moment
                let comment = Comment(rawValue: "\(test.comment), labels \(labels.rawValue)")
                #expect(abs(moment.left - layout.left) < 0.01 && abs(moment.head - layout.head) < 0.01, comment)
                #expect(moment.square == CGSize(width: layout.square, height: layout.row) && moment.view == view, comment)
                let end = moment.origin.y + layout.head + view.height
                #expect(abs(end - Self.column) < 0.01, comment)
                #expect(moment.origin.x >= -0.01, comment)
            }
        }
    }

    @Test("One section is drawn in its place, slid to it among all the sections")
    func aSectionIsDrawnInItsPlace() throws {
        for test in Self.cases {
            let room = room(test), definition = test.request.definition
            guard !room.isWholeGrid else { continue }
            let every = GridMoment().geometry(of: definition).blocks
            for section in [every[0], every[every.count - 1]] {
                let board = room.board.showing(section, of: definition), comment = Comment(rawValue: "\(test.comment), \(section)")
                let moment = GridPose(section: board, offset: .zero, bottom: Self.column, width: test.request.size.width, of: definition).moment
                #expect(moment.square == board.geometry.square && moment.view == board.viewport, comment)
                let end = moment.origin.y + moment.head + moment.view.height
                #expect(abs(end - Self.column) < 0.01, comment)
                let frame = try #require(moment.geometry(of: definition).frame(of: section), comment)
                #expect(abs(frame.minX - moment.slid.x) < 0.01 && abs(frame.minY - moment.slid.y) < 0.01, comment)
            }
        }
    }

    @Test("Halfway, everything is halfway: no part gets ahead of the grid")
    func halfway() throws {
        let test = try #require(Self.cases.first { $0.comment.hasPrefix("4x5") })
        let rooms = WholeGridRoom.each(request: test.request, room: room(test))
        let bare = try #require(rooms[.titles]), full = try #require(rooms[[.titles, .icons, .names]])
        let start = pose(bare.grid, in: bare.most, test).moment, end = pose(full.grid, in: full.most, test).moment
        var middle = start
        var numbers = start.numbers + end.numbers
        numbers.scale(by: 0.5)
        middle.numbers = numbers
        #expect(abs(middle.left - (start.left + end.left) / 2) < 0.01)
        #expect(abs(middle.square.width - (start.square.width + end.square.width) / 2) < 0.01)
        #expect(middle.nameShare == 0.5 && middle.titleShare == 1)
        #expect(end.square.width < start.square.width && end.left > start.left)
    }

    @Test("A grid that slides keeps its top left square through the whole movement")
    func theFirstSquareStays() throws {
        let test = try #require(Self.cases.first { $0.comment.hasPrefix("6x8") })
        let rooms = WholeGridRoom.each(request: test.request, room: room(test)), scroll = WholeGridScroll()
        let bare = try #require(rooms[.titles]), full = try #require(rooms[[.titles, .icons, .names]])
        _ = scroll.change(to: bare.grid, view: bare.grid.view(in: bare.most))
        scroll.state.place(at: CGPoint(x: bare.grid.square * 3, y: bare.grid.row * 2))
        // Known before the slide itself has happened, so that both are one movement.
        let view = full.grid.view(in: full.most), next = scroll.offset(in: full.grid, view: view)
        #expect(abs(next.x / full.grid.square - 3) < 0.01 && abs(next.y / full.grid.row - 2) < 0.01)
        #expect(scroll.change(to: full.grid, view: view) == next)
    }

    @Test("Squares that come on screen are where they were told to go, whatever they report before that")
    func placesOnTheWayDontCount() {
        let scroll = BoardScrollState(), wanted = CGPoint(x: 300, y: 40)
        scroll.place(at: wanted)
        scroll.report(.zero)
        #expect(scroll.offset == wanted)
        scroll.report(wanted)
        scroll.report(CGPoint(x: 280, y: 40))
        #expect(scroll.offset.x == 280, "then a slide counts")
        // The place told is where they are already, so nothing is reported before they glide.
        scroll.place(at: .zero)
        scroll.follow()
        scroll.report(CGPoint(x: 20, y: 0))
        #expect(scroll.offset.x == 20)
        scroll.leave()
        scroll.report(.zero)
        #expect(scroll.offset.x == 20, "squares that leave keep their place")
    }

    @Test("The whole grid comes back with the open section in view")
    func comesBackToTheOpenSection() throws {
        let test = try #require(Self.cases.first { $0.comment.hasPrefix("6x8") }), definition = test.request.definition
        let whole = try #require(WholeGridRoom.each(request: test.request, room: room(test))[.titles]), view = whole.grid.view(in: whole.most)
        let scroll = WholeGridScroll(), geometry = whole.grid.geometry(of: definition)
        for section in [geometry.blocks[4], geometry.blocks[geometry.blocks.count - 1], geometry.blocks[0]] {
            scroll.state.leave()
            scroll.comeBack(to: section, in: whole.grid, view: view, of: definition)
            scroll.state.report(.zero)
            let frame = try #require(geometry.frame(of: section))
            #expect(LabeledGridLayout.share(of: frame, shownAt: scroll.state.offset, in: view) >= 0.5, "\(section)")
        }
    }

    @Test("Turning back halfway fades back to the look before")
    func looksTakeTurns() throws {
        let test = try #require(Self.cases.first { $0.comment.hasPrefix("4x5") })
        let rooms = WholeGridRoom.each(request: test.request, room: room(test)), definition = test.request.definition
        let names = GridLook(try #require(rooms[.names]).grid, of: definition), icons = GridLook(try #require(rooms[.icons]).grid, of: definition)
        var looks = GridLooks(names)
        looks.show(names)
        #expect(looks.turn == 0)
        looks.show(icons)
        #expect(looks.turn == 1)
        #expect(looks.now.side == names.side, "names that go keep their look while they fade")
        looks.show(names)
        #expect(looks.now.side == names.side)
    }
}
