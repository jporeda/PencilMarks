// A photo of a page: turned upright, its page found, cut out straight, and cleaned of shadows.

import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import Vision

/// A photo just taken, upright, to crop to its page.
struct PagePhoto: @unchecked Sendable { // A `CGImage` never changes.
    /// The longest side that is kept: all of a usual photo, and enough for small print.
    static let longestSide = 4032

    let picture: CGImage

    /// Turns the photo upright. Nil when the data isn't a picture.
    init?(data: Data) {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.longestSide
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let picture = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        self.picture = picture
    }

    /// Where the page is, or the whole photo when none stands out.
    func findPage() -> PageCorners {
        let request = VNDetectDocumentSegmentationRequest()
        try? VNImageRequestHandler(cgImage: picture).perform([request])
        guard let page = request.results?.first, page.confidence > 0.5 else { return .whole }
        // Vision measures from the bottom left.
        func fromTop(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x, y: 1 - point.y) }
        return PageCorners(topLeft: fromTop(page.topLeft), topRight: fromTop(page.topRight),
                           bottomRight: fromTop(page.bottomRight), bottomLeft: fromTop(page.bottomLeft)) ?? .whole
    }

    /// The page alone and straight, as a JPEG file. Nil when it can't be made. One that is for reading its text loses its
    /// shadows, where that loses no words; that reads the page twice, which takes a moment. Any other keeps its look.
    func cropped(to corners: PageCorners, isForReading: Bool = true) -> Data? {
        var page = CIImage(cgImage: picture)
        if corners != .whole {
            let size = page.extent.size
            func place(_ corner: PageCorners.Place) -> CIVector {
                CIVector(x: corners[corner].x * size.width, y: (1 - corners[corner].y) * size.height)
            }
            page = page.applyingFilter("CIPerspectiveCorrection", parameters: [
                "inputTopLeft": place(.topLeft), "inputTopRight": place(.topRight),
                "inputBottomRight": place(.bottomRight), "inputBottomLeft": place(.bottomLeft)
            ])
        }
        let context = CIContext()
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let plain = context.createCGImage(page, from: page.extent) else { return nil }
        let best = CIImage(cgImage: isForReading ? Self.cleaned(plain, in: context) ?? plain : plain)
        let quality = CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String)
        return context.jpegRepresentation(of: best, colorSpace: space, options: [quality: 0.9])
    }

    /// The page brighter and without shadows, which makes a dim or grainy one easier to read. Nil when
    /// words went missing: a deep shadow with a sharp edge makes the filter black out a part of the page.
    private static func cleaned(_ page: CGImage, in context: CIContext) -> CGImage? {
        let picture = CIImage(cgImage: page)
        guard let clean = context.createCGImage(picture.applyingFilter("CIDocumentEnhancer"), from: picture.extent) else { return nil }
        // A few letters more or less are read by chance.
        return Double(letterCount(in: clean)) >= Double(letterCount(in: page)) * 0.97 ? clean : nil
    }

    private static func letterCount(in page: CGImage) -> Int {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // As `TextRecognizer` reads, so that the phone gets ready for it only once.
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        try? VNImageRequestHandler(cgImage: page).perform([request])
        return (request.results ?? []).reduce(0) { $0 + ($1.topCandidates(1).first?.string.count ?? 0) }
    }
}
