// All photos of a series in one row that slides, to go to any of them.

import SwiftUI

/// Small photos side by side, with a line around the one that shows. VoiceOver has the arrows instead.
struct PhotoStrip: View {
    let photos: SeriesPhotos
    let current: UUID
    let onChoose: (UUID) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(photos.list) { photo in
                        Button { onChoose(photo.id) } label: { picture(photo) }
                            .buttonStyle(.plain)
                            .id(photo.id)
                    }
                }
                .padding(.horizontal, 13)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.center, for: .alignment)
            .onAppear { proxy.scrollTo(current, anchor: .center) }
            .onChange(of: current) { _, id in
                withAnimation(reduceMotion ? nil : Timing.Photos.stripFollows) { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .frame(height: 64)
        .accessibilityHidden(true)
    }

    private func picture(_ photo: SeriesPhoto) -> some View {
        let shape = RoundedRectangle(cornerRadius: Corner.smallPhoto)
        let isCurrent = photo.id == current
        return SmallPhoto(photo: photo)
            .frame(width: 42, height: 56)
            .clipShape(shape)
            .overlay { shape.strokeBorder(isCurrent ? PageColor.link : PageColor.tagEdge, lineWidth: isCurrent ? 3 : 1) }
            .frame(width: 48, height: 64)
            .contentShape(.rect)
    }
}
