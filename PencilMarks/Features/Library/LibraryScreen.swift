// The home screen: search and Random at the top, then the series, the saved
// puzzles that are in no series, and the way to the Archive.

import SwiftData
import SwiftUI

/// The home screen's list. Adding, importing and exporting are passed in, and
/// other pages are opened with `openPlace`, so this screen names none of them.
struct LibraryScreen: View {
    /// When this copy of the app was built; nil shows nothing.
    var buildTime: Date?
    /// What the Undo bar shows. A series archived on its own page puts it here too.
    @Binding var undo: OrganizeUndo?
    let onNewPuzzle: () -> Void
    let onImportPuzzle: () -> Void
    let onRandomPuzzle: () -> Void
    let onExport: () -> Void
    let onImportFiles: () -> Void
    let onPrivacyPolicy: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.openPlace) private var openPlace
    @Query private var puzzles: [PuzzleRecord]
    @Query private var series: [SeriesRecord]
    @Query private var folders: [FolderRecord]
    @Query private var tags: [TagRecord]
    /// Whether finished puzzles show when there are enough to fold, kept on this device.
    @AppStorage(SavedSetting.homeShowsFinished) private var showsFinished = false
    @State private var requests = OrganizeRequests()
    @State private var isNamingSeries = false
    /// The series just made, opened once the sheet that named it has closed.
    @State private var createdID: UUID?

    var body: some View {
        content
            .navigationTitle("Pencil Marks")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { OptionsMenu() }
                ToolbarItemGroup(placement: .primaryAction) {
                    transferMenu
                    addMenu
                }
            }
            .organizing($requests, undo: $undo, isCovered: isNamingSeries)
            .background {
                // A view of its own, so this sheet does not compete with a puzzle's.
                Color.clear.sheet(isPresented: $isNamingSeries, onDismiss: openCreated) { newSeriesSheet }
            }
    }

    private var content: some View {
        let library = LibraryContents(series: series, folders: folders, puzzles: puzzles, tags: tags)
        return List {
            if let buildTime {
                Text("Built \(buildTime.formatted(date: .abbreviated, time: .shortened))")
                    .font(.footnote)
                    .foregroundStyle(PageColor.quietText)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .listSectionSpacing(8)
            }
            Section {
                SearchFieldButton(words: SearchWording.prompt) { openPlace(.search(series: nil)) }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            .listSectionSpacing(12)
            Section { RandomPuzzleRow(action: leaving(onRandomPuzzle)) }
            LibrarySeriesSection(entries: seriesEntries(in: library),
                                 onOpen: { openPlace(.series($0, folder: nil)) },
                                 onNew: { isNamingSeries = true },
                                 onArchive: { archive(.init(series: [$0])) },
                                 onDelete: { requests.deleting = .init(series: [$0]) })
            LibraryPuzzleSections(items: library.openLoosePuzzles.sorted(by: PuzzleSort.lastWorkedOn.isBefore).map(library.listItem),
                                  isFinishedOpen: $showsFinished,
                                  onOpen: { openPlace(.puzzle($0, clue: nil, notes: false)) },
                                  onOrganize: { requests.puzzleID = $0 },
                                  onArchive: { archive(.init(puzzles: [$0])) },
                                  onDelete: { requests.deleting = .init(puzzles: [$0]) })
            Section { ArchiveLinkRow(summary: ArchivePage(library).summary) { openPlace(.archive) } }
            Section { PrivacyPolicyLink(action: leaving(onPrivacyPolicy)) }
        }
        // Lets the build time be as low as its words. Other rows are taller by themselves.
        .environment(\.defaultMinListRowHeight, 0)
    }

    private func seriesEntries(in library: LibraryContents) -> [SeriesEntry] {
        SeriesEntries.make(series: library.openSeries.map { ($0.id, $0.title) },
                           puzzles: library.openPuzzles.map { ($0.seriesID, $0.isFinished) })
    }

    private func archive(_ chosen: LibrarySelection) { requests.archive(chosen, in: modelContext, undo: &undo) }

    /// An action that opens a sheet over this page, after which its last change is old.
    private func leaving(_ action: @escaping () -> Void) -> () -> Void {
        {
            undo = nil
            action()
        }
    }

    private var transferMenu: some View {
        Menu("Import and Export", systemImage: "arrow.up.arrow.down") {
            Button("Export CSV", systemImage: "square.and.arrow.up", action: leaving(onExport))
            Button("Import CSV", systemImage: "square.and.arrow.down", action: leaving(onImportFiles))
        }
    }

    /// For puzzles the person brings. Not a +, which adds a series on this screen.
    private var addMenu: some View {
        Menu("Add Puzzle", systemImage: "square.and.pencil") {
            Button("Type In a Puzzle", systemImage: "keyboard", action: leaving(onNewPuzzle))
            Button("Scan or Import a Page", systemImage: "doc.viewfinder", action: leaving(onImportPuzzle))
            Button("Try the Sample Puzzle", systemImage: "sparkles", action: addSample)
        }
    }

    private var newSeriesSheet: some View {
        SeriesNameSheet(edit: .newSeries, startingText: "") { name in
            SeriesEditor(context: modelContext).create(named: name) { createdID = $0 }
        } onClose: {
            isNamingSeries = false
        }
        .presentationDetents([.medium, .large])
        .presentationSizing(.page)
    }

    private func openCreated() {
        guard let id = createdID else { return }
        createdID = nil
        openPlace(.series(id, folder: nil))
    }

    private func addSample() {
        do {
            openPlace(.puzzle(try PuzzleStore(context: modelContext).addSamplePuzzle().id, clue: nil, notes: false))
        } catch {
            requests.problem = "The sample puzzle couldn't be added. \(error.localizedDescription)"
        }
    }
}
