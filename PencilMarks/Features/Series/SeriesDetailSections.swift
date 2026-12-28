// The pieces of a series' page: its name with New Puzzle, the guide to
// setting it up, and its categories.

import SwiftUI

/// The series' name, which wraps, and once it is set up the button that
/// starts a puzzle in it. An archived series has Bring Back in its place.
struct SeriesTopSection: View {
    let name: String
    /// Nil while the series is still being set up, when another button is the one to press.
    let onNewPuzzle: (() -> Void)?
    /// Brings the series back from the Archive; nil when it isn't there.
    var onBringBack: (() -> Void)?
    /// Told whether the name can be seen as the page scrolls.
    var onNameVisible: (Bool) -> Void = { _ in }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                Text(name)
                    .font(.title.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .onScrollVisibilityChange(threshold: 0.1, onNameVisible)
                if let onBringBack {
                    Text("Archived").font(.headline).foregroundStyle(PageColor.quietText)
                    button("Bring Back", symbol: "arrow.up.bin", action: onBringBack)
                } else if let onNewPuzzle {
                    button("New Puzzle", symbol: "square.grid.3x3.fill", action: onNewPuzzle)
                }
            }
        }
    }

    private func button(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        SeriesMainButton(action: action) {
            // Not a Label: in a list its symbol takes the button's own blue.
            HStack(spacing: 8) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(title)
            }
        }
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

/// The row that opens the puzzle last worked on that is not finished.
struct SeriesContinueRow: View {
    let item: PuzzleListItem
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "play.fill").foregroundStyle(PageColor.link).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Continue: \(item.puzzle.title)").font(.headline).foregroundStyle(Color.primary)
                    Text(item.folderTitle ?? OrganizeWording.notInAFolder).quietText()
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                RowChevron()
            }
            .contentShape(.rect)
        }
        .tint(.primary)
    }
}

/// The row that leads to a series' categories once it has puzzles.
struct SeriesCategoriesLink: View {
    let lists: [SeriesList]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Categories").foregroundStyle(Color.primary)
                    if !lists.isEmpty { NameSummaryText(names: lists.map(\.name)) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                RowChevron()
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityLabel("Categories")
        .accessibilityValue(lists.isEmpty ? "None yet" : NameSummary(lists.map(\.name), inLargeText: false).spoken)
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
