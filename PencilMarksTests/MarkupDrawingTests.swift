// Tests the strokes of markup: the same on every screen's width, and drawn where they were on the picture.

import CoreGraphics
import ImageIO
import PencilKit
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct MarkupDrawingTests {
    /// A thick black line across the middle of a page 400 wide and 600 high.
    private static func line() -> PKDrawing {
        let points = [40.0, 200, 360].map { x in
            PKStrokePoint(location: CGPoint(x: x, y: 300), timeOffset: 0, size: CGSize(width: 40, height: 40), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let path = PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: 0))
        return PKDrawing(strokes: [PKStroke(ink: PKInk(.pen, color: .black), path: path)])
    }

    @Test func strokesKeepTheirPlaceOnAScreenOfAnotherWidth() throws {
        let saved = try #require(MarkupDrawing.saved(Self.line(), width: 400))
        let wider = MarkupDrawing.strokes(saved, width: 800)
        #expect(abs(wider.bounds.midX - 400) < 10 && abs(wider.bounds.midY - 600) < 10)
        #expect(MarkupDrawing.saved(PKDrawing(), width: 400) == nil)
        #expect(MarkupDrawing.strokes(Data([1]), width: 400).strokes.isEmpty)
    }

    @Test func thePictureKeepsItsSizeAndHasDarkInkWhereItWasDrawn() throws {
        let file = try SeriesPhotoStorageTests.page(width: 800, height: 1200)
        let page = try #require(SeriesPhotoPictures.decode(file, .whole))
        let saved = try #require(MarkupDrawing.saved(Self.line(), width: 400))
        let picture = try #require(SeriesPhotoPictures.decode(try MarkupDrawing.picture(of: page, with: saved), .whole))
        #expect(picture.width == 800 && picture.height == 1200)
        #expect(try brightness(of: picture, x: 400, y: 600) < 80, "the line")
        #expect(try brightness(of: picture, x: 400, y: 200) > 150, "the page")
    }

    private func brightness(of picture: CGImage, x: Int, y: Int) throws -> Int {
        let one = try #require(picture.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        var gray: UInt8 = 0
        try withUnsafeMutableBytes(of: &gray) { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
                                                 space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return Int(gray)
    }
}
