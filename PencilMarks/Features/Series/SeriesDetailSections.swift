// The pieces of a series' page: its name with New Puzzle, the guide to
// setting it up, and its categories.

import SwiftUI

/// The series' name, which wraps, and once it is set up the button that
/// starts a puzzle in it, with Continue beside it. An archived series has
/// Bring Back in the first one's place.
struct SeriesTopSection: View {
    let name: String
    /// Nil while the series is still being set up, when another button is the one to press.
    let onNewPuzzle: (() -> Void)?
    /// The puzzle last worked on that is not finished, if any.
    var continuing: PuzzleListItem?
    var onContinue: (UUID) -> Void = { _ in }
    /// Brings the series back from the Archive; nil when it isn't there.
    var onBringBack: (() -> Void)?
    /// Told whether the name can be seen as the page scrolls.
    var onNameVisible: (Bool) -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                Text(name)
                    .font(.title.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .onScrollVisibilityChange(threshold: 0.1, onNameVisible)
                if onBringBack != nil { Text("Archived").font(.headline).foregroundStyle(PageColor.quietText) }
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    if let onBringBack {
                        button("Bring Back", symbol: "arrow.up.bin", action: onBringBack)
                    } else if let onNewPuzzle {
                        button("New Puzzle", symbol: "square.grid.3x3.fill", action: onNewPuzzle)
                    }
                    if let continuing { SeriesContinueButton(item: continuing) { onContinue(continuing.id) } }
                }
            }
        }
    }

    /// As high as Continue, whether that is there or not, so nothing under it moves.
    private func button(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        SeriesMainButton(action: action) {
            ContinueWords(title: "A").hidden().overlay {
                // Not a Label: in a list its symbol takes the button's own blue.
                HStack(spacing: 8) {
                    Image(systemName: symbol).accessibilityHidden(true)
                    Text(title)
                }
            }
        }
        .accessibilityLabel(title)
    }
}

/// Opens the puzzle last worked on that is not finished.
private struct SeriesContinueButton: View {
    let item: PuzzleListItem
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ContinueWords(title: item.puzzle.title)
                .foregroundStyle(isEnabled ? PageColor.link : Color.secondary)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.bordered)
        .tint(PageColor.link)
        .buttonBorderShape(.roundedRectangle(radius: 24))
        .accessibilityLabel("Continue: \(item.puzzle.title)")
        .accessibilityValue(item.folderTitle ?? OrganizeWording.notInAFolder)
    }
}

/// "Continue" over the puzzle's name, with room for two lines of it.
private struct ContinueWords: View {
    let title: String

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: "play.fill").font(.footnote).accessibilityHidden(true)
                Text("Continue").font(.headline)
            }
            Text("A\nA").hidden().accessibilityHidden(true)
                .frame(maxWidth: .infinity)
                .overlay { Text(title).lineLimit(2).minimumScaleFactor(0.7) }
                .font(.subheadline)
        }
        .multilineTextAlignment(.center)
    }
}

/// The title in the bar: "Series" while the page shows the series' name,
/// then the name itself. A long one takes two lines, made smaller to fit.
struct SeriesBarTitle: View {
    let name: String?

    var body: some View {
        Text(name ?? "Series")
            .font(.headline)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.5)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The one solid, full-width button of the page. Its words wrap.
struct SeriesMainButton<Words: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Words

    var body: some View {
        Button(action: action) {
            label
                .font(.headline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.borderedProminent)
        .tint(PageColor.solid)
        .buttonBorderShape(.roundedRectangle(radius: 24))
    }
}

/// Setting up a new series: how far it is, its categories and suggested
/// ones, the one next step, and a puzzle of the person's own meanwhile.
struct SeriesGuideSections: View {
    let series: PuzzleSeries
    let onEdit: (CategoryEdit) -> Void
    let onRemove: (SeriesList) -> Void
    let onNewPuzzle: () -> Void

    var body: some View {
        let guide = SeriesSetupGuide(series)
        Section {
            CategoryRows(lists: series.lists, showsReadiness: true, onOpen: { onEdit(.existing($0.id)) },
                         onRemove: onRemove)
            ForEach(guide.suggestions, id: \.self) { name in
                SuggestedCategoryRow(name: name) { onEdit(.new(suggestion: name)) }
            }
            AddCategoryButton { onEdit(.new()) }
            ImportCategoryButton { onEdit(.imported) }
        } header: {
            header(guide).textCase(nil)
        }
        if let step = guide.nextStep {
            Section {
                SeriesMainButton { take(step) } label: { Text(step.title) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
        Section("Puzzles") {
            Button(action: onNewPuzzle) {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("New Puzzle")
                        Text(Self.newPuzzleDetail)
                            .font(.subheadline)
                            .foregroundStyle(Color.primary.opacity(0.7))
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "square.grid.3x3.fill")
                }
            }
            .accessibilityLabel("New Puzzle")
            .accessibilityHint(Self.newPuzzleDetail)
        }
    }

    private static let newPuzzleDetail = "Type one in or scan one now. Its names are added here."

    private func header(_ guide: SeriesSetupGuide) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Categories").font(.headline).accessibilityAddTraits(.isHeader)
            Text(SeriesSetupGuide.explanation).font(.subheadline)
            Text(guide.progressText).font(.subheadline.weight(.bold))
            HStack(spacing: 6) {
                ForEach(0..<SeriesSetupGuide.neededCount, id: \.self) { part in
                    Capsule().fill(part < guide.readyCount ? Color.green : Color(.systemFill)).frame(height: 8)
                }
            }
            .accessibilityHidden(true)
        }
        .foregroundStyle(Color.primary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.bottom, 8)
    }

    private func take(_ step: SeriesSetupGuide.Step) {
        switch step {
        case .addItems(let list): onEdit(.existing(list.id))
        case .setUp(let name): onEdit(.new(suggestion: name))
        }
    }
}

/// The row that leads to a series' categories once it has puzzles. One line,
/// with as many of their names as fit whole.
struct SeriesCategoriesLink: View {
    let lists: [SeriesList]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text("Categories").foregroundStyle(Color.primary).fixedSize()
                ViewThatFits(in: .horizontal) {
                    ForEach(Self.lines(for: lists.map(\.name)), id: \.self) { Text($0).lineLimit(1).quietText() }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                RowChevron()
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityLabel("Categories")
        .accessibilityValue(lists.isEmpty ? "None yet" : NameSummary(lists.map(\.name), inLargeText: false).spoken)
    }

    /// All the names, then fewer and fewer, then only how many there are.
    static func lines(for names: [String]) -> [String] {
        guard !names.isEmpty else { return ["None yet"] }
        let all = names.joined(separator: ", ")
        return [all] + (1..<names.count).reversed().map { count in
            names.prefix(count).joined(separator: ", ") + " and \(names.count - count) more"
        } + ["\(names.count)"]
    }
}

/// A name that can be tapped to change it. It wraps and is never cut off.
struct SeriesEditableName: View {
    let name: String
    let font: Font

    var body: some View {
        HStack(spacing: 8) {
            Text(name)
                .font(font)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "pencil")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
    }
}
