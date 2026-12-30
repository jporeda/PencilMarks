// The page about one category of a puzzle: its items and what the series
// says about each, with a row at the bottom to go to the other categories.

import SwiftUI

/// Opens from a name beside the grid, which is then in view, or from the category's title.
/// The items are always in the order they have on the grid.
struct CategoryPage: View {
    let session: GridPuzzleSession
    /// The category the page opens at.
    let category: Int
    /// The item of it that was tapped, if one was.
    let item: Int?
    /// Opens an item to change it.
    let onEdit: (ItemRef) -> Void
    let onClose: () -> Void

    @State private var index: Int
    /// The size of the words before they grow to fill the page.
    @ScaledMetric private var wordSize: CGFloat = 17
    @State private var series: PuzzleSeries?
    @State private var isUnreadable = false
    /// The items wait for the series, whose values make them higher, so that the page scrolls to the right place.
    @State private var isLoaded = false

    init(session: GridPuzzleSession, category: Int, item: Int?, onEdit: @escaping (ItemRef) -> Void, onClose: @escaping () -> Void) {
        self.session = session
        self.category = category
        self.item = item
        self.onEdit = onEdit
        self.onClose = onClose
        _index = State(initialValue: category)
    }

    private var categories: [PuzzleCategory] { session.definition.categories }

    var body: some View {
        let category = categories[index]
        VStack(spacing: 0) {
            CategoryHeading(categories: categories, index: index)
            // The largest words that stay on one line and fit without scrolling;
            // then the usual size, which wraps, and scrolls when it must.
            Group {
                if isLoaded {
                    ViewThatFits(in: [.horizontal, .vertical]) {
                        ForEach(Self.scales, id: \.self) { items(of: category, scale: $0) }
                        ViewThatFits(in: .vertical) {
                            items(of: category, scale: 1)
                            scrollingItems(of: category)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // Every category starts at its first item, or where the tapped one shows.
            .id(index)
            if let note = note(for: category) {
                Text(note).quietText().fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
            }
            CategorySteps(categories: categories, index: $index, onClose: onClose)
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

    /// The items when they don't fit, with the tapped one's name as near the middle as the ends of the list allow.
    private func scrollingItems(of category: PuzzleCategory) -> some View {
        ScrollViewReader { scroller in
            ScrollView { items(of: category, scale: 1) }
                .scrollIndicatorsFlash(onAppear: true)
                .onAppear {
                    if let item, index == self.category { scroller.scrollTo(ItemRef(category: index, item: item), anchor: .center) }
                }
        }
    }

    /// The items of a category, sharing all the height there is.
    private func items(of category: PuzzleCategory, scale: CGFloat) -> some View {
        let facts = CategoryFacts.list(of: category, in: session.list(ofCategory: index, in: series), puzzleFrom: session.record.createdAt)
        let icons = LetterColors.icons(for: session.definition, known: session.icons(in: series))
        return VStack(spacing: 8) {
            ForEach(facts.indices, id: \.self) { item in
                let ref = ItemRef(category: index, item: item)
                card(facts[item], of: ref, icon: icons[ref] ?? .suggested(for: facts[item].item), scale: scale)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func card(_ facts: CategoryFacts, of item: ItemRef, icon: ItemIcon, scale: CGFloat) -> some View {
        let size = wordSize * scale, side = iconSide * scale
        let words = VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 12) {
                ItemIconTile(icon: icon, name: facts.item, fontSize: 20 * scale, side: side, corner: Corner.categoryIcon * scale).accessibilityHidden(true)
                Text(facts.item).font(.system(size: size, weight: .semibold)).fixedSize(horizontal: false, vertical: true).frame(minHeight: side)
                    .id(item)
            }
            .padding(.trailing, Self.pencil - Self.padding)
            // Under the icon and the pencil too, so that a value has the card's whole width.
            ForEach(facts.values, id: \.self) { value in
                NameAndValue(name: Text(value.name).foregroundStyle(PageColor.quietText), value: Text(value.value))
                    .font(.system(size: size))
            }
        }
        .padding(Self.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        return words
            .overlay(alignment: .topTrailing) {
                // It ends over the first value, or takes the space under a card's only line.
                editButton(item, name: facts.item, height: side + Self.padding * (facts.values.isEmpty ? 2 : 1))
            }
            .frame(maxHeight: .infinity)
            .foregroundStyle(Color.primary)
            .background(PageColor.card, in: .rect(cornerRadius: Corner.card))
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

    private func load() {
        do { series = try session.readSeries() } catch { isUnreadable = true }
        isLoaded = true
    }
}
