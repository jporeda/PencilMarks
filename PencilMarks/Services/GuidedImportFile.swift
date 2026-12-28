// Keeps a puzzle that is being put together from photos between visits: one
// versioned JSON file for each series in Application Support, on this device
// only, and beside it the photos that are not read yet.

import Foundation

/// What `GuidedImportFile.load()` found.
enum GuidedImportLoad: Equatable, Sendable {
    /// No unfinished puzzle.
    case none
    case work(GuidedImport)
    /// A file that is damaged or was written by a newer version of the app. It stays as it is.
    case unreadable
}

/// Why unfinished work couldn't be written.
enum GuidedImportFileError: LocalizedError {
    /// The file there can't be read, so it is not written over.
    case unreadable

    var errorDescription: String? { "What was kept of this puzzle can't be read, so it was not changed." }
}

/// The unfinished puzzle of one series, as files. Layout, under `root`:
///
///     <series id>/work.json            the `GuidedImport`, with `version`
///     <series id>/Waiting/             left out of backups
///     <series id>/Waiting/<id>.photo   a photo not read yet
///     <series id>/Waiting/snippets.json  pictures of words that are asked about
///
/// A file that can't be read, or is from a newer version, is never written over: `save` works
/// only after `load()` found none or one it could read, or after `startOver(number:)`.
/// Writes are atomic, and may come from any thread; each has a number, and one with a
/// lower number than the last is passed over, so an older state never replaces a newer one.
final class GuidedImportFile: @unchecked Sendable {
    /// The version this build writes. A file with a higher one is unreadable here.
    static let version = 1

    /// Where the unfinished puzzles of every series are.
    static var root: URL { URL.applicationSupportDirectory.appending(path: "GuidedImport", directoryHint: .isDirectory) }

    let folder: URL
    private let lock = NSLock()
    private var canWrite = false
    private var lastNumber = 0
    private var lastSnippets: [String: Data]?

    private struct Saved: Codable {
        var version: Int
        var work: GuidedImport
    }

    private struct Header: Decodable {
        var version: Int
    }

    init(seriesID: UUID, in root: URL = GuidedImportFile.root) {
        folder = root.appending(path: seriesID.uuidString, directoryHint: .isDirectory)
    }

    private var file: URL { folder.appending(path: "work.json") }
    private var waiting: URL { folder.appending(path: "Waiting", directoryHint: .isDirectory) }
    private var snippets: URL { waiting.appending(path: "snippets.json") }

    // MARK: The puzzle

    /// Reads what is kept. Pictures of words that are gone, as after a restore from a backup, are just missing.
    func load() -> GuidedImportLoad {
        lock.withLock {
            guard FileManager.default.fileExists(atPath: file.path) else {
                canWrite = true
                return .none
            }
            let decoder = JSONDecoder()
            guard let data = try? Data(contentsOf: file), let header = try? decoder.decode(Header.self, from: data),
                  header.version <= Self.version, var work = try? decoder.decode(Saved.self, from: data).work else {
                canWrite = false
                return .unreadable
            }
            let pictures = (try? Data(contentsOf: snippets)).flatMap { try? decoder.decode([String: Data].self, from: $0) } ?? [:]
            work.restore(snippets: pictures)
            lastSnippets = pictures
            canWrite = true
            return .work(work)
        }
    }

    /// Writes the puzzle in place of what is kept. `number` rises with each change.
    func save(_ work: GuidedImport, number: Int) throws {
        try lock.withLock {
            guard canWrite else { throw GuidedImportFileError.unreadable }
            guard number > lastNumber else { return }
            let (plain, pictures) = work.withoutSnippets
            if pictures != lastSnippets {
                if pictures.isEmpty {
                    try? FileManager.default.removeItem(at: snippets)
                } else {
                    try makeWaitingFolder()
                    try JSONEncoder().encode(pictures).write(to: snippets, options: .atomic)
                }
                lastSnippets = pictures
            }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(Saved(version: Self.version, work: plain)).write(to: file, options: .atomic)
            lastNumber = number
        }
    }

    /// Removes the puzzle, the photos and the pictures of words, readable or not. A write
    /// with `number` or a lower one that arrives later is passed over.
    func startOver(number: Int) throws {
        try lock.withLock {
            if FileManager.default.fileExists(atPath: folder.path) { try FileManager.default.removeItem(at: folder) }
            lastNumber = max(lastNumber, number)
            lastSnippets = nil
            canWrite = true
        }
    }

    // MARK: Photos

    /// Keeps a photo until it is read.
    func addPhoto(_ data: Data, id: UUID) throws {
        try lock.withLock {
            try makeWaitingFolder()
            try data.write(to: photoFile(id), options: .atomic)
        }
    }

    func photo(_ id: UUID) -> Data? { try? Data(contentsOf: photoFile(id)) }

    func removePhoto(_ id: UUID) { try? FileManager.default.removeItem(at: photoFile(id)) }

    /// The photos that are kept.
    func photoIDs() -> [UUID] {
        let files = (try? FileManager.default.contentsOfDirectory(at: waiting, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "photo" }.compactMap { UUID(uuidString: $0.deletingPathExtension().lastPathComponent) }
    }

    private func photoFile(_ id: UUID) -> URL { waiting.appending(path: id.uuidString + ".photo") }

    /// Photos and pictures of words are not for backups: they go once they are read and checked.
    private func makeWaitingFolder() throws {
        var folder = waiting
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
    }

    // MARK: Series that are gone

    /// Removes the unfinished puzzles of every series but these. A folder that isn't named for a series is left.
    static func removeAll(except series: Set<UUID>, in root: URL = GuidedImportFile.root) {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for folder in folders {
            guard let id = UUID(uuidString: folder.lastPathComponent), !series.contains(id) else { continue }
            try? FileManager.default.removeItem(at: folder)
        }
    }

    /// Whether any series has something kept, so nothing more is looked up when none has.
    static func hasAny(in root: URL = GuidedImportFile.root) -> Bool {
        !((try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []).isEmpty
    }
}
