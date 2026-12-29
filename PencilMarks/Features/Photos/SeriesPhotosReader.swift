// The photos of a series as its screens show them, kept up to date with the store.

import SwiftData
import SwiftUI

/// A series and its photos, and what can be done with them.
struct PhotosOfSeries: Equatable {
    let id: UUID?
    /// Nil when there is no such series.
    var name: String?
    var isArchived = false
    /// A newer version of the app changed it: its photos can only be looked at.
    var isFromNewerVersion = false
    var photos = SeriesPhotos([])

    var isThere: Bool { name != nil }
    var canChange: Bool { isThere && !isFromNewerVersion }
    var canTake: Bool { canChange && !isArchived }
}

/// Reads one series' photos for what is in it. Without their pictures, which are read as they are shown.
struct SeriesPhotosReader<Content: View>: View {
    private let id: UUID?
    private let content: (PhotosOfSeries) -> Content
    @Query private var series: [SeriesRecord]
    @Query private var photos: [SeriesPhotoRecord]

    /// For a puzzle without a series: an id that nothing has.
    private static var none: UUID { UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) }

    init(seriesID: UUID?, @ViewBuilder content: @escaping (PhotosOfSeries) -> Content) {
        id = seriesID
        self.content = content
        let wanted = seriesID ?? Self.none
        _series = Query(filter: #Predicate<SeriesRecord> { $0.id == wanted })
        _photos = Query(filter: #Predicate<SeriesPhotoRecord> { $0.seriesID == wanted })
    }

    var body: some View {
        let record = series.first
        content(PhotosOfSeries(id: id, name: record?.title, isArchived: record?.archivedAt != nil,
                               isFromNewerVersion: record?.isFromNewerVersion == true,
                               photos: SeriesPhotos(photos.map(SeriesPhoto.init))))
    }
}

extension EnvironmentValues {
    /// Where the pictures come from. The app supplies the one that knows its store.
    @Entry var photoPictures = SeriesPhotoPictures(container: nil)
}
