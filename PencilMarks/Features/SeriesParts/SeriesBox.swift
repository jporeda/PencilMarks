// The white box shown over a dimmed screen for one item or for adding
// items: its place above the keyboard, and the buttons at its bottom.

import SwiftUI

/// A box as tall as the room above the keyboard (or the whole screen), so
/// nothing in it moves as it fills. `buttons` stay in view at its bottom.
struct SeriesBox<Content: View, Buttons: View>: View {
    /// Whether to keep clear of the keyboard. Its room is kept from the
    /// start, before the keyboard has come up.
    let isTyping: Bool
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    @AppStorage(SavedSetting.keyboardHeight) private var keyboardHeight = KeyboardRoom.usualHeight
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        GeometryReader { room in
            ZStack {
                PageColor.boxDimming.ignoresSafeArea().accessibilityHidden(true)
                VStack(spacing: isLarge ? 8 : 16) {
                    content.frame(maxHeight: .infinity, alignment: .top)
                    HStack(spacing: 10) { buttons }
                }
                .padding(.vertical, isLarge ? 10 : 20)
                .padding(.horizontal, isLarge ? 8 : 20)
                .frame(maxWidth: 480)
                .background(PageColor.box, in: .rect(cornerRadius: Corner.box))
                .padding(.horizontal, isLarge ? 4 : 14)
                .padding(.bottom, isTyping ? max(keyboardHeight - room.safeAreaInsets.bottom, 0) + 12 : 0)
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
