// Where the screens that organize puzzles lead. The places are data and the
// way there is handed down, so no feature folder names another's screen.

import SwiftUI

/// A page that can be opened from another one.
enum OrganizePlace: Hashable {
    /// Search in one series, or in everything.
    case search(series: UUID?)
    case archive
    /// A series' page, with a folder of it open and in view.
    case series(UUID, folder: UUID?)
    /// A puzzle, at a clue or with its notes showing.
    case puzzle(UUID, clue: UUID?, notes: Bool)
    /// All photos of a series, with one just taken marked.
    case photos(series: UUID, new: UUID?)
    /// One of them, large.
    case photo(UUID, series: UUID)
}

extension EnvironmentValues {
    /// Opens a place on top of the page that is showing. `RootView` supplies it.
    @Entry var openPlace: (OrganizePlace) -> Void = { _ in }
}
