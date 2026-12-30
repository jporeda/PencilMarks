// Gives the guided photo import's screen the model of its series, and tells
// `GuidedImportModels` when the screen is gone.

import SwiftData
import SwiftUI

/// The sheet of a series' guided photo import. The model comes from `models`, which keeps
/// one for a series for as long as it is in use, so photos are read on after the sheet
/// closes, however it closes.
struct GuidedImportHost: View {
    let models: GuidedImportModels
    let seriesID: UUID
    /// Where a new puzzle goes. An unfinished one keeps its own folder.
    let folderID: UUID?
    let onClose: () -> Void
    let onOpen: (PuzzleRecord) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var model: GuidedImportModel?

    var body: some View {
        Group {
            if let model {
                GuidedImportScreen(model: model, onClose: onClose, onOpen: onOpen, picturesInstead: Self.picturesInstead)
            } else {
                PageColor.page.ignoresSafeArea()
            }
        }
        .onAppear(perform: start)
        .onDisappear { models.closed(forSeries: seriesID) }
    }

    private func start() {
        guard model == nil else { return }
        let found = models.model(forSeries: seriesID, folderID: folderID, context: modelContext)
        // Nothing done yet: the puzzle goes where New Puzzle was started this time.
        if found.status == .open, found.work.isUntouched, found.work.folderID != folderID {
            found.change { $0.folderID = folderID }
            found.refreshSeries()
        }
        model = found
    }

    /// The app's one `GuidedImportModels`. A walk-through test gets one that reads its own pages.
    static func makeModels() -> GuidedImportModels {
        #if DEBUG
        if let models = UITestingGuided.models() { return models }
        #endif
        return GuidedImportModels()
    }

    private static var picturesInstead: ((GuidedPhotoPurpose) -> [Data])? {
        #if DEBUG
        return UITestingGuided.pictures
        #else
        return nil
        #endif
    }
}
