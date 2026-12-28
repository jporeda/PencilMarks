// The box at the top of the puzzle screen: the clue being read, the matches
// so far, or the notes. The buttons at the bottom choose which.

import SwiftUI

/// Shows one part of what is not the grid.
struct ClueBox: View {
    let session: GridPuzzleSession
    let tab: PuzzleTab
    @Binding var page: PuzzlePage?

    @State private var isPasteEmpty = false

    var body: some View {
        Group {
            switch tab {
            case .clues where session.clues.isEmpty:
                CluesEmptyView(onType: { page = .typeClues },
                               onPaste: { isPasteEmpty = !CluePaste.add(to: session) }, isLocked: session.lock != nil)
            case .clues:
                if let index = session.clues.firstIndex(where: { $0.id == session.place.clueID }) {
                    OneClue(session: session, clue: session.clues[index], number: index + 1,
                            onAllClues: { page = .allClues(.clues) })
                } else {
                    AllCluesDone(onAllClues: { page = .allClues(.clues) })
                }
            case .matches: MatchesTable(session: session, onOpen: {})
            case .notes:
                // The editor's own margins are for a page; here it fills the box.
                NotesEditor(session: session).padding([.horizontal, .bottom], -16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(.rect(cornerRadius: 16))
        .nothingToPasteAlert(isPresented: $isPasteEmpty)
    }
}

/// The sizes of the clue box, for drawing it and for leaving room for it.
enum ClueBoxMetrics {
    /// Every button in the box is at least this high and wide.
    static let button: CGFloat = 44
    /// The space above the clue's words, and the little under them.
    static let aroundWords: CGFloat = 7
    static let underWords: CGFloat = 2
    /// The least height: two whole lines of the clue, and the row of buttons under it.
    static func least(line: CGFloat) -> CGFloat { (aroundWords + line * 2 + button).rounded(.up) + 1 }
    /// What the clue has over the least before the section bar grows.
    static let spare: CGFloat = 16
    /// The room that shows a clue about three sections with its buttons, where there is that much.
    static let usual: CGFloat = 150
    /// The most room the squares are made smaller for. A larger clue gets more only where it is free.
    static let most: CGFloat = 225
    /// The empty space at the end of what scrolls, which is nothing to read.
    static func blankEnd(isWords: Bool) -> CGFloat { isWords ? underWords + 2 : 2 }
    static let circle: CGFloat = 48
    static let trailing: CGFloat = 12
    static let aroundPairs: CGFloat = 10
    /// The space under the pair buttons.
    static let underPairs: CGFloat = 4

    /// The room for words that go on past it: whole lines only, so that none is cut in half.
    static func wholeLines(in height: CGFloat, textScale: CGFloat) -> CGFloat {
        let line = BoardFonts.measurer(size: 17 * textScale).lineHeight
        return aroundWords + max(1, ((height - aroundWords) / line).rounded(.down)) * line
    }

    /// Where the pair buttons are.
    enum Pairs { case below, sliding, withWords }

    /// Under the clue and always in view where two lines of the clue stay over them: in
    /// all their rows, or else in one that slides. Or else they scroll with the words.
    static func pairs(_ titles: [String], in size: CGSize, textScale: CGFloat) -> Pairs {
        let pairs = CluePairButtons.Arrangement(titles: titles, width: size.width - aroundPairs * 2, textScale: textScale)
        let free = size.height - least(line: BoardFonts.measurer(size: 17 * textScale).lineHeight) - underPairs
        if free >= pairs.height { return .below }
        // One line of a name in a button of the least height.
        return free >= max(48, 18 * textScale) ? .sliding : .withWords
    }
}

/// What stands in the place of the clue when every one is done.
private struct AllCluesDone: View {
    let onAllClues: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label("Every clue is done.", systemImage: "checkmark.circle.fill")
                .padding(.horizontal, ClueBoxMetrics.trailing)
                .frame(maxHeight: .infinity)
            HStack {
                Spacer(minLength: 0)
                AllCluesButton(action: onAllClues)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(PageColor.card)
    }
}

/// Goes to the page with every clue, done or not.
private struct AllCluesButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("All Clues")
                .font(.subheadline.weight(.semibold))
                .fixedSize()
                .foregroundStyle(PageColor.link)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(PageColor.soft, in: .rect(cornerRadius: 12))
                .frame(height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, 6)
    }
}

/// One clue with its circle, the arrows to the clues beside it and the way to all of them.
private struct OneClue: View {
    let session: GridPuzzleSession
    let clue: Clue
    let number: Int
    let onAllClues: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var roomHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @State private var pairsHeight: CGFloat = 0
    /// The end of the clue was asked for with the arrow at the left.
    @State private var isAtEnd = false

    private enum Part { case start, end }

