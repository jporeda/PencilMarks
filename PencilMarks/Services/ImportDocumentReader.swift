// Reads all the text from what the person chose: pictures, or a picture or PDF file.

import CoreGraphics
import Foundation
import PDFKit

/// What the person chose to import.
enum ImportSource: Sendable {
    /// One or more pictures, each the data of an image file.
    case pictures([Data])
    /// A picture or PDF chosen in Files.
    case file(URL)
}

/// The text read from an `ImportSource`.
struct ImportReadResult: Equatable, Sendable {
    var text: String
    /// Pages of a long PDF that were not read.
    var skippedPages = 0
    /// The pages that are laid out in cards, in order.
    var cards: [PageCards] = []
}

/// Why something could not be read, in words for the person.
enum ImportReadError: LocalizedError, Equatable {
    case cannotOpen(String)
    case tooLarge
    case notAPicture
    case lockedPDF
    case damagedPDF
    case recognitionFailed(String)

    var errorDescription: String? {
        switch self {
        case .cannotOpen(let reason): "The file could not be opened. \(reason)"
        case .tooLarge: "The file is too large. Choose a file smaller than 100 MB."
        case .notAPicture: "This is not a picture or PDF that can be read."
        case .lockedPDF: "This PDF has a password. Save a copy without a password and choose that copy."
        case .damagedPDF: "This PDF is damaged and could not be opened."
        case .recognitionFailed(let reason): "The text on the page could not be read. \(reason)"
        }
    }
}

/// Reads the text of pictures and PDF files on the device.
struct ImportDocumentReader: Sendable {
    static let maxFileBytes = 100_000_000
    static let maxPDFPages = 10
    /// A PDF page with fewer letters than this of its own is treated as a scan.
    static let minimumPDFTextLength = 40

    private let recognizer = TextRecognizer()

    /// Reads every page. `progress` gets the page being read and the page count.
    func read(_ source: ImportSource,
              progress: @MainActor @Sendable (Int, Int) -> Void = { _, _ in }) async throws -> ImportReadResult {
        switch source {
        case .pictures(let pictures):
            var pages: [String] = []
            var cards: [PageCards] = []
            for (index, data) in pictures.enumerated() {
                try Task.checkCancellation()
                await progress(index + 1, pictures.count)
                let page = try await recognizer.page(inImageData: data)
                pages.append(page.lines.joined(separator: "\n"))
                if let found = page.cards { cards.append(found) }
            }
            return ImportReadResult(text: joined(pages), cards: cards)
        case .file(let url):
            let data = try await contents(of: url)
            guard data.prefix(1024).range(of: Data("%PDF".utf8)) != nil else {
                return try await read(.pictures([data]), progress: progress)
            }
            return try await readPDF(data, progress: progress)
        }
    }

    private func joined(_ pages: [String]) -> String {
        pages.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    /// The bytes of a file from the file picker. The coordinated read lets a
    /// file that is only in iCloud download first.
    private func contents(of url: URL) async throws -> Data {
        try await Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            var coordinationError: NSError?
            var result: Result<Data, Error> = .failure(ImportReadError.cannotOpen(""))
            NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges,
                                           error: &coordinationError) { readable in
                result = Result {
                    let size = try readable.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                    guard size <= Self.maxFileBytes else { throw ImportReadError.tooLarge }
                    return try Data(contentsOf: readable)
                }
            }
            if let coordinationError {
                throw ImportReadError.cannotOpen(coordinationError.localizedDescription)
            }
            do {
                return try result.get()
            } catch let error as ImportReadError {
                throw error
            } catch {
                throw ImportReadError.cannotOpen(error.localizedDescription)
            }
        }.value
    }

    /// Uses each page's own text where it has some, and reads a rendering of
    /// the page where it does not.
    private func readPDF(_ data: Data,
                         progress: @MainActor @Sendable (Int, Int) -> Void) async throws -> ImportReadResult {
        guard let document = PDFDocument(data: data) else { throw ImportReadError.damagedPDF }
        guard !document.isLocked else { throw ImportReadError.lockedPDF }
        let count = min(document.pageCount, Self.maxPDFPages)
        var pages: [String] = []
        var cards: [PageCards] = []
        for index in 0..<count {
            try Task.checkCancellation()
            await progress(index + 1, count)
            guard let page = document.page(at: index) else { continue }
            let own = page.string?.trimmed ?? ""
            if own.count(where: \.isLetter) >= Self.minimumPDFTextLength {
                pages.append(own)
            } else if let image = render(page) {
                let found = try await recognizer.page(in: image)
                let read = found.lines.joined(separator: "\n")
                if let page = found.cards { cards.append(page) }
                pages.append(read.isEmpty ? own : read)
            }
        }
        return ImportReadResult(text: joined(pages), skippedPages: document.pageCount - count, cards: cards)
    }

    /// The page drawn upright on white, about 3000 pixels on its longer side.
    private func render(_ page: PDFPage) -> CGImage? {
        let bounds = page.bounds(for: .cropBox)
        let turned = page.rotation % 180 != 0
        let size = turned ? CGSize(width: bounds.height, height: bounds.width) : bounds.size
        let longest = max(size.width, size.height)
        guard longest.isFinite, longest > 0, min(size.width, size.height) > 0 else { return nil }
        let scale = 3000 / longest
        let width = max(1, Int(size.width * scale))
        let height = max(1, Int(size.height * scale))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        page.draw(with: .cropBox, to: context)
        return context.makeImage()
    }
}
