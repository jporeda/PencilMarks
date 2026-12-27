// The buttons under a clue about several sections: one for each pair of
// names, with a small picture of the person's own mark there.

import SwiftUI

/// One button for each place a clue is about. A button opens its section
/// and never marks anything.
struct CluePairButtons: View {
    let session: GridPuzzleSession
    let clue: Clue

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0

    private static let gap: CGFloat = 12
    /// The picture, the gap after it and the button's own margins.
    static let around: CGFloat = 36

    var body: some View {
        let places = session.places(in: clue)
        let size = Self.fontSize(for: places.map(\.title), width: width, gap: Self.gap,
                                 textScale: PuzzleText.scale(typeSize))
        let stack = size == nil ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: Self.gap))
        stack {
            ForEach(places) { button($0, size: size ?? 15 * PuzzleText.scale(typeSize)) }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// The size of the words when the buttons fit side by side with their
    /// names on two lines each; nil when they have to go under each other.
    static func fontSize(for titles: [String], width: CGFloat, gap: CGFloat, textScale: CGFloat) -> CGFloat? {
        guard !titles.isEmpty, titles.count <= 3 else { return nil }
        let each = (width - gap * CGFloat(titles.count - 1)) / CGFloat(titles.count) - around
        return [15 * textScale, 13 * textScale].first { size in
            let text = BoardFonts.measurer(size: size)
            return BoardTextFitting.minimalWidth(for: titles, lines: 2, text: text) <= each
        }
    }

    private func button(_ place: CluePlace, size: CGFloat) -> some View {
        let isOpen = place.section == session.place.section
        let mark = place.square.map { session.mark(at: $0) }
        return Button { session.open(place) } label: {
            HStack(spacing: 6) {
                if let mark { MarkPicture(mark: mark) }
                Text(place.title)
                    .font(.system(size: size, weight: .semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(isOpen ? Color.white : PageColor.link)
            .background(isOpen ? PageColor.solid : PageColor.card, in: .rect(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(place.title)
        .accessibilityValue(mark.map(\.mark.word) ?? "")
        .accessibilityHint("Opens this section")
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}

/// A square as it is now, small.
private struct MarkPicture: View {
    let mark: EffectiveMark

    var body: some View {
        Image(systemName: mark.mark == .no ? "xmark" : "circle.fill")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Color.primary)
            .opacity(mark.mark == .blank ? 0 : 1)
            .frame(width: 18, height: 18)
            .background(PageColor.card, in: .rect(cornerRadius: 3))
            .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(PageColor.quietText, lineWidth: 1.5) }
    }
}
