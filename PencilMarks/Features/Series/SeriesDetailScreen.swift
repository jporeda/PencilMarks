// One series: where its puzzles are made, played and organized, and its
// setup, the categories those puzzles use.

import SwiftData
import SwiftUI

/// Guides a new series' setup, then shows its puzzles, with its categories
/// one tap away once it has some. Starting a puzzle and the categories' page
/// are passed in, and puzzles and Search open through `openPlace`, so this
/// screen does not name them. Every change goes through `SeriesEditor` or `PuzzleStore`.
struct SeriesDetailScreen: View {
    let seriesID: UUID
    private let openFolderID: UUID?
    /// Starts a puzzle in a folder of the series, or in none.
    let onNewPuzzle: (UUID?) -> Void
    private let onOpenCategories: () -> Void
    /// Leaves the screen once its series has been deleted, or archived,
    /// which the Undo given takes back.
    let onLeave: (OrganizeUndo?) -> Void

    @Environment(\.modelContext) var modelContext
    @Environment(\.openPlace) var openPlace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    // All of them: what is archived, and how much a tag is used, depends on more than one series.
    @Query private var allSeries: [SeriesRecord]
    @Query private var folders: [FolderRecord]
    @Query private var puzzles: [PuzzleRecord]
    @Query private var tags: [TagRecord]
    let settings: SeriesPageSettings
    /// The tags the page is filtered by, for this visit.
    @State var chosenTags: Set<UUID> = []
    /// An archived folder the person came here to see, listed with the others.
    @State var archivedFolderID: UUID?
    /// The series' name being typed, if any.
    @State private var nameEdit: SeriesNameEdit?
    /// The category being added or changed, if any.
    @State private var categoryEdit: CategoryEdit?
    /// The category the person asked to delete.
    @State private var listPendingRemoval: SeriesList?
    /// The name of a folder being typed, if any.
    @State var naming: NameBoxRequest?
    /// The puzzle whose sheet is open.
    @State var organizing: OrganizedPuzzle?
    @State var isOrdering = false
    /// Set while a photo is being taken for the series.
    @State private var takingPhoto: PhotoTaking?
    /// What the person is asked about before it is deleted.
    @State var pendingDeletion: LibrarySelection?
    @State var undo: OrganizeUndo?
    /// What the page is to scroll to.
    @State var scrollTarget: AnyHashable?
    /// Whether the name at the top of the page is in view.
    @State private var showsName = true
    @State private var hasAppeared = false
    @State var errorMessage: String?

    /// Shows a series, with the folder given open and in view.
    init(seriesID: UUID, openFolderID: UUID? = nil, onNewPuzzle: @escaping (UUID?) -> Void,
         onOpenCategories: @escaping () -> Void, onLeave: @escaping (OrganizeUndo?) -> Void = { _ in }) {
        self.seriesID = seriesID
        self.openFolderID = openFolderID
        self.onNewPuzzle = onNewPuzzle
        self.onOpenCategories = onOpenCategories
        self.onLeave = onLeave
        settings = SeriesPageSettings(seriesID: seriesID)
    }

    var record: SeriesRecord? { allSeries.first { $0.id == seriesID } }

