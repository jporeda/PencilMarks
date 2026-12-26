// Brings in a puzzle from a photo, a scan or a file by reading its text on the device.

import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// Reads a puzzle page and hands back a `PuzzleDraft` for the person to check.
struct ImportPuzzleScreen: View {
    let onFinish: (PuzzleDraft) -> Void
    let onCancel: () -> Void

    @State private var model = ImportModel()
    @State private var photo: PhotosPickerItem?
    @State private var isScanning = false
    @State private var isChoosingFile = false
    @State private var cameraProblem = Self.currentCameraProblem()
    @State private var discard: Discard?
    @Environment(\.scenePhase) private var scenePhase

    /// What happens once the person agrees to throw away their corrections.
    private enum Discard {
        case leave, chooseAnother
    }

    var body: some View {
        NavigationStack {
            // The pickers hang on this view, which stays while the steps change.
            ScrollView {
                VStack {
                    content
                }
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Import Puzzle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if model.hasEdits {
                            discard = .leave
                        } else {
                            model.startOver()
                            onCancel()
                        }
                    }
                }
            }
            .fullScreenCover(isPresented: $isScanning) { scanner }
            .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.image, .pdf]) { result in
                switch result {
                case .success(let url):
                    model.start { .file(url) }
                case .failure(let error):
                    model.fail(error.localizedDescription)
                }
            }
            .alert("Discard your changes to the text?", isPresented: isAskingToDiscard) {
                Button("Discard Changes", role: .destructive) { performDiscard() }
                Button("Keep Editing", role: .cancel) {}
            }
        }
        // Swiping the sheet down would lose the text without asking.
        .interactiveDismissDisabled(model.step != .choosing)
        .onChange(of: photo) { _, item in read(item) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { cameraProblem = Self.currentCameraProblem() }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.step {
        case .choosing:
            ImportChoicesView(photo: $photo, cameraProblem: cameraProblem,
                              onScan: scan, onChooseFile: { isChoosingFile = true })
        case .reading(let page, let count):
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                    .accessibilityHidden(true)
                Text(count > 1 ? "Reading page \(page) of \(count)" : "Reading the page")
                    .font(.headline)
                Button("Stop Reading") { model.startOver() }
                    .frame(minHeight: 44)
            }
            .padding(.top, 40)
        case .reviewing:
            ImportReviewView(model: model,
                             onUse: { onFinish(model.draft) },
                             onChooseAnother: {
                                 if model.hasEdits { discard = .chooseAnother } else { model.startOver() }
                             })
        case .noText:
            problem(title: "No Text Found",
                    message: "Try a sharper picture in good light, or type the puzzle in yourself.")
        case .failed(let message):
            problem(title: "Could Not Read", message: message)
        }
    }

    private func problem(title: String, message: String) -> some View {
        ImportProblemView(title: title, message: message,
                          onTryAgain: { model.startOver() },
                          onTypeIn: { onFinish(.blank()) })
    }

    private var scanner: some View {
        DocumentScanner(
            onScan: { pages in
                isScanning = false
                guard !pages.isEmpty else { return }
                model.start {
                    let pictures = pages.compactMap { $0.jpegData(compressionQuality: 0.9) }
                    guard pictures.count == pages.count else { throw ImportReadError.notAPicture }
                    return .pictures(pictures)
                }
            },
            onCancel: { isScanning = false },
            onError: { message in
                isScanning = false
                model.fail("The camera stopped. \(message)")
            })
        .ignoresSafeArea()
    }

    private func read(_ item: PhotosPickerItem?) {
        guard let item else { return }
        // Cleared so that choosing the same photo again is noticed.
        photo = nil
        model.start {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw ImportReadError.notAPicture
            }
            return .pictures([data])
        }
    }

    private func scan() {
        Task {
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                _ = await AVCaptureDevice.requestAccess(for: .video)
            }
            cameraProblem = Self.currentCameraProblem()
            if cameraProblem == nil { isScanning = true }
        }
    }

    private static func currentCameraProblem() -> ImportCameraProblem? {
        guard VNDocumentCameraViewController.isSupported else { return .unsupported }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied: return .denied
        case .restricted: return .restricted
        default: return nil
        }
    }

    private var isAskingToDiscard: Binding<Bool> {
        Binding(get: { discard != nil }, set: { if !$0 { discard = nil } })
    }

    private func performDiscard() {
        let action = discard
        discard = nil
        model.startOver()
        if action == .leave { onCancel() }
    }
}
