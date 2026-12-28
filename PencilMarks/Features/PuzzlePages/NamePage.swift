// The page about one name of a puzzle: its properties, and under them the
// clues that have the name in their words.

import SwiftUI

/// Two lists, one above the other, so both are in view at once. At the
/// largest text sizes they are one list that scrolls as a whole.
struct NamePage: View {
    let session: GridPuzzleSession
    let item: ItemRef
    var backTitle = "Back to Grid"
    let onClose: () -> Void
    /// Goes to the grid, where the clue that was tapped is open.
    let onRead: () -> Void

    @State private var editor: ListEditor?
    @State private var state: NameProperties = .noSeries
    @State private var filling: ItemProperty?
    @State private var isAddingProperties = false
    @State private var edit: ClueEdit?
    /// The heights where the properties can end with a row cut in half.
    @State private var rowMiddles: [ItemProperty.ID: CGFloat] = [:]
    @State private var propertiesHeight: CGFloat = 0
    @FocusState private var focus: ClueListField?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var name: String { session.definition.name(of: item) }

    var body: some View {
        PuzzlePageFrame(title: name, isTyping: focus != nil || filling != nil, hasReturn: true, backTitle: backTitle, onClose: onClose) {
            Group {
                if typeSize.isAccessibilitySize {
                    List {
                        Group {
                            heading("Properties")
                            properties
                            heading(cluesTitle)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        clueRows
                    }
                    .modifier(PlainClues())
                } else {
                    GeometryReader { room in halves(room.size.height) }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { DeletedClueBar(session: session) }
        }
        .onAppear(perform: load)
        .onChange(of: focus) { old, new in
            // Every change is already saved; this only closes the editor.
            if case let .editing(id, part) = old, new != old, edit?.id == id, edit?.part == part { edit = nil }
        }
        .fullScreenCover(item: $filling) { property in
            if let editor {
                PropertyFillBox(editor: editor, walk: FillWalk([name], in: editor.list),
                                note: "Changes here apply to every puzzle in \(editor.series.name).",
                                opensAt: property.id) { filling = nil }
                    .presentationBackground(.clear)
            }
        }
        // The box appears in place; a full-screen cover would slide up.
        .transaction(value: filling) { $0.disablesAnimations = true }
        .sheet(isPresented: $isAddingProperties, onDismiss: load) {
            if let editor {
                NavigationStack {
                    PropertiesPage(editor: editor)
                }
            }
        }
    }

    private func halves(_ room: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            heading("Properties").padding(.horizontal, 16)
            ScrollView {
                properties
                    .padding(.horizontal, 16)
                    .coordinateSpace(.named(Self.scrolled))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { propertiesHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicatorsFlash(onAppear: true)
            .frame(height: Self.height(of: propertiesHeight, middles: Array(rowMiddles.values), within: room / 2 - 44))
            heading(cluesTitle).padding(.horizontal, 16).padding(.top, 8)
            List { clueRows }.modifier(PlainClues())
        }
    }

    /// As high as the properties are, or as much of `most` as ends in the
    /// middle of a row, which shows there is more.
    static func height(of content: CGFloat, middles: [CGFloat], within most: CGFloat) -> CGFloat {
        content <= most ? content : middles.filter { $0 <= most }.max() ?? max(most, 0)
    }

    nonisolated private static let scrolled = "properties"

    private func heading(_ words: String) -> some View {
        Text(words)
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Properties

    @ViewBuilder private var properties: some View {
        if let text = state.text {
            VStack(alignment: .leading, spacing: 12) {
                Text(text).quietText()
                if case .empty = state {
                    Button("Add Properties") { isAddingProperties = true }
                        .buttonStyle(PageButtonStyle(kind: .soft))
                }
            }
            .pageCard()
        } else if let editor, let list = editor.list {
            VStack(alignment: .leading, spacing: 8) {
                VStack(spacing: 0) {
                    ForEach(list.properties) { property in
                        if property != list.properties.first { Divider().padding(.leading, 16) }
                        row(property, value: list.value(of: property.id, for: name))
                    }
                    let archived = list.archivedProperties(for: name, inPuzzleFrom: session.record.createdAt)
                    ForEach(archived) { property in
                        if property != archived.first || !list.properties.isEmpty { Divider().padding(.leading, 16) }
                        archivedRow(property, value: list.value(of: property.id, for: name) ?? "")
                    }
                }
                .background(PageColor.card, in: .rect(cornerRadius: 16))
                Text("Kept in the series \(editor.series.name). These are not clues.").quietText()
            }
        }
    }

    private func row(_ property: ItemProperty, value: String?) -> some View {
        let words = Text(value ?? ItemProperty.notFilledIn)
            .foregroundStyle(value == nil ? PageColor.quietText : Color.primary)
        return Button { filling = property } label: {
            HStack(spacing: 12) {
                nameAndValue(property.name, words)
                Image(systemName: "pencil").foregroundStyle(PageColor.link)
            }
            .modifier(PropertyRowFrame())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(property.name)
        .accessibilityValue(value ?? ItemProperty.notFilledIn)
        .accessibilityHint("Fills in or changes it")
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.scrolled)).midY
        } action: { rowMiddles[property.id] = $0 }
    }

    /// One archived since the puzzle was made: to read, not to change.
    private func archivedRow(_ property: ItemProperty, value: String) -> some View {
        nameAndValue("\(property.name) (archived)", Text(value))
            .modifier(PropertyRowFrame())
            .accessibilityElement(children: .combine)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.scrolled)).midY
            } action: { rowMiddles[property.id] = $0 }
    }

    /// Side by side, or one above the other when they don't fit.
    private func nameAndValue(_ name: String, _ value: Text) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                Text(name).fixedSize()
                Spacer(minLength: 0)
                value.fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                value
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Reads the name's properties from the puzzle's series.
    private func load() {
        let store = PuzzleStore(context: session.context)
        let category = session.definition.categories[item.category].name
        do {
            let series = try store.series(for: session.record)?.series()
            state = NameProperties(item: name, category: category, series: series, puzzleFrom: session.record.createdAt)
            guard let series else { return }
            editor = ListEditor(editor: SeriesEditor(context: session.context), series: series,
                                listID: series.list(named: category)?.id)
        } catch {
            state = .unreadable
        }
    }

    // MARK: Clues

    private var cluesTitle: String {
        session.clues.isEmpty ? "This puzzle has no clues yet."
            : NumberedClue.title(count: session.clues(about: item).count, about: name)
    }

    private var clueRows: some View {
        ForEach(NumberedClue.list(session.clues, onlyIDs: Set(session.clues(about: item).map(\.id)),
                                  hidingDone: false)) { entry in
            ClueListRow(session: session, entry: entry, edit: $edit, focus: $focus, onRead: {
                session.read(entry.id)
                onRead()
            }, onDelete: {
                if edit?.id == entry.id { edit = nil }
                session.deleteClue(id: entry.id)
                if let text = session.status?.text { PageAnnouncement.say(text) }
            })
        }
    }
}

/// The room around a property's row.
private struct PropertyRowFrame: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 48)
            .contentShape(.rect)
    }
}

/// The look of a list of clues on the page's own grey.
private struct PlainClues: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
    }
}
