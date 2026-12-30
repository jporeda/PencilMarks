// The page that markup is drawn on, with the system's pens, markers and eraser under it.

import Observation
import PencilKit
import SwiftUI

/// What the buttons around the page need to know of the drawing, and do with it.
@MainActor @Observable
final class MarkupModel {
    private(set) var canUndo = false
    private(set) var canRedo = false
    /// Whether anything was drawn or erased.
    private(set) var isChanged = false
    @ObservationIgnored fileprivate weak var canvas: MarkupCanvasView?

    /// The strokes to keep; nil when nothing is drawn.
    var saved: Data? { canvas.flatMap { MarkupDrawing.saved($0.drawing, width: $0.pageSize.width) } }

    func undo() { step { $0.undo() } }
    func redo() { step { $0.redo() } }

    private func step(_ step: (UndoManager) -> Void) {
        guard let steps = canvas?.undoManager else { return }
        step(steps)
        refresh()
    }

    fileprivate func refresh() {
        canUndo = canvas?.undoManager?.canUndo == true
        canRedo = canvas?.undoManager?.canRedo == true
        isChanged = isChanged || canUndo
    }
}

/// One finger or a pencil draws; two fingers move the page and make it larger.
struct MarkupCanvas: UIViewRepresentable {
    let page: CGImage
    /// The strokes that are there already.
    let markup: Data?
    let model: MarkupModel

    func makeUIView(context: Context) -> MarkupCanvasView {
        let canvas = MarkupCanvasView(page: page, markup: markup)
        canvas.delegate = context.coordinator
        canvas.tools.addObserver(context.coordinator)
        context.coordinator.canvas = canvas
        model.canvas = canvas
        return canvas
    }

    func updateUIView(_ canvas: MarkupCanvasView, context: Context) {}

    static func dismantleUIView(_ canvas: MarkupCanvasView, coordinator: Coordinator) { canvas.hideTools() }

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    @MainActor
    final class Coordinator: NSObject, PKCanvasViewDelegate, PKToolPickerObserver {
        private let model: MarkupModel
        fileprivate weak var canvas: MarkupCanvasView?

        init(model: MarkupModel) { self.model = model }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            // The step is put on the list of undo right after this.
            Task { model.refresh() }
        }

        func toolPickerFramesObscuredDidChange(_ toolPicker: PKToolPicker) { canvas?.fitPage() }
        func toolPickerVisibilityDidChange(_ toolPicker: PKToolPicker) { canvas?.fitPage() }

        func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) { (scrollView as? MarkupCanvasView)?.isZoomChosen = true }

        func scrollViewDidZoom(_ scrollView: UIScrollView) { (scrollView as? MarkupCanvasView)?.placePage() }
    }
}

/// The system's canvas with the photo under the ink. The strokes' measure is the page as wide as the screen.
final class MarkupCanvasView: PKCanvasView {
    /// The page at its usual size; zero until the canvas has a place on the screen.
    private(set) var pageSize = CGSize.zero
    /// The person has made the page larger or smaller, so it isn't fitted again.
    var isZoomChosen = false

    private let page: UIImageView
    private let markup: Data?
    fileprivate let tools = PKToolPicker()
    /// Its own, so that Undo takes back strokes only.
    private let steps = UndoManager()

    override var undoManager: UndoManager? { steps }

    init(page: CGImage, markup: Data?) {
        self.page = UIImageView(image: UIImage(cgImage: page))
        self.markup = markup
        super.init(frame: .zero)
        // Paper is white in dark mode too, and black ink stays black.
        overrideUserInterfaceStyle = .light
        tools.overrideUserInterfaceStyle = .light
        tools.colorUserInterfaceStyle = .light
        tools.stateAutosaveName = SavedSetting.markupTools
        isOpaque = false
        backgroundColor = .clear
        drawingPolicy = .anyInput
        contentInsetAdjustmentBehavior = .never
        maximumZoomScale = 5
        insertSubview(self.page, at: 0)
        isAccessibilityElement = true
        accessibilityLabel = "Photo to draw on"
        accessibilityTraits = [.image, .allowsDirectInteraction]
        accessibilityIdentifier = "markupCanvas"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        // The canvas takes the pen that is chosen.
        tools.addObserver(self)
        tools.setVisible(true, forFirstResponder: self)
        becomeFirstResponder()
    }

    func hideTools() {
        tools.setVisible(false, forFirstResponder: self)
        tools.removeObserver(self)
        resignFirstResponder()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard pageSize == .zero, bounds.width > 0, bounds.height > 0, let image = page.image, image.size.width > 0 else { return }
        pageSize = CGSize(width: bounds.width, height: bounds.width * image.size.height / image.size.width)
        drawing = MarkupDrawing.strokes(markup, width: pageSize.width)
        steps.removeAllActions()
        fitPage()
    }

    /// How much of the bottom the tools cover.
    private var covered: CGFloat {
        let frame = tools.frameObscured(in: self)
        return frame.isNull ? safeAreaInsets.bottom : max(bounds.maxY - frame.minY, safeAreaInsets.bottom)
    }

    /// Shows the whole page over the tools, until the person chooses another size.
    fileprivate func fitPage() {
        guard pageSize.height > 0 else { return }
        minimumZoomScale = min(1, max((bounds.height - covered) / pageSize.height, 0.2))
        if !isZoomChosen { zoomScale = minimumZoomScale }
        placePage()
        if !isZoomChosen { contentOffset = CGPoint(x: -contentInset.left, y: 0) }
    }

    /// Keeps the photo under the ink, and in the middle when it is narrower than the screen.
    func placePage() {
        guard pageSize.width > 0 else { return }
        let size = CGSize(width: pageSize.width * zoomScale, height: pageSize.height * zoomScale)
        contentSize = size
        page.frame = CGRect(origin: .zero, size: size)
        contentInset = UIEdgeInsets(top: 0, left: max(0, (bounds.width - size.width) / 2), bottom: covered, right: 0)
    }
}
