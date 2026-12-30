// The sheet a series' New Puzzle button opens: who makes the puzzle.

import SwiftData
import SwiftUI

/// Which folder the puzzle goes in, then four ways to start it. The app
/// can make one only when the series has enough categories and items; until
/// then that row is off and says what is missing. Each way gets the folder chosen.
/// The sheet has its full height from the start, as the one each way leads to
/// has, so it doesn't grow on the way.
///
/// Putting a puzzle together from photos, step by step, is offered only here, for a
/// series. With an unfinished one in this series the row goes on with it, and one under it starts over.
struct NewPuzzleSheet: View {
    let series: PuzzleSeries
    let onMake: (UUID?) -> Void
    let onTypeIn: (UUID?) -> Void
    /// Opens the guided photo import of this series.
    let onPhotos: (UUID?) -> Void
    /// Throws the unfinished one away, and opens the import from its start.
    let onStartPhotosOver: (UUID?) -> Void
    let onImport: (UUID?) -> Void
    let onCancel: () -> Void
    /// What there is to continue with photos in this series, as it was when the sheet opened.
    let photos: PhotosRow

    @Query private var folders: [FolderRecord]
    @State private var folderID: UUID?
    @State private var naming: NameBoxRequest?
    @State private var isAskingToStartOver = false

    /// Opens set to `folderID`, the folder it was started from, or to none.
    init(series: PuzzleSeries, folderID: UUID? = nil, onMake: @escaping (UUID?) -> Void, onTypeIn: @escaping (UUID?) -> Void,
         onPhotos: @escaping (UUID?) -> Void, onStartPhotosOver: @escaping (UUID?) -> Void, onImport: @escaping (UUID?) -> Void, onCancel: @escaping () -> Void,
         unfinishedPhotos: GuidedImportLoad) {
        self.series = series
        self.onMake = onMake
        self.onTypeIn = onTypeIn
        self.onPhotos = onPhotos
        self.onStartPhotosOver = onStartPhotosOver
        self.onImport = onImport
        self.onCancel = onCancel
        photos = PhotosRow(unfinishedPhotos)
        _folderID = State(initialValue: folderID)
    }

    var body: some View {
        let missing = SeriesPuzzleForm.whatIsMissing(in: series)
        let open = LibraryContents(series: [], folders: folders, puzzles: []).openFolders(in: series.id)
        // One that is gone or archived meanwhile counts as none, as it will when the puzzle is saved.
        let folder = open.first { $0.id == folderID }
        NavigationStack {
            List {
                Section {
                    PuzzleFolderRow(folders: open, chosen: folder, onChoose: { folderID = $0 }) {
                        naming = .init(kind: .newFolder(series: series.id, with: []))
                    }
                }
                Section {
                    NewPuzzleRow(title: "Make One for Me", symbol: "dice.fill",
                                 detail: missing ?? "Uses this series' categories and writes the clues.") { onMake(folder?.id) }
                        .disabled(missing != nil)
                    NewPuzzleRow(title: "Type In My Own", symbol: "keyboard",
                                 detail: "You enter the clues.") { onTypeIn(folder?.id) }
                    NewPuzzleRow(title: photos.title, symbol: "camera", detail: photos.detail) { onPhotos(folder?.id) }
                    if photos.unfinished != nil {
                        NewPuzzleRow(title: "Start Over with Photos", symbol: "arrow.counterclockwise",
                                     detail: "Throws away what you did, after asking.") { isAskingToStartOver = true }
                    }
                    NewPuzzleRow(title: "Scan or Import a Page", symbol: "doc.viewfinder",
                                 detail: "Reads a photo or a file, for you to check.") { onImport(folder?.id) }
                }
            }
            .navigationTitle("New Puzzle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
            }
        }
        .alert("Start this puzzle over?", isPresented: $isAskingToStartOver) {
            Button("Start Over", role: .destructive) { onStartPhotosOver(folder?.id) }
            Button("Keep Puzzle", role: .cancel) {}
        } message: {
            Text((photos.unfinished ?? GuidedImport()).startOverMessage(series: series.name))
        }
        .nameBox($naming) { made in folderID = made.change.folders.first?.id }
    }
}

/// The words of the row that puts a puzzle together from photos: a new one, or the unfinished one.
struct PhotosRow: Equatable {
    let title: String
    let detail: String
    /// What starting over throws away, empty when it can't be read; nil when nothing was started.
    let unfinished: GuidedImport?

    init(_ unfinished: GuidedImportLoad) {
        switch unfinished {
        case .work(let work) where !work.isUntouched:
            title = "Continue with Photos"
            detail = work.progressText
            self.unfinished = work
        case .unreadable:
            title = "Continue with Photos"
            detail = "What was kept can't be opened. Tap to see what can be done."
            self.unfinished = GuidedImport()
        case .none, .work:
            title = "Photograph Step by Step"
            detail = "Photos or saved categories, then the clues."
            self.unfinished = nil
        }
    }
}

/// "Put it in", with a button that shows the folder and opens the choice of one.
private struct PuzzleFolderRow: View {
    let folders: [LibraryFolder]
    let chosen: LibraryFolder?
    let onChoose: (UUID?) -> Void
    let onNew: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            if !typeSize.isAccessibilitySize {
                Image(systemName: "folder").font(.title3).foregroundStyle(PageColor.link).accessibilityHidden(true)
            }
            Text("Put it in").fixedSize().accessibilityHidden(true)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Menu {
                Picker("Put it in", selection: Binding { chosen?.id } set: { onChoose($0) }) {
                    Text(OrganizeWording.notInAFolder).tag(UUID?.none)
                    ForEach(folders) { folder in Label(folder.title, systemImage: "folder").tag(Optional(folder.id)) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                Divider()
                Button("New Folder", systemImage: "folder.badge.plus", action: onNew)
            } label: {
                HStack(spacing: 8) {
                    // Room for two lines from the start, so a long name moves nothing under it.
                    ZStack(alignment: .leading) {
                        Text("A\nA").hidden().accessibilityHidden(true)
                        Text(title).multilineTextAlignment(.leading)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            .minimumScaleFactor(0.7)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold))
                }
                .fontWeight(.semibold)
                .foregroundStyle(PageColor.link)
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .frame(minHeight: 44)
                .background(PageColor.smallButton, in: .rect(cornerRadius: Corner.placeButton))
                .contentShape(.rect)
            }
            .accessibilityLabel("Put it in")
            .accessibilityValue(title)
        }
    }

    private var title: String { chosen?.title ?? OrganizeWording.notInAFolder }
}

/// One way to start, with a line about it. Both wrap.
private struct NewPuzzleRow: View {
    let title: String
    let symbol: String
    let detail: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(isEnabled ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .frame(minWidth: 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                        .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
                    Text(detail).quietText()
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(title)
        .accessibilityHint(detail)
    }
}
