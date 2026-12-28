// The look shared by the pages of an open puzzle: buttons, cards
// and the frame with a page's name and "Back to Grid".

import SwiftUI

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
