// Reads the text in a picture with Vision, entirely on the device.

import CoreGraphics
import Foundation
import ImageIO
import Vision

/// What was read in one picture.
struct RecognizedPage: Sendable {
    /// The lines of text in reading order.
    var lines: [String]
    /// The page's cards, when it is laid out in cards.
    var cards: PageCards?
}

/// Recognizes the text in a picture off the main thread.
struct TextRecognizer: Sendable {
    /// The longest side of a picture given to Vision; larger ones are scaled down.
    static let maxPixelSide = 4096

    /// Vision is this sure of a line, or less, when words in it are often wrong. It gives 1 to a clear line.
    static let unclearConfidence: Float = 0.5

    /// The text in an image file's data (JPEG, PNG, HEIC and the like),
    /// turned upright using the file's orientation.
    func page(inImageData data: Data) async throws -> RecognizedPage {
        try await inBackground {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: Self.maxPixelSide
            ]
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                throw ImportReadError.notAPicture
            }
            return try Self.recognize(image)
        }
    }

    /// The text in an upright image.
    func page(in image: CGImage) async throws -> RecognizedPage {
        try await inBackground { try Self.recognize(image) }
    }

    /// Vision's work blocks its thread, so it stays off the shared task pool.
    private func inBackground(_ work: @escaping @Sendable () throws -> RecognizedPage) async throws -> RecognizedPage {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try autoreleasepool { try work() } })
            }
        }
    }

    private static func recognize(_ image: CGImage) throws -> RecognizedPage {
        var boxes = try read(image, correctsWords: true)
        guard PageCards(boxes) != nil else { return RecognizedPage(lines: ImportReadingOrder.lines(from: boxes)) }
        // Vision is sure of nearly everything. Words it reads differently
        // without help from a dictionary are the ones that are hard to read.
        let plain = try read(image, correctsWords: false)
        for index in boxes.indices where !boxes[index].isReadTheSame(in: plain) { boxes[index].isUnclear = true }
        return RecognizedPage(lines: ImportReadingOrder.lines(from: boxes),
                              cards: PageCards(boxes).map(PagePictures(page: image).adding).flatMap(checked))
    }

    /// Names alone are cards only when most have a drawing; otherwise it is a plain list.
    private static func checked(_ page: PageCards) -> PageCards? {
        !page.hasNamesOnly || page.cards.count(where: { $0.drawing != nil }) * 2 > page.cards.count ? page : nil
    }

    private static func read(_ image: CGImage, correctsWords: Bool) throws -> [ImportTextBox] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = correctsWords
        request.automaticallyDetectsLanguage = true
        do {
            try VNImageRequestHandler(cgImage: image).perform([request])
        } catch {
            throw ImportReadError.recognitionFailed(error.localizedDescription)
        }
        return (request.results ?? []).compactMap { observation -> ImportTextBox? in
            guard let best = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox   // measured from the bottom left
            return ImportTextBox(text: best.string, x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height,
                                 isUnclear: best.confidence <= unclearConfidence)
        }
    }
}
