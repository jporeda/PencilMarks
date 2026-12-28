// The buttons under a clue about several sections: one for each pair of
// names, with a small picture of the person's own mark there.

import SwiftUI

/// One button for each place a clue is about. A button opens its section
/// and never marks anything.
struct CluePairButtons: View {
    let session: GridPuzzleSession
    let clue: Clue
    /// The room the buttons have side by side.
    let width: CGFloat
    /// In one row that slides, where there is no room for more rows.
    var slides = false

    @Environment(\.dynamicTypeSize) private var typeSize

    static let gap: CGFloat = 12
    /// The picture, the gap after it and the button's own margins.
    static let around: CGFloat = 36

    var body: some View {
        let places = session.places(in: clue)
        let layout = Arrangement(titles: places.map(\.title), width: width, textScale: PuzzleText.scale(typeSize))
        if slides {
            ScrollView(.horizontal) {
                HStack(spacing: Self.gap) { ForEach(places) { button($0, size: 15 * PuzzleText.scale(typeSize)) } }
            }
            .scrollIndicatorsFlash(onAppear: true)
        } else {
            rows(places, layout)
        }
    }

    private func rows(_ places: [CluePlace], _ layout: Arrangement) -> some View {
        VStack(spacing: Self.between) {
            ForEach(0..<layout.rows, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(places.dropFirst(row * layout.columns).prefix(layout.columns)) { button($0, size: layout.fontSize) }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The space between rows of buttons.
    static let between: CGFloat = 6

    /// How the buttons share out their room: as few rows as their names allow.
    struct Arrangement: Equatable {
        let columns: Int
        let rows: Int
        let fontSize: CGFloat
        /// The height of all the rows.
        let height: CGFloat

        init(titles: [String], width: CGFloat, textScale: CGFloat) {
            let most = min(3, max(1, titles.count))
            let found = stride(from: most, to: 1, by: -1).lazy.compactMap { columns in
                CluePairButtons.fontSize(for: titles, columns: columns, width: width, gap: CluePairButtons.gap, textScale: textScale)
                    .map { (columns, $0) }
            }.first
            (columns, fontSize) = found ?? (1, 15 * textScale)
            rows = (titles.count + columns - 1) / columns
            // Names are on two lines at the most, but for a very long one alone in its row.
            let text = BoardFonts.measurer(size: fontSize)
            let lines = columns > 1 ? 2 : titles.map { BoardTextFitting.lineCount(of: $0, width: width - CluePairButtons.around, text: text) }.max() ?? 1
            let button = max(48, CGFloat(lines) * text.lineHeight)
            height = CGFloat(rows) * (button + CluePairButtons.between) - CluePairButtons.between
        }
    }

    /// The size of the words when the buttons fit side by side with their
    /// names on two lines each; nil when they don't.
    private static func fontSize(for titles: [String], columns: Int, width: CGFloat, gap: CGFloat, textScale: CGFloat) -> CGFloat? {
        guard !titles.isEmpty else { return nil }
        let each = (width - gap * CGFloat(columns - 1)) / CGFloat(columns) - around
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
            .background(isOpen ? PageColor.solid : PageColor.soft, in: .rect(cornerRadius: 14))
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
