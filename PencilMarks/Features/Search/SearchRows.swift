// The rows of the Search page: what was found, why, and where it is.

import SwiftUI

extension MarkedText {
    /// The text with the letters that were found bold on yellow.
    var attributed: AttributedString {
        pieces.reduce(into: AttributedString()) { text, piece in
            var part = AttributedString(piece.text)
            if piece.isMarked {
                part.backgroundColor = Color(red: 1, green: 0.88, blue: 0.48)
                // The yellow is the same in dark mode, so the letters on it are always black.
                part.foregroundColor = .black
                part.inlinePresentationIntent = .stronglyEmphasized
            }
            text += part
        }
    }
}

/// The lines of one result: its name, why it was found, where it is.
struct SearchResultText: View {
    let result: SearchResult

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(result.title.attributed).font(.headline).foregroundStyle(Color.primary)
            if let line = result.reasonLine { Text(line.attributed).quietText() }
            if let line = result.secondLine { Text(line.attributed).quietText() }
            if let place = result.place { Text(place).quietText() }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    /// Everything the lines say, without the marks.
    static func spoken(_ result: SearchResult) -> String {
        [result.title.text, result.reasonLine?.text, result.secondLine?.text, result.place].compactMap { $0 }.joined(separator: ", ")
    }
}

/// A series or folder that was found.
struct SearchPlaceRow: View {
    let result: SearchResult
    let isFolder: Bool
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                if isFolder, !typeSize.isAccessibilitySize {
                    Image(systemName: "folder").font(.title3).foregroundStyle(PageColor.link)
                }
                SearchResultText(result: result)
                // At the largest sizes a name needs its room.
                if !typeSize.isAccessibilitySize { RowChevron() }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((isFolder ? "Folder " : "Series ") + SearchResultText.spoken(result))
        .accessibilityAddTraits(.isButton)
    }
}

/// A puzzle that was found, with "..." or, while selecting, a circle.
struct SearchPuzzleRow: View {
    let result: SearchResult
    /// Nil when not selecting.
    let isSelected: Bool?
    let onOpen: () -> Void
    let onMore: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize && isSelected == nil
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Button(action: onOpen) {
                HStack(spacing: 8) {
                    SearchResultText(result: result)
                    if let isSelected { SelectionCircle(mark: isSelected ? .all : .none).frame(minWidth: 44, minHeight: 44) }
                }
                .contentShape(.rect)
            }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(SearchResultText.spoken(result))
                .accessibilityAddTraits(isSelected == true ? [.isButton, .isSelected] : .isButton)
            if isSelected == nil {
                Button(action: onMore) { MoreButtonLabel() }
                    .accessibilityLabel("More for \(result.title.text)")
            }
        }
        // Each control takes its own taps, not the whole row's.
        .buttonStyle(.plain)
    }
}
