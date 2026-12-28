// A category's page in the guided photo import: its name and its items,
// each with a tick that puts it in this puzzle.

import SwiftUI

/// What a category's page shows between the top bar and the dock. A category of the series
/// lists every saved item to tick; one read or typed here lists what was read, to tick,
/// correct or leave out. Only the person ticks and unticks.
struct GuidedCategoryContent: View {
    let model: GuidedImportModel
    let id: GuidedCategory.ID
    let perform: (GuidedAction) -> Void

    @State private var search = ""

    var body: some View {
        if let category = model.work.category(id) {
            let list = model.list(for: category)
            nameRow(category)
            if category.origin == .saved {
                searchField(in: category)
                if let names = model.lastPuzzle?.items(ofListNamed: category.name), let title = model.lastPuzzle?.title {
                    sameAsLast(names, title: title)
                }
            }
            GuidedCard {
                let items = shown(of: category)
                ForEach(items) { item in
                    row(item, in: category, list: list)
                    if item.id != items.last?.id { GuidedRowLine() }
                }
                if category.origin != .saved, needsMore(category) { moreRows(hasItems: !items.isEmpty) }
            }
            if let count = model.work.countToUse(from: id) { useCount(count) }
            if category.isIn { takeOut(category) }
            ForEach(tips(for: category, list: list), id: \.self) { GuidedTip(text: $0) }
        }
    }

    // MARK: Rows

    private func nameRow(_ category: GuidedCategory) -> some View {
        Button {
            model.change { $0.open(.categoryName(id)) }
        } label: {
            HStack(spacing: 10) {
                Text("Category").font(.subheadline).foregroundStyle(PageColor.quietText)
                Text(category.name.trimmed.isEmpty ? "No name yet" : category.name.trimmed).fontWeight(.semibold)
                    .foregroundStyle(category.name.trimmed.isEmpty ? PageColor.problem : Color.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Edit").font(.subheadline.weight(.medium)).foregroundStyle(PageColor.link)
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 50)
            .background(PageColor.card, in: .rect(cornerRadius: 25))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, GuidedSize.margin)
        .accessibilityLabel("Category name, \(category.name.trimmed.isEmpty ? "none yet" : category.name.trimmed)")
        .accessibilityHint("Changes the name")
    }

    private func searchField(in category: GuidedCategory) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(PageColor.quietText).accessibilityHidden(true)
            TextField("Search in \(model.work.label(for: id))", text: $search)
                .autocorrectionDisabled()
                .submitLabel(.done)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(PageColor.card, in: .rect(cornerRadius: 22))
        .padding(.horizontal, GuidedSize.margin)
    }