    var body: some View {
        let library = LibraryContents(series: allSeries, folders: folders, puzzles: puzzles, tags: tags)
        let page = SeriesPage(of: seriesID, in: library, choices: SeriesPageChoices(
            sort: settings.sort, showsFolders: settings.showsFolders, tagIDs: library.tags.map(\.id).filter(chosenTags.contains),
            archivedFolderID: archivedFolderID))
        let series = try? record?.series()
        content(page, series, library)
            .navigationTitle("Series")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(isSelecting(page))
            .toolbar { toolbar(page) }
            .undoBar($undo, isCovered: nameEdit != nil || categoryEdit != nil || listPendingRemoval != nil || naming != nil
                || organizing != nil || isOrdering || pendingDeletion != nil)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let page, isSelecting(page) {
                    SelectionBar(library: library, puzzleIDs: ticked(on: page), onDone: finishSelecting, onTagged: { undo = $0 },
                                 onDelete: { pendingDeletion = LibrarySelection(puzzles: ticked(on: page)) })
                }
            }
            .sheet(item: $nameEdit) { edit in nameSheet(for: edit) }
            .sheet(item: $organizing) { puzzle in
                PuzzleOrganizeSheet(puzzleID: puzzle.id, onRemove: { remove(puzzle.id, $0) }, onDone: { undo = $0 })
            }
            .sheet(isPresented: $isOrdering) {
                FolderOrderSheet(library: library, seriesID: seriesID) { undo = $0 }
            }
            .nameBox($naming, onDone: named)
            .deleteQuestion(about: $pendingDeletion, onArchived: archivedInstead, onDeleted: deleted)
            .modifier(CategoryDialogs(series: series, edit: $categoryEdit,
                                      pendingRemoval: $listPendingRemoval))
            .background { ErrorAlert(message: $errorMessage) }
            .background {
                // The page with all photos is there when the camera closes, with the new one marked.
                SeriesPhotoCamera(seriesID: seriesID, taking: $takingPhoto) { openPlace(.photos(series: seriesID, new: $0)) }
            }
            .onAppear { openFolderAskedFor(in: library) }
            .onChange(of: chosenTags) { announceCount(page) }
            .onDisappear { undo = nil }
    }

    // MARK: Contents

    @ViewBuilder private func content(_ page: SeriesPage?, _ series: PuzzleSeries?, _ library: LibraryContents) -> some View {
        if let record, let page, let series {
            ScrollViewReader { proxy in
                List { sections(of: series, record: record, page: page, library) }
                    .listSectionSpacing(12)
                    // Little over the name, so more puzzles show.
                    .contentMargins(.top, 8, for: .scrollContent)
                    .keepsPlace(when: chosenTags)
                    .onChange(of: scrollTarget) { _, target in scroll(to: target, proxy) }
            }
        } else if record == nil {
            ContentUnavailableView("This series can't be shown", systemImage: "square.stack",
                                   description: Text("It has been deleted."))
        } else {
            // Saved, but its lists can't be read. It can still be archived or deleted.
            ContentUnavailableView {
                Label("This series can't be read", systemImage: "exclamationmark.triangle")
            } description: {
                Text(SeriesWording.unreadable)
            } actions: {
                Button("Delete Series", role: .destructive) { pendingDeletion = LibrarySelection(series: [seriesID]) }
                    .foregroundStyle(PageColor.problem)
            }
        }
    }

    /// While it is being set up, the guide; then its categories until it
    /// has a puzzle, and after that its puzzles.
    @ViewBuilder private func sections(of series: PuzzleSeries, record: SeriesRecord, page: SeriesPage,
                                       _ library: LibraryContents) -> some View {
        let isArchived = record.archivedAt != nil
        // A newer version of the app changed it: it says so, and nothing is added to it here.
        let isNewer = record.isFromNewerVersion
        if isNewer { Section { SeriesLockLine() } }
        let isSetUp = record.isSetUp == true || !library.puzzles(in: seriesID).isEmpty || SeriesSetupGuide.isReady(series)
        SeriesTopSection(name: series.name, onNewPuzzle: isSetUp ? { startPuzzle(in: nil) } : nil,
                         continuing: isSetUp ? page.continuing : nil,
                         onContinue: { openPlace(.puzzle($0, clue: nil, notes: false)) },
                         onBringBack: isArchived ? { bringBack(LibrarySelection(series: [seriesID])) } : nil,
                         onNameVisible: { showsName = $0 })
            .disabled(isSelecting(page))
        if !isSetUp {
            SeriesGuideSections(series: series, onEdit: { categoryEdit = $0 },
                                onRemove: { listPendingRemoval = $0 }, onNewPuzzle: { startPuzzle(in: nil) }) { photosRow }
        } else if isEmpty(page) {
            Section {
                CategoryRows(lists: series.lists, showsReadiness: false,
                             onOpen: { categoryEdit = .existing($0.id) }, onRemove: { listPendingRemoval = $0 })
                AddCategoryButton { categoryEdit = .new() }.disabled(isNewer)
                ImportCategoryButton { categoryEdit = .imported }.disabled(isNewer)
            }
            Section { photosRow }
        } else {
            Section {
                SeriesCategoriesLink(lists: series.lists, action: onOpenCategories)
                photosRow
            }
            .disabled(isSelecting(page))
            .opacity(isSelecting(page) ? 0.4 : 1)
            Section { tools(page, seriesName: series.name, library) }
            SeriesPuzzleSections(page: page, hasFolders: !library.folders(in: seriesID).isEmpty,
                                 isFiltered: !chosenTags.isDisjoint(with: library.tags.map(\.id)), settings: settings, perform: perform)
        }
    }

    private var photosRow: some View {
        SeriesPhotosRow(seriesID: seriesID, onOpen: { openPlace(.photos(series: seriesID, new: nil)) }, onTake: { takingPhoto = .new })
    }

    func startPuzzle(in folder: UUID?) {
        undo = nil
        onNewPuzzle(folder)
    }

    /// The search field, the tags and the three buttons, in one row of the
    /// list, so the tags' sheet stays open whatever happens to the list.
    /// The buttons keep their room while selecting, so no row moves.
    private func tools(_ page: SeriesPage, seriesName: String, _ library: LibraryContents) -> some View {
        let isSelecting = isSelecting(page)
        return VStack(alignment: .leading, spacing: 12) {
            SearchFieldButton(words: "Search in \(seriesName)") { openPlace(.search(series: seriesID)) }
            TagRow(library: library, seriesID: seriesID, chosen: $chosenTags, onOpen: { undo = nil }, onDone: { undo = $0 })
            if isSelecting, typeSize.isAccessibilitySize {
                // The bar has no room for it at this size.
                Text(selectedText(page)).font(.headline).accessibilityAddTraits(.isHeader)
            } else {
                SeriesToolButtons(isArchived: page.series.archivedAt != nil, sort: settings.$sort, showsFolders: settings.$showsFolders,
                                  onNewFolder: { naming = .init(kind: .newFolder(series: seriesID, with: [])) }, onSelect: startSelecting)
                    .disabled(isSelecting)
                    .opacity(isSelecting ? 0.4 : 1)
            }
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    // MARK: Bar

    @ToolbarContentBuilder private func toolbar(_ page: SeriesPage?) -> some ToolbarContent {
        if let page, isSelecting(page) {
            ToolbarItem(placement: .topBarLeading) {
                let isAll = ticked(on: page).count == page.puzzleIDs.count && !page.puzzleIDs.isEmpty
                Button(isAll ? "Select None" : "Select All") {
                    settings.ticked.ids = isAll ? settings.ticked.ids.subtracting(page.puzzleIDs) : settings.ticked.ids.union(page.puzzleIDs)
                }
                .disabled(page.puzzleIDs.isEmpty)
            }
            ToolbarItem(placement: .principal) {
                if !typeSize.isAccessibilitySize { Text(selectedText(page)).font(.headline).accessibilityAddTraits(.isHeader) }
            }
            ToolbarItem(placement: .confirmationAction) { Button("Done") { endSelecting() } }
        } else {
            ToolbarItem(placement: .principal) { SeriesBarTitle(name: showsName ? nil : record?.title) }
            if let record {
                ToolbarItem(placement: .primaryAction) { optionsMenu(isArchived: record.archivedAt != nil) }
            }
        }
    }

    /// Changes to the series itself, out of the way of playing.
    private func optionsMenu(isArchived: Bool) -> some View {
        Menu("Series Options", systemImage: "ellipsis.circle") {
            Button("Rename Series", systemImage: "pencil") { nameEdit = .renameSeries }
                .disabled(record?.isFromNewerVersion == true)
            if isArchived {
                Button("Bring Back", systemImage: "arrow.up.bin") { bringBack(LibrarySelection(series: [seriesID])) }
            } else {
                Button("Archive Series", systemImage: "archivebox", action: archiveSeries)
            }
            Divider()
            Button("Delete Series", systemImage: "trash", role: .destructive) { pendingDeletion = LibrarySelection(series: [seriesID]) }
        }
    }

    private func nameSheet(for edit: SeriesNameEdit) -> some View {
        let series = try? record?.series()
        return SeriesNameSheet(edit: edit, startingText: series.map(edit.startingText(in:)) ?? "") { text in
            guard let record else { return SeriesProblem.notFound.errorDescription }
            undo = nil
            return SeriesEditor(context: modelContext).change(record) { try edit.apply(text, to: &$0) }
        } onClose: {
            nameEdit = nil
        }
        .presentationDetents([.medium, .large])
        .presentationSizing(.page)
    }
}

// MARK: Selecting, and where the page is

private extension SeriesDetailScreen {
    /// No puzzles, and no folder that would otherwise be out of sight.
    func isEmpty(_ page: SeriesPage) -> Bool {
        guard page.puzzleCount == 0 else { return false }
        if case .folders = page.layout { return false }
        // Folders switched off, or a tag chosen, still leave the way back.
        return !folders.contains { $0.seriesID == seriesID && $0.archivedAt == nil }
    }

    /// Selecting ends by itself when there is nothing left to select, or the series was archived.
    func isSelecting(_ page: SeriesPage?) -> Bool {
        guard let page else { return false }
        return settings.isSelecting && page.puzzleCount > 0 && page.series.archivedAt == nil
    }

    /// The ticked puzzles that the page shows. One hidden by a tag keeps
    /// its tick, but nothing is done to what can't be seen.
    func ticked(on page: SeriesPage) -> Set<UUID> { settings.ticked.ids.intersection(page.puzzleIDs) }

    func selectedText(_ page: SeriesPage) -> String { "\(ticked(on: page).count) selected" }

    func startSelecting() {
        undo = nil
        settings.ticked = IDSet()
        withAnimation(reduceMotion ? nil : Timing.Series.selectingStarts) { settings.isSelecting = true }
    }

    func openFolderAskedFor(in library: LibraryContents) {
        guard !hasAppeared else { return }
        hasAppeared = true
        guard let folder = library.folder(openFolderID), folder.seriesID == seriesID else { return }
        if folder.archivedAt != nil { archivedFolderID = folder.id }
        settings.showsFolders = true
        settings.openFolders.ids.insert(folder.id)
        scrollTarget = folder.id
    }

    func scroll(to target: AnyHashable?, _ proxy: ScrollViewProxy) {
        guard let target else { return }
        Task {
            // Once the list has the rows of the change that asked for this.
            try? await Task.sleep(for: .seconds(Timing.Series.scrollToFolderWaits))
            withAnimation(reduceMotion ? nil : Timing.Series.scrollsToFolder) { proxy.scrollTo(target, anchor: .center) }
            scrollTarget = nil
        }
    }

    /// Tells VoiceOver how long the list is after a tag was chosen.
    func announceCount(_ page: SeriesPage?) {
        guard let page else { return }
        if case .oneList(let heading, _) = page.layout {
            PageAnnouncement.say(heading)
        } else {
            PageAnnouncement.say(OrganizeWording.count(page.puzzleCount, "puzzle"))
        }
    }
}

/// The puzzle a sheet is for.
struct OrganizedPuzzle: Identifiable { let id: UUID }
