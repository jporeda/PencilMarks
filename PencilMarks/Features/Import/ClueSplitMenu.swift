// How imported text is split into clues: the menu that changes it and the
// list that shows what it gives.

import SwiftUI

/// "Each clue starts with", or "Each statement starts with", and the choice. On two lines when one is too narrow.
struct ClueSplitMenu: View {
    @Binding var split: ClueSplit
    var kind = Clue.Kind.clue

    private var question: String { "Each \(kind.name.lowercased()) starts with" }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                title
                Spacer(minLength: 12)
                menu
            }
            VStack(alignment: .leading, spacing: 4) {
                title
                menu
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: some View {
        Text(question).accessibilityHidden(true)
    }

    private var menu: some View {
        Menu {
            Picker(question, selection: $split) {
                ForEach(ClueSplit.allCases) { Text($0.label).tag($0) }
            }
        } label: {
            HStack(spacing: 6) {
                // The room for every label, so the page doesn't move when the choice changes.
                ZStack(alignment: .trailing) {
                    ForEach(ClueSplit.allCases) { Text($0.label).hidden() }
                    Text(split.label)
                }
                .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.up.chevron.down").font(.footnote)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .accessibilityLabel(question)
        .accessibilityValue(split.label)
    }
}

/// The clues as they will be added, numbered.
struct FoundCluesList: View {
    let clues: [String]

    var body: some View {
        if !clues.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(Clue.statementWords(of: clues[0]) == nil ? "The Clues" : "The Statements").font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(Array(clues.enumerated()), id: \.offset) { index, clue in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1).").monospacedDigit().foregroundStyle(PageColor.quietText)
                        Text(clue).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        }
    }
}

/// The words about what was found.
enum ClueSplitWording {
    /// `statements` is nil on a page that has none to look for, and `clues` on one of statements.
    static func found(_ clues: Int?, statements: Int? = nil, leftOut: [String]) -> String {
        let found = [clues.map { "Clues found: \($0)." }, statements.map { "Statements found: \($0)." }].compactMap(\.self).joined(separator: " ")
        let kind = clues == nil ? "statement" : "clue"
        guard let first = leftOut.first else { return found + " They are listed below." }
        let what = leftOut.count == 1 ? "“\(first)” is" : "The first \(leftOut.count) lines are"
        return found + " \(what) before the first \(kind) and not used."
    }
}
