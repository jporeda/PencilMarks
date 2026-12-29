// Hears every tap on the screen without taking it, also those on the title bar and on what is off.

import SwiftUI
import UIKit

/// Lies behind a view that wants to know of taps anywhere.
struct TapWatcher: UIViewRepresentable {
    /// Called when a finger lifts where it touched. Answers whether the tap was used up, so that the second tap of a
    /// double tap must not reach what is there now.
    let onTap: (ScreenTap) -> Bool

    func makeUIView(context: Context) -> WatchingView { WatchingView() }

    func updateUIView(_ view: WatchingView, context: Context) { view.watcher.onTap = onTap }

    /// Listens in its window for as long as it is in one.
    final class WatchingView: UIView {
        let watcher = Recognizer()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func willMove(toWindow window: UIWindow?) {
            super.willMove(toWindow: window)
            watcher.view?.removeGestureRecognizer(watcher)
            window?.addGestureRecognizer(watcher)
        }
    }

    /// Recognizes nothing, so that it is in no other gesture's way, but the second tap that it takes from all of them.
    final class Recognizer: UIGestureRecognizer {
        var onTap: (ScreenTap) -> Bool = { _ in false }
        private var first: (touch: UITouch, point: CGPoint)?
        private var usedUp: ScreenTap?
        private var takesTouch = false
        /// How far a finger moves before it slides, as on the squares.
        private static let slack: CGFloat = 10

        init() {
            super.init(target: nil, action: nil)
            delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard first == nil, let touch = touches.first else { return }
            let point = touch.location(in: nil)
            first = (touch, point)
            if usedUp?.isFollowed(at: touch.timestamp, point) == true {
                takesTouch = true
                state = .began
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let first, touches.contains(first.touch) else { return }
            guard !takesTouch else { return state = .ended }
            let end = first.touch.location(in: nil)
            if hypot(end.x - first.point.x, end.y - first.point.y) <= Self.slack {
                let tap = ScreenTap(time: first.touch.timestamp, point: first.point)
                usedUp = onTap(tap) ? tap : nil
            }
            state = .failed
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = takesTouch ? .cancelled : .failed }

        override func reset() { (first, takesTouch) = (nil, false) }

        // The squares and menus recognize their own touches, which would otherwise end this one.
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { takesTouch }
    }
}
