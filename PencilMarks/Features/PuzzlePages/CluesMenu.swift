// The "..." of All Clues: the photos of the puzzle's series, and the ways to add clues and statements.

import SwiftUI

/// Three groups: what there is to look at, clues, statements. Adding is off while the puzzle can't be changed.
struct CluesMenu: View {
    let session: GridPuzzleSession
    let onPhotos: () -> Void
    let onType: (Clue.Kind) -> Void
    let onPaste: () -> Void
    let onImport: (ImportPurpose) -> Void

    var body: some View {
        SeriesPhotosReader(seriesID: session.record.seriesID) { series in
            Menu {
                button("Series Photos", series.isThere ? photosDetail(series.photos) : "This puzzle is not in a series",
                       symbol: "photo.on.rectangle", action: onPhotos)
                Divider()
                Group {
                    Button("Type Clues", systemImage: "keyboard") { onType(.clue) }
                    Button("Paste Clues", systemImage: "doc.on.clipboard", action: onPaste)
                    button("Import or Take Photo", "Reads the clues on a page", symbol: "doc.viewfinder") { onImport(.clues) }
                    Divider()
                    Button("Type Statements", systemImage: "quote.bubble") { onType(.statement) }
                    button("Import Statements", "Reads the statements on a page", symbol: "doc.viewfinder") { onImport(.statements) }
                }
                .disabled(session.lock != nil)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(PageColor.link)
                    .frame(width: 44, height: 44)
                    .background(PageColor.card, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More")
        }
    }

    private func photosDetail(_ photos: SeriesPhotos) -> String {
        photos.isEmpty ? "No photos yet" : photos.countText + " kept in the series"
    }

    /// A choice with a line under it.
    private func button(_ title: String, _ detail: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
            Text(detail)
            Image(systemName: symbol)
        }
    }
}
