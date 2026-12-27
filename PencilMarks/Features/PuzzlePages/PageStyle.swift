// The look shared by the pages of an open puzzle: colors, buttons, cards
// and the frame with a page's name and "Back to Grid".

import SwiftUI
import UIKit

/// Colors of the puzzle's pages, each with a light and a dark form.
enum PageColor {
    /// Behind everything on a page.
    static let page = Color(.systemGroupedBackground)
    /// Cards, rows and white buttons.
    static let card = Color(.secondarySystemGroupedBackground)
    /// The only grey used for words. At least 7:1 on every background here.
    static let quietText = adaptive(light: 0x48484A, dark: 0xC7C7CC)
    /// Words and symbols that can be tapped.
    static let link = adaptive(light: 0x0062CC, dark: 0x6CB4FF)
    /// Behind the white words of the main button.
    static let solid = adaptive(light: 0x0066DB, dark: 0x0A6AD6)
    /// Behind the blue words of a second button.
    static let soft = adaptive(light: 0xE5EDFA, dark: 0x25344A)
    /// Behind the button of the part that shows, and its words.
    static let shown = adaptive(light: 0xCFE0F8, dark: 0x2F4A70)
    static let shownText = adaptive(light: 0x004A9C, dark: 0xFFFFFF)
    /// The clue being read.
    static let reading = adaptive(light: 0xFEF1C6, dark: 0x4A3C10)
    /// The edge of the clue being read, and the half circle of a partly done one.
    static let readingEdge = adaptive(light: 0xC05A00, dark: 0xFFB04D)

    private static func adaptive(light: Int, dark: Int) -> Color {
        Color(UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(value >> 16 & 0xFF) / 255,
                           green: CGFloat(value >> 8 & 0xFF) / 255,
                           blue: CGFloat(value & 0xFF) / 255, alpha: 1)
        })
    }
}

/// A rounded button with its words in full: solid blue, pale blue or white.
struct PageButtonStyle: ButtonStyle {
    enum Kind {
        /// The one main button.
        case solid
        /// A second choice beside or under it, on a card.
        case soft
        /// A button on the grey page.
        case white
    }

    var kind: Kind
    /// Takes the whole width; otherwise as wide as its words.
    var isWide = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(kind == .solid ? Color.white : PageColor.link)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: isWide ? .infinity : nil, minHeight: isWide ? 48 : 44)
            .background(background, in: RoundedRectangle(cornerRadius: 24))
            .contentShape(RoundedRectangle(cornerRadius: 24))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }

    private var background: Color {
        switch kind {
        case .solid: PageColor.solid
        case .soft: PageColor.soft
        case .white: PageColor.card
        }
    }
}

extension View {
    /// Puts the view on a white card as wide as the page.
    func pageCard() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PageColor.card, in: RoundedRectangle(cornerRadius: 16))
    }

    /// Small grey words under a heading or a button.
    func quietText() -> some View {
        font(.subheadline)
            .foregroundStyle(PageColor.quietText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A page over the grid: its name and "Back to Grid" stay in place, and
/// `content` has the rest. At the largest text sizes "Back to Grid" is a
/// wide button at the bottom, where it leaves the name room to show in full.
struct PuzzlePageFrame<Menu: View, Content: View>: View {
    let title: String
    /// True while the keyboard is up, when the bottom button would take
    /// the room left for what is being typed.
    var isTyping = false
    /// Adds a wide Return button at the bottom, in reach of a thumb.
    var hasReturn = false
    /// The words of the top button, for a page over another page.
    var backTitle = "Back to Grid"
    let onClose: () -> Void
    /// What stands at the end of the name's row.
    @ViewBuilder let menu: Menu
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if (hasReturn || typeSize.isAccessibilitySize) && !isTyping { bottomButton }
            }
            .background(PageColor.page.ignoresSafeArea())
            .accessibilityAction(.escape, onClose)
    }

    @ViewBuilder
    private var header: some View {
        Group {
            if typeSize.isAccessibilitySize {
                HStack(spacing: 12) {
                    name
                    menu
                }
            } else {
                HStack(spacing: 12) {
                    name
                    Button(backTitle, action: onClose)
                        .buttonStyle(PageButtonStyle(kind: .white, isWide: false))
                        .fixedSize()
                    menu
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(PageColor.page)
    }

    private var name: some View {
        Text(title)
            .font(.title2.bold())
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private var bottomButton: some View {
        Button(hasReturn ? "Return" : backTitle, action: onClose)
            .buttonStyle(PageButtonStyle(kind: .solid))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(PageColor.page)
    }
}

extension PuzzlePageFrame where Menu == EmptyView {
    init(title: String, isTyping: Bool = false, hasReturn: Bool = false, backTitle: String = "Back to Grid",
         onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(title: title, isTyping: isTyping, hasReturn: hasReturn, backTitle: backTitle, onClose: onClose, menu: { EmptyView() }, content: content)
    }
}

/// Speaks a sentence to a person using VoiceOver.
enum PageAnnouncement {
    static func say(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}
