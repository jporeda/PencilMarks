// The white box shown over a dimmed screen for one item or for adding
// items: its place above the keyboard, and the buttons at its bottom.

import SwiftUI

/// A box as tall as the room above the keyboard (or the whole screen), so
/// nothing in it moves as it fills. `buttons` are at its bottom.
struct SeriesBox<Content: View, Buttons: View>: View {
    /// Whether to keep clear of the keyboard. Its room is kept from the
    /// start, before the keyboard has come up.
    let isTyping: Bool
    /// Whether the keyboard covers the buttons. The box then keeps its size, and only what is in it stays above the keyboard.
    var keyboardCoversButtons = false
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    @AppStorage(SavedSetting.keyboardHeight) private var keyboardHeight = KeyboardRoom.usualHeight
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var buttonsHeight: CGFloat = 0

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize, spacing: CGFloat = isLarge ? 8 : 16, edge: CGFloat = isLarge ? 10 : 20
        GeometryReader { room in
            let keyboard = isTyping ? max(keyboardHeight - room.safeAreaInsets.bottom, 0) + 12 : 0
            ZStack {
                PageColor.boxDimming.ignoresSafeArea().accessibilityHidden(true)
                VStack(spacing: spacing) {
                    content.frame(maxHeight: .infinity, alignment: .top)
                        .padding(.bottom, keyboardCoversButtons ? max(keyboard - buttonsHeight - spacing - edge, 0) : 0)
                    HStack(spacing: 10) { buttons }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { buttonsHeight = $0 }
                }
                .padding(.vertical, edge)
                .padding(.horizontal, isLarge ? 8 : 20)
                .frame(maxWidth: 480)
                .background(PageColor.box, in: .rect(cornerRadius: Corner.box))
                .padding(.horizontal, isLarge ? 4 : 14)
                .padding(.bottom, keyboardCoversButtons ? 0 : keyboard)
            }
        }
        .ignoresSafeArea(.keyboard)
        .modifier(KeyboardRoom())
    }
}

/// Remembers how tall the keyboard is, for a box that opens before it comes up.
struct KeyboardRoom: ViewModifier {
    static let usualHeight = 336.0

    @AppStorage(SavedSetting.keyboardHeight) private var height = Self.usualHeight

    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            // With a hardware keyboard only a thin bar shows.
            guard frame.height > 150 else { return }
            // The number keyboard has no row of words and is that much lower. The
            // taller room is kept, so a box stays still between the two.
            if frame.height > height || height - frame.height > 90 { height = frame.height }
        }
    }
}

/// One of a box's buttons, equally wide. Its words stop growing at a size
/// where they all still fit side by side.
struct SeriesBoxButton: View {
    let title: String
    /// Shown in place of the title, which VoiceOver still reads.
    var symbol: String?
    var isMain = false
    /// Three in a row leave less room for words than two.
    var isOfThree = false
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Group {
                if let symbol { Image(systemName: symbol).fontWeight(.bold).accessibilityLabel(title) } else { Text(title) }
            }
                .font(.body.weight(.semibold))
                .foregroundStyle(words)
                .fixedSize()
                .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize && !isOfThree ? 60 : 48)
                .background(isMain && isEnabled ? AnyShapeStyle(PageColor.solid) : AnyShapeStyle(PageColor.boxButton),
                            in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...(isOfThree ? DynamicTypeSize.accessibility1 : .accessibility3))
    }

    private var words: AnyShapeStyle {
        guard isEnabled else { return AnyShapeStyle(.secondary) }
        return isMain ? AnyShapeStyle(PageColor.solidText) : AnyShapeStyle(.tint)
    }
}
