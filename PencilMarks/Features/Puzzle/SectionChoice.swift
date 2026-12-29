// Choosing a section of the whole grid to zoom in on: whether it goes on,
// and what a tap means while it does.

import Observation
import SwiftUI

/// Whether the person is choosing a section. While they are, every other
/// control is off, and a tap on one only ends the choosing. Never saved.
@MainActor
@Observable
final class SectionChoice {
    /// The coordinate space of everything under the title bar.
    nonisolated static let space = "puzzle"
    /// How soon the second tap of a double tap comes.
    private static let doubleTap = Duration.milliseconds(350)
    /// How far it can be from the first.
    private static let reach: CGFloat = 24

    private(set) var isOn = false
    /// The section under the finger, whose two titles light up.
    var pressed: GridBlock?
    /// Goes up when a tap hit nothing, which makes the sections blink.
    private(set) var misses = 0
    /// Where the second tap of a double tap would land, just after a change. It
    /// takes that tap, which was not meant for what is there now.
    private(set) var shield: CGRect?
    @ObservationIgnored private var changes = 0

    /// Whether the title bar's buttons only end the choosing, or take the second tap of having done so.
    var holdsTitleBar: Bool { isOn || shield == .zero }

    /// Starts from a button, whose place is given.
    func start(from button: CGRect) {
        isOn = true
        hold(button)
        say("Choose a section")
    }

    /// Ends the choosing without a section. `place` is what was tapped, if it is under the title bar.
    /// The second tap of the double tap that started it doesn't: it can come before the shield is on screen.
    func cancel(from place: CGRect = .zero) {
        guard isOn, shield?.contains(CGPoint(x: place.midX, y: place.midY)) != true else { return }
        end(at: place)
        say("Zoom canceled")
    }

    func cancel(at point: CGPoint) { cancel(from: Self.around(point)) }

    /// Ends it with a section chosen by a tap, or by VoiceOver, which has no place.
    func choose(at point: CGPoint?) { end(at: point.map(Self.around)) }

    func miss() { misses += 1 }

    private func end(at place: CGRect?) {
        isOn = false
        pressed = nil
        if let place { hold(place) }
    }

    private func hold(_ place: CGRect) {
        shield = place
        changes += 1
        let change = changes
        Task {
            try? await Task.sleep(for: Self.doubleTap)
            if change == changes { shield = nil }
        }
    }

    private static func around(_ point: CGPoint) -> CGRect {
        CGRect(x: point.x, y: point.y, width: 0, height: 0).insetBy(dx: -reach, dy: -reach)
    }

    private func say(_ words: String) {
        var words = AttributedString(words)
        // Not to be lost under the name of the button just pressed.
        words.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(words).post()
    }
}

/// What a tap on the whole grid means while a section is chosen. Pure maths,
/// measured from the top left of the grid with its titles and names.
struct SectionTargets {
    enum Target: Equatable {
        case section(GridBlock)
        /// A name beside the grid, or a title that is a button, which only ends the choosing.
        case name
        case nothing
    }

    let geometry: BoardGeometry
    /// Where the squares start, and the titles end.
    let squares: CGPoint
    let titleBand: CGFloat
    /// Names or icons are between the two.
    let hasNames: Bool
    /// The titles can be tapped when nothing is chosen.
    let hasTitleButtons: Bool
    /// How far the names over the columns move to the left for each point they are higher.
    var slope: CGFloat = 0
    /// How far the names beside the rows move up for each point they are farther from the squares.
    var sideSlope: CGFloat = 0
    /// The room between the squares and the leaning names, for icons, which stand straight.
    var straight: CGFloat = 0

    /// The space between a section's button and the section's edge.
    static let inset: CGFloat = 2
    /// How far beside a section a tap still means it.
    static let near: CGFloat = 13
    /// How far a finger can move and still tap.
    static let slack: CGFloat = 8

    func button(of section: GridBlock) -> CGRect? {
        geometry.frame(of: section)?.offsetBy(dx: squares.x, dy: squares.y).insetBy(dx: Self.inset, dy: Self.inset)
    }

    func target(at point: CGPoint) -> Target {
        let distances = geometry.blocks.compactMap { section in button(of: section).map { (section, Self.distance(from: point, to: $0)) } }
        guard let (section, distance) = distances.min(by: { $0.1 < $1.1 }), distance == 0 || !isName(point) else { return .name }
        return distance < Self.near ? .section(section) : isTitle(point) ? .name : .nothing
    }

    /// Whether a finger that went from one point to another dragged, which isn't a tap.
    static func isDrag(from start: CGPoint, to end: CGPoint) -> Bool { hypot(end.x - start.x, end.y - start.y) > slack }

    private func isTitle(_ point: CGPoint) -> Bool {
        guard hasTitleButtons else { return false }
        let isSide = (0..<squares.x).contains(point.x) && (squares.y..<squares.y + geometry.size.height).contains(point.y)
        let isTop = (0..<squares.y).contains(point.y) && (squares.x..<squares.x + geometry.size.width).contains(point.x)
        return isSide || isTop
    }

    private func isName(_ point: CGPoint) -> Bool {
        guard hasNames else { return false }
        let atRows = point.y + max(0, squares.x - straight - point.x) * sideSlope
        let isSide = (titleBand..<squares.x).contains(point.x) && (squares.y..<squares.y + geometry.size.height).contains(atRows)
        let atSquares = point.x + max(0, squares.y - straight - point.y) * slope
        let isTop = (titleBand..<squares.y).contains(point.y) && (squares.x..<squares.x + geometry.size.width).contains(atSquares)
        return isSide || isTop
    }

    private static func distance(from point: CGPoint, to box: CGRect) -> CGFloat {
        hypot(max(box.minX - point.x, 0, point.x - box.maxX), max(box.minY - point.y, 0, point.y - box.maxY))
    }
}

/// Lies over what is off while a section is chosen: a tap there ends it and does nothing else.
struct ChoiceCover: View {
    let choice: SectionChoice

    var body: some View {
        if choice.isOn {
            Color.clear
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture(coordinateSpace: .named(SectionChoice.space)).onEnded { choice.cancel(at: $0.location) })
                .accessibilityHidden(true)
        }
    }
}

/// Takes the second tap of a double tap, for a moment and only where the first one was.
struct DoubleTapShield: View {
    let choice: SectionChoice

    var body: some View {
        if let place = choice.shield, !place.isEmpty {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {}
                .frame(width: place.width, height: place.height)
                .position(x: place.midX, y: place.midY)
                .accessibilityHidden(true)
        }
    }
}
