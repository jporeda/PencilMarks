// The photos of a series as values: their order, what they are called, and the words about them.

import Foundation

/// One photo that is kept in a series, without its picture.
struct SeriesPhoto: Identifiable, Hashable, Sendable {
    let id: UUID
    /// Empty for a photo without a name. Names may repeat.
    var name: String
    /// When it was first taken, which is its place among the others.
    var takenAt: Date
    /// When the picture it has now was made. Later than `takenAt` once it was taken again or drawn on.
    var pictureDate: Date
    /// Whether the picture has markup drawn on it.
    var isMarkedUp = false

    /// How wide a photo is in the measure its markup is kept in, whatever screen it was drawn on.
    static let markupWidth = 1000.0

    /// Another one when there is another picture to show, and the same after a new name.
    var pictureKey: String { "\(id) \(pictureDate.timeIntervalSinceReferenceDate)" }
}

/// The photos of one series in the order they were taken.
struct SeriesPhotos: Hashable, Sendable {
    let list: [SeriesPhoto]

    /// Two devices can each take one at the same time; the id then decides, so both show one order.
    init(_ photos: [SeriesPhoto]) {
        list = photos.sorted { ($0.takenAt, $0.id.uuidString) < ($1.takenAt, $1.id.uuidString) }
    }

    var isEmpty: Bool { list.isEmpty }

    func index(of id: UUID?) -> Int? { list.firstIndex { $0.id == id } }

    /// The photo that a number of steps leads to, going round. Nil when `id` is not here.
    func photo(from id: UUID, by step: Int) -> SeriesPhoto? {
        index(of: id).map { list[(($0 + step) % list.count + list.count) % list.count] }
    }

    /// What to show once the photo at a place is gone: the one that followed it, or the first after the last.
    func photo(afterLosing index: Int) -> SeriesPhoto? { list.indices.contains(index) ? list[index] : list.first }

    // MARK: Words

    /// "6 photos", "1 photo", "None yet".
    var countText: String { isEmpty ? "None yet" : OrganizeWording.count(list.count, "photo") }

    /// The photo's name, or "Photo 2" by its place.
    func title(at index: Int) -> String { list[index].name.isEmpty ? "Photo \(index + 1)" : list[index].name }

    /// "1 of 6".
    func place(at index: Int) -> String { "\(index + 1) of \(list.count)" }

    /// "The Guest List, photo 1 of 6", or "Photo 2 of 6".
    func spoken(at index: Int) -> String {
        list[index].name.isEmpty ? "Photo " + place(at: index) : "\(list[index].name), photo " + place(at: index)
    }

    /// What is asked before a photo is deleted.
    func deleteQuestion(at index: Int, inSeries name: String) -> (title: String, text: String) {
        (list[index].name.isEmpty ? "Delete photo \(index + 1)?" : "Delete “\(list[index].name)”?",
         "This deletes the photo from the series \(name). You can't undo this.")
    }
}
