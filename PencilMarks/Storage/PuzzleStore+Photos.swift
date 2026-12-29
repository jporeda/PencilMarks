// Adds, replaces, names and deletes the photos of a series. Puzzles have no part in them.

import Foundation
import SwiftData

extension PuzzleStore {
    /// The photos of a series in the order they were taken.
    func photos(inSeries id: UUID) throws -> SeriesPhotos {
        SeriesPhotos(try photoRecords(inSeries: id).map(SeriesPhoto.init))
    }

    /// How many photos these series have together.
    func photoCount(inSeries ids: Set<UUID>) throws -> Int {
        try ids.map { id in
            try context.fetchCount(FetchDescriptor<SeriesPhotoRecord>(predicate: #Predicate { $0.seriesID == id }))
        }.reduce(0, +)
    }

    /// Saves a cropped photo as the last one of a series. An archived series takes no new ones.
    @discardableResult
    func addPhoto(_ picture: Data, toSeries id: UUID, at now: Date = Date()) throws -> UUID {
        guard let series = try series(withID: id), series.archivedAt == nil else {
            throw PuzzleStoreError(message: "The series is no longer there to keep photos in.")
        }
        try checkCanChange(series)
        // Last also when the device's clock was put back since.
        let last = try photos(inSeries: id).list.last?.takenAt
        let record = SeriesPhotoRecord(seriesID: id, picture: picture, takenAt: last.map { max(now, $0.addingTimeInterval(0.001)) } ?? now)
        context.insert(record)
        try saveOrRollBack()
        return record.id
    }

    /// Gives a photo another picture. It keeps its place and its name.
    func replacePicture(ofPhoto id: UUID, with picture: Data, at now: Date = Date()) throws {
        let record = try changeablePhoto(id)
        record.picture = picture
        record.pictureDate = max(now, record.pictureDate.addingTimeInterval(0.001))
        try saveOrRollBack()
    }

    /// Names a photo. Without words it has no name.
    func renamePhoto(_ id: UUID, to name: String) throws {
        try changeablePhoto(id).name = name.trimmed
        try saveOrRollBack()
    }

    /// Deletes a photo for good. One that is gone already is passed over.
    func deletePhoto(_ id: UUID) throws {
        guard try photoRecord(id) != nil else { return }
        context.delete(try changeablePhoto(id))
        try saveOrRollBack()
    }

    /// Deletes all photos of a series, without saving.
    func deletePhotos(inSeries id: UUID) throws {
        for photo in try photoRecords(inSeries: id) { context.delete(photo) }
    }

    private func photoRecords(inSeries id: UUID) throws -> [SeriesPhotoRecord] {
        try context.fetch(FetchDescriptor<SeriesPhotoRecord>(predicate: #Predicate { $0.seriesID == id }))
    }

    private func photoRecord(_ id: UUID) throws -> SeriesPhotoRecord? {
        try context.fetch(FetchDescriptor<SeriesPhotoRecord>(predicate: #Predicate { $0.id == id })).first
    }

    /// The photo, unless it is gone or its series was saved by a newer version of the app.
    private func changeablePhoto(_ id: UUID) throws -> SeriesPhotoRecord {
        guard let record = try photoRecord(id) else { throw PuzzleStoreError(message: "The photo is no longer there.") }
        if let series = try series(withID: record.seriesID) { try checkCanChange(series) }
        return record
    }
}
