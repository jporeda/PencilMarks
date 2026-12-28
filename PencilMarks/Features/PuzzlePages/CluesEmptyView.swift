// What stands in the place of the clues when a puzzle has none.

import SwiftUI
import UIKit

/// Says that a puzzle needs no clues in the app, with the ways to add
/// them. For the Clues tab under the grid as well as the All Clues page.
struct CluesEmptyView: View {
    let onType: () -> Void
    let onPaste: () -> Void
    /// Reads clues from a page; without it there is no button for that.
    var onImport: (() -> Void)?
    /// The puzzle can only be looked at, so nothing can be added.
    var isLocked = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("No clues in the app.")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                if isLocked {
                    Text("Clues can't be added here while this puzzle can't be changed.")
                } else {
                    Text("That's fine. Work from your paper, or add them here to tick them off.")
                    Button("Type Clues", action: onType)
                        .buttonStyle(PageButtonStyle(kind: .soft))
                    Button("Paste Clues", action: onPaste)
                        .buttonStyle(PageButtonStyle(kind: .soft))
                    if let onImport {
                        Button("Import or Take Photo", action: onImport)
                            .buttonStyle(PageButtonStyle(kind: .soft))
                    }
                    Text("Paste Clues: copy them first from a message, a web page or a document.")
                        .quietText()
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .background(PageColor.card)
    }
}

/// Adding the clues a person has copied.
@MainActor
enum CluePaste {
    /// Adds each clue on the clipboard to the puzzle. Returns false when
    /// there is no text to add.
    static func add(to session: GridPuzzleSession) -> Bool {
        add(UIPasteboard.general.string ?? "", to: session)
    }

    /// Adds each clue in `text` to the puzzle.
    static func add(_ text: String, to session: GridPuzzleSession) -> Bool {
        let clues = ClueTextParser.clues(from: text)
        for clue in clues { session.addClue(text: clue) }
        return !clues.isEmpty
    }
}

extension View {
    /// The message for Paste Clues when nothing has been copied.
    func nothingToPasteAlert(isPresented: Binding<Bool>) -> some View {
        alert("Nothing to paste", isPresented: isPresented) {
            Button("OK") {}
        } message: {
            Text("Copy the text of your clues first, then tap Paste Clues.")
        }
    }
}
