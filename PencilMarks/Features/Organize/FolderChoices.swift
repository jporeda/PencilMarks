// Which folders a puzzle's sheet offers as bubbles. Plain values, no views.

import Foundation

/// Every folder of a series, or when there are many only the ones likely
/// wanted, so the tags under them stay in view.
struct FolderChoices: Equatable {
    /// More folders than this are not all shown.
    static let limit = 6

    let folders: [LibraryFolder]
    /// How many there are when not all are shown, for "All 12 Folders".
    let hiddenCount: Int?

    /// `kept` is what `kept(in:seriesID:current:)` gave when the sheet
    /// opened, so no bubble moves while the person taps.
    init(_ library: LibraryContents, in seriesID: UUID, current: UUID?, kept: [UUID]) {
        let open = library.openFolders(in: seriesID)
        let isLong = open.count > Self.limit
        var shown = isLong ? kept.compactMap { id in open.first { $0.id == id } } : open
        // The folder it is in always shows, one just made or archived too.
        if let folder = library.folder(current), folder.seriesID == seriesID, !shown.contains(folder) { shown.append(folder) }
        folders = shown
        hiddenCount = isLong ? open.count : nil
    }

    /// The folder the puzzle is in, then the three used last.
    static func kept(in library: LibraryContents, seriesID: UUID, current: UUID?) -> [UUID] {
        [current].compactMap { $0 } + library.recentFolders(in: seriesID, except: current).map(\.id)
    }
}
