// The page about one category of a puzzle: its items and what the series
// says about each, with a row at the bottom to go to the other categories.

import SwiftUI

/// Opens at the people, or at the first category in a puzzle without any.
struct CategoryPage: View {
    let session: GridPuzzleSession
    /// Opens an item to change it.
    let onEdit: (ItemRef) -> Void
    let onClose: () -> Void

    @State private var index: Int
    /// The size of the words before they grow to fill the page.
    @ScaledMetric private var wordSize: CGFloat = 17
    @State private var series: PuzzleSeries?
    @State private var isUnreadable = false

    init(session: GridPuzzleSession, onEdit: @escaping (ItemRef) -> Void, onClose: @escaping () -> Void) {
        self.session = session
        self.onEdit = onEdit
        self.onClose = onClose
        _index = State(initialValue: CategoryFacts.opening(in: session.definition.categories))
    }

    private var categories: [PuzzleCategory] { session.definition.categories }

    var body: some View {
        let category = categories[index]
        VStack(spacing: 0) {
            heading(category.name)
            // The largest words that stay on one line and fit without scrolling;
            // then the usual size, which wraps, and scrolls when it must.
            ViewThatFits(in: [.horizontal, .vertical]) {
                ForEach(Self.scales, id: \.self) { items(of: category, scale: $0) }
                ViewThatFits(in: .vertical) {
                    items(of: category, scale: 1)
                    ScrollView { items(of: category, scale: 1) }.scrollIndicatorsFlash(onAppear: true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // Every category starts at its first item.
            .id(index)
            if let note = note(for: category) {
                Text(note).quietText().fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
            }
            controls
        }
        .accessibilityAction(.escape, onClose)
        .onAppear(perform: load)
    }

    /// How much larger than usual the words can be, largest first.
    private static let scales: [CGFloat] = [1.8, 1.6, 1.45, 1.3, 1.15]

    /// The items of a category, sharing all the height there is.
    private func items(of category: PuzzleCategory, scale: CGFloat) -> some View {
        let facts = CategoryFacts.list(of: category, in: session.list(ofCategory: index, in: series), puzzleFrom: session.record.createdAt)
        let icons = LetterColors.icons(for: session.definition, known: session.icons(in: series))
        return VStack(spacing: 8) {
            ForEach(Array(facts.enumerated()), id: \.offset) { item, facts in
                let ref = ItemRef(category: index, item: item)
                Button { onEdit(ref) } label: { card(facts, icon: icons[ref] ?? .suggested(for: facts.item), scale: scale) }
                    .buttonStyle(.plain)
                    .changesPuzzle(session)
                    .accessibilityHint("Changes it in this puzzle")
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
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

    private func card(_ facts: CategoryFacts, icon: ItemIcon, scale: CGFloat) -> some View {
        let size = wordSize * scale, side = 34 * scale
        return HStack(alignment: .top, spacing: 12) {
            ItemIconTile(icon: icon, name: facts.item, fontSize: 20 * scale, side: side, corner: 9 * scale).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(facts.item).font(.system(size: size, weight: .semibold)).fixedSize(horizontal: false, vertical: true).frame(minHeight: side)
                ForEach(facts.values, id: \.self) { value in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(value.name).foregroundStyle(PageColor.quietText)
                        Text(value.value).multilineTextAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .font(.system(size: size))
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "pencil").foregroundStyle(PageColor.link).frame(minHeight: side).accessibilityHidden(true)
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .foregroundStyle(Color.primary)
        .background(PageColor.card, in: .rect(cornerRadius: 16))
        .contentShape(.rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    /// Why no values show, when there are none.
    private func note(for category: PuzzleCategory) -> String? {
        if isUnreadable { return NameProperties.unreadable.text }
        guard !category.items.isEmpty else { return nil }
        switch session.properties(of: ItemRef(category: index, item: 0), in: series) {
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

    private func load() {
        do { series = try session.readSeries() } catch { isUnreadable = true }
    }
}
