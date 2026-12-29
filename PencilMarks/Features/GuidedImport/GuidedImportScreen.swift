// The guided photo import: a puzzle put together from photos of its pages
// and from what its series has, a step at a time. This file shows the page
// that is open and carries out what the buttons say; the pages themselves
// are in the other files of this folder.

import PhotosUI
import SwiftUI

/// The sheet of one series' guided photo import. Which page shows is part of the unfinished
/// puzzle (`GuidedImport.place`), so the same page is there after the app was closed.
/// Close and Back never ask: everything is kept as it is done.
struct GuidedImportScreen: View {
    let model: GuidedImportModel
    let onClose: () -> Void
    /// Opens the puzzle that was just saved.
    let onOpen: (PuzzleRecord) -> Void
    /// Gives the pictures for a step in place of the camera and the photo library; nil in
    /// the app. The walk-through tests use it, since they have neither.
    var picturesInstead: ((GuidedPhotoPurpose) -> [Data])?

    @State private var camera = ImportCameraProblem.current()
    @State private var purpose = GuidedPhotoPurpose.category
    @State private var isScanning = false
    @State private var isChoosing = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var isAskingToStartOver = false
    @State private var problem: String?
    /// Said while photos are made ready, which can take a moment for several pages.
    @State private var waitingFor: String?
    /// Counts the puzzles started here, so a new one gets a fresh page.
    @State private var puzzleNumber = 0
    @AccessibilityFocusState private var isAtHeading: Bool
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        page
            .overlay {
                if model.status == .open, model.work.box != nil { GuidedEditBox(model: model) }
            }
            .background { ErrorAlert(message: $problem) }
            .waiting(waitingFor, after: Timing.Waiting.guidedImportShows)
            .fullScreenCover(isPresented: $isScanning) { scanner }
            .photosPicker(isPresented: $isChoosing, selection: $picked, maxSelectionCount: 8, matching: .images)
            .alert("Start this puzzle over?", isPresented: $isAskingToStartOver) {
                Button("Start Over", role: .destructive) {
                    model.startOver()
                    puzzleNumber += 1
                }
                Button("Keep Puzzle", role: .cancel) {}
            } message: {
                Text(Self.startOverMessage(for: model.work, series: model.seriesName))
            }
            .onAppear { model.refreshSeries() }
            .onChange(of: picked) { _, items in take(items) }
            .onChange(of: pageKey) { isAtHeading = true }
            .onChange(of: model.readProblem) { _, nothing in sayNothingWasRead(nothing) }
            .onChange(of: model.announcement) { _, words in
                if let words { AccessibilityNotification.Announcement(words).post() }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                camera = ImportCameraProblem.current()
                model.refreshSeries()
            }
    }

    // MARK: Pages

    /// Why no photo can be taken; nil when pictures are given in place of the camera.
    private var cameraProblem: ImportCameraProblem? { picturesInstead == nil ? camera : nil }

    private var facts: GuidedFacts { model.facts(cameraOff: cameraProblem?.shortReason) }

    private var subtitle: String {
        [model.seriesName, model.folderName ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// Names the page that shows, apart from a box over it, to tell when another one opens.
    private var pageKey: String {
        guard model.status == .open else { return "unreadable" }
        switch model.work.shownPlace {
        case .puzzle: return "puzzle \(puzzleNumber) \(model.readProblem != nil)"
        case .question(let id): return "question \(id)"
        case .category(let id), .editItem(let id, _): return "category \(id)"
        case .differences(let id): return "differences \(id)"
        case .clues, .editClue: return "clues"
        case .cluesText: return "cluesText"
        case .saved: return "saved"
        case .unknownPage(let id): return "unknown \(id)"
        }
    }

    private func bar(_ title: String, back: GuidedPlace? = nil, trailing: (title: String, action: () -> Void)? = nil,
                     showsTrailing: Bool = true) -> GuidedTopBar {
        GuidedTopBar(title: title, subtitle: subtitle, onBack: back.map { place in { show(place) } }, onClose: onClose,
                     trailing: trailing, showsTrailing: showsTrailing, heading: $isAtHeading)
    }

    @ViewBuilder private var page: some View {
        let place = model.work.shownPlace
        if model.status == .unreadable {
            GuidedPage(bar: bar("New Puzzle"), dock: .unreadable, perform: perform) { GuidedNotice.cantBeOpened(series: model.seriesName) }
        } else {
            switch place {
            case .puzzle:
                puzzlePage
            case .question(let id):
                if let category = model.work.category(id), let question = category.openQuestion {
                    GuidedQuestionPage(model: model, category: category, question: question).id(question.id)
                }
            case .category(let id), .editItem(let id, _):
                categoryPage(id)
            case .differences(let id):
                GuidedPage(bar: bar("Check Differences", back: .category(id)), fileProblem: model.fileProblem,
                           dock: .make(for: place, facts), perform: perform) { GuidedDifferencesContent(model: model, id: id) }
            case .clues, .editClue:
                GuidedPage(bar: bar("Check Clues", back: .puzzle, trailing: ("Photo Again", { perform(.camera(.cluesAgain)) })),
                           fileProblem: model.fileProblem, dock: .make(for: place, facts), perform: perform,
                           scrollTo: model.work.staleNames.first.map { GuidedCluesContent.rowID($0.clue) }) { GuidedCluesContent(model: model) }
            case .cluesText:
                GuidedCluesTextPage(model: model, subtitle: subtitle, onClose: onClose)
            case .saved:
                GuidedPage(bar: bar("Saved in \(model.seriesName)", back: .puzzle), fileProblem: model.fileProblem,
                           dock: .make(for: place, facts), perform: perform) { GuidedSavedContent(model: model, perform: perform) }
            case .unknownPage(let id):
                GuidedPage(bar: bar("Category \(model.work.categories.count + 1)", back: .puzzle,
                                    trailing: ("Photo Again", { perform(.photoInstead(of: id, fromCamera: true)) })),
                           fileProblem: model.fileProblem, dock: .make(for: place, facts), perform: perform) {
                    GuidedNotice.looksLikeClues(lineCount: model.work.unknownPages.first { $0.id == id }?.lineCount ?? 0)
                }
            }
        }
    }

    /// The puzzle page, or, after a photo that gave nothing to check, what to do about that.
    @ViewBuilder private var puzzlePage: some View {
        if let nothing = model.readProblem {
            let isClues = nothing.purpose == .clues || nothing.purpose == .cluesAgain
            GuidedPage(bar: bar(isClues ? "Clues" : "Category \(model.work.categories.count + 1)", back: .puzzle),
                       fileProblem: model.fileProblem, dock: .make(for: .puzzle, facts), perform: perform) {
                GuidedNotice.nothingRead(reason: nothing.reason)
            }
        } else {
            GuidedPage(bar: bar("New Puzzle", trailing: ("Start Over", { perform(.startOver) }), showsTrailing: !model.work.isUntouched), fileProblem: model.fileProblem,
                       dock: .make(for: .puzzle, facts), perform: perform) {
                GuidedPuzzleContent(model: model, camera: cameraProblem, perform: perform)
            }
            .id(puzzleNumber)
        }
    }

    @ViewBuilder private func categoryPage(_ id: GuidedCategory.ID) -> some View {
        if let category = model.work.category(id) {
            let number = (model.work.categories.firstIndex { $0.id == id } ?? 0) + 1
            // Going back from a category of the series that was opened and not added forgets it.
            let isUnused = category.origin == .saved && !category.isIn
            GuidedPage(bar: GuidedTopBar(title: category.isIn || category.origin == .saved ? model.work.label(for: id) : "Category \(number)", subtitle: subtitle,
                                         onBack: { isUnused ? forget(id) : show(.puzzle) }, onClose: onClose,
                                         trailing: category.origin == .photo ? ("Photo Again", { perform(.camera(.again(id))) }) : nil,
                                         heading: $isAtHeading),
                       fileProblem: model.fileProblem, dock: .make(for: .category(id), facts), perform: perform) {
                GuidedCategoryContent(model: model, id: id, perform: perform)
            }
        }
    }

    /// "People, Places and Things are thrown away. Nothing has been added to Manor yet, so Manor stays as it was."
    static func startOverMessage(for work: GuidedImport, series: String) -> String {
        let names = work.categories.map { work.label(for: $0.id) }
        let what = names.isEmpty ? "What you did is"
            : names.count == 1 ? "\(names[0]) is" : names.dropLast().joined(separator: ", ") + " and \(names[names.count - 1]) are"
        return "\(what) thrown away. Nothing has been added to \(series) yet, so \(series) stays as it was."
    }

    // MARK: What the buttons do

    private func show(_ place: GuidedPlace) {
        model.dismissReadProblem()
        model.change { $0.go(to: place) }
    }

    private func forget(_ id: GuidedCategory.ID) {
        model.change {
            $0.remove(id)
            $0.go(to: .saved)
        }
    }

    private func perform(_ action: GuidedAction) {
        model.dismissReadProblem()
        let lists = model.lists
        switch action {
        case .camera(let purpose): takePhoto(purpose)
        case .choosePhoto(let purpose): choosePhoto(purpose)
        case .stop: model.stop()
        case .open(let place): show(place)
        case .useSaved:
            if lists.isEmpty { model.change { $0.open(.newCategory) } } else { show(.saved) }
        case .goToClues:
            let hasClues = !model.work.clues.texts.isEmpty
            model.change {
                $0.goToClues()
                $0.place = hasClues ? .clues : .puzzle
            }
        case .skipClues: model.change { $0.skipClues() }
        case .useClues:
            model.change {
                $0.useClues()
                $0.place = .puzzle
            }
        case .useCountBefore: model.change { $0.useCountBefore() }
        case .next(let id, let follow): next(id, then: follow)
        case .untickAll(let id): model.change { $0.edit(id) { $0.untickAll() } }
        case .newItem(let id): model.change { $0.open(.newItem(id)) }
        case .useLastPuzzle:
            if let last = model.lastPuzzle { model.change { $0.use(last) } }
        case .save(let opens): save(opens: opens)
        case .startOver: isAskingToStartOver = true
        case .tryAgain: model.tryAgain()
        case .close: onClose()
        case .useForClues(let page):
            model.change {
                $0.useForClues(page)
                $0.place = $0.placeOfNext(lists: lists)
            }
        case .useAsCategory(let page):
            model.change { work in
                if let id = work.useAsCategory(page) { work.place = .category(id) }
            }
        case .photoInstead(let page, let fromCamera):
            model.change { $0.dropUnknownPage(page) }
            if fromCamera { takePhoto(.category) } else { choosePhoto(.category) }
        }
    }

    /// Next on a category's page: puts it in the puzzle and goes where the button said. With
    /// differences from the series, those are shown first, and nothing is added yet.
    private func next(_ id: GuidedCategory.ID, then follow: GuidedFollow) {
        let lists = model.lists
        var outcome = GuidedNextOutcome.added
        model.change { outcome = $0.next(id, lists: lists) }
        switch outcome {
        case .refused(let words): problem = words
        case .differences: show(.differences(id))
        case .added:
            switch follow {
            case .camera: takePhoto(.category)
            case .saved: show(.saved)
            case .clues: perform(.goToClues)
            case .puzzle: show(.puzzle)
            case .nextPhoto: model.change { $0.place = $0.placeOfNext(lists: lists) }
            }
        }
    }

    private func save(opens: Bool) {
        switch model.save() {
        case .saved(let record):
            puzzleNumber += 1
            if opens { onOpen(record) }
        case .needsChoices:
            break
        case .failed(let words):
            problem = words
        }
    }

    /// A photo that gave nothing is told about on the puzzle page, where the next step is.
    /// On any other page, which keeps what it had, an alert says so.
    private func sayNothingWasRead(_ nothing: GuidedImportModel.ReadProblem?) {
        guard let nothing, model.work.shownPlace != .puzzle else { return }
        problem = nothing.reason.map { "The photo couldn't be read. \($0)" }
            ?? "No words were found on the photo. Hold the phone flat over the page, in good light, close enough to fill the frame."
        model.dismissReadProblem()
    }

    // MARK: Photos

    /// Shows the page a photo's reading is waited for on. The next category and the first
    /// page of clues are waited for on the puzzle page, so that is where the person is when
    /// the camera is closed without a photo, or can't be used.
    private func goWhereItIsRead(_ purpose: GuidedPhotoPurpose) {
        if purpose == .category || (purpose == .clues && model.work.shownPlace != .clues) { show(.puzzle) }
    }

    private func takePhoto(_ purpose: GuidedPhotoPurpose) {
        goWhereItIsRead(purpose)
        if let pictures = picturesInstead?(purpose) { return model.add(pictures, for: purpose) }
        Task {
            camera = await ImportCameraProblem.afterAsking()
            guard camera == nil else { return }
            self.purpose = purpose
            isScanning = true
        }
    }

    private func choosePhoto(_ purpose: GuidedPhotoPurpose) {
        goWhereItIsRead(purpose)
        if let pictures = picturesInstead?(purpose) { return model.add(pictures, for: purpose) }
        self.purpose = purpose
        isChoosing = true
    }

    private var scanner: some View {
        DocumentScanner(
            onScan: { pages in
                isScanning = false
                guard pages.count > 0 else { return }
                let purpose = purpose
                Task {
                    waitingFor = "Getting the photos ready"
                    do {
                        model.add(try await pages.jpegs(), for: purpose)
                    } catch {
                        problem = "The photos couldn't be used. \(error.localizedDescription)"
                    }
                    waitingFor = nil
                }
            },
            onCancel: { isScanning = false },
            onError: { message in
                isScanning = false
                problem = "The camera stopped. \(message)"
            })
        .ignoresSafeArea()
    }

    /// Takes the photos chosen from the library, in the order they were chosen.
    private func take(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        // Cleared so that choosing the same photo again is noticed.
        picked = []
        let purpose = purpose
        Task {
            waitingFor = "Getting the photos ready"
            var pictures: [Data] = []
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self) { pictures.append(data) }
            }
            waitingFor = nil
            if pictures.count < items.count { problem = pictures.isEmpty ? "The photos couldn't be opened." : "Some of the photos couldn't be opened. The others are read." }
            model.add(pictures, for: purpose)
        }
    }
}
