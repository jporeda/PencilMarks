// The saved form of one photo that belongs to a series.

import Foundation
import SwiftData

/// One photo of a page, kept with a series to look at while solving. It points at the series by its id, as a puzzle
/// does. All editing goes through `PuzzleStore`.
@Model
final class SeriesPhotoRecord {
    var id: UUID = UUID()
    var seriesID: UUID = UUID()
    /// Empty for a photo without a name.
    var name: String = ""
    /// When it was first taken, which is its place among the others.
    var takenAt: Date = Date()
    /// When the picture it has now was taken, or last drawn on.
    var pictureDate: Date = Date()
    /// The cropped page as a JPEG file, in a file of its own beside the store. Empty while iCloud has not brought it
    /// yet. Lists read it through `SeriesPhotoPictures`, away from the main thread.
    @Attribute(.externalStorage) var picture: Data = Data()
    /// Whether `picture` has markup on it. Read instead of the two below, which are files of their own.
    var isMarkedUp: Bool = false
    /// The picture without its markup, while it has any.
    @Attribute(.externalStorage) var unmarkedPicture: Data?
    /// The strokes of the markup, to change or erase them later: a PencilKit drawing on a page `SeriesPhoto.markupWidth` wide.
    @Attribute(.externalStorage) var markup: Data?

    init(seriesID: UUID, picture: Data, takenAt: Date) {
        self.seriesID = seriesID
        self.picture = picture
        self.takenAt = takenAt
        pictureDate = takenAt
    }
}

extension SeriesPhoto {
    init(_ record: SeriesPhotoRecord) {
        self.init(id: record.id, name: record.name, takenAt: record.takenAt, pictureDate: record.pictureDate,
                  isMarkedUp: record.isMarkedUp)
    }
}
