// What is typed in the adding box and what came of each name, kept apart
// from the box so the rules for Return, paste and Done can be tested.

import Foundation

/// The state of the box that adds items to a category, one after another.
struct AddingEntry: Equatable {
    /// What one edit of the name field was.
    enum Edit: Equatable {
        case typed
        case pressedReturn
        case pasted([String])
    }

    private(set) var text = ""
    /// What the field last reported. It differs from `text` after a change
    /// made here, until the field has been redrawn with it.
    private var shown = ""
    /// How many line breaks of Returns in the empty field it may still have.
    /// One can end up after the next letter typed, and is no Return then.
    private var leftover = 0
    /// The icon the person chose for the name being typed.
    var chosenIcon: ItemIcon?
    /// What is wrong with the name in the field.
    private(set) var problem: String?
    /// Every name added since the box opened, newest first.
    private(set) var added: [String] = []
    /// The list just pasted, until something else is added.
    private(set) var paste: PasteOutcome?

    var isEmpty: Bool { text.trimmed.isEmpty }

    /// Takes a new value of the field and says what the edit was. A line
    /// break at the end of one name is Return; a list pasted in is taken
    /// out of the field, which keeps what was typed before it.
    mutating func edit(to reported: String) -> Edit {
        // Keys pressed before the field is redrawn come after its old text.
        let isStale = shown != text && reported.hasPrefix(shown)
        let new = isStale ? text + reported.dropFirst(shown.count) : reported
        shown = reported
        let inserted = PastedNames.inserted(from: text, to: new)
        let names = PastedNames.names(in: inserted) ?? []
        let breaks = reported.count(where: \.isNewline)
        if breaks == 0 { leftover = 0 }
        if breaks > 0, breaks <= leftover, names.count < 2 {
            let line = String(new.filter { !$0.isNewline })
            if line != text { problem = nil }
            text = line
            return .typed
        }
        if inserted.last?.isNewline == true, inserted.count(where: \.isNewline) == 1 {
            text = text.isEmpty ? names.first ?? "" : String(new.filter { !$0.isNewline })
            return .pressedReturn
        }
        if names.count > 1 { return .pasted(names) }
        let line = String(new.filter { !$0.isNewline })
        if line != text { problem = nil }
        text = line
        return .typed
    }

    /// Notes that the field has been redrawn and shows `text`.
    mutating func fieldWasRedrawn() {
        if shown != text { shown = text }
    }

    /// Return in an empty field: `text` is the line break the field shows, until `dropLineBreak()`.
    mutating func keepLineBreak() {
        guard isEmpty else { return }
        text = shown
        leftover = shown.count(where: \.isNewline)
    }

    /// Clears the field of line breaks, unless a name was begun meanwhile.
    mutating func dropLineBreak() {
        if isEmpty { text = "" }
    }

    /// Return or Add: adds the name and clears the field for the next one.
    /// Does nothing with an empty field. Returns the name when it was added.
    mutating func add(suggesting icon: ItemIcon, _ save: (String, ItemIcon) -> String?) -> String? {
        guard !isEmpty else { return nil }
        let name = text.trimmed
        problem = save(name, chosenIcon ?? icon)
        guard problem == nil else { return nil }
        added.insert(name, at: 0)
        text = ""
        chosenIcon = nil
        paste = nil
        return name
    }

    /// Notes what came of a pasted list.
    mutating func take(_ outcome: PasteOutcome) {
        problem = outcome.problem
        guard problem == nil else { return }
        added.insert(contentsOf: outcome.added.reversed(), at: 0)
        paste = outcome
    }

    /// Takes the pasted names out again; `remove` answers with what went wrong, or nil.
    mutating func undoPaste(_ remove: ([String]) -> String?) {
        guard let paste else { return }
        problem = remove(paste.added)
        guard problem == nil else { return }
        let names = Set(paste.added)
        added.removeAll { names.contains($0) }
        self.paste = nil
    }

    var countText: String { added.isEmpty ? "No names added yet" : "\(added.count) added" }
}

/// What came of adding a pasted list.
struct PasteOutcome: Equatable {
    /// The names added, in the list's order.
    let added: [String]
    /// Names the category had already, or that came twice.
    let leftOutCount: Int
    /// What went wrong when nothing could be saved.
    let problem: String?

    /// Such as "Added 5. Left out 1 already here."
    var text: String {
        let first = added.isEmpty ? "Nothing added." : "Added \(added.count)."
        return leftOutCount > 0 ? "\(first) Left out \(leftOutCount) already here." : first
    }
}
