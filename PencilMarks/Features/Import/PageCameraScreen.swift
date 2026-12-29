// The camera for a page: the person takes the photo, crops it, and accepts it or takes it again.

import AVFoundation
import SwiftUI

/// Takes the photo of one page. Nothing is taken by itself. After the shutter comes `CropPage`, and
/// Accept there is the end.
struct PageCameraScreen: View {
    /// The page as a JPEG file.
    let onAccept: (Data) -> Void
    let onCancel: () -> Void
    let onError: (String) -> Void

    @State private var camera = PageCamera()
    @State private var crop: Crop?
    @State private var isReady = false
    /// Said while a photo is taken or cut out.
    @State private var waitingFor: String?
    @Environment(\.scenePhase) private var scenePhase

    /// A photo that isn't accepted yet, with the page found in it.
    private struct Crop {
        let photo: PagePhoto
        let found: PageCorners
    }

    var body: some View {
        Group {
            if let crop {
                CropPage(photo: crop.photo, found: crop.found, onAccept: { accept(crop.photo, $0) }, onRetake: { self.crop = nil })
            } else {
                viewfinder
            }
        }
        .waiting(waitingFor, after: Timing.Waiting.pagePhotoShows)
        .background(PageColor.camera.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .task { await start() }
        .onDisappear { camera.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await start() } }
        }
    }

    private var viewfinder: some View {
        VStack(spacing: 0) {
            Text("Fit the page in the picture")
                .font(.headline)
                .foregroundStyle(PageColor.cameraText)
                .frame(minHeight: 52)
            CameraPreview(session: camera.session)
                .accessibilityElement()
                .accessibilityLabel("Camera")
            HStack {
                Button(action: onCancel) {
                    Text("Cancel").frame(maxWidth: .infinity, minHeight: 56).contentShape(.rect)
                }
                shutter
                // As wide as Cancel, so the shutter is in the middle.
                Spacer().frame(maxWidth: .infinity)
            }
            .font(.title3)
            .foregroundStyle(PageColor.cameraText)
            .buttonStyle(.plain)
            .padding(.vertical, 20)
        }
    }

    private var shutter: some View {
        Button(action: takePhoto) {
            Circle()
                .fill(PageColor.cameraText)
                .padding(6)
                .overlay { Circle().strokeBorder(PageColor.cameraText, lineWidth: 3) }
                .frame(width: 76, height: 76)
                .contentShape(.circle)
                .opacity(isReady ? 1 : 0.4)
        }
        .disabled(!isReady)
        .accessibilityLabel("Take Photo")
    }

    private func start() async {
        do {
            try await camera.start()
            isReady = true
        } catch {
            onError(error.localizedDescription)
        }
    }

    private func takePhoto() {
        guard waitingFor == nil else { return }
        waitingFor = "Taking the photo"
        Task {
            defer { waitingFor = nil }
            do {
                let data = try await camera.takePhoto()
                let found = await Task.detached(priority: .userInitiated) {
                    PagePhoto(data: data).map { Crop(photo: $0, found: $0.findPage()) }
                }.value
                guard let found else { throw PageCameraError.noPhoto }
                crop = found
            } catch {
                onError(error.localizedDescription)
            }
        }
    }

    private func accept(_ photo: PagePhoto, _ corners: PageCorners) {
        guard waitingFor == nil else { return }
        waitingFor = "Cropping the photo"
        Task {
            defer { waitingFor = nil }
            guard let page = await Task.detached(priority: .userInitiated, operation: { photo.cropped(to: corners) }).value else {
                return onError("The photo couldn't be cropped.")
            }
            onAccept(page)
        }
    }
}

/// What the camera sees, all of what a photo will have.
private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> Preview {
        let view = Preview()
        view.layer.session = session
        view.layer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: Preview, context: Context) {}

    final class Preview: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        // The class above makes it one.
        override var layer: AVCaptureVideoPreviewLayer { super.layer as! AVCaptureVideoPreviewLayer }
    }
}
