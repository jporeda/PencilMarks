// The photos of a puzzle's series, over a page of the puzzle, which stays as it was underneath.

import SwiftUI

/// Opens at the photo last looked at. A puzzle in no series can be put in one here, and its photos then show.
struct PuzzlePhotos: View {
    let seriesID: UUID?
    let zoom: PhotoZoom
    let backTitle: String
    let onAddToSeries: () -> Void
    let onClose: () -> Void

    var body: some View {
        SeriesPhotosReader(seriesID: seriesID) { series in
            ZStack {
                PageColor.page.ignoresSafeArea()
                if let id = series.id, series.isThere {
                    PuzzlePhotoPages(series: series, seriesID: id, zoom: zoom, backTitle: backTitle, onClose: onClose).id(id)
                } else {
                    noSeries
                }
            }
            // The series was deleted on another device.
            .onChange(of: series.isThere) { _, isThere in if !isThere { onClose() } }
        }
        .accessibilityAction(.escape, onClose)
    }

    private var noSeries: some View {
        VStack(spacing: 0) {
            PuzzlePhotosHeader(seriesName: nil)
            VStack(spacing: 16) {
                EmptyMessage(symbol: "photo.on.rectangle", title: "This puzzle is not in a series",
                             text: "Photos are kept in a series. You can see them in all its puzzles.")
                Button("Add to a Series", action: onAddToSeries).buttonStyle(PageButtonStyle(kind: .soft))
            }
            .padding(.horizontal, 32)
            .frame(maxHeight: .infinity)
            Button(backTitle, action: onClose)
                .buttonStyle(PageButtonStyle(kind: .solid))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
    }
}

/// All photos or one of them, in place of each other.
private struct PuzzlePhotoPages: View {
    let series: PhotosOfSeries
    let zoom: PhotoZoom
    let backTitle: String
    let onClose: () -> Void

    @AppStorage private var lastPhoto: String?
    /// The photo that shows. Nil while all of them do.
    @State private var current: UUID?
    /// The photo just taken.
    @State private var marked: UUID?

    init(series: PhotosOfSeries, seriesID: UUID, zoom: PhotoZoom, backTitle: String, onClose: @escaping () -> Void) {
        (self.series, self.zoom, self.backTitle, self.onClose) = (series, zoom, backTitle, onClose)
        _lastPhoto = AppStorage(SavedSetting.lastPhoto(series: seriesID))
        let last = UserDefaults.standard.string(forKey: SavedSetting.lastPhoto(series: seriesID)).flatMap(UUID.init)
        let start = series.photos.index(of: last).map { series.photos.list[$0] } ?? series.photos.list.first
        _current = State(initialValue: start?.id)
    }

    var body: some View {
        Group {
            if let current {
                PhotoPage(series: series, current: Binding { current } set: { self.current = $0 }, zoom: zoom, backTitle: backTitle,
                          onBack: onClose, onAllPhotos: { self.current = nil }, onEmpty: { self.current = nil })
            } else {
                VStack(spacing: 0) {
                    PuzzlePhotosHeader(seriesName: series.name)
                    AllPhotosPage(series: series, marked: $marked, shown: marked == nil ? lastPhoto.flatMap(UUID.init) : nil,
                                  backTitle: backTitle, onBack: onClose) { id in
                        // Chosen from all of them, a photo opens whole.
                        zoom.forget()
                        current = id
                    }
                }
            }
        }
        .onChange(of: current, initial: true) { _, id in if let id { lastPhoto = id.uuidString } }
    }
}

/// "Photos" as large as the titles of the puzzle's other pages, with the series' name under it.
private struct PuzzlePhotosHeader: View {
    let seriesName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Photos")
                .font(.title2.bold())
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: seriesName == nil ? 60 : 36, alignment: .bottomLeading)
                .accessibilityAddTraits(.isHeader)
            if let seriesName { PhotosSeriesName(name: seriesName) }
        }
    }
}
