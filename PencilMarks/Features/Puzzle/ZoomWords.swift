// The words on Zoom while a section is chosen, in the largest letters its shape has room for. Pure maths on measured words.

import UIKit

/// "Tap a section" with Cancel under it or beside it. Zoom can be a wide low button, a high narrow one or a large one.
struct ZoomWords: Equatable {
    /// What to do, on one line or two.
    var lines: [String]
    /// Cancel is at the right of the words, and not under them.
    var isBeside: Bool
    var size: CGFloat
    var isNarrow: Bool
    /// The size of the letters of Cancel, and of the pill around it.
    var cancelSize: CGFloat
    var pill: CGSize

    static let cancel = "Cancel"
    /// The space between the button's edge and what is on it.
    static let around: CGFloat = 3
    private static let largest: CGFloat = 20
    private static let least: CGFloat = 9
    private static let largestCancel: CGFloat = 15

    /// The space between the words and Cancel.
    var gap: CGFloat { isBeside ? 6 : size > 15 ? 6 : 1 }

    init(button: CGSize) {
        let room = CGSize(width: button.width - Self.around * 2, height: button.height - Self.around * 2)
        let tries = stride(from: Self.largest, through: Self.least, by: -0.5).lazy.flatMap { size in
            [false, true].flatMap { isNarrow in
                [["Tap a section"], ["Tap a", "section"]].flatMap { lines in
                    [false, true].map { ZoomWords(lines: lines, isBeside: $0, size: size, isNarrow: isNarrow) }
                }
            }
        }
        self = tries.first { $0.measured.width <= room.width && $0.measured.height <= room.height }
            ?? ZoomWords(lines: ["Tap a", "section"], isBeside: false, size: Self.least, isNarrow: true)
    }

    private init(lines: [String], isBeside: Bool, size: CGFloat, isNarrow: Bool) {
        (self.lines, self.isBeside, self.size, self.isNarrow) = (lines, isBeside, size, isNarrow)
        cancelSize = min(Self.largestCancel, max(Self.least, size - 2))
        // More around it where the letters are large, which they are where there is room.
        let words = Self.measure(Self.cancel, cancelSize, isNarrow), roomy = size > 15
        pill = CGSize(width: words.width + (roomy ? 24 : 8), height: words.height + (roomy ? 8 : 0))
    }

    var font: UIFont { Self.font(size, isNarrow) }
    var cancelFont: UIFont { Self.font(cancelSize, isNarrow) }

    /// The room all of it takes.
    var measured: CGSize {
        let sizes = lines.map { Self.measure($0, size, isNarrow) }
        let words = CGSize(width: sizes.map(\.width).max() ?? 0, height: sizes.reduce(0) { $0 + $1.height })
        return isBeside ? CGSize(width: words.width + gap + pill.width, height: max(words.height, pill.height))
            : CGSize(width: max(words.width, pill.width), height: words.height + gap + pill.height)
    }

    private static func font(_ size: CGFloat, _ isNarrow: Bool) -> UIFont {
        .systemFont(ofSize: size, weight: .semibold, width: isNarrow ? .condensed : .standard)
    }

    private static func measure(_ word: String, _ size: CGFloat, _ isNarrow: Bool) -> CGSize {
        let size = (word as NSString).size(withAttributes: [.font: font(size, isNarrow)])
        return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
    }
}
