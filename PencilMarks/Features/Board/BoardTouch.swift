// What a finger on the squares means: a tap marks the square under it when
// it lifts, and a slide crosses out a straight run of squares.

import CoreGraphics
import Observation
import SwiftUI
import UIKit

/// The squares under a finger that is down.
struct BoardPress: Equatable {
    /// The square the finger is on now; its two names light up.
    var square: CellAddress
    /// Every square lifting the finger would mark, the first one touched first.
    var run: [CellAddress]
}

/// The finger on the grid, in an object of its own so that only the names,
/// the pressed squares and the status row are redrawn while it moves.
@MainActor
@Observable
final class BoardTouch {
    fileprivate(set) var press: BoardPress?
    /// The last tap that only canceled something.
    @ObservationIgnored var canceled: ScreenTap?
}

/// A tap by its time and its place on the screen.
struct ScreenTap {
    /// When the finger lifted, as touches count it.
    var time: TimeInterval
    var point: CGPoint

    /// How soon the second tap of a double tap comes, and how far it can be from the first.
    static let soon: TimeInterval = 0.35
    static let near: CGFloat = 24

    /// Whether a finger that comes down then and there is the second tap of a double tap. By the touches' own times,
    /// since the screen may not have been redrawn between the two.
    func isFollowed(at time: TimeInterval, _ point: CGPoint) -> Bool {
        time - self.time <= Self.soon && abs(point.x - self.point.x) <= Self.near && abs(point.y - self.point.y) <= Self.near
    }
}

/// Follows one finger from touching the squares to lifting. Pure maths.
struct BoardTouchTracker {
    enum Outcome: Equatable {
        case none
        case tap(CellAddress)
        case slide([CellAddress])
    }

    let geometry: BoardGeometry
    /// Sliding crosses squares out, so it only works with Everything or Cross.
    /// With the other tools the finger can move on to a different square.
    let canSlide: Bool
    private let start: BoardHit
    private(set) var press: BoardPress?

    /// How far past its square a finger may roll and still mean that square.
    static let slack: CGFloat = 10
    /// How far outside the squares a finger has to go to change its mind.
    static let letGo: CGFloat = 44

    /// Nil when the finger landed on no square.
    init?(geometry: BoardGeometry, at point: CGPoint, canSlide: Bool) {
        guard let hit = geometry.hit(at: point) else { return nil }
        self.geometry = geometry
        self.canSlide = canSlide
        start = hit
        press = BoardPress(square: hit.address, run: [hit.address])
    }

    mutating func move(to point: CGPoint) {
        guard let first = geometry.frame(of: start), let block = geometry.frame(of: start.block) else { return }
        if first.insetBy(dx: -Self.slack, dy: -Self.slack).contains(point) {
            press = BoardPress(square: start.address, run: [start.address])
        } else if !block.insetBy(dx: -Self.letGo, dy: -Self.letGo).contains(point) {
            press = nil
        } else {
            let inside = CGPoint(x: min(max(point.x, block.minX), block.maxX - 1),
                                 y: min(max(point.y, block.minY), block.maxY - 1))
            guard let end = geometry.hit(at: inside) else { return }
            if canSlide {
                let run = start.block.run(from: start.address, to: end.address)
                press = BoardPress(square: run[run.count - 1], run: run)
            } else {
                press = BoardPress(square: end.address, run: [end.address])
            }
        }
    }

    /// What lifting the finger now does.
    var outcome: Outcome {
        guard let press else { return .none }
        return press.run.count > 1 ? .slide(press.run) : .tap(press.square)
    }
}

/// Reports one finger from the moment it touches. When the squares can
/// scroll, a drag the way they scroll is left to the scrolling.
final class SquareTouchRecognizer: UIGestureRecognizer {
    /// The ways the squares scroll.
    var scrolling: Axis.Set = []

    /// The finger, and when and where it came down.
    private(set) var first: (touch: UITouch, point: CGPoint, time: TimeInterval)?
    private var isDecided = false
    /// The finger moved, and not to scroll.
    var hasDragged: Bool { isDecided }
    /// How far a finger moves before it is a drag.
    private static let dragDistance: CGFloat = 10

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard first == nil, let touch = touches.first else {
            touches.forEach { ignore($0, for: event) }
            return
        }
        first = (touch, touch.location(in: nil), touch.timestamp)
        state = .began
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let first, touches.contains(first.touch) else { return }
        let now = first.touch.location(in: nil)
        let across = abs(now.x - first.point.x), down = abs(now.y - first.point.y)
        if !isDecided, max(across, down) > Self.dragDistance {
            isDecided = true
            if scrolling.contains(across > down ? .horizontal : .vertical) {
                state = .cancelled
                return
            }
        }
        state = .changed
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let first, touches.contains(first.touch) else { return }
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .cancelled
    }

    override func reset() {
        first = nil
        isDecided = false
    }

    // Scrolling goes on beside this one; anything else (a swipe back) waits.
    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { scrolling.isEmpty || !(other.view is UIScrollView) }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
}

/// Turns the finger on the squares into taps and slides on a puzzle.
struct SquareTouchGesture: UIGestureRecognizerRepresentable {
    let geometry: BoardGeometry
    let scrolling: Axis.Set
    let canSlide: Bool
    let touch: BoardTouch
    /// The squares can be slid and not marked.
    let isOff: Bool
    /// Called when a finger slid over squares that are off, and not to scroll them.
    let onDragWhileOff: () -> Void
    let onLift: (BoardTouchTracker.Outcome) -> Void

    final class Coordinator {
        var tracker: BoardTouchTracker?
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> SquareTouchRecognizer {
        let recognizer = SquareTouchRecognizer()
        recognizer.scrolling = scrolling
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: SquareTouchRecognizer, context: Context) {
        recognizer.scrolling = scrolling
    }

    func handleUIGestureRecognizerAction(_ recognizer: SquareTouchRecognizer, context: Context) {
        let point = context.converter.localLocation
        switch recognizer.state {
        case .began:
            let isSecond = recognizer.first.map { touch.canceled?.isFollowed(at: $0.time, $0.point) == true } ?? false
            context.coordinator.tracker = isOff || isSecond ? nil : BoardTouchTracker(geometry: geometry, at: point, canSlide: canSlide)
        case .changed:
            context.coordinator.tracker?.move(to: point)
        case .ended:
            let outcome = context.coordinator.tracker?.outcome ?? .none
            context.coordinator.tracker = nil
            if outcome != .none { onLift(outcome) }
            if isOff, recognizer.hasDragged { onDragWhileOff() }
        default:
            context.coordinator.tracker = nil
        }
        let press = context.coordinator.tracker?.press
        if touch.press != press { touch.press = press }
    }
}
