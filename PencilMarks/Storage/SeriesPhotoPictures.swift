// Reads the pictures of a series' photos away from the main thread, small ones for lists and whole ones to look at.

import CoreGraphics
import Foundation
import ImageIO
import SwiftData

/// The pictures of photos, read one after the other. Small ones are remembered while there is memory for them.
actor SeriesPhotoPictures {
    /// What there is to show of a photo.
    enum Found: @unchecked Sendable { // A `CGImage` never changes.
        case picture(CGImage)
        /// iCloud has not brought the picture yet.
        case missing
        case unreadable
    }

    enum Size {
        /// As wide as a column of the page with all photos, on the sharpest screen.
        case small
        /// All there is.
        case whole
    }

    static let smallWidth: CGFloat = 560

    private let container: ModelContainer?
    private let small = NSCache<NSString, CGImage>()

    /// Without a store every picture is missing.
    init(container: ModelContainer?) {
        self.container = container
        small.totalCostLimit = 80_000_000
    }

    /// The picture that a photo has now.
    func picture(of photo: SeriesPhoto, _ size: Size) -> Found {
        let key = photo.pictureKey as NSString
        if size == .small, let known = small.object(forKey: key) { return .picture(known) }
        // A row that was scrolled away meanwhile needs none.
        guard !Task.isCancelled, let data = data(of: photo.id), !data.isEmpty else { return .missing }
        guard let picture = Self.decode(data, size) else { return .unreadable }
        if size == .small { small.setObject(picture, forKey: key, cost: picture.bytesPerRow * picture.height) }
        return .picture(picture)
    }

    /// A photo to draw on: the picture without markup, and the strokes it has so far.
    struct ToMarkUp: @unchecked Sendable { // A `CGImage` never changes.
        let page: CGImage
        let markup: Data?
    }

    /// What is drawn on for markup. Nil when it can't be read, or iCloud has not brought all of it yet.
    func toMarkUp(_ photo: SeriesPhoto) -> ToMarkUp? {
        read(photo.id) { record in
            let plain = record.isMarkedUp ? record.unmarkedPicture : record.picture
            // Without its strokes, saving would drop them.
            guard let plain, !(record.isMarkedUp && record.markup == nil), let page = Self.decode(plain, .whole) else { return nil }
            return ToMarkUp(page: page, markup: record.markup)
        }
    }

    private func data(of id: UUID) -> Data? { read(id) { $0.picture } }

    private func read<Value>(_ id: UUID, _ value: (SeriesPhotoRecord) -> Value?) -> Value? {
        guard let container else { return nil }
        // A context for this one photo, so none stays in memory.
        let context = ModelContext(container)
        let records = try? context.fetch(FetchDescriptor<SeriesPhotoRecord>(predicate: #Predicate { $0.id == id }))
        return records?.first.flatMap(value)
    }

    static func decode(_ data: Data, _ size: Size) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (facts[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let height = (facts[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue, width > 0, height > 0 else { return nil }
        let longest = switch size {
        // A very long page is read less sharp.
        case .small: min(smallWidth * max(1, height / width), 2400)
        case .whole: max(width, height)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longest,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
