// The text field used for every name in the setup form, and the order the
// Return key moves through them.

import SwiftUI

/// Each place the keyboard can be in the setup form.
enum SetupField: Hashable {
    case title
    case categoryName(Int)
    case item(category: Int, item: Int)
    case clues

    /// Where Return goes from here: name, then each category and its items,
    /// then the clues.
    func next(categoryCount: Int, itemCount: Int) -> SetupField {
        switch self {
        case .title:
            return .categoryName(0)
        case .categoryName(let category):
            return .item(category: category, item: 0)
        case .item(let category, let item):
            if item + 1 < itemCount { return .item(category: category, item: item + 1) }
            return category + 1 < categoryCount ? .categoryName(category + 1) : .clues
        case .clues:
            return .clues
        }
    }
}

/// Keeps a name on one line of text even though its field can wrap.
enum SetupText {
    /// Removes line breaks from an edited name. `pressedReturn` is true when
    /// a line break is the only change, or the edit ends with a line break, which is how a wrapping field
    /// reports the Return key, even when other letters arrived in the same
    /// edit. Line breaks inside the text (a pasted name) become spaces.
    static func singleLine(_ new: String, was old: String) -> (text: String, pressedReturn: Bool) {
        guard new.contains(where: \.isNewline) else { return (new, false) }
        if new.components(separatedBy: .newlines).joined() == old { return (old, true) }
        let pressedReturn = new.last?.isNewline == true
        let text = new.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return (text, pressedReturn)
    }
}

/// A name field that wraps instead of cutting a long name off, and moves to
/// the next field on Return.
struct SetupNameField: View {
    let prompt: String
    let accessibilityName: String
    @Binding var text: String
    let field: SetupField
    let focus: FocusState<SetupField?>.Binding
    let onReturn: () -> Void

    var body: some View {
        TextField(prompt, text: singleLineText, axis: .vertical)
            .focused(focus, equals: field)
            .submitLabel(.next)
            .textInputAutocapitalization(.sentences)
            .autocorrectionDisabled()
            .onSubmit(onReturn)
            .accessibilityLabel(accessibilityName)
    }

    /// A wrapping field may type a line break for Return instead of submitting.
    private var singleLineText: Binding<String> {
        Binding {
            text
        } set: { new in
            let result = SetupText.singleLine(new, was: text)
            text = result.text
            if result.pressedReturn { onReturn() }
        }
    }
}
