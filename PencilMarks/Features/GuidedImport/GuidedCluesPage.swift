// The clues of the guided photo import: the clues as rows to check, and the
// same clues as one text to edit.

import SwiftUI

/// What starts a clue, and each clue as a row; a tap opens one to change it. A clue that
/// still has a name which isn't in the puzzle now says so, and the page opens there.
struct GuidedCluesContent: View {
    let model: GuidedImportModel

    var body: some View {
        let work = model.work
        let stale = Dictionary(grouping: work.staleNames, by: \.clue)
        GuidedCard {
            ClueSplitMenu(split: Binding { model.work.clues.split } set: { new in model.change { $0.setSplit(new) } })
                .padding(.horizontal, GuidedSize.margin)
                .padding(.vertical, 4)
        }
        if work.clues.texts.isEmpty {
            GuidedTip(text: "No clues yet. Take a photo of the page with the clues, or type them with Edit as Text.")
        } else {
            GuidedCard {
                ForEach(Array(work.clues.texts.enumerated()), id: \.offset) { index, clue in
                    row(index, clue, stale: stale[index]?.map(\.name) ?? [])
                    if index < work.clues.texts.count - 1 { GuidedRowLine() }
                }
            }
        }
    }

    private func row(_ index: Int, _ clue: String, stale: [String]) -> some View {
        let entry = Clue(line: clue)
        return Button {
            model.change { $0.open(.clue(index)) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(index + 1).").monospacedDigit().foregroundStyle(PageColor.quietText)
                VStack(alignment: .leading, spacing: 2) {
                    Text(clue)
                    if !stale.isEmpty {
                        Text("Still says \(stale.joined(separator: ", "))").font(.subheadline.weight(.semibold)).foregroundStyle(PageColor.problem)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, GuidedSize.margin)
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .id(GuidedCluesContent.rowID(index))
        .accessibilityLabel("\(entry.kind.name) \(index + 1). \(entry.text)" + (stale.isEmpty ? "" : ". Still says \(stale.joined(separator: ", "))"))
        .accessibilityHint("Changes the \(entry.kind.name.lowercased())")
    }

    /// Names a clue's row, to scroll to it.
    static func rowID(_ index: Int) -> String { "clue \(index)" }
}

/// The clues as one text, for changes that are easier there, and for typing them. Every
/// letter is taken at once, so Back and Done both keep what was typed.
struct GuidedCluesTextPage: View {
    let model: GuidedImportModel
    let subtitle: String
    let onClose: () -> Void

    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 8) {
            GuidedTopBar(title: "Clues as Text", subtitle: subtitle, onBack: done, onClose: onClose, trailing: ("Done", done))
            ClueSplitMenu(split: Binding { model.work.clues.split } set: { new in model.change { $0.setSplit(new) } })
                .padding(.horizontal, GuidedSize.margin * 2)
            TextEditor(text: Binding { model.work.clues.text } set: { new in model.change { $0.setCluesText(new) } })
                .focused($isTyping)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(PageColor.card, in: .rect(cornerRadius: Corner.pageCard))
                .padding(.horizontal, GuidedSize.margin)
                .accessibilityLabel("The clues")
            Text(ClueCount.words(model.work.clues.texts) + " found. Statements come after a line that says Statements.")
                .font(.subheadline).foregroundStyle(PageColor.quietText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, GuidedSize.margin * 2)
                .padding(.bottom, 8)
        }
        .background(PageColor.page)
        .onAppear { isTyping = true }
    }

    private func done() {
        model.change { $0.place = .clues }
    }
}
