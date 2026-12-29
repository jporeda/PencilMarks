// The pages that open on top of the home screen, as data.

import Foundation

/// The screens `RootView` can push onto the library.
enum RootRoute: Hashable {
    /// A puzzle, at a clue or with its notes showing when one is given.
    case puzzle(UUID, clue: UUID? = nil, notes: Bool = false)
    /// A series' page, with a folder of it open.
    case series(UUID, folder: UUID? = nil)
    /// The categories of the series with this id.
    case categories(UUID)
    /// Search in one series, or in everything.
    case search(series: UUID?)
    case archive
    /// The photos of a series, with one just taken marked.
    case photos(series: UUID, new: UUID?)
    /// One photo of a series.
    case photo(UUID, series: UUID)

    init(_ place: OrganizePlace) {
        self = switch place {
        case .search(let series): .search(series: series)
        case .archive: .archive
        case .series(let id, let folder): .series(id, folder: folder)
        case .puzzle(let id, let clue, let notes): .puzzle(id, clue: clue, notes: notes)
        case .photos(let series, let new): .photos(series: series, new: new)
        case .photo(let id, let series): .photo(id, series: series)
        }
    }

    /// A photo that was just accepted is there when the camera closes, without a slide.
    var isNewPhoto: Bool { if case .photos(_, _?) = self { true } else { false } }

    var isSearch: Bool { if case .search = self { true } else { false } }

    /// How to reach a puzzle from the home screen.
    static func path(toPuzzle id: UUID, in seriesID: UUID?) -> [RootRoute] {
        (seriesID.map { [.series($0)] } ?? []) + [.puzzle(id)]
    }

    /// The puzzle that shows with these screens open, if one does.
    static func puzzle(onScreenOf path: [RootRoute]) -> UUID? {
        if case .puzzle(let id, _, _) = path.last { id } else { nil }
    }

    /// Where to be once a series has been deleted from its own page: back
    /// on the last screen that was not about the series.
    static func path(_ path: [RootRoute], afterDeletingSeries id: UUID) -> [RootRoute] {
        Array(path.prefix { !$0.isAbout(series: id) })
    }

    private func isAbout(series id: UUID) -> Bool {
        switch self {
        case .series(let own, _), .categories(let own), .photos(let own, _), .photo(_, let own): own == id
        case .search(let own): own == id
        case .puzzle, .archive: false
        }
    }
}
