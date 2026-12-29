// Letting the names beside one section lean. Pure maths on measured words.

import SwiftUI

extension BoardLayout {
    /// What the names at the side can be while they lean: on one line or two, and at which angle.
    struct SideChoice {
        let lines: Int
        let degrees: CGFloat
    }

    /// The choices to try, the largest angles first.
    static func sideChoices(_ wish: CGFloat) -> [SideChoice] {
        stride(from: wish, through: 1, by: -1).flatMap { degrees in [1, 2].map { SideChoice(lines: $0, degrees: degrees) } }
    }

    /// The same with the names at the side leaning. They then take less width, which goes to the squares. Nil when
    /// there is no room for that, or nothing to gain and the angle isn't one that was asked for.
    func leaningSide(_ choice: SideChoice, isAsked: Bool, definition: GridDefinition, width: CGFloat, measurer: (CGFloat) -> BoardTextMeasurer) -> BoardLayout? {
        let text = measurer(fonts.side), names = Self.names(in: definition, definition.rowCategories)
        let longest = BoardTextFitting.minimalWidth(for: names, lines: choice.lines, text: text)
        guard longest <= width * Self.largestSideShare, choice.lines == 1 || names.contains(where: { $0.contains(" ") }) else { return nil }
        let straight = showsIcons ? Self.iconSize + Self.sidePadding.after : 0
        let measures = NameLean.Names(longest: longest, lines: choice.lines, font: BoardFonts.lean(size: fonts.side), square: geometry.square.height,
                                      height: longest + Self.turnedPadding, padding: Self.turnedPadding, between: NameLean.between)
        // Whether it stays clear of the names on top and the buttons is seen with those.
        let lean = NameLean(choice.degrees, edge: .side, names: measures, mayGrow: isAsked) { overhang, _ in overhang <= top }
        guard lean.degrees == choice.degrees else { return nil }
        var layout = self
        (layout.sideLean, layout.sideStraight, layout.sideWidth) = (lean, straight, lean.height + straight)
        let room = max(0, width - layout.left - (showsIcons ? Self.rightMargin : Self.slimMargin)), across = CGFloat(geometry.itemCount * geometry.columns.count)
        // Rounded down to a pixel of the sharpest screens.
        let share = (room / across * 3).rounded(.down) / 3
        let square = min(Self.widest(of: geometry.itemCount), share >= Self.narrowSquare ? share : Self.smallestSquare.width)
        layout.geometry = BoardGeometry(definition: definition, rows: geometry.rows, columns: geometry.columns,
                                        square: CGSize(width: square, height: geometry.square.height))
        layout.viewport.width = min(layout.geometry.size.width, room)
        guard isAsked || layout.viewport.width > viewport.width else { return nil }
        return layout
    }

    /// The same with the turned names leaning. They then take less height, which goes to the rows, so
    /// all of it stays as high as it was. Everything else was chosen for upright names, and no square is
    /// smaller than with those. `fits` says whether names can reach so far past the first column at the top.
    func leaning(_ wish: CGFloat, definition: GridDefinition, measurer: (CGFloat) -> BoardTextMeasurer,
                 fits: (_ overhang: CGFloat, _ height: CGFloat) -> Bool) -> BoardLayout {
        guard !turned.isEmpty else { return self }
        var layout = self
        // A level name would be under its neighbor's lean.
        if geometry.columns.count > 1 { layout.turned = Set(geometry.columns) }
        let text = measurer(fonts.head)
        let names = turnedNames(of: layout.turned, in: definition, text: text)
        // Another section can have level names, which need their height too.
        let hasLevel = !Set(definition.columnCategories).isSubset(of: layout.turned)
        let level = hasLevel ? min(headHeight, text.lineHeight + (showsIcons ? Self.iconSize : 0) + 10) : 0
        let lean = NameLean(wish, names: names, leastHeight: level, fits: fits)
        // Whole points for every row. What is left over stays with the names.
        let rows = CGFloat(geometry.itemCount * geometry.rows.count)
        let more = scrollsDown ? 0 : ((headHeight - lean.height) / rows).rounded(.down)
        let height = headHeight - more * rows
        let final = NameLean(wish, names: names, leastHeight: height, fits: fits)
        guard more >= 1, final.height == height else {
            layout.lean = NameLean(wish, names: names, leastHeight: headHeight, fits: fits)
            return layout
        }
        layout.lean = final
        layout.headHeight = height
        layout.geometry = BoardGeometry(definition: definition, rows: geometry.rows, columns: geometry.columns,
                                        square: CGSize(width: geometry.square.width, height: geometry.square.height + more))
        layout.viewport.height = layout.geometry.size.height
        return layout
    }

    /// The measures of the turned names of all sections, which lean alike.
    private func turnedNames(of categories: Set<Int>, in definition: GridDefinition, text: BoardTextMeasurer) -> NameLean.Names {
        let all = Self.names(in: definition, Array(categories)), most = Self.linesTurned(square: geometry.square.width, text: text)
        let longest = min(Self.longestTurnedName, BoardTextFitting.minimalWidth(for: all, lines: most, text: text))
        let lines = all.map { BoardTextFitting.lineCount(of: $0, width: longest, text: text) }.max() ?? 1
        return .init(longest: longest, lines: min(most, lines), font: BoardFonts.lean(size: fonts.head),
                     square: geometry.square.width, height: headHeight, padding: Self.turnedPadding, between: NameLean.between)
    }
}
