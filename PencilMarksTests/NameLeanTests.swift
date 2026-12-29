// Tests for the names that lean over the columns, in one section and on the whole grid.

import CoreGraphics
@testable import PencilMarks
import Testing

@MainActor
struct NameLeanTests {
    /// Every number of categories, on small, usual and large phones, with names of every length.
    private static let cases = BoardTest.nameCases

    private static func upright(_ request: PuzzleRoomRequest) -> PuzzleRoomRequest {
        var request = request
        request.angles = NameAngles(top: 0, side: 0)
        return request
    }

    private static func room(_ request: PuzzleRoomRequest) -> PuzzleRoom { PuzzleRoom.fit(request, measurer: BoardFonts.measurer(size:)) }

    // MARK: The grid keeps its size

    @Test func noSquareOfASectionIsSmallerThanWithUprightNames() {
        for one in Self.cases {
            let leaning = Self.room(one.request), upright = Self.room(Self.upright(one.request)), comment = Comment(rawValue: one.comment)
            #expect(leaning.board.geometry.square.width >= upright.board.geometry.square.width, comment)
            #expect(leaning.board.geometry.square.height >= upright.board.geometry.square.height, comment)
            #expect(leaning.board.size.height == upright.board.size.height && leaning.board.size.width <= one.request.size.width, comment)
            #expect(leaning.board.viewport.height >= upright.board.viewport.height && leaning.board.viewport.width >= upright.board.viewport.width, comment)
            #expect(leaning.sectionBar == upright.sectionBar && leaning.controls == upright.controls, comment)
            let (corner, before) = (leaning.board.corner, upright.board.corner)
            #expect(min(corner.room.width, corner.room.height) >= min(44, before.room.width, before.room.height) - 0.01, comment)
            #expect(min(corner.button.width, corner.button.height) >= min(40, before.room.width, before.room.height) - 0.01, comment)
        }
    }

