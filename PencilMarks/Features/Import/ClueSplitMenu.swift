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

/// The clues and then the statements as they will be added, numbered on.
struct FoundCluesList: View {
    let clues: [String]

    var body: some View {
        if !clues.isEmpty {
            let numbered = Array(clues.enumerated())
            VStack(alignment: .leading, spacing: 10) {
                part("The Clues", numbered.filter { Clue.statementWords(of: $0.element) == nil })
                part("The Statements", numbered.filter { Clue.statementWords(of: $0.element) != nil })
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        }
    }

    @ViewBuilder
    private func part(_ heading: String, _ lines: [EnumeratedSequence<[String]>.Element]) -> some View {
        if !lines.isEmpty {
            Text(heading).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(lines, id: \.offset) { index, clue in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(index + 1).").monospacedDigit().foregroundStyle(PageColor.quietText)
                    Text(clue).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// The words about what was found.
enum ClueSplitWording {
    /// The lines before the first clue and before the first statement, which are in neither.
    struct LeftOut: Equatable {
        var clues: [String] = []
        var statements: [String] = []
    }

    /// `statements` is nil on a page that has none to look for, and `clues` on one of statements.
    static func found(_ clues: Int?, statements: Int? = nil, leftOut: LeftOut = LeftOut()) -> String {
        let found = [clues.map { "Clues found: \($0)." }, statements.map { "Statements found: \($0)." }].compactMap(\.self).joined(separator: " ")
        let all = leftOut.clues + leftOut.statements
        guard let first = all.first else { return found + " They are listed below." }
        // One kind says where the lines are; with both, their number has to do.
        let kind = leftOut.clues.isEmpty ? " before the first statement" : leftOut.statements.isEmpty ? " before the first clue" : ""
        return found + (all.count == 1 ? " “\(first)”\(kind) is not used." : " \(all.count) lines\(kind) are not used.")
    }
}
