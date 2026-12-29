// The puzzle page of the guided photo import: the puzzle's name, a row for
// each category, one for the clues and one for the statements. It is the start, the progress and
// the last check before saving.

import SwiftUI

/// What the puzzle page shows between the top bar and the dock.
struct GuidedPuzzleContent: View {
    let model: GuidedImportModel
    /// Why the camera can't be used, with whether Settings can change that; nil when it can.
    let camera: ImportCameraProblem?
    let perform: (GuidedAction) -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        let work = model.work
        GuidedNameField(model: model)
        GuidedCard {
            let rows = work.puzzleRows(lists: model.lists)
            ForEach(rows) { row in
                GuidedPuzzleRowView(row: row, perform: perform)
                if row.id != rows.last?.id { GuidedRowLine() }
            }
        }
        if let last = model.lastPuzzle, let title = last.buttonTitle(for: work) {
            GuidedLastPuzzleCard(last: last, buttonTitle: title) { perform(.useLastPuzzle) }
        }
        if let camera { cameraCard(camera) }
        if work.isUntouched {
            GuidedTip(text: "One category on each photo. You can take several in a row.")
            GuidedTip(text: "Photos are read on this iPhone, sent nowhere, and not kept once they are checked.", symbol: "lock")
        }
    }

    private func cameraCard(_ problem: ImportCameraProblem) -> some View {
        GuidedCard {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(problem.shortReason).fontWeight(.semibold)
                    Text(problem == .denied ? "Turn on Camera in Settings, or choose photos you have." : "You can choose photos you have.")
                        .font(.subheadline).foregroundStyle(PageColor.quietText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    GuidedPill(title: "Settings") { openURL(settings) }
                }
            }
            .padding(.horizontal, GuidedSize.margin)
            .padding(.vertical, 10)
        }
    }
}

/// The puzzle's name. Once a letter is typed the field shows what is typed, until the
/// cursor leaves it; otherwise the puzzle's name, which is the clue page's title until one
/// is typed. So emptying the field doesn't bring the title back under the cursor.
private struct GuidedNameField: View {
    let model: GuidedImportModel
    /// What is typed since the cursor came; nil before the first letter.
    @State private var typed: String?
    @FocusState private var isTyping: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text("Name").font(.subheadline).foregroundStyle(PageColor.quietText).accessibilityHidden(true)
            SeriesNameField(name: "Puzzle name", label: "Puzzle name", text: text) { isTyping = false }
                .focused($isTyping)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 50)
        .background(PageColor.card, in: .rect(cornerRadius: Corner.card))
        .padding(.horizontal, GuidedSize.margin)
        .onChange(of: isTyping) { _, isTyping in
            if !isTyping { typed = nil }
        }
    }

    private var text: Binding<String> {
        Binding {
            typed ?? model.work.name
        } set: { new in
            guard new != (typed ?? model.work.name) else { return }
            typed = new
            model.change { $0.typeName(new) }
        }
    }
}

/// One row of the puzzle page.
struct GuidedPuzzleRowView: View {
    let row: GuidedPuzzleRow
    let perform: (GuidedAction) -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let action = row.action {
                Button { perform(action) } label: { words(opens: true) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(row.spoken)
            } else {
                words(opens: false).accessibilityElement(children: .ignore).accessibilityLabel(row.spoken)
            }
            if let pill = row.pill { GuidedPill(title: pill.title, isMain: pill.action == .goToClues && row.isNow) { perform(pill.action) } }
        }
        .padding(.leading, GuidedSize.margin)
        .padding(.trailing, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 56)
        .background(row.isNow ? PageColor.soft : Color.clear)
    }

    private func words(opens: Bool) -> some View {
        HStack(spacing: 10) {
            mark.frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.title).fontWeight(isPlain ? .regular : .semibold)
                if !row.detail.isEmpty { Text(row.detail).font(.subheadline).foregroundStyle(PageColor.quietText) }
                if let warning = row.warning { Text(warning).font(.subheadline.weight(.semibold)).foregroundStyle(PageColor.problem) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if case .reading = row.mark { ProgressView() }
            if opens { RowChevron() }
        }
        .contentShape(.rect)
    }

    /// The steps still to come are in plain letters.
    private var isPlain: Bool {
        switch row.mark {
        case .later, .cluesLater: true
        case .done, .wrong, .now, .reading, .cluesNow: false
        }
    }

    @ViewBuilder private var mark: some View {
        switch row.mark {
        case .done: Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(PageColor.solid)
        case .wrong: Image(systemName: "circle").font(.title2).foregroundStyle(PageColor.quietText)
        case .now(let number), .reading(let number): badge(Text("\(number)"), isNow: true)
        case .later(let number): badge(Text("\(number)"), isNow: false)
        case .cluesNow: badge(Text(Image(systemName: "list.bullet")), isNow: true)
        case .cluesLater: badge(Text(Image(systemName: "list.bullet")), isNow: false)
        }
    }

    private func badge(_ text: Text, isNow: Bool) -> some View {
        text.font(.footnote.weight(.bold))
            .foregroundStyle(isNow ? PageColor.solidText : PageColor.quietText)
            .frame(width: 28, height: 28)
            .background(isNow ? PageColor.solid : Color.clear, in: .circle)
            .overlay { Circle().strokeBorder(isNow ? PageColor.solid : PageColor.quietText, lineWidth: 2) }
    }
}

/// "Same as The Lantern Supper", with one button for all its categories that can be taken.
struct GuidedLastPuzzleCard: View {
    let last: LastPuzzleChoices
    let buttonTitle: String
    let onUse: () -> Void

    var body: some View {
        GuidedCard {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Same as \(last.title)").fontWeight(.semibold)
                    Text(names + ", with the same items").font(.subheadline).foregroundStyle(PageColor.quietText)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                GuidedPill(title: buttonTitle, action: onUse)
                    // The room of the longer title, so the words beside it stay put.
                    .frame(minWidth: 94)
            }
            .padding(.horizontal, GuidedSize.margin)
            .padding(.vertical, 10)
        }
    }

    /// "People, Places, Things and Suppers"
    private var names: String {
        let all = last.choices.map(\.list.name)
        return all.count < 2 ? all.first ?? "" : all.dropLast().joined(separator: ", ") + " and " + all[all.count - 1]
    }
}
