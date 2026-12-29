// A photo that can be pinched, double tapped, dragged and swiped to the next one.

import SwiftUI
import UIKit

/// Shows all of a picture in the room it has, and enlarges it up to five times. `zoom` remembers how.
struct ZoomablePhoto: UIViewRepresentable {
    let picture: CGImage
    let zoom: PhotoZoom
    /// A sideways swipe over a photo that is not enlarged: 1 for the next, -1 for the one before.
    let onStep: (Int) -> Void

    func makeUIView(context: Context) -> PhotoScrollView { PhotoScrollView(zoom: zoom) }

    func updateUIView(_ view: PhotoScrollView, context: Context) {
        view.onStep = onStep
        view.show(picture)
    }
}

/// The system's scroll view around one picture.
final class PhotoScrollView: UIScrollView, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    var onStep: (Int) -> Void = { _ in }

    private let zoom: PhotoZoom
    private let pictureView = UIImageView()
    private var swipes: [UISwipeGestureRecognizer] = []
    /// The room the picture was last fitted to. Nil when it must be fitted again.
    private var fittedTo: CGSize?
    /// While the picture is being fitted, what the scroll view reports is not the person's doing.
    private var isFitting = false

    init(zoom: PhotoZoom) {
        self.zoom = zoom
        super.init(frame: .zero)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = PhotoZoom.largest
        contentInsetAdjustmentBehavior = .never
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        backgroundColor = .clear
        clipsToBounds = true
        addSubview(pictureView)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
        for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped))
            swipe.direction = direction
            swipe.delegate = self
            addGestureRecognizer(swipe)
            swipes.append(swipe)
        }
        zoom.toggle = { [weak self] in self?.toggleFromCorner() }
    }

    required init?(coder: NSCoder) { nil }

    func show(_ picture: CGImage) {
        guard pictureView.image?.cgImage !== picture else { return }
        pictureView.image = UIImage(cgImage: picture)
        fittedTo = nil
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if fittedTo != bounds.size { fit() }
        center()
    }

    /// Makes the picture as large as the room allows, then enlarges it as `zoom` remembers.
    private func fit() {
        guard let picture = pictureView.image?.size, picture.width > 0, picture.height > 0, bounds.width > 0, bounds.height > 0 else { return }
        fittedTo = bounds.size
        isFitting = true
        defer { isFitting = false }
        let (scale, corner) = (zoom.scale, zoom.corner)
        zoomScale = 1
        let fitting = min(bounds.width / picture.width, bounds.height / picture.height)
        pictureView.frame = CGRect(x: 0, y: 0, width: picture.width * fitting, height: picture.height * fitting)
        contentSize = pictureView.frame.size
        zoomScale = scale
        center()
        let place = CGPoint(x: corner.x * contentSize.width, y: corner.y * contentSize.height)
        contentOffset = within(place)
        panGestureRecognizer.isEnabled = zoom.isEnlarged
    }

    /// The nearest place that leaves no empty room beside the picture.
    private func within(_ place: CGPoint) -> CGPoint {
        CGPoint(x: max(-contentInset.left, min(place.x, contentSize.width + contentInset.right - bounds.width)),
                y: max(-contentInset.top, min(place.y, contentSize.height + contentInset.bottom - bounds.height)))
    }

    /// Keeps a picture that is smaller than the room in the middle of it.
    private func center() {
        let side = max(0, (bounds.width - contentSize.width) / 2), top = max(0, (bounds.height - contentSize.height) / 2)
        let inset = UIEdgeInsets(top: top, left: side, bottom: top, right: side)
        if contentInset != inset { contentInset = inset }
    }

    // MARK: What the person does

    private func toggleFromCorner() {
        zoomTo(CGPoint(x: 0, y: 0))
    }

    @objc private func doubleTapped(_ tap: UITapGestureRecognizer) {
        let finger = tap.location(in: pictureView)
        zoomTo(CGPoint(x: finger.x - bounds.width / PhotoZoom.step / 2, y: finger.y - bounds.height / PhotoZoom.step / 2))
    }

    /// Enlarges the photo with this place of it at the top left, or shows all of it again.
    private func zoomTo(_ corner: CGPoint) {
        let isAnimated = !UIAccessibility.isReduceMotionEnabled
        if zoom.isEnlarged {
            setZoomScale(1, animated: isAnimated)
        } else {
            zoom(to: CGRect(origin: corner, size: CGSize(width: bounds.width / PhotoZoom.step, height: bounds.height / PhotoZoom.step)),
                 animated: isAnimated)
        }
    }

    @objc private func swiped(_ swipe: UISwipeGestureRecognizer) { onStep(swipe.direction == .left ? 1 : -1) }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        if recognizer is UISwipeGestureRecognizer { return !zoom.isEnlarged }
        return super.gestureRecognizerShouldBegin(recognizer)
    }

    /// From iOS 26 a swipe to the right anywhere goes back a page. Over the photo it goes to the photo before.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, #available(iOS 26.0, *) else { return }
        let responders = sequence(first: self as UIResponder) { $0.next }
        guard let goesBack = responders.lazy.compactMap({ ($0 as? UIViewController)?.navigationController }).first?
            .interactiveContentPopGestureRecognizer else { return }
        for own in swipes + [panGestureRecognizer] { goesBack.require(toFail: own) }
    }

    // MARK: UIScrollViewDelegate

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { pictureView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        center()
        remember()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) { remember() }

    private func remember() {
        guard !isFitting, fittedTo != nil, contentSize.width > 0, contentSize.height > 0 else { return }
        zoom.keep(scale: zoomScale, corner: CGPoint(x: contentOffset.x / contentSize.width, y: contentOffset.y / contentSize.height))
        panGestureRecognizer.isEnabled = zoom.isEnlarged
    }
}
