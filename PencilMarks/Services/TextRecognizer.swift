// Reads the text in a picture with Vision, entirely on the device.

import CoreGraphics
import Foundation
import ImageIO
import Vision

/// Recognizes lines of text in a picture, in reading order, off the main thread.
struct TextRecognizer: Sendable {
    /// The longest side of a picture given to Vision; larger ones are scaled down.
    static let maxPixelSide = 4096

    /// The lines in an image file's data (JPEG, PNG, HEIC and the like),
    /// turned upright using the file's orientation.
    func lines(inImageData data: Data) async throws -> [String] {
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

    /// The lines in an upright image.
    func lines(in image: CGImage) async throws -> [String] {
        try await inBackground { try Self.recognize(image) }
    }

    /// Vision's work blocks its thread, so it stays off the shared task pool.
    private func inBackground(_ work: @escaping @Sendable () throws -> [String]) async throws -> [String] {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try autoreleasepool { try work() } })
            }
        }
    }

    private static func recognize(_ image: CGImage) throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        do {
            try VNImageRequestHandler(cgImage: image).perform([request])
        } catch {
            throw ImportReadError.recognitionFailed(error.localizedDescription)
        }
        let boxes = (request.results ?? []).compactMap { observation -> ImportTextBox? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox   // measured from the bottom left
            return ImportTextBox(text: text, x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
        }
        return ImportReadingOrder.lines(from: boxes)
    }
}
