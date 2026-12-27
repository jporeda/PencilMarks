// Tests for where the squares are and for what a finger on them does.

import CoreGraphics
import Testing
@testable import PencilMarks

@MainActor
struct BoardTouchTests {
    private let definition = BoardTest.definition(categories: 4, items: 5)
    private var section: GridBlock { definition.blocks[0] }
    private var geometry: BoardGeometry {
        BoardGeometry(definition: definition, rows: [section.rowCategory], columns: [section.columnCategory],
                      square: CGSize(width: 50, height: 44))
    }

    private func square(_ row: Int, _ column: Int) -> CellAddress { section.address(rowItem: row, columnItem: column) }
    private func center(_ row: Int, _ column: Int) -> CGPoint {
        CGPoint(x: CGFloat(column) * 50 + 25, y: CGFloat(row) * 44 + 22)
    }

    private func lift(from start: CGPoint, through points: [CGPoint], canSlide: Bool = true) -> BoardTouchTracker.Outcome {
        guard var tracker = BoardTouchTracker(geometry: geometry, at: start, canSlide: canSlide) else { return .none }
        points.forEach { tracker.move(to: $0) }
        return tracker.outcome
    }

    @Test func everySquareIsFoundAtItsOwnCentre() throws {
        for block in definition.blocks {
            let geometry = BoardGeometry(definition: definition, rows: [block.rowCategory],
                                         columns: [block.columnCategory], square: CGSize(width: 50, height: 44))
            for row in 0..<5 {
                for column in 0..<5 {
                    let hit = try #require(geometry.hit(at: center(row, column)))
                    #expect(hit.address == block.address(rowItem: row, columnItem: column))
                    #expect(geometry.hit(for: hit.address) == hit)
                }
            }
        }
    }

    @Test func pointsOutsideTheSquaresAreOnNone() {
        #expect(geometry.hit(at: CGPoint(x: -1, y: 10)) == nil)
        #expect(geometry.hit(at: CGPoint(x: 250, y: 10)) == nil)
        #expect(geometry.hit(at: CGPoint(x: 10, y: 220)) == nil)
    }

    @Test func theMissingCornerOfAWholeGridHasNoSquares() {
        let small = BoardTest.definition(categories: 3, items: 3)
        let whole = BoardGeometry(definition: small, rows: small.rowCategories, columns: small.columnCategories,
                                  square: CGSize(width: 50, height: 50))
        #expect(whole.hit(at: CGPoint(x: 10, y: 10)) != nil)
        #expect(whole.hit(at: CGPoint(x: 290, y: 290)) == nil)
    }

    @Test func aTapMarksTheSquareUnderTheFinger() {
        #expect(lift(from: center(1, 2), through: []) == .tap(square(1, 2)))
    }

    @Test func aRollPastTheEdgeStaysOnTheSquare() {
        #expect(lift(from: center(1, 2), through: [CGPoint(x: 158, y: 66)]) == .tap(square(1, 2)))
    }

    @Test func aSlideIsAStraightRunFromWhereItBegan() {
        #expect(lift(from: center(1, 1), through: [center(1, 2), CGPoint(x: 225, y: 90)])
            == .slide([square(1, 1), square(1, 2), square(1, 3), square(1, 4)]))
    }

    @Test func aSlideCanGoBackToItsFirstSquare() {
        #expect(lift(from: center(1, 1), through: [center(1, 4), center(1, 1)]) == .tap(square(1, 1)))
    }

    @Test func withoutSlidingTheFingerMovesOnToOneOtherSquare() {
        #expect(lift(from: center(1, 1), through: [center(3, 2)], canSlide: false) == .tap(square(3, 2)))
    }

    @Test func liftingWellOutsideTheGridDoesNothing() {
        #expect(lift(from: center(0, 0), through: [CGPoint(x: 20, y: -60)]) == .none)
        #expect(lift(from: center(0, 0), through: [CGPoint(x: 20, y: -60), center(0, 0)]) == .tap(square(0, 0)))
    }

    @Test func revealingASquareScrollsNoFurtherThanNeeded() throws {
        let view = CGSize(width: 150, height: 220)
        let last = try #require(geometry.hit(for: square(0, 4))), first = try #require(geometry.hit(for: square(0, 0)))
        #expect(geometry.offset(revealing: last, in: view, from: .zero).x == 100)
        #expect(geometry.offset(revealing: first, in: view, from: .zero) == .zero)
        #expect(geometry.offset(revealing: first, in: view, from: CGPoint(x: 100, y: 0)).x == 0)
    }
}
