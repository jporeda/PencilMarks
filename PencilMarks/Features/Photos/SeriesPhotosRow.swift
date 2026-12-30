// The row on a series' page that leads to its photos.

import SwiftUI

/// "Photos" with how many there are and the newest two. New ones are taken on the pages it opens.
struct SeriesPhotosRow: View {
    let seriesID: UUID
    let onOpen: () -> Void

    var body: some View {
        SeriesPhotosReader(seriesID: seriesID) { series in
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
                    RowChevron()
                }
                .frame(minHeight: 64)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Photos")
            .accessibilityValue(series.photos.countText)
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 10))
    }
}
