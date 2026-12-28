// Whether the document camera can be used, and asking to use it. Shared by
// the import of one page and the guided photo import.

import AVFoundation
import UIKit
import VisionKit

extension ImportCameraProblem {
    /// Why the camera can't be used now, or nil when it can or hasn't been asked for yet.
    @MainActor
    static func current() -> ImportCameraProblem? {
        guard VNDocumentCameraViewController.isSupported else { return .unsupported }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied: return .denied
        case .restricted: return .restricted
        default: return nil
        }
    }

    /// Asks the person for the camera when they haven't been asked, then says what stops it, if anything.
    @MainActor
    static func afterAsking() async -> ImportCameraProblem? {
        if VNDocumentCameraViewController.isSupported, AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        return current()
    }

    /// The reason in a few words, for a button that is dimmed because of it.
    var shortReason: String {
        switch self {
        case .unsupported: "This device can't scan."
        case .denied: "The camera is off for Pencil Marks."
        case .restricted: "The camera is blocked on this device."
        }
    }
}

extension ScannedPages {
    /// Every page as a JPEG file, in order. A page is drawn on the main thread, as VisionKit
    /// needs, and made a file away from it. Throws when a page can't be made one.
    func jpegs() async throws -> [Data] {
        var pictures: [Data] = []
        for index in 0..<count {
            try Task.checkCancellation()
            let picture = await page(index)
            guard let data = await Task.detached(priority: .userInitiated, operation: { picture.jpegData(compressionQuality: 0.9) }).value else {
                throw ImportReadError.notAPicture
            }
            pictures.append(data)
        }
        return pictures
    }
}
