// The page about one name of a puzzle: its properties, and under them the
// clues that have the name in their words.

import SwiftUI

/// Two lists, one above the other, so both are in view at once. At the
/// largest text sizes they are one list that scrolls as a whole.
struct NamePage: View {
    let session: GridPuzzleSession
    let item: ItemRef
    var backTitle = "Back to Grid"
    /// Opens the item to change it, at one of its values or at its name.
    let onEdit: (ItemProperty.ID?) -> Void
    let onClose: () -> Void
    /// Goes to the grid, where the clue that was tapped is open.
    let onRead: () -> Void

    @State private var series: PuzzleSeries?
    @State private var isUnreadable = false
    @State private var edit: ClueEdit?
    /// The heights where the properties can end with a row cut in half.
    @State private var rowMiddles: [ItemProperty.ID: CGFloat] = [:]
    @State private var propertiesHeight: CGFloat = 0
    @FocusState private var focus: ClueListField?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var name: String { session.definition.name(of: item) }

    var body: some View {
        PuzzlePageFrame(title: name, isTyping: focus != nil, hasReturn: true, backTitle: backTitle, onClose: onClose) {
            Group {
                if typeSize.isAccessibilitySize {
                    List {
                        Group {
                            propertiesHeading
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
    }

    private func halves(_ room: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            propertiesHeading.padding(.horizontal, 16)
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

    private var propertiesHeading: some View {
        HStack {
            heading("Properties")
            Button("Edit Item", systemImage: "pencil") { onEdit(nil) }
                .foregroundStyle(PageColor.link)
                .frame(minHeight: 44)
                .fixedSize()
                .changesPuzzle(session)
        }
    }

    @ViewBuilder private var properties: some View {
        let state = isUnreadable ? .unreadable : session.properties(of: item, in: series)
        if let text = state.text {
            Text(text).quietText().pageCard()
        } else {
            let list = session.list(ofCategory: item.category, in: series)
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
                Text("Changes stay in this puzzle. These are not clues.").quietText()
            }
        }
    }

    private func row(_ property: ItemProperty, value: String?) -> some View {
        let words = Text(value ?? ItemProperty.notFilledIn)
            .foregroundStyle(value == nil ? PageColor.quietText : Color.primary)
        return Button { onEdit(property.id) } label: {
            HStack(spacing: 12) {
                nameAndValue(property.name, words)
                Image(systemName: "pencil").foregroundStyle(PageColor.link)
            }
            .modifier(PropertyRowFrame())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(property.name)
        .accessibilityValue(value ?? ItemProperty.notFilledIn)
        .changesPuzzle(session)
        .accessibilityHint("Fills in or changes it in this puzzle")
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

    private func load() {
        do { series = try session.readSeries() } catch { isUnreadable = true }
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
