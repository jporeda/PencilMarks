// Photos of drawn pages for the walk-through tests, which have no camera. Debug builds only.

#if DEBUG
import UIKit

/// Draws pages that look like the ones in a puzzle book.
@MainActor
enum UITestingPhotos {
    /// Any value: the shutter takes a drawn page, and nobody is asked for the camera.
    static let cameraKey = "UITESTING_CAMERA"

    /// What the shutter takes instead of a photo, or nil when a test did not ask for that.
    static var shutter: (() -> Data)? {
        ProcessInfo.processInfo.environment[cameraKey] == nil ? nil : { page(titled: "A New Page", onTable: true) }
    }

    /// A white page with a heading and lines, alone or lying on a dark table.
    static func page(titled title: String, onTable: Bool = false) -> Data {
        let size = CGSize(width: 1200, height: 1600)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { context in
            UIColor(white: 0.25, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let page = CGRect(origin: .zero, size: size).insetBy(dx: onTable ? 150 : 0, dy: onTable ? 200 : 0)
            UIColor(red: 0.98, green: 0.96, blue: 0.9, alpha: 1).setFill()
            context.fill(page)
            (title as NSString).draw(in: page.insetBy(dx: 80, dy: 80), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 80)])
            UIColor(white: 0.6, alpha: 1).setFill()
            for line in stride(from: page.minY + 260, to: page.maxY - 80, by: 60) {
                context.fill(CGRect(x: page.minX + 80, y: line, width: page.width - 160, height: 14))
            }
        }
    }
}
#endif
