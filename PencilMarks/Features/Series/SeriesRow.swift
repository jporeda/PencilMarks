// A series as a row, and the words the series screens share.

import SwiftUI

/// A series in a list, with a line about it. The name always wraps and is never cut off.
struct SeriesRow: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(detail)
                    .quietText()
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            RowChevron()
        }
        .contentShape(.rect)
    }
}

/// Words the series screens share.
enum SeriesWording {
    static let deleteCategoryMessage = "The category and the names in it leave the series. "
        + "Puzzles you have already saved keep their names."
    static let unreadable = "Its saved categories are damaged, so its names can't be shown or changed. "
        + "Deleting the series deletes its puzzles too."
    static let whatASeriesIs = "A series is a set of puzzles that share the same people, places and things. "
        + "You set up its categories once, then make and play its puzzles there."
    static let whatACategoryIs = "A category is a group of names to choose from, such as People, Places or Things. "
        + "Add as many as you like."
}
