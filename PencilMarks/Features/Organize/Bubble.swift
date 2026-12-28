// The bubbles folders and tags are chosen with, and the layout that puts
// as many on a line as fit.

import SwiftUI

/// One folder or tag to tap. What is chosen is filled and has a badge on
/// its corner. The badge's room is kept from the start, so it covers no
/// letter and a bubble is as wide chosen as not. Its name wraps.
struct Bubble: View {
    enum Mark {
        case none
        /// Some of the chosen puzzles have it.
        case some
        case all
    }

    let title: String
    var symbol: String?
    var mark = Mark.none
    /// True for a button among the bubbles, such as New Tag.
    var isButton = false
    var minHeight: CGFloat = 40
    /// For a button that says something else later, and can be marked then:
    /// everything it can say. It is as large as the largest from the start.
    var otherTitles: [String] = []
    /// What VoiceOver calls it, when that isn't its title.
    var spokenTitle: String?
    /// What VoiceOver says of its state, for something other than selected or not.
    var spokenValue: String?
    let action: () -> Void

    @ScaledMetric(relativeTo: .subheadline) private var badgeSize = 20.0

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                ZStack(alignment: .leading) {
                    ForEach(otherTitles, id: \.self) { Text($0).hidden() }
                    Text(title)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(.subheadline)
            .foregroundStyle(mark == .all ? Color.white : isButton ? PageColor.link : Color.primary)
            .padding(.leading, 14)
            .padding(.trailing, canBeMarked ? max(14, badge.width - badge.overhang + 2) : 14)
            .padding(.vertical, 6)
            .frame(minHeight: minHeight)
            .background(mark == .all ? PageColor.solid : isButton ? .clear : PageColor.card, in: shape)
            .overlay { shape.strokeBorder(edge, style: StrokeStyle(lineWidth: mark == .some ? 2 : 1, dash: isButton && mark == .none ? [4, 3] : [])) }
            .overlay(alignment: .topTrailing) { badgeCircle }
            // A little taller than it looks, for a thumb.
            .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spokenTitle ?? title)
        .accessibilityInputLabels([title, spokenTitle ?? title])
        .accessibilityValue(spokenValue ?? (isButton ? "" : mark == .all ? "Selected" : "Not selected"))
    }

    private var canBeMarked: Bool { !isButton || !otherTitles.isEmpty }

    /// How wide the badge is, and how much of that is past the bubble's edge.
    private var badge: (width: CGFloat, overhang: CGFloat) { (min(badgeSize, 40), 5) }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 20) }

    private var edge: Color {
        if mark == .all { return PageColor.solid }
        return isButton || mark == .some ? PageColor.link : Color(.separator)
    }

    @ViewBuilder private var badgeCircle: some View {
        if mark != .none {
            let size = badge.width
            Image(systemName: mark == .all ? "checkmark" : "minus")
                .font(.system(size: size * 0.55, weight: .bold))
                .foregroundStyle(PageColor.link)
                .frame(width: size, height: size)
                // Not the primary color: a sheet makes a filled shape of it see-through.
                .background(PageColor.card, in: .circle)
                .overlay { Circle().strokeBorder(PageColor.solid, lineWidth: 1.5) }
                .offset(x: badge.overhang, y: -6)
                .accessibilityHidden(true)
        }
    }
}

/// Puts views next to each other and goes on to a new line when one doesn't
/// fit whole. One wider than a line gets the line and wraps.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    /// For the largest text, where each view has a line of its own.
    var isOnePerLine = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = frames(of: subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(of: subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(of subviews: Subviews, width: CGFloat) -> [CGRect] {
        var next = CGPoint.zero, lineHeight: CGFloat = 0
        return subviews.map { view in
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if next.x > 0, isOnePerLine || next.x + size.width > width {
                next = CGPoint(x: 0, y: next.y + lineHeight + spacing)
                lineHeight = 0
            }
            let frame = CGRect(origin: next, size: size)
            next.x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            return frame
        }
    }
}
