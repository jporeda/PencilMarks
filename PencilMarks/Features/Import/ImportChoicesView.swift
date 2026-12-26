// The first import step: the three places a puzzle page can come from.

import PhotosUI
import SwiftUI

/// Why the camera can't be used, when it can't.
enum ImportCameraProblem {
    /// This device has no document camera.
    case unsupported
    /// The person has turned camera access off for the app.
    case denied
    /// Camera access is blocked by a device rule such as Screen Time.
    case restricted

    var explanation: String {
        switch self {
        case .unsupported:
            "Scanning is not available on this device. You can choose a photo or a file instead."
        case .denied:
            "Pencil Marks is not allowed to use the camera. To allow it, open Settings and turn on Camera."
        case .restricted:
            "The camera is blocked on this device, for example by Screen Time. You can choose a photo or a file instead."
        }
    }
}

/// Three large choices, and the promise that pages stay on the device.
struct ImportChoicesView: View {
    @Binding var photo: PhotosPickerItem?
    let cameraProblem: ImportCameraProblem?
    let onScan: () -> Void
    let onChooseFile: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 16) {
            Text("Pencil Marks reads the clues from the page. You type the categories and items yourself on a later screen.")
                .frame(maxWidth: .infinity, alignment: .leading)
            Label("The page is read on this device. Nothing is sent anywhere.", systemImage: "lock.shield")
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onScan) {
                ImportChoiceLabel(title: "Scan with Camera", detail: "Take pictures of one or more pages.",
                                  symbol: "doc.viewfinder")
            }
            .disabled(cameraProblem != nil)
            if let cameraProblem {
                Text(cameraProblem.explanation)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if cameraProblem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    Button("Open Settings") { openURL(settings) }
                        .frame(minHeight: 44)
                }
            }
            PhotosPicker(selection: $photo, matching: .images) {
                ImportChoiceLabel(title: "Choose a Photo", detail: "Use a picture from your photo library.",
                                  symbol: "photo")
            }
            Button(action: onChooseFile) {
                ImportChoiceLabel(title: "Choose a File", detail: "Use a picture or a PDF from Files.",
                                  symbol: "folder")
            }
        }
        .buttonStyle(.bordered)
    }
}

/// The inside of one choice button. At the largest text sizes the symbol moves
/// above the words so they keep the full width.
private struct ImportChoiceLabel: View {
    let title: String
    let detail: String
    let symbol: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 16))
        layout {
            Image(systemName: symbol)
                .font(.title)
                .frame(minWidth: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .padding(.vertical, 6)
    }
}
