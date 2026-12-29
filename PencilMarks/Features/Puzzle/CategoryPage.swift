// The page about one category of a puzzle: its items and what the series
// says about each, with a row at the bottom to go to the other categories.

import SwiftUI

/// Opens from a name beside the grid, which is then first in its category, or from the category's title.
/// The others follow in the puzzle's order.
struct CategoryPage: View {
    let session: GridPuzzleSession
    /// The category the page opens at.
    let category: Int
    /// The item of it that was tapped, if one was.
    let first: Int?
    /// Opens an item to change it.
    let onEdit: (ItemRef) -> Void
    let onClose: () -> Void

    @State private var index: Int
    /// The size of the words before they grow to fill the page.
    @ScaledMetric private var wordSize: CGFloat = 17
    @State private var series: PuzzleSeries?
    @State private var isUnreadable = false

    init(session: GridPuzzleSession, category: Int, first: Int?, onEdit: @escaping (ItemRef) -> Void, onClose: @escaping () -> Void) {
        self.session = session
        self.category = category
        self.first = first
        self.onEdit = onEdit
        self.onClose = onClose
        _index = State(initialValue: category)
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

    private let iconSide: CGFloat = 34
    private static let padding: CGFloat = 12
    /// The width of the pencil's place, enough for a finger.
    private static let pencil: CGFloat = 44

    /// How much larger than usual the words can be, largest first.
    private static let scales: [CGFloat] = [1.8, 1.6, 1.45, 1.3, 1.15]

    /// The items of a category, sharing all the height there is.
    private func items(of category: PuzzleCategory, scale: CGFloat) -> some View {
        let facts = CategoryFacts.list(of: category, in: session.list(ofCategory: index, in: series), puzzleFrom: session.record.createdAt)
        let icons = LetterColors.icons(for: session.definition, known: session.icons(in: series))
        return VStack(spacing: 8) {
            ForEach(CategoryFacts.order(count: facts.count, first: index == self.category ? first : nil), id: \.self) { item in
                let ref = ItemRef(category: index, item: item)
                card(facts[item], of: ref, icon: icons[ref] ?? .suggested(for: facts[item].item), scale: scale)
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

    private func card(_ facts: CategoryFacts, of item: ItemRef, icon: ItemIcon, scale: CGFloat) -> some View {
        let size = wordSize * scale, side = iconSide * scale
        let words = HStack(alignment: .top, spacing: 12) {
            ItemIconTile(icon: icon, name: facts.item, fontSize: 20 * scale, side: side, corner: Corner.categoryIcon * scale).accessibilityHidden(true)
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
        }
        .padding([.vertical, .leading], Self.padding)
        .accessibilityElement(children: .combine)
        return HStack(alignment: .top, spacing: 0) {
            words
            editButton(item, name: facts.item, height: side + Self.padding * 2)
        }
        .frame(maxHeight: .infinity)
        .foregroundStyle(Color.primary)
        .background(PageColor.card, in: .rect(cornerRadius: Corner.pageCard))
    }

    /// The pencil at a card's right end, as high as its first line with the space around it, so the card is no higher for it.
    private func editButton(_ item: ItemRef, name: String, height: CGFloat) -> some View {
        Button { onEdit(item) } label: {
            Image(systemName: "pencil")
                .foregroundStyle(PageColor.link)
                .frame(width: Self.pencil, height: height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .changesPuzzle(session)
        .accessibilityLabel("Edit \(name)")
        .accessibilityInputLabels(["Edit \(name)", "Edit"])
        .accessibilityHint("Changes it in this puzzle")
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
            .buttonStyle(PageButtonStyle(kind: .card))
            .accessibilityLabel(title)
            .accessibilityValue(categories[next].name)
    }

    private func load() {
        do { series = try session.readSeries() } catch { isUnreadable = true }
    }
}
