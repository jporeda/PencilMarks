// Takes a photo for a series: the question for the camera, the camera with its crop, and saving what is accepted.

import SwiftData
import SwiftUI

/// What a photo is taken for.
enum PhotoTaking: Hashable, Identifiable {
    /// One more, after the others.
    case new
    /// Another picture for the photo with this id.
    case again(UUID)

    var id: Self { self }
}

/// Opens the camera over the page while `taking` is set, or says why there is none. Put it behind the page.
struct SeriesPhotoCamera: View {
    let seriesID: UUID?
    @Binding var taking: PhotoTaking?
    /// Called with the photo once it is saved, while the camera still covers the page.
    let onTaken: (UUID) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.photoInstead) private var photoInstead
    @Environment(\.openURL) private var openURL
    @State private var open: PhotoTaking?
    @State private var trouble: Trouble?
    /// What stopped the camera, said once its cover is gone.
    @State private var stopped: String?

    enum Trouble: Equatable {
        case camera(ImportCameraProblem)
        case stopped(String)

        var title: String {
            switch self {
            case .camera(.denied): "The camera is off for Pencil Marks"
            case .camera: "The camera can't be used"
            case .stopped: "The camera stopped"
            }
        }

        func text(hasPhotos: Bool) -> String {
            switch self {
            case .camera(.denied):
                "To take photos, open Settings and turn on Camera." + (hasPhotos ? " You can still look at the photos you have." : "")
            case .camera(.restricted): "The camera is blocked on this device, for example by Screen Time."
            case .camera(.unsupported): "This device has no camera on its back."
            case .stopped(let reason): reason
            }
        }
    }

    var body: some View {
        Color.clear
            .onChange(of: taking) { _, wanted in if let wanted { ask(wanted) } }
            .fullScreenCover(item: $open, onDismiss: closed) { wanted in
                PageCameraScreen(isForReading: false, onAccept: { try save($0, for: wanted) }, onCancel: { open = nil },
                                 onError: { message in
                                     stopped = message
                                     open = nil
                                 })
            }
            .background { alertHost }
    }

    private var alertHost: some View {
        Color.clear.alert(trouble?.title ?? "", isPresented: Binding { trouble != nil } set: { if !$0 { dropTrouble() } },
                          presenting: trouble) { trouble in
            if trouble == .camera(.denied), let settings = URL(string: UIApplication.openSettingsURLString) {
                Button("Not Now", role: .cancel) {}
                Button("Open Settings") { openURL(settings) }
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: { Text($0.text(hasPhotos: hasPhotos)) }
    }

    private var hasPhotos: Bool {
        guard let seriesID else { return false }
        return (try? PuzzleStore(context: modelContext).photoCount(inSeries: [seriesID])) ?? 0 > 0
    }

    private func ask(_ wanted: PhotoTaking) {
        guard open == nil, trouble == nil else { return }
        Task {
            if photoInstead == nil, let problem = await ImportCameraProblem.afterAsking() {
                trouble = .camera(problem)
            } else {
                open = wanted
            }
        }
    }

    private func save(_ picture: Data, for wanted: PhotoTaking) throws {
        let store = PuzzleStore(context: modelContext)
        switch wanted {
        case .new:
            guard let seriesID else { return }
            onTaken(try store.addPhoto(picture, toSeries: seriesID))
        case .again(let id):
            try store.replacePicture(ofPhoto: id, with: picture)
            onTaken(id)
        }
        taking = nil
        open = nil
    }

    private func closed() {
        taking = nil
        if let stopped { trouble = .stopped(stopped) }
        stopped = nil
    }

    private func dropTrouble() {
        trouble = nil
        taking = nil
    }
}
