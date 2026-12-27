// The icons beside the names in the grid.

import SwiftUI
import Testing
@testable import PencilMarks

@MainActor
struct BoardIconTests {
    private func picture(_ icon: ItemIcon, _ name: String) throws -> Data {
        let renderer = ImageRenderer(content: BoardIcon(icon: icon, name: name))
        renderer.scale = 3
        return try #require(renderer.uiImage?.pngData())
    }

    @Test(arguments: [ItemIcon.letterSymbol, "a symbol this app doesn't know"])
    func aLetterIconShowsTheNamesLetter(symbol: String) throws {
        let icon = ItemIcon(symbol: symbol, color: .blue)
        #expect(try picture(icon, "Ada") == picture(icon, "Alma"))
        #expect(try picture(icon, "Ada") != picture(icon, "Ben"), "both would be plain squares")
    }

    @Test func aSymbolIconDoesNotDependOnTheName() throws {
        let icon = ItemIcon(symbol: "star.fill", color: .blue)
        #expect(try picture(icon, "Ada") == picture(icon, "Ben"))
    }
}
