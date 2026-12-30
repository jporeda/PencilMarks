// Made-up categories and puzzles for the guided photo import's tests.

import Foundation
@testable import PencilMarks

enum Guided {
    static let people = ["Ada", "Ben", "Cy", "Dot"]
    static let places = ["Attic", "Garden", "Cellar", "Hall"]
    static let things = ["Key", "Rope", "Lamp", "Bell"]

    /// A category as a photo of cards gives it: names, and one value for each when `hair` has some.
    static func read(_ category: String, _ names: [String], hair: [String] = [], drawing: Data? = nil) -> CategoryImport {
        var found = CategoryImport(names: names, category: category)
        if !hair.isEmpty {
            let column = CategoryImport.Column(name: "Hair")
            found.columns = [column]
            for (index, value) in hair.enumerated() { found.items[index].values[column.id] = value }
        }
        for index in found.items.indices { found.items[index].drawing = drawing }
        return found
    }

    /// Adds a category read from a photo to be checked, and answers its id.
    @discardableResult
    static func check(_ found: CategoryImport, in work: inout GuidedImport) -> GuidedCategory.ID {
        let category = GuidedCategory(read: found)
        work.add(category)
        return category.id
    }

    /// A puzzle with People, Places and Things in it, four items each, named, with its clues used and no statements.
    static func ready(clues: String = "1. Ada was in the Attic today.\n2. Ben never had the Rope.") -> GuidedImport {
        var work = GuidedImport()
        for (name, items) in [("People", people), ("Places", places), ("Things", things)] {
            _ = work.next(check(read(name, items), in: &work), lists: [])
        }
        work.typeName("Supper")
        work.takeClues(clues)
        work.useClues()
        work.skipStatements()
        return work
    }

    static func id(of name: String, in category: GuidedCategory) -> GuidedCategory.ItemID {
        category.found.items.first { $0.name == name }?.id ?? UUID()
    }
}
