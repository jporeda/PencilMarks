// The categories the series has, in the guided photo import: take one whole
// in one tap, open one to choose its items, or type a new one.

import SwiftUI

/// "Saved in Manor": the last puzzle's categories in one tap, then every category of the
/// series. "Use All 4" adds a category in place and becomes "Take Out"; nothing else moves.
struct GuidedSavedContent: View {
    let model: GuidedImportModel
    let perform: (GuidedAction) -> Void

    var body: some View {
        let work = model.work
        if let last = model.lastPuzzle, let title = last.buttonTitle(for: work) {
            GuidedLastPuzzleCard(last: last, buttonTitle: title) { perform(.useLastPuzzle) }
        }
        GuidedCard {
            ForEach(model.lists) { list in
                row(list, in: work)
                GuidedRowLine()
            }
            Button {
                model.change { $0.open(.newCategory) }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "keyboard").font(.title3).frame(width: 30).accessibilityHidden(true)
                    Text("Type a New Category").frame(maxWidth: .infinity, alignment: .leading)
                }
                .foregroundStyle(PageColor.link)
                .padding(.horizontal, GuidedSize.margin)
                .frame(minHeight: 56)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private func row(_ list: SeriesList, in work: GuidedImport) -> some View {
        let used = work.categoryUsing(listNamed: list.name)
        let detail = used.map { "\($0.tickedCount) of \(list.items.count) in this puzzle" } ?? "\(list.items.count) saved"
        let canUseAll = work.canUseAll(list)
        return HStack(spacing: 10) {
            Button {
                open(list, used: used)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: used == nil ? "square.stack" : "checkmark.circle.fill").font(.title2)
                        .foregroundStyle(used == nil ? PageColor.link : PageColor.solid)
                        .frame(width: 30)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(list.name).fontWeight(.semibold)
                        Text(detail).font(.subheadline).foregroundStyle(PageColor.quietText)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if used == nil, !canUseAll { RowChevron() }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(list.name), \(detail)")
            .accessibilityHint(used == nil ? "Opens its items to choose from" : "Opens it")
            if used != nil || canUseAll {
                GuidedPill(title: used == nil ? "Use All \(list.items.count)" : "Take Out") { model.toggleUse(of: list) }
                    // The room of the wider title, so the button stays under the finger when it changes.
                    .frame(minWidth: 96, alignment: .trailing)
                    .accessibilityLabel(used == nil ? "Use all \(list.items.count) of \(list.name)" : "Take \(list.name) out")
            }
        }
        .padding(.leading, GuidedSize.margin)
        .padding(.trailing, 14)
        .padding(.vertical, 6)
        .frame(minHeight: 56)
    }

    /// Opens the category that is in the puzzle, or the series' items to choose from. One that
    /// was opened before and not added is opened again, not listed twice.
    private func open(_ list: SeriesList, used: GuidedCategory?) {
        let waiting = model.work.checking.first { $0.origin == .saved && $0.name.nameKey == list.name.nameKey }
        if let id = (used ?? waiting)?.id {
            model.change { $0.place = .category(id) }
        } else {
            let category = GuidedCategory(saved: list)
            model.change {
                $0.add(category)
                $0.place = .category(category.id)
            }
        }
    }
}