    private func sameAsLast(_ names: [String], title: String) -> some View {
        GuidedCard {
            Button {
                model.change { $0.edit(id) { $0.tickOnly(names) } }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Same \(names.count) as \(title)").fontWeight(.semibold).foregroundStyle(PageColor.link)
                    Text(names.joined(separator: ", ")).font(.subheadline).foregroundStyle(PageColor.quietText)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, GuidedSize.margin)
                .padding(.vertical, 10)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private func shown(of category: GuidedCategory) -> [CategoryImport.Item] {
        let words = search.trimmed
        guard category.origin == .saved, !words.isEmpty else { return category.found.items }
        return category.found.items.filter { $0.name.localizedCaseInsensitiveContains(words) }
    }

    private func row(_ item: CategoryImport.Item, in category: GuidedCategory, list: SeriesList?) -> some View {
        var icon = (list ?? SeriesList(name: category.name)).icon(for: item.name)
        if let drawing = item.drawing { icon.picture = drawing }
        let isListed = category.listed.contains(item.id)
        let isLeftOut = category.leftOut.contains(item.id)
        let end: GuidedItemRow.End = isListed ? .none : isLeftOut ? .putBack : category.canLeaveOut(item.id) ? .leaveOut : .edit
        return GuidedItemRow(name: item.name.trimmed, detail: detail(of: item, in: category), icon: icon,
                             isTicked: category.ticked.contains(item.id), isLeftOut: isLeftOut,
                             status: isListed ? nil : category.isSaved(item.id, in: list) ? "Saved" : "New", end: end,
                             onTick: { isOn in model.change { $0.edit(id) { $0.setTicked(isOn, item.id) } } },
                             // An item of the series is only ticked here; it is changed on the series' own pages.
                             onEdit: isListed ? nil : { model.change { $0.open(.item(id, item.id)) } },
                             onEnd: { model.change { $0.edit(id) { isLeftOut ? $0.putBack(item.id) : $0.leaveOut(item.id) } } })
    }

    /// "Hair: Red. Hand: Left", or the item's notes when it has no values.
    private func detail(of item: CategoryImport.Item, in category: GuidedCategory) -> String {
        let values = category.found.columns.compactMap { column -> String? in
            guard let value = item.values[column.id]?.trimmed, !value.isEmpty else { return nil }
            return column.name.trimmed.isEmpty ? value : "\(column.name.trimmed): \(value)"
        }
        return values.isEmpty ? item.notes.trimmed : values.joined(separator: ". ")
    }

    private func needsMore(_ category: GuidedCategory) -> Bool {
        if case .tooFew = model.work.countProblem(for: id) { true } else { category.found.items.isEmpty }
    }

    @ViewBuilder private func moreRows(hasItems: Bool) -> some View {
        if hasItems { GuidedRowLine() }
        actionRow("Add an Item", symbol: "plus") { perform(.newItem(id)) }
        GuidedRowLine()
        actionRow("Photograph the Rest", symbol: "camera") { perform(.camera(.rest(of: id))) }
    }

    private func actionRow(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 26).accessibilityHidden(true)
                Text(title).frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(PageColor.link)
            .padding(.horizontal, GuidedSize.margin)
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: Under the items

    @ViewBuilder private func useCount(_ count: Int) -> some View {
        Button {
            model.change { $0.useCount(from: id) }
        } label: {
            Text("Use \(count) of Everything").fontWeight(.semibold).foregroundStyle(PageColor.link)
                .frame(maxWidth: .infinity)
                .frame(height: GuidedSize.smallButton)
                .background(PageColor.soft, in: .capsule)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, GuidedSize.margin)
        .padding(.top, 6)
        GuidedTip(text: Self.afterUsing(count, others: model.work.inPuzzle.count { $0.id != id }, each: model.work.itemCount ?? count))
    }

    /// "The other 3 categories then need 1 more each."
    static func afterUsing(_ count: Int, others: Int, each: Int) -> String {
        let who = others == 1 ? "The other category then" : "The other \(others) categories then"
        let more = count - each
        if more > 0 { return "\(who) \(others == 1 ? "needs" : "need") \(more) more\(others == 1 ? "" : " each")." }
        return "\(who) \(others == 1 ? "has" : "have") \(-more) too many\(others == 1 ? "" : " each")."
    }

    private func takeOut(_ category: GuidedCategory) -> some View {
        GuidedCard {
            Button {
                model.change {
                    $0.remove(id)
                    $0.place = .puzzle
                }
            } label: {
                Text("Take \(model.work.label(for: id)) Out of This Puzzle").foregroundStyle(PageColor.problem)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, GuidedSize.margin)
                    .frame(minHeight: 52)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private func tips(for category: GuidedCategory, list: SeriesList?) -> [String] {
        var tips: [String] = []
        let series = model.seriesName
        let new = category.kept.items.filter { !category.isSaved($0.id, in: list) }.map(\.name.trimmed)
        if category.origin != .saved, !category.name.trimmed.isEmpty {
            if list == nil {
                tips.append("\(category.name.trimmed) is a new category. It is added to \(series) when you save the puzzle.")
            } else if new.count == 1 {
                tips.append("\(new[0]) is new, and is added to \(series) when you save the puzzle.")
            } else if new.count > 1 {
                tips.append("\(new.count) are new. They are added to \(series) when you save the puzzle.")
            }
        }
        let others = model.work.checking.count { $0.id != id } + model.work.waiting.count
        if !category.isIn, others > 0 {
            tips.append(others == 1 ? "1 more photo to check after this one." : "\(others) more photos to check after this one. They are read meanwhile.")
        }
        return tips
    }
}

/// One item: the tick, 42 points wide and as high as the row, puts it in this puzzle; the
/// rest of the row opens Edit Item. A left-out item keeps its row, struck through, with
/// Put Back, so nothing moves.
struct GuidedItemRow: View {
    /// What the end of the row offers.
    enum End {
        case none, edit, leaveOut, putBack
    }

    let name: String
    let detail: String
    let icon: ItemIcon
    let isTicked: Bool
    let isLeftOut: Bool
    /// "Saved" or "New"; nil for an item listed from the series.
    let status: String?
    let end: End
    let onTick: (Bool) -> Void
    /// Opens Edit Item; nil when a tap on the row ticks it instead.
    let onEdit: (() -> Void)?
    /// Leave Out or Put Back.
    let onEnd: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button { onTick(!isTicked) } label: {
                Image(systemName: isTicked ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(isTicked ? PageColor.solid : PageColor.quietText)
                    .opacity(isLeftOut ? 0 : 1)
                    .frame(width: GuidedSize.tick)
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(isLeftOut)
            .accessibilityLabel("\(name), \(isLeftOut ? "left out" : "in this puzzle")")
            .accessibilityAddTraits(isTicked ? .isSelected : [])
            Divider()
            Button { if let onEdit { onEdit() } else { onTick(!isTicked) } } label: { words }
                .buttonStyle(.plain)
                .disabled(isLeftOut)
                .accessibilityLabel(onEdit == nil ? name : "Edit \(name)" + (detail.isEmpty ? "" : ", " + detail.replacingOccurrences(of: ":", with: "")))
                .accessibilityAddTraits(onEdit == nil && isTicked ? .isSelected : [])
            trailing
        }
        .frame(minHeight: 56)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var words: some View {
        HStack(spacing: 9) {
            GuidedItemIcon(icon: icon, name: name).equatable()
            VStack(alignment: .leading, spacing: 1) {
                Text(name).fontWeight(.semibold).strikethrough(isLeftOut)
                if !detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(PageColor.quietText).lineLimit(2) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(isLeftOut ? 0.6 : 1)
        }
        .padding(.leading, 9)
        .padding(.vertical, 8)
        .frame(maxHeight: .infinity)
        .contentShape(.rect)
    }

    /// The same width whatever it says, so the name's room doesn't change when an item is unticked.
    @ViewBuilder private var trailing: some View {
        if end != .none || status != nil {
            VStack(alignment: .trailing, spacing: 2) {
                if let status {
                    Text(status).font(.footnote.weight(.semibold))
                        .foregroundStyle(status == "New" ? Color(red: 0.04, green: 0.42, blue: 0.18) : PageColor.quietText)
                        .padding(.horizontal, 7).padding(.vertical, 1)
                        .background(status == "New" ? Color(red: 0.87, green: 0.95, blue: 0.89) : Color.clear, in: .rect(cornerRadius: 9))
                }
                switch end {
                case .none: EmptyView()
                case .edit: endButton("Edit", color: PageColor.link) { onEdit?() }.accessibilityHidden(true)
                case .leaveOut: endButton("Leave Out", color: PageColor.problem, action: onEnd).accessibilityLabel("Leave out \(name)")
                case .putBack: endButton("Put Back", color: PageColor.link, action: onEnd).accessibilityLabel("Put back \(name)")
                }
            }
            .frame(width: 78, alignment: .trailing)
            .padding(.trailing, 12)
        }
    }

    private func endButton(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.medium)).foregroundStyle(color).fixedSize()
                .frame(minWidth: 44, minHeight: 30, alignment: .trailing)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// An item's drawing from the page, or its icon. Drawn again only when it changes, since a
/// drawing is decoded from its file each time.
struct GuidedItemIcon: View, Equatable {
    let icon: ItemIcon
    let name: String

    var body: some View {
        ItemIconTile(icon: icon, name: name, fontSize: 18, side: 36, corner: 10)
            .accessibilityHidden(true)
    }
}
