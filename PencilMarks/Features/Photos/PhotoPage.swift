// One photo of a series, large: its name, the photo, the others, and what can be done with it.

import SwiftData
import SwiftUI

/// The whole page. From a series' page its title and "..." are in the system's bar, and over a puzzle in a row of their own.
struct PhotoPage: View {
    let series: PhotosOfSeries
    /// The photo that shows. Another one takes its place when it is gone.
    @Binding var current: UUID
    let zoom: PhotoZoom
    /// The words of the way back, such as "Back to All Photos".
    let backTitle: String
    let onBack: () -> Void
    /// Over a puzzle, goes to the page with all photos.
    var onAllPhotos: (() -> Void)?
    /// The last photo is gone.
    let onEmpty: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.photoPictures) private var pictures
    /// What shows, and the photo it is of. It stays until the picture of the next photo is read.
    @State private var shown: (photo: SeriesPhoto, found: SeriesPhotoPictures.Found)?
    @State private var naming: NameBoxRequest?
    @State private var taking: PhotoTaking?
    /// The photo that is being drawn on.
    @State private var markingUp: SeriesPhoto?
    /// The photo whose markup the person asked to remove.
    @State private var unmarking: UUID?
    @State private var asked: Asked?
    @State private var problem: String?

    /// The photo the person asked to delete, with the question as it was asked.
    private struct Asked {
        let id: UUID
        let title: String
        let text: String
        let name: String
    }

    /// Nil only for the moment until another photo has taken the place of one that is gone.
    private var index: Int? { series.photos.index(of: current) }

    var body: some View {
        VStack(spacing: 0) {
            if let index {
                if let onAllPhotos { header(at: index, onAllPhotos) }
                if series.isFromNewerVersion { SeriesLockLine().padding(.horizontal, 16).padding(.top, 8) }
                nameRow(at: index)
                tools
                photo(at: index).frame(maxWidth: .infinity, maxHeight: .infinity)
                PhotoStrip(photos: series.photos, current: current) { current = $0 }.padding(.top, 8)
                steps(at: index)
            } else {
                Color.clear
            }
        }
        .frame(maxWidth: .infinity)
        .background(PageColor.page.ignoresSafeArea())
        .onChange(of: series.photos) { old, new in showAnother(old, new) }
        .task(id: index.map { series.photos.list[$0].pictureKey }) { await read() }
        .nameBox($naming, onDone: { _ in })
        .background {
            SeriesPhotoCamera(seriesID: series.id, taking: $taking, onTaken: showTaken)
        }
        .background { question }
        .background { markupQuestion }
        .background {
            Color.clear.fullScreenCover(item: $markingUp) { photo in MarkupScreen(photo: photo) { markingUp = nil } }
        }
        .background { ErrorAlert(message: $problem) }
        .accessibilityAction(.escape, onBack)
        .navigationTitle(index.map(series.photos.place) ?? "")
        .toolbar { if onAllPhotos == nil { ToolbarItem(placement: .primaryAction) { menu { Image(systemName: "ellipsis") } } } }
    }

    // MARK: Parts

    private func header(at index: Int, _ onAllPhotos: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Text(series.photos.place(at: index))
                .font(.title2.bold())
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Button("All Photos", action: onAllPhotos).buttonStyle(PageButtonStyle(kind: .card, isWide: false)).fixedSize()
            menu {
                Image(systemName: "ellipsis")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(PageColor.link)
                    .frame(width: 44, height: 44)
                    .background(PageColor.card, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func menu(@ViewBuilder label: () -> some View) -> some View {
        let isMarkedUp = index.map { series.photos.list[$0].isMarkedUp } == true
        return Menu {
            if isMarkedUp {
                Button("Remove Markup", systemImage: "eraser") { unmarking = current }.disabled(!series.canChange)
                Divider()
            }
            if !series.isArchived {
                Button(action: takeAgain) {
                    Text("Take Again")
                    Text("Replaces this photo")
                    Image(systemName: "camera")
                }
                .disabled(!series.canTake)
                Divider()
            }
            Button("Delete Photo", systemImage: "trash", role: .destructive, action: askToDelete).disabled(!series.canChange)
        } label: { label() }
        .accessibilityLabel("More")
    }

    private func nameRow(at index: Int) -> some View {
        let name = series.photos.list[index].name
        return HStack(spacing: 8) {
            Button { naming = NameBoxRequest(kind: .namePhoto(current, from: name)) } label: {
                HStack(spacing: 8) {
                    Text(name.isEmpty ? "Add a Name" : name)
                        .fontWeight(.semibold)
                        .foregroundStyle(name.isEmpty ? PageColor.link : Color.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if series.canChange { Image(systemName: "pencil").foregroundStyle(PageColor.link).accessibilityHidden(true) }
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!series.canChange)
            .accessibilityHint(name.isEmpty ? "" : "Changes the name")
        }
        .padding(.horizontal, 20)
    }

    /// Three buttons of one width, over the photo.
    private var tools: some View {
        HStack(spacing: 8) {
            if !series.isArchived { tool("Take Photo", symbol: "camera", isOn: series.canTake) { taking = .new } }
            tool("Markup", symbol: "pencil.tip.crop.circle", isOn: canMarkUp, markUp)
            tool(zoom.isEnlarged ? "Zoom Out" : "Zoom", symbol: zoom.isEnlarged ? "minus.magnifyingglass" : "plus.magnifyingglass",
                 isOn: isPictureShown) { zoom.toggle() }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func tool(_ title: String, symbol: String, isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(title).lineLimit(1)
            }
            .font(.system(size: 15))
            // Whole on the narrowest phone too.
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PageButtonStyle(kind: .card, isWide: false, sideRoom: 4))
        .disabled(!isOn)
        .opacity(isOn ? 1 : 0.4)
        .accessibilityLabel(title)
    }

    private var isPictureShown: Bool { if case .picture = shown?.found { true } else { false } }

    @ViewBuilder
    private func photo(at index: Int) -> some View {
        Group {
            switch shown?.found {
            case .picture(let picture): ZoomablePhoto(picture: picture, zoom: zoom, onStep: step)
            case .missing: tile("This photo isn't on this iPhone yet.")
            case .unreadable: tile("This photo can't be shown.")
            case nil: Color.clear
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel(at: index))
        .accessibilityAddTraits(.isImage)
        .accessibilityActions {
            if series.photos.list.count > 1 {
                Button("Next Photo") { step(1) }
                Button("Previous Photo") { step(-1) }
            }
            if isPictureShown { Button(zoom.isEnlarged ? "Zoom Out" : "Zoom") { zoom.toggle() } }
            if canMarkUp { Button("Markup", action: markUp) }
            if series.canTake { Button("Take Again", action: takeAgain) }
            if series.canChange { Button("Delete Photo", action: askToDelete) }
        }
    }

    private func spokenLabel(at index: Int) -> String {
        let label = series.photos.spoken(at: index)
        return switch shown?.found {
        case .missing: label + ". This photo isn't on this iPhone yet."
        case .unreadable: label + ". This photo can't be shown."
        case .picture, nil: label
        }
    }

    private func tile(_ words: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "photo").font(.largeTitle).foregroundStyle(PageColor.quietText)
            Text(words).quietText().multilineTextAlignment(.center)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PageColor.card, in: .rect(cornerRadius: Corner.field))
        .padding(.horizontal, 16)
    }

    private func steps(at index: Int) -> some View {
        HStack(spacing: 8) {
            arrow("Previous Photo", symbol: "chevron.left", by: -1)
            Button(backTitle, action: onBack).buttonStyle(PageButtonStyle(kind: .solid, sideRoom: 8))
            arrow("Next Photo", symbol: "chevron.right", by: 1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func arrow(_ title: String, symbol: String, by step: Int) -> some View {
        let next = series.photos.photo(from: current, by: step).flatMap { series.photos.index(of: $0.id) }
        return Button { self.step(step) } label: { Image(systemName: symbol).font(.system(size: 20, weight: .bold)) }
            .buttonStyle(PageButtonStyle(kind: .card, greysWhenOff: true))
            .frame(width: 72)
            .disabled(series.photos.list.count < 2)
            .accessibilityLabel(title)
            .accessibilityValue(next.map(series.photos.title) ?? "")
    }

    private var question: some View {
        Color.clear.alert(asked?.title ?? "", isPresented: Binding { asked != nil } set: { if !$0 { asked = nil } },
                          presenting: asked) { asked in
            Button("Delete Forever", role: .destructive) { delete(asked) }
            Button("Cancel", role: .cancel) {}
        } message: { Text($0.text) }
    }

    private var markupQuestion: some View {
        Color.clear.alert("Remove the markup?", isPresented: Binding { unmarking != nil } set: { if !$0 { unmarking = nil } },
                          presenting: unmarking) { id in
            Button("Remove Markup", role: .destructive) { removeMarkup(of: id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in Text("All you drew on this photo is erased. You can't undo this.") }
    }

    // MARK: Actions

    private var canMarkUp: Bool { series.canChange && isPictureShown && shown?.photo.id == current }

    private func markUp() {
        if canMarkUp, let index { markingUp = series.photos.list[index] }
    }

    private func removeMarkup(of id: UUID) {
        do {
            try PuzzleStore(context: modelContext).removeMarkup(ofPhoto: id)
            PageAnnouncement.say("Removed the markup")
        } catch {
            problem = error.localizedDescription
        }
    }

    private func step(_ step: Int) {
        if let next = series.photos.photo(from: current, by: step) { current = next.id }
    }

    private func takeAgain() { taking = .again(current) }

    /// A new photo shows in place of the one that was here.
    private func showTaken(_ id: UUID) {
        guard id != current else { return }
        current = id
        Task {
            // The camera must be gone.
            try? await Task.sleep(for: .seconds(Timing.Photos.newIsRead))
            if let index { PageAnnouncement.say("\(series.photos.title(at: index)) added") }
        }
    }

    private func askToDelete() {
        guard let index else { return }
        let question = series.photos.deleteQuestion(at: index, inSeries: series.name ?? "")
        asked = Asked(id: current, title: question.title, text: question.text, name: series.photos.title(at: index))
    }

    private func delete(_ asked: Asked) {
        do {
            try PuzzleStore(context: modelContext).deletePhoto(asked.id)
            PageAnnouncement.say("Deleted \(asked.name)")
        } catch {
            problem = error.localizedDescription
        }
    }

    /// When the photo that shows was deleted, here or on another device, the one after it shows.
    private func showAnother(_ old: SeriesPhotos, _ new: SeriesPhotos) {
        guard new.index(of: current) == nil else { return }
        if let next = new.photo(afterLosing: old.index(of: current) ?? 0) { current = next.id } else { onEmpty() }
    }

    private func read() async {
        guard let index else { return }
        let photo = series.photos.list[index]
        await pictures.follow(photo, .whole) { found in
            zoom.begin(photo)
            shown = (photo, found)
        }
    }
}