    var body: some View {
        GeometryReader { proxy in
            let hasPairs = session.hasSeveralSections(clue)
            let pairs = ClueBoxMetrics.pairs(
                session.places(in: clue).map(\.title), in: proxy.size, textScale: PuzzleText.scale(typeSize))
            let pairsAreBelow = hasPairs && pairs != .withWords
            let blankEnd = ClueBoxMetrics.blankEnd(isWords: !hasPairs || pairsAreBelow)
            let free = proxy.size.height - ClueBoxMetrics.button - (pairsAreBelow ? pairsHeight + ClueBoxMetrics.underPairs : 0)
            ScrollViewReader { scroller in
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 0) {
                        if clue.kind == .statement {
                            StatementSymbol()
                                .font(.body)
                                .offset(y: -4)
                                .frame(width: ClueBoxMetrics.circle, height: ClueBoxMetrics.button)
                        } else {
                            ClueCircle(session: session, clue: clue, number: number)
                        }
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                words.id(Part.start)
                                if hasPairs, !pairsAreBelow {
                                    CluePairButtons(session: session, clue: clue, width: proxy.size.width
                                                    - ClueBoxMetrics.circle - ClueBoxMetrics.trailing)
                                        .padding(.top, 8)
                                }
                                Color.clear.frame(height: 1).id(Part.end)
                            }
                            .padding(.trailing, ClueBoxMetrics.trailing)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                        }
                        .frame(maxHeight: contentHeight - blankEnd > free
                               ? ClueBoxMetrics.wholeLines(in: free, textScale: PuzzleText.scale(typeSize)) : .infinity)
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicatorsFlash(onAppear: true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { roomHeight = $0 }
                        // A new clue starts at its first line.
                        .id(clue.id)
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                    if pairsAreBelow {
                        CluePairButtons(session: session, clue: clue,
                                        width: proxy.size.width - ClueBoxMetrics.aroundPairs * 2, slides: pairs == .sliding)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pairsHeight = $0 }
                            .padding(.horizontal, ClueBoxMetrics.aroundPairs)
                            .padding(.bottom, ClueBoxMetrics.underPairs)
                    }
                    HStack(spacing: 0) {
                        let goesOn = contentHeight - blankEnd > roomHeight
                        if goesOn { rest(scroller) }
                        if clue.kind == .statement {
                            StatementButtons(session: session, statement: clue, number: number, aroundWords: 8)
                                .padding(.leading, goesOn ? 0 : ClueBoxMetrics.trailing)
                        }
                        Spacer(minLength: 0)
                        ways
                    }
                }
            }
        }
        .background(PageColor.card)
        .onChange(of: clue.id) { isAtEnd = false }
    }

    /// Shows that the clue goes on, and scrolls to its end or back.
    private func rest(_ scroller: ScrollViewProxy) -> some View {
        Button {
            isAtEnd.toggle()
            withAnimation { scroller.scrollTo(isAtEnd ? Part.end : Part.start, anchor: isAtEnd ? .bottom : .top) }
        } label: {
            Image(systemName: isAtEnd ? "chevron.up" : "chevron.down")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(PageColor.link)
                .frame(width: ClueBoxMetrics.circle, height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isAtEnd ? "Start of the \(clue.kind.name)" : "Rest of the \(clue.kind.name)")
    }

    /// "3/5" and the clue. A tap goes back to its section of the grid.
    private var words: some View {
        Button { session.read(clue.id) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(Text("\(number)/\(session.clues.count)").bold())  \(clue.shownText)")
                if !clue.note.isEmpty {
                    Label(clue.note, systemImage: "note.text").font(.subheadline).foregroundStyle(PageColor.quietText)
                }
            }
            .font(.body)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, ClueBoxMetrics.aroundWords)
            .padding(.bottom, ClueBoxMetrics.underWords)
            .frame(maxWidth: .infinity, minHeight: ClueBoxMetrics.button, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(clue.kind.name) \(number) of \(session.clues.count): \(clue.text)")
        .accessibilityValue([clue.stateWord, clue.note].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Opens its section of the grid")
    }

    /// The ways to other clues, at the right for the thumb.
    @ViewBuilder
    private var ways: some View {
        AllCluesButton(action: onAllClues)
        arrow("Previous Clue", symbol: "chevron.left", step: -1, isPossible: session.openClue(by: -1) != nil)
        arrow("Next Clue", symbol: "chevron.right", step: 1, isPossible: session.openClue(by: 1) != nil)
    }

    private func arrow(_ label: String, symbol: String, step: Int, isPossible: Bool) -> some View {
        Button { session.stepClue(by: step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isPossible ? PageColor.link : PageColor.quietText)
                .frame(width: 52, height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isPossible)
        .accessibilityLabel(label)
    }
}

/// The circle beside a clue, empty or ticked. A tap makes the clue done, or
/// not done again.
private struct ClueCircle: View {
    let session: GridPuzzleSession
    let clue: Clue
    let number: Int

    var body: some View {
        Button {
            session.setClueState(clue.state == .done ? .notDone : .done, id: clue.id)
        } label: {
            ClueStateSymbol(state: clue.state.shown)
                .font(.title2)
                // Level with the first line.
                .offset(y: -4)
                .frame(width: ClueBoxMetrics.circle, height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .changesPuzzle(session)
        .accessibilityLabel("Clue \(number) done")
        .accessibilityValue(clue.state.shown.word)
        .accessibilityAddTraits(clue.state == .done ? .isSelected : [])
    }
}
