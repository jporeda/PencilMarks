// All photos of a series, two in a row. Scrolling stops with a row at the top, so no name is half hidden.

import SwiftUI
import UIKit

/// The list in the room it gets. It starts with `shown` in view.
struct AllPhotosList: View {
    let photos: SeriesPhotos
    /// The photo just taken, with a line around it.
    let marked: UUID?
    /// The photo to come back to.
    let shown: UUID?
    let onOpen: (UUID) -> Void

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > 0, proxy.size.height > 0 {
                let width = PhotoCell.width(in: proxy.size.width)
                let names = PhotoCell.nameHeights(of: photos, width: width)
                let rows = PhotoRows(heights: names.map { PhotoCell.pictureHeight + PhotoCell.nameGap + $0 }, room: proxy.size.height)
                AllPhotosScroll(photos: photos, marked: marked, shown: shown, onOpen: onOpen, width: width, nameHeights: names,
                                rows: rows, room: proxy.size.height)
            }
        }
    }
}

private struct AllPhotosScroll: View {
    let photos: SeriesPhotos
    let marked: UUID?
    let shown: UUID?
    let onOpen: (UUID) -> Void
    let width: CGFloat
    let nameHeights: [CGFloat]
    let rows: PhotoRows
    let room: CGFloat

    @State private var position: ScrollPosition
    /// The rows in view.
    @State private var inView: Range<Int>
    @State private var hasAppeared = false
    @AccessibilityFocusState private var heard: UUID?

    init(photos: SeriesPhotos, marked: UUID?, shown: UUID?, onOpen: @escaping (UUID) -> Void, width: CGFloat,
         nameHeights: [CGFloat], rows: PhotoRows, room: CGFloat) {
        (self.photos, self.marked, self.shown, self.onOpen) = (photos, marked, shown, onOpen)
        (self.width, self.nameHeights, self.rows, self.room) = (width, nameHeights, rows, room)
        let row = photos.index(of: marked ?? shown).map { $0 / 2 }
        let start = row.map { rows.start(showing: $0, room: room) } ?? 0
        _position = State(initialValue: ScrollPosition(y: start))
        _inView = State(initialValue: rows.inView(at: start, room: room))
    }

    var body: some View {
        ScrollView {
            // Not lazy, as the height of every row is known; only pictures near the rows in view are read.
            VStack(alignment: .leading, spacing: PhotoRows.gap) {
                ForEach(rows.tops.indices, id: \.self) { row in
                    HStack(alignment: .top, spacing: PhotoCell.gap) {
                        ForEach(row * 2..<min(row * 2 + 2, photos.list.count), id: \.self) { index in cell(index, row: row) }
                    }
                }
            }
            .padding(.horizontal, PhotoCell.margin)
            .padding(.bottom, PhotoRows.gap + rows.roomAtEnd)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollPosition($position)
        .scrollTargetBehavior(PhotoRowStops(rows: rows))
        .onScrollGeometryChange(for: Range<Int>.self) { rows.inView(at: $0.contentOffset.y, room: $0.containerSize.height)
        } action: { inView = $1 }
        .onChange(of: marked) { _, new in bringIntoView(new) }
        .onChange(of: photos) { bringIntoView(marked) }
        .onAppear {
            // Also on the way back from the page of one photo, when this list is still where it was.
            bringIntoView(marked ?? shown, always: !hasAppeared)
            hasAppeared = true
        }
        .task(id: marked) {
            guard let marked else { return }
            try? await Task.sleep(for: .seconds(Timing.Photos.newIsRead))
            guard !Task.isCancelled, let index = photos.index(of: marked) else { return }
            heard = marked
            // Said also while the photo itself is read.
            var words = AttributedString("Photo \(index + 1) added")
            words.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(words).post()
        }
    }

    private func cell(_ index: Int, row: Int) -> some View {
        let photo = photos.list[index]
        return Button { onOpen(photo.id) } label: {
            PhotoCell(photo: photo, number: index + 1, isMarked: photo.id == marked, nameHeight: nameHeights[row],
                      isNeeded: (inView.lowerBound - 3..<inView.upperBound + 3).contains(row))
                .frame(width: width)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(photos.spoken(at: index))
        .accessibilityFocused($heard, equals: photo.id)
    }

    /// Scrolls to a photo that is out of view, once the list has it.
    private func bringIntoView(_ id: UUID?, always: Bool = false) {
        guard id != nil else { return }
        Task {
            guard let row = photos.index(of: id).map({ $0 / 2 }), rows.tops.indices.contains(row), always || !inView.contains(row) else { return }
            position.scrollTo(y: rows.start(showing: row, room: room))
        }
    }
}

/// Lets a scroll end only with a row at the top.
private struct PhotoRowStops: ScrollTargetBehavior {
    let rows: PhotoRows

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.y = rows.stop(near: target.rect.minY)
    }
}

/// The top of a page with its number, and its name underneath.
private struct PhotoCell: View {
    let photo: SeriesPhoto
    let number: Int
    let isMarked: Bool
    let nameHeight: CGFloat
    let isNeeded: Bool

    static let pictureHeight: CGFloat = 150
    static let nameGap: CGFloat = 6
    static let gap: CGFloat = 8
    static let margin: CGFloat = 16
    private static let nameSize: CGFloat = 15

    static func width(in room: CGFloat) -> CGFloat { ((room - margin * 2 - gap) / 2).rounded(.down) }

    /// The height of the names of each row: that of the longer one, and one line where there is none.
    static func nameHeights(of photos: SeriesPhotos, width: CGFloat) -> [CGFloat] {
        let font = UIFont.systemFont(ofSize: nameSize)
        let heights = photos.list.map { photo in
            // A little narrower than the column, so that the screen breaks no line sooner.
            (photo.name as NSString).boundingRect(with: CGSize(width: width - 1, height: .infinity), options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                  attributes: [.font: font], context: nil).height
        }
        return stride(from: 0, to: heights.count, by: 2).map { first in
            max(font.lineHeight, heights[first], first + 1 < heights.count ? heights[first + 1] : 0).rounded(.up) + 2
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Corner.field)
        VStack(alignment: .leading, spacing: Self.nameGap) {
            SmallPhoto(photo: photo, isNeeded: isNeeded)
                .frame(height: Self.pictureHeight)
                .overlay(alignment: .bottomLeading) {
                    Text("\(number)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(PageColor.card, in: .capsule)
                        .padding(6)
                }
                .clipShape(shape)
                .overlay { shape.strokeBorder(isMarked ? PageColor.link : PageColor.tagEdge, lineWidth: isMarked ? 3 : 1) }
            Text(photo.name)
                .font(.system(size: Self.nameSize))
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: nameHeight, maxHeight: nameHeight, alignment: .topLeading)
        }
        .contentShape(.rect)
    }
}
