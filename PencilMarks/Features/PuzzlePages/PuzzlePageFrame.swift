// The frame of a page of an open puzzle: its name and "Back to Grid".

import SwiftUI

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
