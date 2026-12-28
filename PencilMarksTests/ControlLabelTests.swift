// Tests for the colors of the puzzle screen's buttons, as they are drawn.

@testable import PencilMarks
import SwiftUI
import Testing

@MainActor
struct ControlLabelTests {
    /// The strongest color of what is drawn: how much more blue than red its bluest pixel is, and how dark its darkest.
    private func drawn(_ view: some View) throws -> (blueness: Int, darkest: Int) {
        let renderer = ImageRenderer(content: view.frame(width: 60, height: 44).background(.white))
        let image = try #require(renderer.cgImage)
        var pixels = [UInt8](repeating: 255, count: image.width * image.height * 4)
        let context = try #require(CGContext(data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
                                             bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        var blueness = 0, darkest = 255
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let red = Int(pixels[index]), blue = Int(pixels[index + 2])
            blueness = max(blueness, blue - red)
            darkest = min(darkest, max(red, Int(pixels[index + 1]), blue))
        }
        return (blueness, darkest)
    }

    private var label: some View {
        ControlLabel(title: "Undo", symbol: "arrow.uturn.backward", isLarge: false).foregroundStyle(PageColor.link)
    }

    @Test func aButtonKeepsItsOwnColorAndIsGreyWhileItIsOff() throws {
        #expect(try drawn(label).blueness > 150, "its own blue")
        let off = try drawn(label.environment(\.areControlsOff, true))
        #expect(off.blueness < 30 && (60...120).contains(off.darkest), "grey: \(off)")
    }

    /// `.plain` fades a disabled button, which made the grey words too faint to read.
    @Test func aButtonThatIsOffForAMomentIsNotFadedToo() throws {
        let button = Button {} label: { label }.buttonStyle(ControlButtonStyle()).disabled(true)
        let off = try drawn(button.environment(\.areControlsOff, true))
        #expect((60...120).contains(off.darkest), "\(off)")
        #expect(try drawn(button).darkest > off.darkest + 30, "one with nothing to do is faint")
    }
}
