// The screen on which a person draws on a photo of a series: Cancel, Undo, Redo and Done over the page and its tools.

import SwiftData
import SwiftUI

/// Draws on one photo. Nothing is saved until Done, and the photo without markup is kept.
struct MarkupScreen: View {
    /// The photo as it was when this opened.
    let photo: SeriesPhoto
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.photoPictures) private var pictures
    @State private var model = MarkupModel()
    @State private var page: SeriesPhotoPictures.ToMarkUp?
    @State private var isUnreadable = false
    @State private var isSaving = false
    @State private var isAsking = false
    @State private var problem: String?

    var body: some View {
        VStack(spacing: 0) {
            buttons
            if let page {
                Text("Draw with one finger. Move and zoom with two.").quietText().padding(.bottom, 8)
                MarkupCanvas(page: page.page, markup: page.markup, model: model).ignoresSafeArea(edges: .bottom)
            } else if isUnreadable {
                EmptyMessageText(words: "This photo can't be drawn on. It may not be on this iPhone yet.")
            } else {
                Color.clear
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PageColor.page.ignoresSafeArea())
        .waiting(isSaving ? "Saving the markup" : page == nil && !isUnreadable ? "Opening the photo" : nil, after: Timing.Waiting.markupShows)
        .task {
            page = await pictures.toMarkUp(photo)
            isUnreadable = page == nil
        }
        .alert("Throw away what you drew?", isPresented: $isAsking) {
            Button("Throw Away", role: .destructive, action: onClose)
            Button("Keep Drawing", role: .cancel) {}
        } message: { Text("The photo stays as it was before.") }
        .background { ErrorAlert(message: $problem) }
        .accessibilityAction(.escape, cancel)
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button("Cancel", action: cancel).buttonStyle(PageButtonStyle(kind: .card, isWide: false)).fixedSize()
            Spacer(minLength: 0)
            step("Undo", symbol: "arrow.uturn.backward", isOn: model.canUndo, model.undo)
            step("Redo", symbol: "arrow.uturn.forward", isOn: model.canRedo, model.redo)
            Spacer(minLength: 0)
            Button("Done", action: done).buttonStyle(PageButtonStyle(kind: .solid, isWide: false)).fixedSize().disabled(page == nil)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func step(_ title: String, symbol: String, isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 20, weight: .semibold)).frame(width: 28) }
            .buttonStyle(PageButtonStyle(kind: .card, isWide: false, greysWhenOff: true))
            .disabled(!isOn)
            .accessibilityLabel(title)
    }

    private func cancel() {
        guard !isSaving else { return }
        if model.isChanged { isAsking = true } else { onClose() }
    }

    private func done() {
        guard let page, !isSaving else { return }
        guard model.isChanged else { return onClose() }
        isSaving = true
        let strokes = model.saved, plain = page
        Task {
            do {
                let store = PuzzleStore(context: modelContext)
                if let strokes {
                    let picture = try await Task.detached { try MarkupDrawing.picture(of: plain.page, with: strokes) }.value
                    try store.markUp(photo, with: strokes, picture: picture)
                } else {
                    // All of it was erased.
                    try store.removeMarkup(ofPhoto: photo.id)
                }
                onClose()
            } catch {
                isSaving = false
                problem = error.localizedDescription
            }
        }
    }
}

/// A few words in the middle of an otherwise empty screen.
private struct EmptyMessageText: View {
    let words: String

    var body: some View {
        Text(words).quietText().multilineTextAlignment(.center).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
