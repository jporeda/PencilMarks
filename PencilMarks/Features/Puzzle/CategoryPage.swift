// The page about one category of a puzzle: its items and what the series
// says about each, with a row at the bottom to go to the other categories.

import SwiftUI

/// Opens at the people, or at the first category in a puzzle without any.
struct CategoryPage: View {
    let session: GridPuzzleSession
    let onClose: () -> Void

    @State private var index: Int
    @State private var series: PuzzleSeries?
    @State private var isUnreadable = false

    init(session: GridPuzzleSession, onClose: @escaping () -> Void) {
        self.session = session
        self.onClose = onClose
        _index = State(initialValue: CategoryFacts.opening(in: session.definition.categories))
    }

    private var categories: [PuzzleCategory] { session.definition.categories }

    var body: some View {
        let category = categories[index], list = series?.list(named: category.name)
        let facts = CategoryFacts.list(of: category, in: list, puzzleFrom: session.record.createdAt)
        let icons = LetterColors.icons(for: session.definition, known: icons)
        VStack(spacing: 0) {
            heading(category.name)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(Array(facts.enumerated()), id: \.offset) { item, facts in
                        card(facts, icon: icons[ItemRef(category: index, item: item)] ?? .suggested(for: facts.item))
                    }
                    if let note = note(for: category, in: list) { Text(note).quietText().frame(maxWidth: .infinity, alignment: .leading) }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicatorsFlash(trigger: index)
            // Every category starts at its first item.
            .id(index)
            controls
        }
        .accessibilityAction(.escape, onClose)
        .onAppear(perform: load)
    }

    private func heading(_ name: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(name)
                .font(.title2.bold())
                .lineLimit(2, reservesSpace: false)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Text("\(index + 1) of \(categories.count)")
                .foregroundStyle(PageColor.quietText)
                .accessibilityLabel("Category \(index + 1) of \(categories.count)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func card(_ facts: CategoryFacts, icon: ItemIcon) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ItemIconTile(icon: icon, name: facts.item, fontSize: 20, side: 34, corner: 9).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(facts.item).font(.headline).fixedSize(horizontal: false, vertical: true).frame(minHeight: 34)
                ForEach(facts.values, id: \.self) { value in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(value.name).foregroundStyle(PageColor.quietText)
                        Text(value.value).multilineTextAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(PageColor.card, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    /// Why no values show, when there are none.
    private func note(for category: PuzzleCategory, in list: SeriesList?) -> String? {
        if isUnreadable { return NameProperties.unreadable.text }
        guard let item = category.items.first else { return nil }
        switch NameProperties(item: item, category: category.name, series: series, puzzleFrom: session.record.createdAt) {
        case .noItem, .shown: return nil
        case let other: return other.text
        }
    }

    /// Previous, Return and next, in reach of a thumb. The arrows go round, so neither is ever off.
    private var controls: some View {
        HStack(spacing: 8) {
            step("Previous Category", symbol: "chevron.left", by: -1)
            Button("Return", action: onClose)
                .buttonStyle(PageButtonStyle(kind: .solid))
            step("Next Category", symbol: "chevron.right", by: 1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func step(_ title: String, symbol: String, by step: Int) -> some View {
        let next = (index + step + categories.count) % categories.count
        return Button { index = next } label: { Image(systemName: symbol).font(.system(size: 20, weight: .bold)) }
            .buttonStyle(PageButtonStyle(kind: .white))
            .accessibilityLabel(title)
            .accessibilityValue(categories[next].name)
    }

    private var icons: [ItemRef: ItemIcon] {
        var icons: [ItemRef: ItemIcon] = [:]
        for (place, category) in categories.enumerated() {
            guard let list = series?.list(named: category.name) else { continue }
            for (item, name) in category.items.enumerated() { icons[ItemRef(category: place, item: item)] = list.icon(for: name) }
        }
        return icons
    }

    private func load() {
        do { series = try PuzzleStore(context: session.context).series(for: session.record)?.series() } catch { isUnreadable = true }
    }
}
