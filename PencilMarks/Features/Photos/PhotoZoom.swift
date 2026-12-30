// How far a photo is enlarged and which part shows, kept while the puzzle or the page is open.

import CoreGraphics
import Observation

/// The zoom of the photo that is shown. A page with other photos starts each one whole.
@MainActor @Observable
final class PhotoZoom {
    /// The most a photo can be enlarged, against the size at which all of it shows.
    @ObservationIgnored static let largest: CGFloat = 5
    /// What Zoom and a double tap enlarge it to.
    @ObservationIgnored static let step: CGFloat = 2

    private(set) var isEnlarged = false
    @ObservationIgnored private(set) var scale: CGFloat = 1
    /// The place at the top left, as a part of the whole photo's width and height.
    @ObservationIgnored private(set) var corner: CGPoint = .zero
    @ObservationIgnored private var photo: SeriesPhoto?
    /// Enlarges the photo on screen, or shows all of it again.
    @ObservationIgnored var toggle: () -> Void = {}

    /// Call before a photo is shown. The one that showed last, with the same picture, stays as it was.
    func begin(_ photo: SeriesPhoto) {
        if self.photo?.pictureKey != photo.pictureKey { forget() }
        self.photo = photo
    }

    /// The next photo starts whole, also when it is the same one.
    func forget() {
        photo = nil
        keep(scale: 1, corner: .zero)
    }

    func keep(scale: CGFloat, corner: CGPoint) {
        self.scale = scale
        self.corner = corner
        let isEnlarged = scale > 1.01
        if self.isEnlarged != isEnlarged { self.isEnlarged = isEnlarged }
    }
}
