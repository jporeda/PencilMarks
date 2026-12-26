// What is typed in a name sheet and what came of saving it, kept apart
// from the sheet so the rules for Return, Save and Done can be tested.

import Foundation

/// The text of one name sheet. A sheet that keeps open (adding names to a
/// list) takes one name after another; any other sheet takes one name and
/// is then finished.
struct SeriesNameEntry: Equatable {
    var text: String
    /// True for a sheet that stays open after a name is saved, with the
    /// field cleared for the next one.
    let keepsOpen: Bool
    /// What was wrong with the last name tried, worded for the person.
    private(set) var problem: String?
    /// The names saved while the sheet stayed open, oldest first.
    private(set) var added: [String] = []
    /// True once a sheet that takes one name has saved it.
    private(set) var isFinished = false

    init(text: String, keepsOpen: Bool) {
        self.text = text
        self.keepsOpen = keepsOpen
    }

    /// The Return key, or the button that adds another name. `save` saves
    /// a name and answers with what is wrong with it, or nil. Returns true
    /// when the sheet should close now.
    ///
    /// A wrapping field can report one press of Return twice. The second
    /// report finds the sheet finished, the field empty, or the name just
    /// added typed again; each of those does nothing, so no name is saved
    /// twice and no false "already has that name" is shown.
    @discardableResult
    mutating func submit(_ save: (String) -> String?) -> Bool {
        guard !isFinished else { return false }
        if keepsOpen, let last = added.last {
            if text.nameKey == last.nameKey { text = "" }
            if text.trimmed.isEmpty { return false }
        }
        problem = save(text)
        guard problem == nil else { return false }
        if keepsOpen {
            added.append(text.trimmed)
            text = ""
            return false
        }
        isFinished = true
        return true
    }

    /// The sheet's confirming button: Save, or Done on a sheet that keeps
    /// open. Done saves a name still in the field, so typing is not lost,
    /// and closes with nothing typed. Returns true when the sheet should close.
    mutating func confirm(_ save: (String) -> String?) -> Bool {
        guard keepsOpen else { return submit(save) }
        if text.trimmed.isEmpty { return true }
        submit(save)
        return problem == nil
    }

    /// The names added so far in words, such as "Added: Ada, Ben", or nil
    /// before the first.
    var addedText: String? {
        added.isEmpty ? nil : "Added: " + added.joined(separator: ", ")
    }
}
