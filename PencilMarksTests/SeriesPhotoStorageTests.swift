// Tests for the photos of a series in the store: kept, replaced, named, deleted with the series only, and added to a
// store from before there were any.

import CoreGraphics
import Foundation
import ImageIO
import SwiftData
import Testing
import UniformTypeIdentifiers
@testable import PencilMarks

@MainActor
struct SeriesPhotoStorageTests {
    private let container: ModelContainer
    private let store: PuzzleStore
    private let manor: SeriesRecord

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        store = PuzzleStore(context: container.mainContext)
        manor = try store.createSeries(named: "Manor")
    }

    private func names(_ id: UUID) throws -> [String] {
        try PuzzleStore(context: ModelContext(container)).photos(inSeries: id).list.map(\.name)
    }

    /// A page of one color as a JPEG file.
    static func page(width: Int = 1200, height: Int = 1600) throws -> Data {
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 0.9, green: 0.8, blue: 0.6, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData(), image = try #require(context.makeImage())
        let file = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(file, image, nil)
        #expect(CGImageDestinationFinalize(file))
        return data as Data
    }

    @Test func aNewPhotoIsTheLastAlsoWhenTheClockWasPutBack() throws {
        let first = try store.addPhoto(Data([1]), toSeries: manor.id, at: Date(timeIntervalSince1970: 1000))
        let second = try store.addPhoto(Data([2]), toSeries: manor.id, at: Date(timeIntervalSince1970: 10))
        #expect(try store.photos(inSeries: manor.id).list.map(\.id) == [first, second])
    }

    @Test func aPhotoTakenAgainKeepsItsPlaceAndName() throws {
        let first = try store.addPhoto(Data([1]), toSeries: manor.id), second = try store.addPhoto(Data([2]), toSeries: manor.id)
        try store.renamePhoto(first, to: "  The Guest List ")
        let before = try store.photos(inSeries: manor.id).list[0]
        try store.replacePicture(ofPhoto: first, with: Data([3]))
        let after = try store.photos(inSeries: manor.id).list
        #expect(after.map(\.id) == [first, second] && after[0].name == "The Guest List")
        #expect(after[0].takenAt == before.takenAt && after[0].pictureDate > before.pictureDate)
        try store.renamePhoto(first, to: " ")
        #expect(try names(manor.id) == ["", ""])
    }

    @Test func onlyDeletingTheSeriesTakesItsPhotos() throws {
        let garden = try store.createSeries(named: "Garden")
        let puzzle = try store.createGridPuzzle(from: OrganizedLibrary.draft("One"), in: manor)
        for name in ["a", "b"] { try store.renamePhoto(try store.addPhoto(Data([1]), toSeries: manor.id), to: name) }
        try store.renamePhoto(try store.addPhoto(Data([1]), toSeries: garden.id), to: "c")

        try store.add(puzzle, to: garden)
        #expect(try names(manor.id) == ["a", "b"] && names(garden.id) == ["c"], "a puzzle that moves takes none along")
        try store.delete(puzzle)
        let undo = try #require(try store.archive(.init(series: [manor.id])))
        #expect(try names(manor.id) == ["a", "b"])
        #expect(throws: PuzzleStoreError.self) { try store.addPhoto(Data([1]), toSeries: manor.id) }
        try store.undo(undo)
        #expect(try names(manor.id) == ["a", "b"])

        #expect(try store.deleteQuestion(about: .init(series: [manor.id]))?.text.contains("its 2 photos") == true)
        try store.deleteForever(.init(series: [manor.id]))
        #expect(try names(manor.id).isEmpty && names(garden.id) == ["c"])
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SeriesPhotoRecord>()) == 1)
    }

    @Test func aSeriesFromANewerVersionKeepsItsPhotosAsTheyAre() throws {
        let photo = try store.addPhoto(Data([1]), toSeries: manor.id)
        manor.formatVersion = StoredFormat.current + 1
        try container.mainContext.save()
        #expect(throws: PuzzleStoreError.self) { try store.addPhoto(Data([1]), toSeries: manor.id) }
        #expect(throws: PuzzleStoreError.self) { try store.replacePicture(ofPhoto: photo, with: Data([2])) }
        #expect(throws: PuzzleStoreError.self) { try store.renamePhoto(photo, to: "x") }
        #expect(throws: PuzzleStoreError.self) { try store.deletePhoto(photo) }
        #expect(try names(manor.id) == [""])
    }

    @Test func aPhotoThatIsGoneIsNotChanged() throws {
        let photo = try store.addPhoto(Data([1]), toSeries: manor.id)
        try store.deletePhoto(photo)
        try store.deletePhoto(photo)
        #expect(throws: PuzzleStoreError.self) { try store.replacePicture(ofPhoto: photo, with: Data([2])) }
        #expect(throws: PuzzleStoreError.self) { try store.addPhoto(Data([1]), toSeries: UUID()) }
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SeriesPhotoRecord>()) == 0)
    }

    // MARK: Markup

    private func stored(_ id: UUID) throws -> SeriesPhotoRecord {
        try #require(try ModelContext(container).fetch(FetchDescriptor<SeriesPhotoRecord>(predicate: #Predicate { $0.id == id })).first)
    }

    @Test func markupKeepsThePhotoWithoutItUntilItIsRemoved() throws {
        let id = try store.addPhoto(Data([1]), toSeries: manor.id)
        func photo() throws -> SeriesPhoto { try #require(try store.photos(inSeries: manor.id).list.first) }
        let plain = try photo()
        #expect(!plain.isMarkedUp)
        try store.markUp(plain, with: Data([7]), picture: Data([2]))
        let once = try photo()
        #expect(once.isMarkedUp && once.pictureKey != plain.pictureKey && once.takenAt == plain.takenAt)
        try store.markUp(once, with: Data([8]), picture: Data([3]))
        var record = try stored(id)
        #expect(record.picture == Data([3]) && record.unmarkedPicture == Data([1]) && record.markup == Data([8]))
        #expect(throws: PuzzleStoreError.self, "drawn on an earlier picture") { try store.markUp(once, with: Data([9]), picture: Data([4])) }
        try store.removeMarkup(ofPhoto: id)
        try store.removeMarkup(ofPhoto: id)
        record = try stored(id)
        #expect(record.picture == Data([1]) && record.unmarkedPicture == nil && record.markup == nil && !record.isMarkedUp)
        try store.markUp(try photo(), with: Data([7]), picture: Data([2]))
        try store.replacePicture(ofPhoto: id, with: Data([5]))
        record = try stored(id)
        #expect(record.picture == Data([5]) && record.unmarkedPicture == nil && !record.isMarkedUp, "a photo taken again has none")
    }

    @Test func drawingGoesOnFromThePhotoWithoutMarkup() async throws {
        try store.addPhoto(try Self.page(), toSeries: manor.id)
        let pictures = SeriesPhotoPictures(container: container)
        var photo = try #require(try store.photos(inSeries: manor.id).list.first)
        #expect(await pictures.toMarkUp(photo)?.markup == nil)
        try store.markUp(photo, with: Data([7]), picture: try Self.page(width: 300, height: 400))
        photo = try #require(try store.photos(inSeries: manor.id).list.first)
        let found = try #require(await pictures.toMarkUp(photo))
        #expect(found.page.width == 1200 && found.markup == Data([7]))
    }

    // MARK: Pictures

    @Test func listsGetSmallPicturesAndAPhotoTakenAgainItsNewOne() async throws {
        let id = try store.addPhoto(try Self.page(), toSeries: manor.id)
        let pictures = SeriesPhotoPictures(container: container)
        func size(_ size: SeriesPhotoPictures.Size) async throws -> [Int]? {
            let photo = try #require(try store.photos(inSeries: manor.id).list.first)
            guard case let .picture(image) = await pictures.picture(of: photo, size) else { return nil }
            return [image.width, image.height]
        }
        let small = try #require(try await size(.small))
        #expect(abs(small[0] - 560) <= 1 && abs(small[1] - 747) <= 1)
        #expect(try await size(.whole) == [1200, 1600])
        try store.replacePicture(ofPhoto: id, with: try Self.page(width: 1600, height: 1200))
        #expect(try await size(.small) == [560, 420], "not the one remembered")
    }

    @Test func aPictureThatIsNotHereOrDamagedIsToldApart() async throws {
        try store.addPhoto(Data(), toSeries: manor.id)
        try store.addPhoto(Data("words".utf8), toSeries: manor.id)
        let photos = try store.photos(inSeries: manor.id).list, pictures = SeriesPhotoPictures(container: container)
        var found: [String] = []
        for photo in photos {
            switch await pictures.picture(of: photo, .small) {
            case .picture: found.append("picture")
            case .missing: found.append("missing")
            case .unreadable: found.append("unreadable")
            }
        }
        #expect(found == ["missing", "unreadable"])
    }

    // MARK: Earlier stores

    /// The record as it was before photos could be drawn on.
    enum BeforeMarkup {
        @Model
        final class SeriesPhotoRecord {
            var id: UUID = UUID()
            var seriesID: UUID = UUID()
            var name: String = ""
            var takenAt: Date = Date()
            var pictureDate: Date = Date()
            @Attribute(.externalStorage) var picture: Data = Data()

            init(seriesID: UUID, name: String, picture: Data) { (self.seriesID, self.name, self.picture) = (seriesID, name, picture) }
        }
    }

    @Test func photosFromBeforeMarkupAreKeptAndCanBeDrawnOn() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("markup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("old.store"), page = try Self.page(), seriesID: UUID
        do {
            let schema = Schema([PuzzleRecord.self, SeriesRecord.self, FolderRecord.self, TagRecord.self, BeforeMarkup.SeriesPhotoRecord.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let series = SeriesRecord(title: "Manor")
            old.mainContext.insert(series)
            old.mainContext.insert(BeforeMarkup.SeriesPhotoRecord(seriesID: series.id, name: "The Guest List", picture: page))
            try old.mainContext.save()
            seriesID = series.id
        }
        let container = try PuzzleStore.makeContainer(at: url), store = PuzzleStore(context: container.mainContext)
        let photo = try #require(try store.photos(inSeries: seriesID).list.first)
        #expect(photo.name == "The Guest List" && !photo.isMarkedUp)
        try store.markUp(photo, with: Data([7]), picture: Data([2]))
        #expect(try container.mainContext.fetch(FetchDescriptor<SeriesPhotoRecord>()).map(\.unmarkedPicture) == [page])
    }

    /// Everything a store held before there were photos is still there, and photos can be added.
    @Test func aStoreFromBeforePhotosOpensWithAllItHad() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("photos-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("old.store")
        let seriesID: UUID, puzzleID: UUID, before: LibraryContents
        do {
            let schema = Schema([PuzzleRecord.self, SeriesRecord.self, FolderRecord.self, TagRecord.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let series = SeriesRecord(title: "Manor"), folder = FolderRecord(LibraryFolder(
                id: UUID(), seriesID: series.id, title: "One", position: 0, createdAt: Date(), archivedAt: nil))
            series.listsData = try JSONEncoder().encode([SeriesList(name: "People", items: ["Ada"])])
            let puzzle = PuzzleRecord(title: "Manor 1", kind: .logicGrid)
            (puzzle.seriesID, puzzle.folderID, puzzle.notes) = (series.id, folder.id, "my notes")
            let tag = TagRecord(LibraryTag(id: UUID(), title: "Hard", createdAt: Date()))
            puzzle.tagIDs = [tag.id]
            old.mainContext.insert(series)
            old.mainContext.insert(folder)
            old.mainContext.insert(puzzle)
            old.mainContext.insert(tag)
            try old.mainContext.save()
            (seriesID, puzzleID) = (series.id, puzzle.id)
            before = LibraryContents(series: [series], folders: [folder], puzzles: [puzzle], tags: [tag])
        }
        let page = try Self.page()
        for pass in 1...2 {
            let container = try PuzzleStore.makeContainer(at: url), store = PuzzleStore(context: container.mainContext)
            #expect(try store.libraryContents() == before)
            #expect(try store.series(withID: seriesID)?.series().lists.map(\.items) == [["Ada"]])
            #expect(try container.mainContext.fetch(FetchDescriptor<PuzzleRecord>()).map(\.notes) == ["my notes"])
            #expect(before.puzzles.map(\.id) == [puzzleID])
            #expect(try store.photos(inSeries: seriesID).list.count == pass - 1)
            if pass == 1 { try store.addPhoto(page, toSeries: seriesID) }
            if pass == 2 {
                #expect(try container.mainContext.fetch(FetchDescriptor<SeriesPhotoRecord>()).map(\.picture) == [page])
            }
        }
    }
}
