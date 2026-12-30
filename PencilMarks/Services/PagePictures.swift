// Cuts parts out of the picture of a page: the words, to show when they
// have to be asked about, and the drawings beside the items' names.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Pictures taken from one page.
struct PagePictures {
    let page: CGImage

    /// The page's cards with a drawing for each item that has one, and a picture of the words.
    func adding(to cards: PageCards) -> PageCards {
        var result = cards
        func show(_ text: inout ReadText) { text.picture = picture(of: text.area) }
        if var heading = result.heading {
            show(&heading)
            result.heading = heading
        }
        for index in result.cards.indices {
            show(&result.cards[index].name)
            if var missing = result.cards[index].missingValues {
                show(&missing)
                result.cards[index].missingValues = missing
            }
            for value in result.cards[index].values.indices { show(&result.cards[index].values[value]) }
            result.cards[index].drawing = result.cards[index].drawingArea.flatMap(drawing(in:))
        }
        return result
    }

    /// A part of the page with a little room around it.
    private func picture(of area: PageArea) -> Data? {
        let width = Double(page.width), height = Double(page.height)
        let room = min((area.maxY - area.minY) * height * 0.6, height * 0.012)
        let part = CGRect(x: area.minX * width, y: area.minY * height, width: (area.maxX - area.minX) * width,
                          height: (area.maxY - area.minY) * height).insetBy(dx: -room, dy: -room)
        return page.cropping(to: part).flatMap(Self.png)
    }

    /// The drawing in a card's `drawingArea`, or nil when there is no clear one.
    private func drawing(in area: PageArea) -> Data? {
        let left = area.minX * Double(page.width), right = area.maxX * Double(page.width)
        let top = area.minY * Double(page.height), height = area.maxY * Double(page.height) - top
        // Beside a name: a little less than the room there is, to stay inside the card's border.
        let side = height > 0 ? min(height, right - left) : (right - left) * 0.9
        let square = height > 0
            ? CGRect(x: (left + right - side) / 2, y: top + height - side, width: side, height: side)
            : CGRect(x: left, y: top - side / 2, width: side, height: side)
        guard side >= 24, let part = page.cropping(to: square) else { return nil }
        return Self.lines(of: part).flatMap(Self.png)
    }

    private static let size = 96

    /// The dark lines of a drawing on lighter paper, cut to their size; all else is clear.
    private static func lines(of part: CGImage) -> CGImage? {
        var gray = [UInt8](repeating: 255, count: size * size)
        let drawn = gray.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(part, in: CGRect(x: 0, y: 0, width: size, height: size))
            return true
        }
        guard drawn else { return nil }
        let sorted = gray.sorted()
        let ink = Double(sorted[sorted.count / 50]), paper = Double(sorted[sorted.count * 3 / 4])
        // Too little difference is a shadow or the other side of the paper showing through.
        guard paper - ink > 50 else { return nil }
        var alpha = gray.map { UInt8(min(max((paper - Double($0)) / (paper - ink) * 1.6 - 0.45, 0), 1) * 255) }
        clearEdges(&alpha)
        let dark = alpha.indices.filter { alpha[$0] > 127 }
        guard dark.count > size * size / 40, let top = dark.first.map({ $0 / size }), let bottom = dark.last.map({ $0 / size }),
              let left = dark.map({ $0 % size }).min(), let right = dark.map({ $0 % size }).max() else { return nil }
        return image(alpha)?.cropping(to: CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1))
    }

    /// Clears dark parts that reach the edge: the card's border or a letter of the name.
    private static func clearEdges(_ alpha: inout [UInt8]) {
        let last = size - 1
        var open = (0..<size).flatMap { [$0, last * size + $0, $0 * size, $0 * size + last] }
        while let place = open.popLast() {
            guard alpha[place] > 40 else { continue }
            alpha[place] = 0
            let x = place % size, y = place / size
            if x > 0 { open.append(place - 1) }
            if x < last { open.append(place + 1) }
            if y > 0 { open.append(place - size) }
            if y < last { open.append(place + size) }
        }
    }

    /// Black where `alpha` is, for an icon that takes any color.
    private static func image(_ alpha: [UInt8]) -> CGImage? {
        let pixels = alpha.flatMap { value -> [UInt8] in [0, 0, 0, value] }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    private static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
