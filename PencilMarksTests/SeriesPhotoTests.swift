// Tests for the words and the order of a series' photos, and for where scrolling stops among them.

import CoreGraphics
import Foundation
@testable import PencilMarks
import Testing

struct SeriesPhotoTests {
    private static func photo(_ name: String, _ time: Double) -> SeriesPhoto {
        let date = Date(timeIntervalSince1970: time)
        return SeriesPhoto(id: UUID(), name: name, takenAt: date, pictureDate: date)
    }

    private let photos = SeriesPhotos([photo("Rooms", 3), photo("The Guest List", 1), photo("", 2)])

    @Test func photosAreInTheOrderTaken() {
        #expect(photos.list.map(\.name) == ["The Guest List", "", "Rooms"])
        let twins = [Self.photo("A", 5), Self.photo("B", 5)]
        #expect(SeriesPhotos(twins) == SeriesPhotos(twins.reversed()), "the same on every device")
    }

    @Test func aPhotoWithoutANameIsCalledByItsPlace() {
        #expect((0..<3).map(photos.title) == ["The Guest List", "Photo 2", "Rooms"])
        #expect((0..<2).map(photos.spoken) == ["The Guest List, photo 1 of 3", "Photo 2 of 3"])
        #expect(photos.deleteQuestion(at: 0, inSeries: "Manor").title == "Delete “The Guest List”?")
        let second = photos.deleteQuestion(at: 1, inSeries: "Manor")
        #expect(second.title == "Delete photo 2?")
        #expect(second.text == "This deletes the photo from the series Manor. You can't undo this.")
        #expect(photos.countText == "3 photos")
        #expect(SeriesPhotos([photos.list[0]]).countText == "1 photo" && SeriesPhotos([]).countText == "None yet")
    }

    @Test func theArrowsGoRound() {
        let list = photos.list
        #expect(photos.photo(from: list[2].id, by: 1) == list[0])
        #expect(photos.photo(from: list[0].id, by: -1) == list[2])
        #expect(photos.photo(from: UUID(), by: 1) == nil)
        #expect(SeriesPhotos([list[0]]).photo(from: list[0].id, by: 1) == list[0])
    }

    @Test func theNextPhotoShowsAfterOneIsDeleted() {
        let list = photos.list
        #expect(SeriesPhotos([list[0], list[2]]).photo(afterLosing: 1) == list[2])
        #expect(SeriesPhotos([list[0], list[1]]).photo(afterLosing: 2) == list[0], "after the last one the first")
        #expect(SeriesPhotos([]).photo(afterLosing: 0) == nil)
    }

    @Test(arguments: [0, 1, 2, 3, 4, 15, 50], [240, 300, 552, 640] as [CGFloat])
    func scrollingEndsWithARowAtTheTop(count: Int, room: CGFloat) {
        // Some names take two or three lines.
        let heights = (0..<count).map { 174 + CGFloat($0 % 3) * 18 }
        let rows = PhotoRows(heights: heights, room: room)
        let content = heights.reduce(0, +) + PhotoRows.gap * CGFloat(count) + rows.roomAtEnd
        let end = max(0, content - room)
        #expect(end == 0 || rows.tops.contains { abs($0 - end) < 0.01 }, "\(rows) ends at \(end)")
        #expect(rows.roomAtEnd < room)
        for offset in stride(from: 0, through: end, by: 37) {
            let stop = rows.stop(near: offset)
            #expect(stop <= end + 0.01 && (count == 0 || rows.tops.contains(stop)))
        }
    }

    @Test func aPhotoToComeBackToIsInView() {
        let rows = PhotoRows(heights: Array(repeating: 176, count: 15), room: 552)
        #expect(rows.start(showing: 1, room: 552) == 0)
        for row in 0..<15 {
            #expect(rows.inView(at: rows.start(showing: row, room: 552), room: 552).contains(row), "row \(row)")
        }
    }

    @Test func theQuestionBeforeDeletingASeriesCountsItsPhotos() {
        let manor = LibrarySeries(id: UUID(), title: "Manor", createdAt: Date(), archivedAt: nil)
        let garden = LibrarySeries(id: UUID(), title: "Garden", createdAt: Date(), archivedAt: nil)
        let library = LibraryContents(series: [manor, garden], folders: [], puzzles: [])
        func text(_ ids: Set<UUID>, photos: Int) -> String? {
            DeleteQuestion(about: LibrarySelection(series: ids), in: library, categoryCount: 3, photoCount: photos)?.text
        }
        #expect(text([manor.id], photos: 6)?.hasPrefix("This deletes the series, its 3 categories and its 6 photos. ") == true)
        #expect(text([manor.id], photos: 1)?.contains("and its 1 photo.") == true)
        #expect(text([manor.id, garden.id], photos: 6)?.contains(" Their 6 photos go too. ") == true)
        #expect(text([manor.id], photos: 0)?.contains("photo") == false)
    }
}
