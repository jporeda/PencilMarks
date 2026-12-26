// Proves the sample puzzle has exactly one answer and needs every clue, by
// trying every possible answer. The clue rules live here only, never in the app.

import Foundation
import Testing
@testable import PencilMarks

/// One possible answer: for each guest (by position), the room, thing and hour.
private struct Answer {
    var room: [String]
    var thing: [String]
    var hour: [Int]
    var guests: [String]

    func room(of guest: String) -> String { room[guests.firstIndex(of: guest)!] }
    func hour(of guest: String) -> Int { hour[guests.firstIndex(of: guest)!] }
    func thing(of guest: String) -> String { thing[guests.firstIndex(of: guest)!] }
    func hour(inRoom name: String) -> Int { hour[room.firstIndex(of: name)!] }
    func hour(finding name: String) -> Int { hour[thing.firstIndex(of: name)!] }
    func room(finding name: String) -> String { room[thing.firstIndex(of: name)!] }
}

/// Each clue's exact wording with what it means.
private let rules: [(text: String, holds: @Sendable (Answer) -> Bool)] = [
    ("Theo found the map.",
     { $0.thing(of: "Theo") == "Map" }),
    ("The button was found in the cellar.",
     { $0.room(finding: "Button") == "Cellar" }),
    ("Theo searched one hour after the person who found the coin.",
     { $0.hour(of: "Theo") == $0.hour(finding: "Coin") + 1 }),
    ("Priya searched one hour before the person who searched the attic.",
     { $0.hour(of: "Priya") == $0.hour(inRoom: "Attic") - 1 }),
    ("Theo searched earlier than Nora.",
     { $0.hour(of: "Theo") < $0.hour(of: "Nora") }),
    ("Nora searched the attic or the kitchen.",
     { ["Attic", "Kitchen"].contains($0.room(of: "Nora")) }),
    ("Omar searched later than the person who found the feather.",
     { $0.hour(of: "Omar") > $0.hour(finding: "Feather") })
]

private func orderings<T>(_ items: [T]) -> [[T]] {
    guard items.count > 1 else { return [items] }
    return items.indices.flatMap { index in
        var rest = items
        let first = rest.remove(at: index)
        return orderings(rest).map { [first] + $0 }
    }
}

private func everyAnswer() -> [Answer] {
    let categories = SamplePuzzle.draft.categories
    let hours = orderings(categories[3].items.map { Int($0.prefix(1))! })
    let rooms = orderings(categories[1].items)
    let things = orderings(categories[2].items)
    return rooms.flatMap { room in
        things.flatMap { thing in
            hours.map { Answer(room: room, thing: thing, hour: $0, guests: categories[0].items) }
        }
    }
}

struct SamplePuzzleTests {
    @Test func draftIsAReadyToSaveFourByFour() {
        let draft = SamplePuzzle.draft
        #expect(draft.problems.isEmpty)
        #expect(draft.cleaned == draft)
        #expect(draft.title.hasPrefix("Sample: "))
        #expect(draft.categories.count == 4)
        #expect(draft.categories.allSatisfy { $0.items.count == 4 })
        #expect(draft.categories.flatMap { [$0.name] + $0.items }.allSatisfy { $0.count <= 20 })
        #expect((6...9).contains(draft.clueTexts.count))
    }

    /// Rewording, adding or removing a clue must come with its rule.
    @Test func everyClueHasItsRuleHere() {
        #expect(SamplePuzzle.draft.clueTexts == rules.map(\.text))
    }

    @Test func exactlyOneAnswerSatisfiesEveryClue() {
        let all = everyAnswer()
        #expect(all.count == 24 * 24 * 24)
        #expect(all.filter { answer in rules.allSatisfy { $0.holds(answer) } }.count == 1)
    }

    @Test(arguments: rules.indices)
    func everyClueIsNeeded(without removed: Int) {
        let others = rules.indices.filter { $0 != removed }.map { rules[$0] }
        let answers = everyAnswer().lazy.filter { answer in others.allSatisfy { $0.holds(answer) } }
        #expect(answers.prefix(2).count(where: { _ in true }) > 1, "redundant: \(rules[removed].text)")
    }
}
