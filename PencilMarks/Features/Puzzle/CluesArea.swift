// What is under the grid when there is room for a list: the tabs, the
// button to a clue left behind, and the clues in number order.

import SwiftUI

/// The tabs under the grid and what each shows.
struct CluesArea: View {
    let session: GridPuzzleSession
    @Binding var tab: PuzzleTab
    @Binding var page: PuzzlePage?

    @State private var hidesDone = false
    @State private var isPasteEmpty = false
    /// The room under the tabs, and what the clue being read and the row above the clues take of it.
    @State private var room: CGFloat = 0
    @State private var readingHeight: CGFloat = 0
    @State private var shortcutsHeight: CGFloat = PuzzleRoom.row

    var body: some View {
        VStack(spacing: 0) {
            tabs.frame(height: PuzzleRoom.row)
            Group {
                switch tab {
                case .clues where session.clues.isEmpty:
                    CluesEmptyView(onType: { page = .typeClues },
                                   onPaste: { isPasteEmpty = !CluePaste.add(to: session) })
                case .clues:
                    VStack(spacing: 0) {
                        if Self.showsShortcuts(room: room, shortcuts: shortcutsHeight, clue: readingHeight) {
                            shortcuts
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shortcutsHeight = $0 }
                        }
                        PuzzleClueList(session: session, hidesDone: hidesDone, readingHeight: $readingHeight)
                    }
                    .frame(maxHeight: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
                case .matches: MatchesTable(session: session, onOpen: {})
                case .notes: NotesEditor(session: session)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .nothingToPasteAlert(isPresented: $isPasteEmpty)
    }

    /// The row above the clues gives way when the clue being read would be cut otherwise.
    static func showsShortcuts(room: CGFloat, shortcuts: CGFloat, clue: CGFloat) -> Bool {
        clue + shortcuts <= room
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            ForEach(PuzzleTab.allCases, id: \.self) { item in
                Button { tab = item } label: {
                    Text(item.rawValue)
                        .fixedSize()
                        .foregroundStyle(tab == item ? Color.white : PageColor.link)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(tab == item ? PageColor.solid : .clear, in: Capsule())
                        .frame(height: PuzzleRoom.row)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
            Spacer(minLength: 2)
            Button { page = .allClues(.clues) } label: {
                Text("All Clues")
                    .fixedSize()
                    .foregroundStyle(PageColor.link)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(PageColor.card, in: Capsule())
                    .frame(height: PuzzleRoom.row)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .font(.subheadline.weight(.semibold))
        // Larger, the four don't fit side by side.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 10)
    }

    /// "Go to Clue 4" and "Hide Done Clues (5)", when there is something to say.
    @ViewBuilder
    private var shortcuts: some View {
        let shortcut = session.clueShortcut
        let done = session.doneClueCount
        if shortcut != nil || done > 0 {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { shortcutButtons(shortcut, done: done, hasSpacer: true) }
                VStack(alignment: .leading, spacing: 0) { shortcutButtons(shortcut, done: done, hasSpacer: false) }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.tertiarySystemFill))
        }
    }

    @ViewBuilder
    private func shortcutButtons(_ shortcut: ClueShortcut?, done: Int, hasSpacer: Bool) -> some View {
        if let shortcut {
            ClueRowButton(title: shortcut.title) { session.read(shortcut.clueID) }
        }
        if hasSpacer { Spacer(minLength: 0) }
        if done > 0 {
            ClueRowButton(title: "\(hidesDone ? "Show" : "Hide") Done Clues (\(done))") { hidesDone.toggle() }
        }
    }
}

/// Blue words in the row above the clues.
struct ClueRowButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .fixedSize()
                .foregroundStyle(PageColor.link)
                .frame(minHeight: PuzzleRoom.row)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The clues in number order, kept at the one being read.
struct PuzzleClueList: View {
    let session: GridPuzzleSession
    let hidesDone: Bool
    /// How high the clue being read is with its buttons.
    @Binding var readingHeight: CGFloat

    @State private var room: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let reading = session.place.clueID
        ScrollViewReader { scroller in
            ScrollView {
                // Not lazy: scrolling to a clue needs every row's real height.
                VStack(spacing: 0) {
                    ForEach(Array(session.clues.enumerated()), id: \.element.id) { index, clue in
                        // The clue being read stays, or ticking it would lose the place.
                        if !hidesDone || clue.state != .done || clue.id == reading {
                            VStack(spacing: 0) {
                                PuzzleClueRow(session: session, clue: clue, number: index + 1,
                                              isReading: clue.id == reading)
                                    .equatable()
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                                        if clue.id == reading { readingHeight = height }
                                    }
                                Divider()
                            }
                            .id(clue.id)
                        }
                    }
                }
            }
            .background(PageColor.card)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
            .onAppear { scroller.scrollTo(reading, anchor: anchor) }
            .onChange(of: reading) { _, now in
                withAnimation(reduceMotion ? nil : .default) { scroller.scrollTo(now, anchor: anchor) }
            }
            // The clue grows when it is read, and the room when the row above gives way.
            .onChange(of: [readingHeight, room]) { scroller.scrollTo(reading, anchor: anchor) }
            .onChange(of: hidesDone) { scroller.scrollTo(reading, anchor: anchor) }
        }
    }

    /// In the middle, or from its first line when it is higher than the room.
    private var anchor: UnitPoint { readingHeight < room ? .center : .top }
}

/// One clue: small, or large and yellow with its buttons while it is read.
struct PuzzleClueRow: View, Equatable {
    let session: GridPuzzleSession
    let clue: Clue
    let number: Int
    let isReading: Bool

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.clue == rhs.clue && lhs.number == rhs.number && lhs.isReading == rhs.isReading
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 0) {
                ClueCircle(session: session, clue: clue, number: number)
                Button { session.read(clue.id) } label: { words }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clue \(number): \(clue.text)")
                    .accessibilityValue(isReading ? "\(clue.state.word), being read" : clue.state.word)
                    .accessibilityHint("Opens its section of the grid")
            }
            if isReading { buttons.padding(.bottom, 10) }
        }
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isReading ? PageColor.reading : .clear)
        .overlay(alignment: .leading) {
            if isReading { PageColor.readingEdge.frame(width: 4) }
        }
    }

    private var buttons: some View {
        VStack(alignment: .leading, spacing: 8) {
            if session.hasSeveralSections(clue) {
                CluePairButtons(session: session, clue: clue).padding(.leading, 14)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ClueStateButtons(session: session, clue: clue, kind: .white) }.fixedSize()
                VStack(alignment: .leading, spacing: 8) { ClueStateButtons(session: session, clue: clue, kind: .white) }
            }
            .font(.subheadline)
            .padding(.leading, 48)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(number). \(clue.text)")
                .font(isReading ? .title3.weight(.semibold) : .body)
                .foregroundStyle(clue.state == .done && !isReading ? PageColor.quietText : .primary)
            if clue.state == .partlyDone {
                Text(clue.state.word).font(.subheadline.weight(.semibold)).foregroundStyle(PageColor.quietText)
            }
            if !clue.note.isEmpty {
                Label(clue.note, systemImage: "note.text").font(.subheadline).foregroundStyle(PageColor.quietText)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// The circle beside a clue: empty, half filled or ticked. A tap makes the
/// clue done, or not done again.
struct ClueCircle: View {
    let session: GridPuzzleSession
    let clue: Clue
    let number: Int
    /// Shows the word Done under the circle.
    var isLabelled = false

    var body: some View {
        Button {
            session.setClueState(clue.state == .done ? .notDone : .done, id: clue.id)
        } label: {
            VStack(spacing: 2) {
                ClueStateSymbol(state: clue.state).font(.title2)
                if isLabelled {
                    Text("Done").font(.subheadline.weight(.semibold)).foregroundStyle(PageColor.link)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.top, 9)
            .frame(width: isLabelled ? 60 : 48)
            .frame(minHeight: 44, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clue \(number) done")
        .accessibilityValue(clue.state.word)
        .accessibilityAddTraits(clue.state == .done ? .isSelected : [])
    }
}
