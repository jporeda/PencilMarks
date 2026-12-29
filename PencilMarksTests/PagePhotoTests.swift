// Tests for the corners of a page in a photo, and for cutting the page out.

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import PencilMarks

struct PagePhotoTests {
    @Test func aCornerMovesAndStaysInThePhoto() {
        let moved = PageCorners.whole.moving(.topLeft, to: CGPoint(x: 0.2, y: 0.1))
        #expect(moved[.topLeft] == CGPoint(x: 0.2, y: 0.1))
        #expect(moved[.bottomRight] == CGPoint(x: 1, y: 1))
        #expect(moved.moving(.topLeft, to: CGPoint(x: -3, y: -1)) == .whole)
    }

    @Test func aCornerNeverFoldsThePageOver() {
        for place in [CGPoint(x: 1, y: 1), CGPoint(x: 0.9, y: 0.9), CGPoint(x: 1, y: 0), CGPoint(x: 0.5, y: 0.5)] {
            #expect(PageCorners.whole.moving(.topLeft, to: place) == .whole)
        }
        #expect(PageCorners(topLeft: .zero, topRight: .zero, bottomRight: .zero, bottomLeft: .zero) == nil)
    }

    @Test func theNearestCornerIsMeasuredAsThePhotoIsShown() {
        let size = CGSize(width: 300, height: 400)
        #expect(PageCorners.whole.nearest(to: CGPoint(x: 20, y: 30), in: size) == .topLeft)
        #expect(PageCorners.whole.nearest(to: CGPoint(x: 290, y: 30), in: size) == .topRight)
        #expect(PageCorners.whole.nearest(to: CGPoint(x: 290, y: 390), in: size) == .bottomRight)
        #expect(PageCorners.whole.nearest(to: CGPoint(x: 10, y: 390), in: size) == .bottomLeft)
    }

    /// A page of four colors on black is cut out the right way up, without the black.
    @Test func thePageIsCutOutUpright() throws {
        let photo = try #require(PagePhoto(data: Self.photo()))
        let corners = try #require(PageCorners(topLeft: CGPoint(x: 0.25, y: 0.1), topRight: CGPoint(x: 0.75, y: 0.1),
                                               bottomRight: CGPoint(x: 0.75, y: 0.6), bottomLeft: CGPoint(x: 0.25, y: 0.6)))
        let page = try #require(photo.cropped(to: corners).flatMap(PagePhoto.init))
        #expect(abs(page.picture.width - 200) <= 2 && abs(page.picture.height - 300) <= 2)
        #expect(try Self.colors(of: page.picture) == ["red", "green", "blue", "white"])
        let whole = try #require(photo.cropped(to: .whole).flatMap(PagePhoto.init))
        #expect(whole.picture.width == 400 && whole.picture.height == 600)
    }

    /// The filter that removes shadows blacks out a page with a deep one, which is then kept as it was.
    @Test func noWordIsLostInADeepShadow() async throws {
        let context = try Self.canvas(1500, 1000)
        context.setFillColor(red: 0.96, green: 0.94, blue: 0.9, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 1500, height: 1000))
        let font = CTFontCreateWithName("Georgia" as CFString, 36, nil)
        for line in 0..<7 {
            let words = NSAttributedString(string: "Ben arrived before the person with the lantern and the plum cake.",
                                           attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            context.textPosition = CGPoint(x: 60, y: 880 - line * 120)
            CTLineDraw(CTLineCreateWithAttributedString(words), context)
        }
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 0.8)
        context.fill(CGRect(x: 740, y: 0, width: 760, height: 1000))
        let photo = try #require(PagePhoto(data: try Self.png(context)))
        let page = try #require(photo.cropped(to: .whole))
        let lines = try await TextRecognizer().page(inImageData: page).lines
        #expect(lines.joined().count(where: { $0 == "B" }) == 7, "\(lines)")
        #expect(lines.joined(separator: " ").components(separatedBy: "plum cake").count == 8, "\(lines)")
    }

    @Test func otherDataIsNoPhoto() {
        #expect(PagePhoto(data: Data("words".utf8)) == nil)
    }

    private static func canvas(_ width: Int, _ height: Int) throws -> CGContext {
        try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                               space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    }

    /// 400 by 600, black, with a page of 200 by 300 whose top left is at 100, 60: red and green over blue and white.
    private static func photo() throws -> Data {
        let context = try canvas(400, 600)
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 600))
        // Drawn from the bottom.
        for (x, y, color) in [(100, 390, (1, 0, 0)), (200, 390, (0, 1, 0)), (100, 240, (0, 0, 1)), (200, 240, (1, 1, 1))] {
            context.setFillColor(red: CGFloat(color.0), green: CGFloat(color.1), blue: CGFloat(color.2), alpha: 1)
            context.fill(CGRect(x: x, y: y, width: 100, height: 150))
        }
        return try png(context)
    }

    private static func png(_ context: CGContext) throws -> Data {
        let data = NSMutableData()
        let file = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(file, try #require(context.makeImage()), nil)
        CGImageDestinationFinalize(file)
        return data as Data
    }

    /// The colors in the middle of the four quarters, row by row from the top.
    private static func colors(of picture: CGImage) throws -> [String] {
        let context = try canvas(4, 4)
        context.draw(picture, in: CGRect(x: 0, y: 0, width: 4, height: 4))
        let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        // The first row in memory is the top one.
        return [(0, 0), (3, 0), (0, 3), (3, 3)].map { x, y in
            let pixel = bytes + y * 16 + x * 4
            return switch (pixel[0] > 128, pixel[1] > 128, pixel[2] > 128) {
            case (true, false, false): "red"
            case (false, true, false): "green"
            case (false, false, true): "blue"
            case (true, true, true): "white"
            default: "other"
            }
        }
    }
}
