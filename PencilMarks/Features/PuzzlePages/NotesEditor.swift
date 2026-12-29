// The free-form notes area of a puzzle.

import SwiftUI

/// Edits the free-form notes of an open puzzle. Every change is saved as it
/// is typed, so nothing is waiting to be saved when the editor goes away.
struct NotesEditor: View {
    let session: GridPuzzleSession
    /// Told when the keyboard comes and goes, so a page can make room.
    var onTyping: (Bool) -> Void = { _ in }

    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            if isTyping {
                Button("Done") { isTyping = false }
                    .foregroundStyle(PageColor.link)
                    .frame(minWidth: 44, minHeight: 44)
                    .padding(.horizontal)
                    .accessibilityHint("Hides the keyboard")
            }
            if session.lock != nil {
                readOnly
            } else {
                TextEditor(text: Binding(get: { session.notes }, set: { session.setNotes($0) }))
                    .focused($isTyping)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(PageColor.card, in: RoundedRectangle(cornerRadius: Corner.textCard))
                    .overlay(alignment: .topLeading) { placeholder }
                    .padding([.horizontal, .bottom])
                    .accessibilityLabel("Notes")
                    .accessibilityHint("Write anything about this puzzle")
            }
        }
        .onChange(of: isTyping) { _, typing in onTyping(typing) }
        .onDisappear { onTyping(false) }
    }

    /// The notes to read and scroll, in a puzzle that can't be changed: a
    /// field would take typing that can't be kept.
    private var readOnly: some View {
        ScrollView {
            Text(session.notes.isEmpty ? "No notes. They can't be added while this puzzle can't be changed." : session.notes)
                .foregroundStyle(session.notes.isEmpty ? PageColor.quietText : Color.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(13)
        }
        .background(PageColor.card, in: RoundedRectangle(cornerRadius: Corner.textCard))
        .padding([.horizontal, .bottom])
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Notes")
        .accessibilityValue(session.notes)
        .onAppear { isTyping = false }
    }

    @ViewBuilder
    private var placeholder: some View {
        if session.notes.isEmpty {
            Text("Write anything about this puzzle.")
                .foregroundStyle(PageColor.quietText)
                // The text editor's own inset, so typing starts where this text does.
                .padding(.horizontal, 13)
                .padding(.vertical, 16)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
