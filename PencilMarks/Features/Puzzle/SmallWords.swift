// The size of the words on the puzzle screen's small buttons.

import SwiftUI
import UIKit

/// One size and one width of letters for buttons that show together.
struct SmallWords: Equatable {
    var size: CGFloat
    /// 1 for narrower letters, so that they can be larger, and 0 for usual ones. In between only while a button moves.
    var narrowness: CGFloat
    var isNarrow: Bool { narrowness > 0.5 }
    /// The words would be too small to read, so the buttons have only their symbols.
    var isSymbolsOnly = false

    static let usual: CGFloat = 15
    private static let least: CGFloat = 8
    private static let leastRead: CGFloat = 9
    /// Below this the letters become narrow.
    private static let leastWide: CGFloat = 12

    /// The words of each of the whole grid's buttons. Most share one size. Long words in what can be a
    /// narrow place have their own, so that they make no others smaller: what taps do, and Highlight.
    static func each(of buttons: [WholeGridCorner.Slot]) -> [WholeGridCorner.Control: SmallWords] {
        let alike = buttons.filter { ![.zoom, .tool, .highlight, .labels].contains($0.control) }
        let shared = SmallWords(buttons: alike.map { ($0.control, $0.frame.width) }), most = shared.isSymbolsOnly ? usual : shared.size
        return Dictionary(uniqueKeysWithValues: buttons.map { button in
            switch button.control {
            case .tool: (.tool, own(.tool, width: button.frame.width, most: most))
            case .labels: (.labels, WholeGridLabelsToggles.Cut(button.frame.size).words)
            case .highlight: (.highlight, own(.highlight, width: button.frame.width, most: most))
            default: (button.control, shared)
            }
        })
    }

    /// The words of one button by itself. Smaller than others they are still read.
    static func own(_ control: WholeGridCorner.Control, width: CGFloat, most: CGFloat = usual) -> SmallWords {
        SmallWords(buttons: [(control, width)], most: most, leastRead: least)
    }

    /// For the buttons of the whole grid, in all of which every word fits.
    init(buttons: [(control: WholeGridCorner.Control, width: CGFloat)], most: CGFloat = usual, leastRead: CGFloat = Self.leastRead) {
        self.init(places: buttons.map { ($0.control.words, $0.width) }, most: most, leastRead: leastRead)
    }

    /// For buttons of one width with these words.
    init(words: [String], width: CGFloat, most: CGFloat = usual) {
        self.init(places: [(words, width)], most: most, leastRead: Self.leastRead)
    }

    /// The largest size, up to `most`, at which every word fits its button. Below `leastRead` there are only symbols.
    private init(places: [(words: [String], width: CGFloat)], most: CGFloat, leastRead: CGFloat) {
        // Each size is measured, since small letters stand further apart.
        func largest(_ width: UIFont.Width) -> CGFloat? {
            stride(from: most, through: Self.least, by: -0.5).first { size in
                let font = UIFont.systemFont(ofSize: size, weight: .semibold, width: width)
                return places.allSatisfy { place in
                    place.words.allSatisfy { ($0 as NSString).size(withAttributes: [.font: font]).width <= place.width - 4 }
                }
            }
        }
        let wide = largest(.standard) ?? 0
        let isNarrow = wide < Self.leastWide
        narrowness = isNarrow ? 1 : 0
        let fitting = isNarrow ? min(Self.leastWide, largest(.condensed) ?? 0) : wide
        size = max(Self.least, fitting)
        isSymbolsOnly = fitting < leastRead
    }
}

extension WholeGridCorner.Control {
    /// The words its button can show that could be the longest.
    var words: [String] {
        switch self {
        case .labels: WholeGridLabels.each.map(\.word)
        case .zoom: ["Zoom"]
        case .clues: [PuzzleTab.clues.rawValue]
        case .matches: [PuzzleTab.matches.rawValue]
        case .notes: [PuzzleTab.notes.rawValue]
        case .category: ["Category"]
        case .highlight: ["Highlight"]
        case .crossOut: ["Cross Out"]
        case .undo: ["Undo"]
        case .tool: ["Everything"]
        }
    }
}

extension EnvironmentValues {
    /// How the words of the whole grid's small buttons are drawn; nil for buttons of the usual size.
    @Entry var smallWords: SmallWords?
}
