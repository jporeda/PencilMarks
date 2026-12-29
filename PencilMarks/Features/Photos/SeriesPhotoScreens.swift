// The pages of a series' photos that are opened from its page, in the system's bar.

import SwiftUI

/// All photos of a series. Opened with a photo just taken, it shows that one with a line around it.
struct AllPhotosScreen: View {
    let seriesID: UUID

    @Environment(\.openPlace) private var openPlace
    @Environment(\.dismiss) private var dismiss
    @AppStorage private var lastPhoto: String?
    @State private var marked: UUID?
    /// Whether a photo was opened from here, which is then the one to come back to.
    @State private var hasOpened = false

    init(seriesID: UUID, new: UUID?) {
        self.seriesID = seriesID
        _marked = State(initialValue: new)
        _lastPhoto = AppStorage(SavedSetting.lastPhoto(series: seriesID))
    }

    var body: some View {
        SeriesPhotosReader(seriesID: seriesID) { series in
            VStack(alignment: .leading, spacing: 0) {
                PhotosSeriesName(name: series.name).frame(maxWidth: .infinity).multilineTextAlignment(.center)
                AllPhotosPage(series: series, marked: $marked, shown: hasOpened ? lastPhoto.flatMap(UUID.init) : nil) { id in
                    hasOpened = true
                    openPlace(.photo(id, series: seriesID))
                }
            }
            .background(PageColor.page.ignoresSafeArea())
            .onChange(of: series.isThere) { _, isThere in if !isThere { dismiss() } }
        }
        .navigationTitle("Photos")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One photo of a series. Starts whole.
struct PhotoScreen: View {
    let seriesID: UUID

    @Environment(\.dismiss) private var dismiss
    @AppStorage private var lastPhoto: String?
    @State private var current: UUID
    @State private var zoom = PhotoZoom()

    init(photoID: UUID, seriesID: UUID) {
        self.seriesID = seriesID
        _current = State(initialValue: photoID)
        _lastPhoto = AppStorage(SavedSetting.lastPhoto(series: seriesID))
    }

    var body: some View {
        SeriesPhotosReader(seriesID: seriesID) { series in
            PhotoPage(series: series, current: $current, zoom: zoom, backTitle: "Back to All Photos",
                      onBack: { dismiss() }, onEmpty: { dismiss() })
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: current, initial: true) { lastPhoto = current.uuidString }
    }
}

/// The name of the series under the title of the page with all photos. It wraps.
struct PhotosSeriesName: View {
    let name: String?

    var body: some View {
        Text(name ?? "")
            .font(.system(size: 13))
            .foregroundStyle(PageColor.quietText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
    }
}
