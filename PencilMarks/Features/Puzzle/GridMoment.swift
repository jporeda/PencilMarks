// The numbers the grid is drawn by, at rest and on its way from one size and place to another. Pure maths.

import SwiftUI

/// Where the grid is and how large each part of it is. SwiftUI changes these numbers smoothly when the grid goes
/// from one layout to another, so no layout is worked out for the moments between, and all of it moves as one piece.
struct GridMoment: Equatable {
    /// One movement for everything: the grid, what is beside it, and the buttons around it.
    static let moving = Animation.easeInOut(duration: duration)
    static let duration = 0.32
    /// How long a grid that slides takes to show all its sections, which the person waits for to choose one.
    static let shrinking = 0.18
    /// The fade that takes its place with Reduce Motion.
    static let fading = Animation.easeInOut(duration: 0.15)

    /// The size of a square.
    var square = CGSize(width: 1, height: 1)
    /// The room at the edges for titles, names and icons, from the outside in.
    var titles = Bands(side: 0, top: 0)
    var names = Bands(side: 0, top: 0)
    var icons = Bands(side: 0, top: 0)
    /// How much of the squares shows.
    var view = CGSize.zero
    /// How far the squares have slid, counted in squares.
    var first = CGPoint.zero
    /// The top left of all of it.
    var origin = CGPoint.zero
    /// How much of each kind shows, from 0 to 1.
    var titleShare: CGFloat = 0
    var nameShare: CGFloat = 0
    var iconShares = Bands(side: 0, top: 0)
    /// How far the names lean, in degrees.
    var lean = Bands(side: 0, top: 0)
    /// How far leaning names end from the squares.
    var end = Bands(side: 0, top: 0)
    /// The sizes of the letters and icons.
    var letters = Bands(side: 13, top: 13)
    var titleLetters: CGFloat = 13
    /// The height of a title's line, or of its two lines.
    var titleHeight: CGFloat = 16
    var tile: CGFloat = 20
    /// Which of the two looks that take turns shows, from the first at 0 to the second at 1.
    var turn: CGFloat = 0
    /// How far the lines at the edge show past the squares, which they don't where the grid slides.
    var bleed: CGFloat = 0

    /// The room at the left of the squares, and above them.
    var left: CGFloat { titles.side + names.side + icons.side }
    var head: CGFloat { titles.top + names.top + icons.top }
    /// How far the squares have slid.
    var slid: CGPoint { CGPoint(x: first.x * square.width, y: first.y * square.height) }

    func geometry(of definition: GridDefinition) -> BoardGeometry {
        BoardGeometry(definition: definition, rows: definition.rowCategories, columns: definition.columnCategories, square: square)
    }

    // MARK: For SwiftUI

    /// The same as numbers that SwiftUI can go between.
    var numbers: Numbers {
        get {
            var numbers = Numbers.zero
            for (index, path) in Self.paths.enumerated() { numbers.values[index] = Double(self[keyPath: path]) }
            return numbers
        }
        set { for (index, path) in Self.paths.enumerated() { self[keyPath: path] = CGFloat(newValue.values[index]) } }
    }

    /// Every number, so that none is forgotten on one of the two ways. There can be 32.
    nonisolated(unsafe) static let paths: [WritableKeyPath<GridMoment, CGFloat>] = [
        \.square.width, \.square.height, \.titles.side, \.titles.top, \.names.side, \.names.top, \.icons.side, \.icons.top,
        \.view.width, \.view.height, \.first.x, \.first.y, \.origin.x, \.origin.y, \.titleShare, \.nameShare, \.iconShares.side, \.iconShares.top,
        \.lean.side, \.lean.top, \.end.side, \.end.top, \.letters.side, \.letters.top, \.titleLetters, \.titleHeight, \.tile, \.turn, \.bleed
    ]

    struct Numbers: VectorArithmetic {
        var values: SIMD32<Double>

        static let zero = Numbers(values: .zero)
        static func + (one: Numbers, other: Numbers) -> Numbers { Numbers(values: one.values + other.values) }
        static func - (one: Numbers, other: Numbers) -> Numbers { Numbers(values: one.values - other.values) }
        mutating func scale(by factor: Double) { values *= factor }
        var magnitudeSquared: Double { (values * values).sum() }
    }
}
