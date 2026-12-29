// The row on a series' page that leads to its photos and to the camera.

import SwiftUI

/// "Photos" with how many there are and the newest two, and Take Photo beside it: two buttons in one row of a list. An
/// archived series takes no photos, so an arrow is there.
struct SeriesPhotosRow: View {
    let seriesID: UUID
    let onOpen: () -> Void
    let onTake: () -> Void

    var body: some View {
        SeriesPhotosReader(seriesID: seriesID) { series in
            HStack(spacing: 10) {
                Button(action: onOpen) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Photos").foregroundStyle(Color.primary)
                            Text(series.photos.countText).quietText()
                        }
                        .fixedSize()
                        Spacer(minLength: 0)
                        ForEach(series.photos.list.suffix(2)) { photo in
                            SmallPhoto(photo: photo)
                                .frame(width: 33, height: 44)
                                .clipShape(.rect(cornerRadius: Corner.smallPhoto))
                        }
                        if series.isArchived { RowChevron() }
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                }
                .accessibilityLabel("Photos")
                .accessibilityValue(series.photos.countText)
                if !series.isArchived { takeButton.disabled(!series.canTake).opacity(series.canTake ? 1 : 0.4) }
            }
            .buttonStyle(.plain)
            .frame(minHeight: 64)
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 10))
    }

    private var takeButton: some View {
        Button(action: onTake) {
            HStack(spacing: 6) {
                Image(systemName: "camera").accessibilityHidden(true)
                Text("Take Photo")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(PageColor.link)
            .fixedSize()
            .padding(.horizontal, 13)
            .frame(minHeight: 44)
            .background(PageColor.smallButton, in: .capsule)
            .contentShape(.capsule)
        }
        .accessibilityLabel("Take Photo")
    }
}
