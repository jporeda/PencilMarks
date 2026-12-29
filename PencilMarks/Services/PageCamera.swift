// The back camera, for photos of pages. It takes one only when it is told to.

import AVFoundation

/// Why the camera gave no photo.
enum PageCameraError: LocalizedError {
    case unavailable
    case noPhoto

    var errorDescription: String? {
        switch self {
        case .unavailable: "It can't be used right now."
        case .noPhoto: "The photo couldn't be taken."
        }
    }
}

/// Runs the camera. The session and its output are used only on `queue`, except that a preview shows the session.
final class PageCamera: NSObject, @unchecked Sendable {
    /// Whether this device has a camera on its back.
    static var isThere: Bool { device != nil }

    /// Cameras with a second lens go over to it for close pages by themselves, so those come first.
    private static var device: AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera],
                                         mediaType: .video, position: .back).devices.first
    }

    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "app.pencilmarks.page-camera")
    private var rotation: AVCaptureDevice.RotationCoordinator?
    /// Waits for the photo being taken. Used only on `queue`.
    private var waiting: CheckedContinuation<Data, Error>?

    /// Turns the camera on.
    func start() async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            queue.async {
                done.resume(with: Result {
                    if self.session.inputs.isEmpty { try self.connect() }
                    if !self.session.isRunning { self.session.startRunning() }
                    guard self.session.isRunning else { throw PageCameraError.unavailable }
                })
            }
        }
    }

    func stop() {
        queue.async {
            self.session.stopRunning()
            self.waiting?.resume(throwing: PageCameraError.noPhoto)
            self.waiting = nil
        }
    }

    /// Takes one photo, as the data of an image file.
    func takePhoto() async throws -> Data {
        try await withCheckedThrowingContinuation { done in
            queue.async {
                guard self.waiting == nil, self.session.isRunning, let connection = self.output.connection(with: .video), connection.isActive else {
                    return done.resume(throwing: PageCameraError.unavailable)
                }
                // Upright also when the phone is held sideways.
                if let angle = self.rotation?.videoRotationAngleForHorizonLevelCapture, connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
                let settings = AVCapturePhotoSettings()
                if self.output.supportedFlashModes.contains(.auto) { settings.flashMode = .auto }
                self.waiting = done
                self.output.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    private func connect() throws {
        guard let device = Self.device else { throw PageCameraError.unavailable }
        let input = try AVCaptureDeviceInput(device: device)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(output) else { throw PageCameraError.unavailable }
        session.addInput(input)
        session.addOutput(output)
        rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        // The usual view, and not the widest, where the camera has both.
        if let usual = device.virtualDeviceSwitchOverVideoZoomFactors.first { device.videoZoomFactor = CGFloat(usual.doubleValue) }
        if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
    }
}

extension PageCamera: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let result = Result<Data, Error> {
            if let error { throw error }
            guard let data = photo.fileDataRepresentation() else { throw PageCameraError.noPhoto }
            return data
        }
        queue.async {
            self.waiting?.resume(with: result)
            self.waiting = nil
        }
    }
}
