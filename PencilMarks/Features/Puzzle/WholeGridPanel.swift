// Where the buttons are under a whole grid whose sections are too small
// for buttons in its corner. Pure maths on measured words.

import CoreGraphics
import UIKit

/// Zoom as high as two rows, and beside it the nine other buttons in two rows, as low as
/// a finger allows, so the grid keeps its height. Each is as wide as its word
/// needs, so that all words can be larger.
struct WholeGridPanel: Equatable {
    let slots: [WholeGridCorner.Slot]
    let size: CGSize

    private static let between = WholeGridCorner.between
    private static let finger: CGFloat = 44
    static let height: CGFloat = finger * 2 + between
    private static let rows: [[WholeGridCorner.Control]] = [
        [.clues, .matches, .notes, .category, .highlight], [.labels, .crossOut, .undo, .tool]
    ]

    /// Whether every button can be as wide as a finger needs.
    static func fits(width: CGFloat) -> Bool { width >= (finger + between) * CGFloat(rows[0].count) + height }

    /// `hasLabelsAtRight` is for a puzzle whose buttons are in the grid's corner with other labels: the
    /// place at the bottom right there is then at the bottom right here too, and Zoom at the left.
    init(width: CGFloat, hasLabelsAtRight: Bool) {
        let zoom = Self.height, left = hasLabelsAtRight ? zoom + Self.between : 0
        var slots = [WholeGridCorner.Slot(control: .zoom, frame: CGRect(x: hasLabelsAtRight ? 0 : width - zoom, y: 0, width: zoom, height: zoom))]
        for (index, controls) in Self.rows.enumerated() {
            let controls = hasLabelsAtRight && index == 1 ? Array(controls.dropFirst()) + [.labels] : controls
            var x = left
            for (control, own) in zip(controls, Self.widths(of: controls, sharing: width - zoom - Self.between * CGFloat(controls.count))) {
                slots.append(.init(control: control, frame: CGRect(x: x, y: (Self.finger + Self.between) * CGFloat(index), width: own, height: Self.finger)))
                x += own + Self.between
            }
        }
        self.slots = slots
        size = CGSize(width: width, height: zoom)
    }

    /// The width of each button: its word and an equal share of what is left, but never less than a finger needs.
    private static func widths(of controls: [WholeGridCorner.Control], sharing room: CGFloat) -> [CGFloat] {
        let font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        let words = controls.map { control in
            control.words.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        }
        let share = (room - words.reduce(0, +)) / CGFloat(max(1, words.count))
        let narrow = words.filter { $0 + share < finger }.count
        guard narrow > 0, narrow < words.count else { return words.map { $0 + share } }
        let wide = words.filter { $0 + share >= finger }
        let rest = (room - finger * CGFloat(narrow) - wide.reduce(0, +)) / CGFloat(wide.count)
        return words.map { $0 + share < finger ? finger : $0 + rest }
    }
}