    @Test func noSquareOfTheWholeGridIsSmallerThanWithUprightNames() {
        for one in Self.cases {
            let room = Self.room(one.request), comment = Comment(rawValue: one.comment)
            let all = WholeGridRoom.each(request: one.request, room: room), before = WholeGridRoom.each(request: Self.upright(one.request), room: room)
            for labels in WholeGridLabels.combinations {
                guard let leaning = all[labels], let upright = before[labels] else { Issue.record("no room"); continue }
                #expect(leaning.most.height >= upright.most.height, comment)
                #expect(leaning.grid.square >= upright.grid.square, comment)
                // A grid that slides can show one more row, which takes a little of the others.
                let (rows, before) = (leaning.grid.view(in: leaning.most).height / leaning.grid.row, upright.grid.view(in: upright.most).height / upright.grid.row)
                #expect(leaning.grid.row >= upright.grid.row || rows > before + 0.5 && leaning.grid.row >= leaning.grid.square * 0.9, comment)
                // Letters are only smaller to lean plainly, or as far as the names do by themselves.
                let wished = min(LabeledGridLayout.plainAngle, all[.names]?.grid.sideLean?.degrees ?? 0)
                #expect(leaning.grid.fontSize >= upright.grid.fontSize || leaning.grid.fontSize >= LabeledGridLayout.leastFont
                    && (leaning.grid.sideLean?.degrees ?? 0) >= wished, comment)
                let (view, uprightView) = (leaning.grid.view(in: leaning.most), upright.grid.view(in: upright.most))
                #expect(view.width >= uprightView.width && view.height >= uprightView.height - 0.01, "\(view), \(uprightView), \(comment)")
                #expect(leaning.grid.head + view.height <= leaning.most.height + 0.01, comment)
            }
        }
    }

    /// Titles and icons going on or off don't change how the names look. Names lean less with them only where a row is
    /// too low for two lines at the usual angle, while one line would make the squares smaller than level names do.
    @Test func namesLeanAlikeWithAndWithoutTitlesAndIcons() {
        var less: [String] = []
        let ordinary = [("ordinary", BoardTest.nameSets[0]), ("short", ["Ada", "Ben", "Cy", "Dot", "Eve", "Fay", "Gus", "Hal"])]
        let sets = ordinary + BoardTest.nameSets.dropFirst().enumerated().map { ("long \($0)", $1) }
        for size in BoardTest.phones {
            for (kind, names) in sets {
                for (categories, items) in [(3, 4), (3, 5), (3, 8), (4, 4), (4, 5), (5, 5), (6, 8)] {
                    let request = PuzzleRoomRequest(definition: BoardTest.definition(categories: categories, items: items, names: names), size: size,
                                                    hasIcons: true, textScale: 1, isLargestText: false, showsTitles: true)
                    let all = WholeGridRoom.each(request: request, room: Self.room(request)), comment = "\(kind), \(categories)x\(items), \(size)"
                    guard let alone = all[.names]?.grid else { Issue.record("no room"); continue }
                    let usual = alone.sideLean?.degrees ?? 0
                    for labels in [WholeGridLabels.names, [.titles, .names], [.icons, .names], [.titles, .icons, .names]] {
                        guard let grid = all[labels]?.grid else { continue }
                        #expect(grid.lean?.degrees == NameLean.bestAtTop, "\(labels), \(comment)")
                        if kind == "ordinary" || kind == "short" { #expect(usual == NameLean.bestAtSide, "\(comment)") }
                        let degrees = grid.sideLean?.degrees ?? 0
                        guard degrees != usual else { continue }
                        less.append("\(degrees) for \(usual), rows \(grid.row), \(labels.rawValue), \(comment)")
                        #expect(kind.hasPrefix("long") && grid.row < 32, "\(less.last ?? "")")
                    }
                }
            }
        }
        #expect(less.count <= 30, "\(less)")
    }

    // MARK: Every name is whole and by itself

    /// The corners of a line's letters, from the middle of its column at the squares.
    private func corners(_ lean: NameLean, width: CGFloat, font: NameLean.Font, line: Int, of lines: Int) -> [CGPoint] {
        let middle = lean.middle(ofLine: line, of: lines), angle = lean.turn * .pi / 180
        // From the line's own middle to its corners: it ends where its room does.
        return [(lean.length / 2 - width, -font.above), (lean.length / 2, -font.above), (lean.length / 2, font.below), (lean.length / 2 - width, font.below)]
            .map { CGPoint(x: middle.x + $0.0 * cos(angle) - $0.1 * sin(angle), y: middle.y + $0.0 * sin(angle) + $0.1 * cos(angle)) }
    }

    /// Checks one kind of names: in the band, in their own strips and with lines that don't touch.
    private func check(_ names: [String], lean: NameLean, square: CGFloat, fontSize: CGFloat, mostLines: Int, _ comment: Comment) {
        // The names at the side are the mirror image of those on top.
        func mirrored(_ point: CGPoint) -> CGPoint { lean.edge == .top ? point : CGPoint(x: point.y, y: point.x) }
        let text = BoardFonts.measurer(size: fontSize), font = BoardFonts.lean(size: fontSize)
        for name in names {
            let lines = BoardTextFitting.lines(of: name, width: lean.length, most: mostLines, text: text)
            #expect(lines.joined(separator: " ") == name, comment)
            for (index, line) in lines.enumerated() {
                let width = BoardTextFitting.singleLineWidth(of: line, text: text)
                #expect(width <= lean.length + 0.01, "\(name) is cut off, \(comment)")
                for corner in corners(lean, width: width, font: font, line: index, of: lines.count).map(mirrored) {
                    #expect(corner.y <= 0.01 && corner.y >= -lean.height - 0.01, "\(name) leaves the band: \(corner), \(lean), \(comment)")
                    // Where it would be at the squares, going back along the lean.
                    #expect(abs(corner.x - corner.y * lean.slope) <= square / 2, "\(name) leaves its strip, \(comment)")
                }
            }
        }
    }

    @Test func namesOfASectionAreWholeInTheirOwnStrips() {
        for one in Self.cases {
            let board = Self.room(one.request).board
            guard let lean = board.lean else { continue }
            #expect(lean.height == board.headHeight && lean.overhang <= board.left)
            let square = board.geometry.square.width, text = BoardFonts.measurer(size: board.fonts.head)
            check(one.request.definition.categories[1].items, lean: lean, square: square, fontSize: board.fonts.head,
                  mostLines: BoardLayout.linesTurned(square: square, text: text), Comment(rawValue: one.comment))
        }
    }

    @Test func namesAtTheSideOfASectionAreWholeInTheirOwnStrips() {
        var angles: Set<CGFloat> = []
        for one in Self.cases {
            let board = Self.room(one.request).board
            guard let lean = board.sideLean else { continue }
            angles.insert(lean.degrees)
            #expect(lean.height + board.sideStraight == board.sideWidth && lean.overhang <= board.top)
            #expect(lean.degrees + (board.lean?.degrees ?? 0) <= 90, "clear of the names on top")
            check(one.names, lean: lean, square: board.geometry.square.height, fontSize: board.fonts.side, mostLines: 2, Comment(rawValue: one.comment))
        }
        #expect(!angles.isEmpty && angles.allSatisfy { (1...45).contains($0) })
    }

    /// At the side one line or two are whole, each in its own row, clear of the titles and of the names on top.
    @Test func namesAtTheSideOfTheWholeGridAreWholeInTheirOwnStrips() {
        var most: CGFloat = 0
        for one in Self.cases {
            let all = WholeGridRoom.each(request: one.request, room: Self.room(one.request))
            for labels in WholeGridLabels.combinations {
                guard let grid = all[labels]?.grid, let lean = grid.sideLean, let top = grid.lean else { continue }
                #expect(labels.contains(.names) && lean.height == grid.names.side)
                #expect(lean.overhang <= grid.head && lean.degrees + top.degrees <= 90, "inside the corner")
                check(one.names, lean: lean, square: grid.row, fontSize: grid.fontSize, mostLines: grid.sideLines, Comment(rawValue: one.comment))
                most = max(most, lean.degrees)
            }
        }
        #expect(most == NameLean.bestAtSide)
    }

    /// An angle that was asked for is used, or the nearest under it that there is room for.
    @Test func anAskedAngleIsUsedAsFarAsItFits() {
        for one in Self.cases where one.request.definition.itemCount == 5 {
            for (top, side) in [(CGFloat(0), CGFloat(0)), (15, 10), (60, 20), (20, 60)] {
                var request = one.request
                request.angles = NameAngles(top: top, side: side)
                let grid = BoardTest.whole(request, Self.room(request), [.titles, .names]).grid, comment = Comment(rawValue: "\(top), \(side), \(one.comment)")
                #expect(grid.lean.map { $0.degrees <= top } == true && (grid.sideLean?.degrees ?? 0) <= side, comment)
                #expect(side != 10 || grid.sideLean?.degrees == 10, "small angles always fit, \(comment)")
                if let lean = grid.sideLean {
                    check(one.names, lean: lean, square: grid.row, fontSize: grid.fontSize, mostLines: grid.sideLines, comment)
                }
            }
        }
    }

    @Test func namesOfTheWholeGridAreWholeInTheirOwnStrips() throws {
        for one in Self.cases {
            let grid = BoardTest.whole(one.request, Self.room(one.request), [.titles, .names]).grid
            let lean = try #require(grid.lean)
            #expect(lean.height == grid.names.top && lean.overhang <= grid.left, "inside the screen")
            check(one.request.definition.categories[1].items, lean: lean, square: grid.square, fontSize: grid.fontSize, mostLines: 1, Comment(rawValue: one.comment))
        }
    }

    /// The lines of one name are plainly closer to each other than to its neighbor's.
    @Test func linesOfOneNameAreTogether() {
        for one in Self.cases {
            let board = Self.room(one.request).board
            guard let lean = board.lean else { continue }
            let square = board.geometry.square.width, most = BoardLayout.linesTurned(square: square, text: BoardFonts.measurer(size: board.fonts.head))
            let text = BoardFonts.measurer(size: board.fonts.head)
            guard most == 2, one.names.contains(where: { BoardTextFitting.lineCount(of: $0, width: lean.length, text: text) == 2 }) else { continue }
            let across = square * cos(lean.degrees * .pi / 180)
            #expect(across - lean.line >= lean.line + NameLean.between, "\(across), \(lean.line), \(one.comment)")
        }
    }

    /// Letters are as large as with upright names, and level names on top stay level.
    @Test func onlyUprightNamesLean() {
        for one in Self.cases {
            let leaning = Self.room(one.request).board, upright = Self.room(Self.upright(one.request)).board
            #expect(leaning.fonts == upright.fonts && (leaning.lean == nil) == leaning.turned.isEmpty)
            #expect(leaning.turned == upright.turned)
        }
        let short = BoardTest.definition(categories: 4, items: 5)
        #expect(BoardTest.room(short, BoardTest.phones[2]).board.lean == nil)
    }

    // MARK: Angles and taps

    /// The angle is the one wished for, or as much of it as there is room for.
    @Test(arguments: [CGFloat(0), 10, 20, 30, 45, 60]) func anyAngleKeepsNamesInTheBand(degrees: CGFloat) {
        let font = BoardFonts.lean(size: 13)
        for longest in stride(from: CGFloat(20), through: 160, by: 20) {
            for square in [CGFloat(16), 24, 40] {
                let names = NameLean.Names(longest: longest, font: font, square: square, height: longest + 8, padding: 8)
                let free = NameLean(degrees, names: names) { _, _ in true }
                #expect(free.degrees <= degrees && free.height <= names.height && free.length >= longest - 0.01, "\(free)")
                for corner in corners(free, width: longest, font: font, line: 0, of: 1) where free.degrees > 0 {
                    #expect((-free.height - 0.01...0.01).contains(corner.y) && abs(corner.x - corner.y * free.slope) <= square / 2 + 0.01)
                }
                let held = NameLean(degrees, names: names) { overhang, _ in overhang <= 10 }
                #expect(held.overhang <= 10 && held.degrees <= free.degrees)
            }
        }
    }

    /// Each point beside the squares belongs to one row, the one its name leans from.
    @Test func aTapOnALeaningNameAtTheSideIsForItsRow() {
        let names = NameLean.Names(longest: 80, font: BoardFonts.lean(size: 13), square: 24, height: 88, padding: 8)
        let lean = NameLean(NameLean.bestAtSide, edge: .side, names: names) { _, _ in true }
        #expect(lean.degrees == 45 && lean.turn == 45 && lean.height < 75)
        let strips = (0..<5).map { lean.strip(over: CGRect(x: 0, y: 24 * CGFloat($0), width: lean.height, height: 24)) }
        for row in 0..<5 {
            for share in [CGFloat(0.1), 0.5, 0.9] {
                let out = lean.height * share
                let point = CGPoint(x: lean.height - out, y: 24 * CGFloat(row) + 12 - out * lean.slope)
                #expect(strips.indices.filter { strips[$0].contains(point) } == [row])
            }
        }
        #expect(lean.middle(ofLine: 0, of: 2).y < lean.middle(ofLine: 1, of: 2).y, "the first line is on top")
    }

    /// Each point of the band belongs to one column, the one its name leans from.
    @Test func aTapOnALeaningNameIsForItsColumn() {
        let names = NameLean.Names(longest: 80, font: BoardFonts.lean(size: 13), square: 24, height: 88, padding: 8)
        let lean = NameLean(NameLean.bestAtTop, names: names) { _, _ in true }
        #expect(lean.degrees == 30)
        let strips = (0..<5).map { lean.strip(over: CGRect(x: 24 * CGFloat($0), y: 0, width: 24, height: lean.height)) }
        for column in 0..<5 {
            for share in [CGFloat(0.1), 0.5, 0.9] {
                let up = lean.height * share
                let point = CGPoint(x: 24 * CGFloat(column) + 12 - up * lean.slope, y: lean.height - up)
                #expect(strips.indices.filter { strips[$0].contains(point) } == [column])
            }
        }
        #expect(!strips.contains { $0.contains(CGPoint(x: 5 * 24 - 2, y: 2)) }, "nothing is at the right of the last name")
    }

    @Test func linesBreakBetweenWordsOnly() {
        let text = BoardTextMeasurer(lineHeight: 10, spaceWidth: 1) { CGFloat($0.count) }
        func lines(_ width: CGFloat, _ most: Int) -> [String] { BoardTextFitting.lines(of: "Early Night Mail", width: width, most: most, text: text) }
        #expect(lines(20, 2) == ["Early Night Mail"])
        #expect(lines(11, 2) == ["Early", "Night Mail"], "the longest line as short as can be")
        #expect(lines(6, 3) == ["Early", "Night", "Mail"])
        #expect(lines(6, 2) == ["Early", "Night Mail"], "the last has what is left")
        #expect(lines(3, 9) == ["Early", "Night", "Mail"], "no word is broken")
    }
}
