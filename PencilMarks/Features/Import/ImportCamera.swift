// Whether the camera can be used, and asking to use it. Shared by
// the import of one page and the guided photo import.

import AVFoundation

extension ImportCameraProblem {
    /// Why the camera can't be used now, or nil when it can or hasn't been asked for yet.
    @MainActor
    static func current() -> ImportCameraProblem? {
        guard PageCamera.isThere else { return .unsupported }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied: return .denied
        case .restricted: return .restricted
        default: return nil
        }
    }

    /// Asks the person for the camera when they haven't been asked, then says what stops it, if anything.
    @MainActor
    static func afterAsking() async -> ImportCameraProblem? {
        if PageCamera.isThere, AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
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
