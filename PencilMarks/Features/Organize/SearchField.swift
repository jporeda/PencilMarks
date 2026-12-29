// The field that opens Search, and what it shares with the one in it.

import SwiftUI

/// The look of a search field, the same for the button that opens Search
/// and the field in it. `content` is as high as its text, and at least 44 points.
struct SearchFieldLook<Content: View>: View {
    var isSearching = false
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 8) {
            // Both are always there, so nothing moves when one takes the other's place.
            ZStack {
                Image(systemName: "magnifyingglass").foregroundStyle(PageColor.quietText).opacity(isSearching ? 0 : 1)
                ProgressView().controlSize(.small).opacity(isSearching ? 1 : 0)
            }
            .font(.system(size: 17))
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
            content
        }
        .padding(.leading, 12)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(PageColor.searchField, in: RoundedRectangle(cornerRadius: Corner.searchField))
    }
}

/// Looks like a search field and opens Search.
struct SearchFieldButton: View {
    /// "Search in Manor".
    let words: String
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            SearchFieldLook {
                // One word at the largest sizes, so it is as high as the field in Search.
                Text(typeSize.isAccessibilitySize ? SearchWording.shortPrompt : words)
                    .foregroundStyle(PageColor.quietText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
                    .padding(.trailing, 12)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(words)
        .accessibilityAddTraits(.isSearchField)
    }
}

/// Words shared by the fields that open Search and the one in it.
enum SearchWording {
    static let prompt = "Search puzzles, clues, names"
    /// For the largest text sizes, where the longer one would be cut off.
    static let shortPrompt = "Search"
}
