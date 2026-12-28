// The system document camera, wrapped for SwiftUI.

import SwiftUI
import VisionKit

/// The pages of a scan. Each picture is made when asked for, on the main
/// thread as VisionKit needs, and takes a noticeable part of a second.
struct ScannedPages: Sendable {
    let count: Int
    let page: @MainActor @Sendable (Int) -> UIImage
}

/// Shows `VNDocumentCameraViewController` and hands back the scanned pages.
struct DocumentScanner: UIViewControllerRepresentable {
    let onScan: (ScannedPages) -> Void
    let onCancel: () -> Void
    let onError: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let camera = VNDocumentCameraViewController()
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: VNDocumentCameraViewController, context: Context) {
        context.coordinator.scanner = self
    }

    /// Passes the camera's answers on. The camera calls its delegate on the main thread.
    @MainActor
    final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        var scanner: DocumentScanner

        init(_ scanner: DocumentScanner) { self.scanner = scanner }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            scanner.onScan(ScannedPages(count: scan.pageCount) { scan.imageOfPage(at: $0) })
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            scanner.onCancel()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: Error) {
            scanner.onError(error.localizedDescription)
        }
    }
}
