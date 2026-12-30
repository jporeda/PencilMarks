// Tests the colors the app's pages share.

import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct PageStyleTests {
    /// What the system tints (title bars, switches, alerts) and what the pages draw is one blue.
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func theAccentColorIsTheLinkColor(style: UIUserInterfaceStyle) throws {
        let traits = UITraitCollection(userInterfaceStyle: style)
        func parts(_ color: UIColor) -> [Int] {
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            return [red, green, blue, alpha].map { Int(($0 * 255).rounded()) }
        }
        let accent = try #require(UIColor(named: "AccentColor"))
        #expect(parts(accent) == parts(UIColor(PageColor.link)))
    }

    @Test func anExportLeavesNothingBehind() throws {
        let files = try SharedFiles([TransferFile(name: "Manor.csv", data: Data("a".utf8))])
        let url = try #require(files.urls.first)
        #expect(FileManager.default.fileExists(atPath: url.path))
        SharedFiles.removeAll()
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
