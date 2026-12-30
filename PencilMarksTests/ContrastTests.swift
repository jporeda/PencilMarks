// Tests that words, signs and edges can be told from what is behind them, in light and dark.

import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct ContrastTests {
    /// Light and dark, on a page, in a sheet over one, and with Increase Contrast.
    private static let looks: [UITraitCollection] = [UIUserInterfaceStyle.light, .dark].flatMap { style in
        [UIUserInterfaceLevel.base, .elevated].flatMap { level in
            [UIAccessibilityContrast.normal, .high].map { contrast in
                UITraitCollection { traits in
                    traits.userInterfaceStyle = style
                    traits.userInterfaceLevel = level
                    traits.accessibilityContrast = contrast
                }
            }
        }
    }

    /// The least contrast between two colors in any look, or in the dark ones only.
    private func least(_ color: Color, on back: Color, over page: Color? = nil, inDarkOnly: Bool = false) -> CGFloat {
        Self.looks.filter { !inDarkOnly || $0.userInterfaceStyle == .dark }.map { traits in
            PageColor.contrast(UIColor(color), page.map { Self.blend(back, over: $0, in: traits) } ?? UIColor(back), in: traits)
        }.min() ?? 0
    }

    /// What a see-through color looks like over another.
    private static func blend(_ color: Color, over page: Color, in traits: UITraitCollection) -> UIColor {
        func parts(_ color: Color) -> [CGFloat] {
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            UIColor(color).resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            return [red, green, blue, alpha]
        }
        let over = parts(color), under = parts(page)
        let mixed = (0..<3).map { over[$0] * over[3] + under[$0] * (1 - over[3]) }
        return UIColor(red: mixed[0], green: mixed[1], blue: mixed[2], alpha: 1)
    }

    @Test func contrastIsMeasuredAsOnTheWeb() {
        let traits = UITraitCollection(userInterfaceStyle: .light)
        #expect(abs(PageColor.contrast(.white, .black, in: traits) - 21) < 0.01)
        #expect(PageColor.contrast(.red, .red, in: traits) == 1)
        #expect(abs(PageColor.contrast(UIColor(red: 1, green: 0, blue: 0, alpha: 1), .white, in: traits) - 4) < 0.01)
    }

    @Test func redWordsCanBeReadWhereverTheyStand() {
        for back in [PageColor.page, PageColor.card, PageColor.box, PageColor.tableHead, PageColor.archiveButton] {
            #expect(least(PageColor.problem, on: back) >= 4.5)
        }
        for back in [PageColor.field, PageColor.boxButton] {
            #expect(least(PageColor.problem, on: back, over: PageColor.card) >= 4.5)
        }
    }

    @Test(arguments: ItemIconColor.allCases)
    func theCheckMarkStandsOutOnEveryIconColor(color: ItemIconColor) {
        #expect(least(PageColor.iconColorCheck(on: color.color), on: color.color) >= 3)
    }

    @Test func theUndoBarStandsOutInDarkMode() {
        for back in [PageColor.page, PageColor.card, PageColor.undoBar] {
            #expect(least(PageColor.undoBarEdge, on: back, inDarkOnly: true) >= 3)
        }
        // In light mode the bar itself does.
        let light = UITraitCollection(userInterfaceStyle: .light)
        for back in [PageColor.page, PageColor.card] {
            #expect(PageColor.contrast(UIColor(PageColor.undoBar), UIColor(back), in: light) >= 3)
        }
        #expect(least(PageColor.undoBarText, on: PageColor.undoBar) >= 4.5)
        #expect(least(PageColor.undoBarLink, on: PageColor.undoBar) >= 4.5)
    }

    @Test func theNewBadgeCanBeRead() {
        #expect(least(PageColor.newBadgeText, on: PageColor.newBadge) >= 4.5)
    }

    @Test func aCardIsLessRoundThanTheBoxItIsIn() {
        #expect(Corner.card < Corner.box)
    }
}
