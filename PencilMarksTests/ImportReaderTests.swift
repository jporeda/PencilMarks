// Tests that real pictures and PDFs, drawn here, are read back by the recognition service.

import Foundation
import Testing
import UIKit
@testable import PencilMarks

private let clueLines = ["1. Ada drinks green tea.", "2. Ben sits in the library."]

private func draw(_ lines: [String]) {
    let font = UIFont.systemFont(ofSize: 48)
    for (index, line) in lines.enumerated() {
        (line as NSString).draw(at: CGPoint(x: 60, y: 80 + index * 120),
                                withAttributes: [.font: font, .foregroundColor: UIColor.black])
    }
}

private func picture(_ lines: [String]) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: 900, height: 600), format: format).image { context in
        UIColor.white.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 900, height: 600))
        draw(lines)
    }
}

private func pdf(_ drawPage: () -> Void) -> Data {
    UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 900, height: 600)).pdfData { context in
        context.beginPage()
        drawPage()
    }
}

private func temporaryFile(_ data: Data) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try data.write(to: url)
    return url
}

struct ImportReaderTests {
    @Test func textInAPictureComesBack() async throws {
        let data = try #require(picture(clueLines).pngData())
        let result = try await ImportDocumentReader().read(.pictures([data]))
        #expect(ClueTextParser.clues(from: result.text) == ["Ada drinks green tea.", "Ben sits in the library."])
    }

    @Test func blankPictureHasNoText() async throws {
        let data = try #require(picture([]).pngData())
        #expect(try await ImportDocumentReader().read(.pictures([data])).text.isEmpty)
    }

    @Test func pdfTextIsUsed() async throws {
        let url = try temporaryFile(pdf { draw(clueLines) })
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await ImportDocumentReader().read(.file(url))
        #expect(ClueTextParser.clues(from: result.text) == ["Ada drinks green tea.", "Ben sits in the library."])
    }

    @Test func scannedPDFIsRenderedAndRead() async throws {
        let scan = picture(clueLines)
        let url = try temporaryFile(pdf { scan.draw(at: .zero) })
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await ImportDocumentReader().read(.file(url))
        #expect(result.text.contains("green tea"))
        #expect(result.text.contains("library"))
    }

    @Test(arguments: [Data(), Data("not a picture".utf8)])
    func otherFilesAreRefused(data: Data) async throws {
        let url = try temporaryFile(data)
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: ImportReadError.notAPicture) { try await ImportDocumentReader().read(.file(url)) }
    }

    @Test func damagedPDFAndMissingFileAreReported() async throws {
        let url = try temporaryFile(Data("%PDF-1.7 nonsense".utf8))
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: ImportReadError.damagedPDF) { try await ImportDocumentReader().read(.file(url)) }
        await #expect(throws: ImportReadError.self) {
            try await ImportDocumentReader().read(.file(url.appendingPathExtension("gone")))
        }
    }
}
