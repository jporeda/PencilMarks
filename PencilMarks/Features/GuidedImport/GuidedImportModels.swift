// Keeps one `GuidedImportModel` for each series while it is in use, so that
// reading photos goes on when its screen closes, and removes the unfinished
// puzzles of series that are gone.

import Foundation
import SwiftData

/// The guided photo imports that are open or still reading. The app has one, passed to the screens.
@MainActor
final class GuidedImportModels {
    private var models: [UUID: GuidedImportModel] = [:]
    private let root: URL
    private let reader: GuidedImportModel.Reader?

    /// `root` and `reader` are given by tests; the app keeps its files in `GuidedImportFile.root` and reads with Vision.
    init(root: URL = GuidedImportFile.root, reader: GuidedImportModel.Reader? = nil) {
        self.root = root
        self.reader = reader
    }

    /// The model of a series: the one in use, or a new one that opens what was kept.
    /// `folderID` is where a new puzzle goes; an unfinished one keeps its own.
    func model(forSeries id: UUID, folderID: UUID?, context: ModelContext) -> GuidedImportModel {
        if let model = models[id] {
            // It is in use again, so it stays when its photos are read.
            model.onIdle = nil
            return model
        }
        let file = GuidedImportFile(seriesID: id, in: root)
        let model = reader.map { GuidedImportModel(seriesID: id, folderID: folderID, context: context, file: file, reader: $0) }
            ?? GuidedImportModel(seriesID: id, folderID: folderID, context: context, file: file)
        models[id] = model
        return model
    }

    /// What there is to continue in a series, for the row that opens it: from the model in
    /// use, which may not have written its last change yet, or else from the file.
    func unfinished(forSeries id: UUID) -> GuidedImportLoad {
        if let model = models[id] { return model.status == .unreadable ? .unreadable : .work(model.work) }
        return GuidedImportFile(seriesID: id, in: root).load()
    }

    /// Throws a series' unfinished puzzle away, also one that can't be read. When that fails, the import's screen says so.
    func startOver(forSeries id: UUID, context: ModelContext) {
        model(forSeries: id, folderID: nil, context: context).startOver()
    }

    /// The screen of a series' import closed. What was done is written, and the model stays
    /// only until the photos that wait are read.
    func closed(forSeries id: UUID) {
        guard let model = models[id] else { return }
        model.keepNow()
        if model.isReading {
            model.onIdle = { [weak self, weak model] in
                model?.keepNow()
                self?.models[id] = nil
            }
        } else {
            models[id] = nil
        }
    }

    /// The app leaves the foreground: everything open is written now.
    func keepAllNow() {
        for model in models.values { model.keepNow() }
    }

    /// Removes the unfinished puzzles, with their photos, of series the store has no more:
    /// deleted here or on another device. Does nothing when the series can't be read.
    static func removeWorkOfDeletedSeries(context: ModelContext, in root: URL = GuidedImportFile.root) {
        guard GuidedImportFile.hasAny(in: root), let series = try? PuzzleStore(context: context).allSeries() else { return }
        GuidedImportFile.removeAll(except: Set(series.map(\.id)), in: root)
    }
}
