// A small picture of a photo, and what stands in its place when there is none.

import SwiftUI

/// Fills its room with a photo from the top, where a page has its heading. The picture is made away from the main thread.
struct SmallPhoto: View {
    let photo: SeriesPhoto
    /// Whether the picture is needed now. One that is far out of view is let go.
    var isNeeded = true

    @Environment(\.photoPictures) private var pictures
    @State private var found: SeriesPhotoPictures.Found?

    /// What the picture is read again for.
    private struct Wanted: Equatable {
        let picture: String
        let isNeeded: Bool
    }

    var body: some View {
        PageColor.card
            .overlay(alignment: .top) {
                switch found {
                case .picture(let picture): Image(decorative: picture, scale: 1).resizable().aspectRatio(contentMode: .fill)
                case .missing, .unreadable: Color.clear.overlay { Image(systemName: "photo").foregroundStyle(PageColor.quietText) }
                case nil: Color.clear
                }
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: Wanted(picture: photo.pictureKey, isNeeded: isNeeded)) {
                if isNeeded {
                    await pictures.follow(photo, .small) { found = $0 }
                } else {
                    found = nil
                }
            }
    }
}

extension SeriesPhotoPictures {
    /// Tells what there is to show of a photo, and looks again while iCloud has not brought its picture.
    @MainActor
    func follow(_ photo: SeriesPhoto, _ size: Size, tell: @MainActor (Found) -> Void) async {
        while !Task.isCancelled {
            let found = await picture(of: photo, size)
            guard !Task.isCancelled else { return }
            tell(found)
            guard case .missing = found else { return }
            try? await Task.sleep(for: .seconds(Timing.Photos.looksAgain))
        }
    }
}
