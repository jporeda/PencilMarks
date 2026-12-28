// The size of the words on the whole grid's small buttons.

import SwiftUI
import UIKit

/// One size and one width of letters for all the buttons that show together.
struct SmallWords: Equatable {
    var size: CGFloat
    /// Narrower letters, so that they can be larger.
    var isNarrow: Bool
    /// The words would be too small to read, so the buttons have only their symbols.
    var isSymbolsOnly = false

    static let usual: CGFloat = 15
    private static let least: CGFloat = 8
    private static let leastRead: CGFloat = 9
    /// Below this the letters become narrow.
    private static let leastWide: CGFloat = 12

    /// The largest size at which every word fits its button.
    init(buttons: [(control: WholeGridCorner.Control, width: CGFloat)]) {
        // Each size is measured, since small letters stand further apart.
        func largest(_ width: UIFont.Width) -> CGFloat {
            stride(from: Self.usual, to: Self.least, by: -0.5).first { size in
                let font = UIFont.systemFont(ofSize: size, weight: .semibold, width: width)
                return buttons.allSatisfy { button in
                    (button.control.longestWord as NSString).size(withAttributes: [.font: font]).width <= button.width - 4
                }
            } ?? Self.least
        }
        let wide = largest(.standard)
        isNarrow = wide < Self.leastWide
        size = isNarrow ? min(Self.leastWide, largest(.condensed)) : wide
        isSymbolsOnly = size < Self.leastRead
    }
}

extension WholeGridCorner.Control {
    /// The longest word its button can show.
    var longestWord: String {
        switch self {
        case .names: "Names"
        case .icons: "Icons"
        case .zoom: "Zoom"
        case .clues: PuzzleTab.clues.rawValue
        case .matches: PuzzleTab.matches.rawValue
        case .notes: PuzzleTab.notes.rawValue
        case .category: "Category"
        case .highlight: "Highlight"
        case .crossOut: "Cross Out"
        case .tool: "Everything"
        }
    }
}

extension EnvironmentValues {
    /// How the words of the whole grid's small buttons are drawn; nil for buttons of the usual size.
    @Entry var smallWords: SmallWords?
}
