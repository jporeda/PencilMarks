// Brings in a puzzle from a photo, a scan or a file by reading its text on the device.

import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// What a page is read for.
enum ImportPurpose {
    case newPuzzle
    /// Adding its clues to the puzzle that is open.
    case clues
    /// Adding items to a category, which is as it was when the screen opened.
    case items(SeriesList)
    /// Adding a category to a series, given the categories it has at the time.
    case category(() -> [SeriesList])

    var title: String {
        switch self {
        case .newPuzzle: "Import Puzzle"
        case .clues: "Import Clues"
        case .items: "Import Items"
        case .category: "Import Category"
        }
    }

    /// What reading the page gives, before anything is chosen.
    var introduction: String {
        switch self {
        case .newPuzzle: "Pencil Marks reads the clues from the page. You type the categories and items yourself on a later screen."
        case .clues: "Pencil Marks reads the clues from the page. You check them before they are added to this puzzle."
        case .items(let list): "Pencil Marks reads a list of items from the page. You check them before they are added to \(list.name)."
        case .category: "Pencil Marks reads a category and its items from the page. You check them before they are added."
        }
    }

    /// What can be typed in when a page can't be read.
    var typedInstead: String {
        switch self {
        case .newPuzzle: "the puzzle"
        case .clues: "the clues"
        case .items: "the items"
        case .category: "the category"
        }
    }
}

/// Reads a puzzle page and hands back a `PuzzleDraft` for the person to check.
/// For `.clues` only the draft's clues are of use. For `.items` and
/// `.category` it hands back what to add, once the person has checked it.
struct ImportPuzzleScreen: View {
    var purpose = ImportPurpose.newPuzzle
    let onFinish: (PuzzleDraft) -> Void
    /// Adds the items of one category. Returns what went wrong, or nil. `onCancel` follows the last.
    var onItems: (CategoryImportPlan) -> String? = { _ in nil }
    let onCancel: () -> Void

    @State private var model = ImportModel()
    @State private var photo: PhotosPickerItem?
    @State private var isScanning = false
    @State private var isChoosingFile = false
    @State private var cameraProblem = Self.currentCameraProblem()
    @State private var discard: Discard?
    /// The names of a plain list, once its text is checked.
    @State private var listed: CategoryImport?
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
            // Covered then, so VoiceOver shouldn't find it.
            .accessibilityHidden(isCheckingCards)
            .navigationTitle(purpose.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if model.hasEdits || isCheckingCards || (model.step == .reviewing && !model.pages.isEmpty) {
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
            .overlay {
                if isCheckingCards { cards.background(Color(.systemGroupedBackground)) }
            }
            .alert(isCheckingCards || !model.hasEdits ? "Discard what was read?" : "Discard your changes to the text?", isPresented: isAskingToDiscard) {
                Button(isCheckingCards || !model.hasEdits ? "Discard" : "Discard Changes", role: .destructive) { performDiscard() }
                Button("Keep Editing", role: .cancel) {}
            }
        }
        // Swiping the sheet down would lose the text without asking.
        .interactiveDismissDisabled(model.step != .choosing)
        .onAppear { model.readsCards = isForCategory }
        .onChange(of: photo) { _, item in read(item) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { cameraProblem = Self.currentCameraProblem() }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.step {
        case .choosing:
            ImportChoicesView(purpose: purpose, photo: $photo, cameraProblem: cameraProblem,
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
            ImportReviewView(purpose: purpose, model: model,
                             onUse: use,
                             onChooseAnother: {
                                 if model.hasEdits { discard = .chooseAnother } else { model.startOver() }
                             })
        case .checkingCards:
            EmptyView()
        case .noText:
            problem(title: "No Text Found",
                    message: "Try a sharper picture in good light, or type \(purpose.typedInstead) in yourself.")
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
                guard pages.count > 0 else { return }
                model.start {
                    // One at a time, so the wait keeps moving in between.
                    var pictures: [Data] = []
                    for index in 0..<pages.count {
                        try Task.checkCancellation()
                        let picture = await pages.page(index)
                        if let data = picture.jpegData(compressionQuality: 0.9) { pictures.append(data) }
                    }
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

    // MARK: Items

    /// Goes on with the checked text.
    private func use() {
        switch purpose {
        case .newPuzzle, .clues: onFinish(model.draft)
        case .items(let list): listed = CategoryImport(names: model.itemNames, category: list.name)
        case .category: listed = CategoryImport(names: model.itemNames, category: "")
        }
    }

    /// Checks the names of a plain list, or the cards of the page the model is at.
    @ViewBuilder private var cards: some View {
        if let listed {
            checking(listed, place: nil, onReadAsList: nil)
        } else if case .checkingCards(let index) = model.step {
            checking(CategoryImport(model.pages[index], lists: lists, target: target),
                     place: model.pages.count > 1 ? "Category \(index + 1) of \(model.pages.count)" : nil,
                     onReadAsList: index == 0 ? { model.readAsList() } : nil)
                .id(index)
        }
    }

    private func checking(_ found: CategoryImport, place: String?, onReadAsList: (() -> Void)?) -> some View {
        CardImportView(found: found, lists: lists, namesCategory: target == nil, place: place, onAdd: { plan in
            let problem = onItems(plan)
            if problem == nil, listed != nil || !model.checkNextCards() { onCancel() }
            return problem
        }, onBackToText: listed == nil ? nil : { listed = nil }, onReadAsList: onReadAsList)
    }

    private var isCheckingCards: Bool {
        if case .checkingCards = model.step { true } else { listed != nil }
    }

    private var isForCategory: Bool {
        switch purpose {
        case .newPuzzle, .clues: false
        case .items, .category: true
        }
    }

    private var target: SeriesList? {
        if case .items(let list) = purpose { list } else { nil }
    }

    private var lists: [SeriesList] {
        switch purpose {
        case .newPuzzle, .clues: []
        case .items(let list): [list]
        case .category(let lists): lists()
        }
    }

    private var isAskingToDiscard: Binding<Bool> {
        Binding(get: { discard != nil }, set: { if !$0 { discard = nil } })
    }

    private func performDiscard() {
        let action = discard
        discard = nil
        listed = nil
        model.startOver()
        if action == .leave { onCancel() }
    }
}
