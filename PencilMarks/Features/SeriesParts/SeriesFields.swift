// Pieces shared by the forms and boxes that edit a series: a name field, a
// problem in words and a red button.

import SwiftUI

/// A name field that wraps instead of cutting a long name off, and calls
/// `onReturn` for the Return key instead of adding a line.
struct SeriesNameField: View {
    let name: String
    /// What VoiceOver calls the field; its name when nil.
    var label: String?
    @Binding var text: String
    /// What the keyboard's Return key says.
    var submitLabel: SubmitLabel = .done
    let onReturn: () -> Void
    /// The text when Return was last pressed, and when that was.
    @State private var returned: String?
    @State private var returnedAt = Date.distantPast
    /// How long a busy phone may take to clear the field on screen, in seconds.
    private static let clearingTime: TimeInterval = 1

    var body: some View {
        TextField(name, text: singleLineText,
                  prompt: label.map { _ in Text(name).foregroundStyle(PageColor.quietText) }, axis: .vertical)
            .submitLabel(submitLabel)
            .textInputAutocapitalization(.sentences)
            .autocorrectionDisabled()
            .onSubmit {
                noteReturn(of: text)
                onReturn()
            }
            .accessibilityLabel(label ?? name)
    }

    /// A wrapping field may type a line break for Return instead of submitting.
    private var singleLineText: Binding<String> {
        Binding {
            text
        } set: { new in
            let result = SeriesNameText.singleLine(new, was: text, returned: returned,
                                                   isClearing: Date.now.timeIntervalSince(returnedAt) < Self.clearingTime)
            text = result.text
            if result.pressedReturn {
                noteReturn(of: result.text)
                onReturn()
            }
        }
    }

    /// Return pressed again on the empty field leaves the name to look for.
    private func noteReturn(of name: String) {
        guard !name.isEmpty else { return }
        (returned, returnedAt) = (name, .now)
    }
}

/// What is wrong with a name, in the form's own row so it wraps.
struct SeriesProblemLabel: View {
    let problem: String

    var body: some View {
        Label {
            Text(problem)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// A button that removes or deletes something, red all over: in a form a
/// destructive button's words are red but its symbol takes the tint.
struct SeriesDestructiveButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(role: .destructive, action: action) {
            Label(title, systemImage: systemImage).foregroundStyle(.red)
        }
        .tint(.red)
    }
}

/// Keeps a typed name on one line even though its field can wrap.
enum SeriesNameText {
    /// Removes line breaks from an edited name. `pressedReturn` is true
    /// when a line break is the only change or the edit ends with one,
    /// which is how a wrapping field reports the Return key. Line breaks
    /// inside the text (a pasted name) become spaces.
    ///
    /// `returned` is the text Return was last pressed on. Letters typed
    /// before a field shows that it was cleared come after that text and a
    /// line break; only the letters are kept. While the field `isClearing`,
    /// just after Return, they are kept too when there is no line break.
    static func singleLine(_ new: String, was old: String, returned: String? = nil,
                           isClearing: Bool = false) -> (text: String, pressedReturn: Bool) {
        if let returned, !returned.isEmpty, old != returned, new.hasPrefix(returned + "\n") {
            let typed = String(new.dropFirst(returned.count + 1))
            return typed.isEmpty ? (returned, true) : singleLine(typed, was: old)
        }
        if isClearing, let returned, !returned.isEmpty, !old.hasPrefix(returned), new.count > returned.count,
           new.hasPrefix(returned + old) {
            return singleLine(String(new.dropFirst(returned.count)), was: old)
        }
        guard new.contains(where: \.isNewline) else { return (new, false) }
        if new.components(separatedBy: .newlines).joined() == old { return (old, true) }
        let text = new.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return (text, new.last?.isNewline == true)
    }
}

/// The arrow at the end of a row that opens something.
struct RowChevron: View {
    var body: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            // Not .tertiary: in a button that is a pale blue.
            .foregroundStyle(Color(.tertiaryLabel))
            .accessibilityHidden(true)
    }
}
