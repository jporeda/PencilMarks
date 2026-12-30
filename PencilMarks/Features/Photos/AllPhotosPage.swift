// The page with all photos of a series, under its title.

import SwiftUI

/// The photos, or that there are none, with Take Photo in reach of a thumb. Over a puzzle the way back is beside it.
struct AllPhotosPage: View {
    let series: PhotosOfSeries
    /// The photo just taken, marked until the next tap.
    @Binding var marked: UUID?
    /// The photo to come back to.
    let shown: UUID?
    /// The words of the way back over a puzzle; nil where the system's bar has one.
    var backTitle: String?
    var onBack: () -> Void = {}
    let onOpen: (UUID) -> Void

    @State private var taking: PhotoTaking?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if series.isFromNewerVersion { SeriesLockLine().padding(.horizontal, 16).padding(.bottom, 8) }
            if series.photos.isEmpty {
                empty.frame(maxHeight: .infinity)
            } else {
                AllPhotosList(photos: series.photos, marked: marked, shown: shown) { id in
                    marked = nil
                    onOpen(id)
                }
            }
            bottomBar
        }
        .simultaneousGesture(TapGesture().onEnded { marked = nil })
        .background(PageColor.page.ignoresSafeArea())
        .background {
            SeriesPhotoCamera(seriesID: series.id, taking: $taking) { marked = $0 }
        }
    }

    private var empty: some View {
        EmptyMessage(symbol: "photo.on.rectangle", title: "No photos yet",
                     text: series.canTake ? "Photograph the pages you want at hand, such as the story or the list of guests. "
                        + "You can see them in every puzzle of \(series.name ?? "the series")." : "")
            .padding(.horizontal, 32)
    }

    @ViewBuilder
    private var bottomBar: some View {
        if backTitle != nil || !series.isArchived {
            HStack(spacing: 8) {
                if let backTitle { Button(backTitle, action: onBack).buttonStyle(PageButtonStyle(kind: .card, sideRoom: 4)) }
                if !series.isArchived {
                    Button { taking = .new } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "camera").accessibilityHidden(true)
                            Text("Take Photo")
                        }
                    }
                    .buttonStyle(PageButtonStyle(kind: .solid, greysWhenOff: true, sideRoom: 4))
                    .accessibilityLabel("Take Photo")
                    .disabled(!series.canTake)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(PageColor.page)
        }
    }
}
