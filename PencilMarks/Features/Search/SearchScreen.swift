// The Search page: one field over a list of what was found in series,
// folders, puzzles, tags, clues, names and notes.

import SwiftData
import SwiftUI

/// Searches everything, or one series. What is found opens on top of this
/// page, so Back returns to the same words, results and place in the list.
struct SearchScreen: View {
    /// Leaves the page.
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var series: [SeriesRecord]
    @Query private var folders: [FolderRecord]
    @Query private var puzzles: [PuzzleRecord]
    @Query private var tags: [TagRecord]
    @SceneStorage(SavedSetting.search) private var saved: Data?
    @State private var memory: SearchMemory
    @State private var model: SearchModel?
    @State private var requests = OrganizeRequests()
    @State private var undo: OrganizeUndo?
    @FocusState private var isTyping: Bool

    init(seriesID: UUID?, onClose: @escaping () -> Void) {
        self.onClose = onClose
        _memory = State(initialValue: SearchMemory(seriesID: seriesID))
    }

    var body: some View {
        let library = LibraryContents(series: series, folders: folders, puzzles: puzzles, tags: tags)
        let results = model?.shown?.without(goneFrom: library)
        // The field is beside the list, not an inset of it: a list that is
        // replaced by one with other results would take the keyboard with it.
        VStack(spacing: 0) {
            top(library)
            SearchResultsList(results: results, problem: model?.problem, isFaded: model?.isSlow == true,
                              memory: $memory, onHeld: { model?.isHeld = $0 }, onTouch: { isTyping = false },
                              onArchive: { archive($0) }, onSelect: { undo = nil }, requests: $requests)
        }
            .organizing($requests, undo: $undo, onDeleted: stopSelecting)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if memory.isSelecting {
                    SelectionBar(library: library, puzzleIDs: picked(in: results), onDone: { done in
                        undo = done
                        stopSelecting()
                    }, onTagged: { undo = $0 }, onDelete: { requests.deleting = .init(puzzles: picked(in: results)) })
                }
            }
            .background(PageColor.page.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar { toolbar(library, results) }
            .onAppear(perform: start)
            // A puzzle may have been changed on the way here, and archiving changes what the rows say.
            .onChange(of: library) { model?.refresh() }
            .onChange(of: memory) { old, new in remember(old, new) }
    }

    // MARK: The top, which stays in place

    private func top(_ library: LibraryContents) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SearchFieldLook(isSearching: model?.isSlow == true) {
                TextField("Search", text: $memory.text,
                          prompt: Text(typeSize.isAccessibilitySize ? SearchWording.shortPrompt : SearchWording.prompt)
                              .foregroundStyle(PageColor.quietText))
                    .focused($isTyping)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityLabel("Search")
                // Always there, so the field's text doesn't move when it comes.
                Button { memory.text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(PageColor.quietText)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .opacity(memory.text.isEmpty ? 0 : 1)
                .disabled(memory.text.isEmpty)
                .accessibilityHidden(memory.text.isEmpty)
                .accessibilityLabel("Clear")
            }
            if !library.tags.isEmpty {
                TagRow(library: library, seriesID: memory.seriesID, chosen: $memory.tagIDs, onOpen: { undo = nil }, onDone: { undo = $0 })
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(PageColor.page)
    }

    @ToolbarContentBuilder
    private func toolbar(_ library: LibraryContents, _ results: SearchResults?) -> some ToolbarContent {
        let all = Set(results?.puzzles.map(\.id) ?? [])
        let count = picked(in: results).count
        if memory.isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(count == all.count && count > 0 ? "Select None" : "Select All") {
                    memory.selected = count == all.count ? [] : all
                }
            }
        }
        ToolbarItem(placement: .principal) {
            SearchBarTitle(text: memory.isSelecting && !typeSize.isAccessibilitySize ? "\(count) selected"
                           : library.series(memory.seriesID).map { "Search in \($0.title)" } ?? "Search")
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { memory.isSelecting ? stopSelecting() : onClose() }
        }
    }

    // MARK: Searching

    /// The first time: takes up the words kept from before iOS closed the
    /// app, and puts the cursor in the field. Coming back: looks again.
    private func start() {
        if let model { return model.refresh() }
        let store = PuzzleStore(context: modelContext)
        let model = SearchModel(say: PageAnnouncement.say) { try await store.searchIndex() }
        self.model = model
        if let kept = saved.flatMap({ try? JSONDecoder().decode(SearchMemory.self, from: $0) }), kept.seriesID == memory.seriesID {
            memory = kept
        }
        model.refresh()
        model.ask(memory.query)
        isTyping = !memory.isSelecting
    }

    private func remember(_ old: SearchMemory, _ new: SearchMemory) {
        if old.query != new.query, model?.query != new.query {
            // Other words or tags: back to the groups, unless the person is selecting from the list.
            if !new.isSelecting, new.showsAll { memory.showsAll = false }
            model?.ask(new.query, isTyping: old.text != new.text)
        }
        saved = try? JSONEncoder().encode(new)
    }

    // MARK: Organizing

    /// The ticks on what the search shows.
    private func picked(in results: SearchResults?) -> Set<UUID> {
        memory.isSelecting ? memory.selected.intersection(results?.puzzles.map(\.id) ?? []) : []
    }

    private func stopSelecting() {
        memory.isSelecting = false
        memory.selected = []
    }

    private func archive(_ id: UUID) { requests.archive(.init(puzzles: [id]), in: modelContext, undo: &undo) }
}

/// The bar's title. A series' name is never cut off: it takes two lines, made smaller to fit.
private struct SearchBarTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.headline)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.5)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityAddTraits(.isHeader)
    }
}

extension SearchResults {
    /// Without what has been deleted since the search ran, so no row leads nowhere.
    func without(goneFrom library: LibraryContents) -> SearchResults {
        let puzzleIDs = Set(library.puzzles.map(\.id))
        var results = self
        results.series.removeAll { library.series($0.id) == nil }
        results.folders.removeAll { library.folder($0.id) == nil }
        results.puzzles.removeAll { !puzzleIDs.contains($0.id) }
        return results
    }
}
