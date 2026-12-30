// How far the names of a puzzle can lean when a person chooses the angle. Pure maths.

import CoreGraphics

/// The angles a person can choose for one puzzle, in whole degrees from 0.
struct NameAngleLimits: Equatable {
    /// More is harder to read, and saves little.
    static let most = 60

    /// The largest angle there is room for. Nil where the names lie level because each fits over its column.
    var top: Int?
    var side: Int

    subscript(edge: NameLean.Edge) -> Int? { edge == .top ? top : side }

    /// `shown` works out how the names lean in this puzzle when certain angles are asked for.
    init(asked: NameAngles, shown: (NameAngles) -> NameAngles) {
        let now = shown(asked)
        top = now.top.map { _ in Self.largest(.top, asked: asked, now: now, shown: shown) }
        side = Self.largest(.side, asked: asked, now: now, shown: shown)
    }

    /// The largest angle at one edge that is followed. An angle that was chosen for the other edge is kept, and one that
    /// wasn't gives way.
    private static func largest(_ edge: NameLean.Edge, asked: NameAngles, now: NameAngles, shown: (NameAngles) -> NameAngles) -> Int {
        let other: NameLean.Edge = edge == .top ? .side : .top
        func fits(_ degrees: Int) -> Bool {
            var angles = asked
            angles[edge] = CGFloat(degrees)
            let found = shown(angles)
            let isKept = asked[other] == nil || found[other] ?? 0 > (now[other] ?? 0) - 1
            return found[edge] ?? 0 >= CGFloat(degrees) && isKept
        }
        // Every angle under one that fits does too.
        var fitting = 0, tooFar = most + 1
        while tooFar - fitting > 1 {
            let middle = (fitting + tooFar) / 2
            if fits(middle) { fitting = middle } else { tooFar = middle }
        }
        return fitting
    }

    /// What a slider shows: the angle that was chosen, as far as there is room for it here, or else the one the names have.
    func value(_ edge: NameLean.Edge, asked: NameAngles, now: NameAngles) -> Int {
        min(Int(asked[edge] ?? now[edge] ?? 0), self[edge] ?? 0)
    }
}

extension LabeledGridLayout {
    /// How the names lean.
    var angles: NameAngles { NameAngles(top: lean?.degrees, side: sideLean?.degrees ?? 0) }
}

extension BoardLayout {
    /// How the names of the open section lean.
    var angles: NameAngles {
        NameAngles(top: geometry.columns.allSatisfy(turned.contains) ? lean?.degrees : nil, side: sideLean?.degrees ?? 0)
    }
}
