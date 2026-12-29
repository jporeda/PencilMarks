// The strokes of markup on a photo: read and kept in one measure for every screen, and drawn into the picture.

import PencilKit
import UIKit

/// Turns markup into what is saved. Black ink stays black in dark mode, as the page is paper.
enum MarkupDrawing {
    /// The strokes to go on with, for a page as wide as `width` on the screen.
    static func strokes(_ saved: Data?, width: CGFloat) -> PKDrawing {
        guard let saved, let drawing = try? PKDrawing(data: saved) else { return PKDrawing() }
        let scale = width / SeriesPhoto.markupWidth
        return drawing.transformed(using: CGAffineTransform(scaleX: scale, y: scale))
    }

    /// The strokes to keep, from a page as wide as `width` on the screen. Nil when nothing is drawn.
    static func saved(_ drawing: PKDrawing, width: CGFloat) -> Data? {
        guard !drawing.strokes.isEmpty, width > 0 else { return nil }
        let scale = SeriesPhoto.markupWidth / width
        return drawing.transformed(using: CGAffineTransform(scaleX: scale, y: scale)).dataRepresentation()
    }

    /// The page with the strokes on it, as a JPEG file as large as the page. It takes a while: call it away from the main thread.
    static func picture(of page: CGImage, with saved: Data) throws -> Data {
        let drawing = try PKDrawing(data: saved)
        let size = CGSize(width: page.width, height: page.height)
        let scale = size.width / SeriesPhoto.markupWidth
        let area = CGRect(x: 0, y: 0, width: SeriesPhoto.markupWidth, height: size.height / scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        var picture = Data()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            let ink = drawing.image(from: area, scale: scale)
            picture = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.9) { _ in
                UIImage(cgImage: page).draw(in: CGRect(origin: .zero, size: size))
                ink.draw(in: CGRect(origin: .zero, size: size))
            }
        }
        return picture
    }
}
