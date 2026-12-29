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
                    AllCluesDone(session: session, onAllClues: { page = .allClues(.clues) })
                }
            case .matches: MatchesTable(session: session, onOpen: {})
            case .notes:
                // The editor's own margins are for a page; here it fills the box.
                NotesEditor(session: session).padding([.horizontal, .bottom], -16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(.rect(cornerRadius: Corner.clueBox))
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
    /// The room for a puzzle without clues.
    static let usual: CGFloat = 150
    /// The most room the squares are made smaller for. A larger clue gets more only where it is free.
    static let most: CGFloat = 225
    static let circle: CGFloat = 48
    /// The space at each side of the words.
    static let beside: CGFloat = 12

    /// The room for words that go on past it: whole lines only, so that none is cut in half.
    static func wholeLines(in height: CGFloat, textScale: CGFloat) -> CGFloat {
        let line = BoardFonts.measurer(size: 17 * textScale).lineHeight
        return aroundWords + max(1, ((height - aroundWords) / line).rounded(.down)) * line
    }
}

/// What stands in the place of the clue when every one is done.
private struct AllCluesDone: View {
    let session: GridPuzzleSession
    let onAllClues: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label("Every clue is done.", systemImage: "checkmark.circle.fill")
                .padding(.horizontal, ClueBoxMetrics.beside)
                .padding(.top, ClueBoxMetrics.aroundWords)
                .frame(maxHeight: .infinity, alignment: .top)
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ClueWays(session: session, onAllClues: onAllClues)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(PageColor.card)
    }
}

/// Goes to the page with every clue, done or not.
private struct AllCluesButton: View {
    let action: () -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        Button(action: action) {
            Text("All Clues")
                .font(.subheadline.weight(.semibold))
                .fixedSize()
                .foregroundStyle(isOff ? PageColor.off : PageColor.link)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(isOff ? PageColor.offBack : PageColor.soft, in: .rect(cornerRadius: Corner.clueButton))
                .frame(height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlButtonStyle())
        .padding(.trailing, 6)
    }
}

/// The ways to other clues, at the right for the thumb: always in the same place.
private struct ClueWays: View {
    let session: GridPuzzleSession
    let onAllClues: () -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        AllCluesButton(action: onAllClues)
        arrow("Previous Clue", symbol: "chevron.left", step: -1)
        arrow("Next Clue", symbol: "chevron.right", step: 1)
    }

    private func arrow(_ label: String, symbol: String, step: Int) -> some View {
        let isPossible = session.openClue(by: step) != nil
        return Button { session.stepClue(by: step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isOff ? PageColor.off : isPossible ? PageColor.link : PageColor.quietText)
                .frame(width: ClueBoxMetrics.button, height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlButtonStyle())
        .disabled(!isPossible)
        .accessibilityLabel(label)
    }
}

/// One clue over one row of buttons: done or true and false, its sections, and the ways to other clues.
private struct OneClue: View {
    let session: GridPuzzleSession
    let clue: Clue
    let number: Int
    let onAllClues: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    /// The end of the clue was asked for with the arrow beside it.
    @State private var isAtEnd = false
    @Environment(\.areControlsOff) private var isOff

    private enum Part { case start, end }

    var body: some View {
        GeometryReader { proxy in
            let free = proxy.size.height - ClueBoxMetrics.button
            // Measured at the full width, so that the arrow, which takes some of it, can't come and go.
            let goesOn = ClueBoxHeight.wordsHeight(of: .init(clue, number: number, count: session.clues.count),
                                                   width: proxy.size.width, category: UIContentSizeCategory(typeSize)) > free
            VStack(spacing: 0) {
                ScrollViewReader { scroller in
                    HStack(alignment: .bottom, spacing: 0) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                words.id(Part.start)
                                // As much space under a long clue as over it, so that its end shows whole lines too.
                                Color.clear.frame(height: goesOn ? ClueBoxMetrics.aroundWords - ClueBoxMetrics.underWords : 1).id(Part.end)
                            }
                            .padding(.leading, ClueBoxMetrics.beside)
                            .padding(.trailing, goesOn ? 0 : ClueBoxMetrics.beside)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicatorsFlash(onAppear: true)
                        // A new clue starts at its first line.
                        .id(clue.id)
                        if goesOn { rest(scroller) }
                    }
                    .frame(maxHeight: goesOn ? ClueBoxMetrics.wholeLines(in: free, textScale: PuzzleText.scale(typeSize)) : .infinity)
                    .frame(maxHeight: .infinity, alignment: .top)
                }
                buttons
            }
        }
        .background(PageColor.card)
        .onChange(of: clue.id) { isAtEnd = false }
    }

    private var buttons: some View {
        HStack(spacing: 0) {
            if clue.kind == .statement {
                StatementButtons(session: session, statement: clue, number: number, aroundWords: 8)
                    .padding(.leading, ClueBoxMetrics.beside)
                    .padding(.trailing, 4)
            } else {
                ClueCircle(session: session, clue: clue, number: number)
            }
            ClueSectionButton(session: session, clue: clue)
            Spacer(minLength: 0)
            ClueWays(session: session, onAllClues: onAllClues)
        }
    }

    /// Shows that the clue goes on, and scrolls to its end or back.
    private func rest(_ scroller: ScrollViewProxy) -> some View {
        Button {
            isAtEnd.toggle()
            withAnimation(Timing.Clues.scrollsToEndOrBack) { scroller.scrollTo(isAtEnd ? Part.end : Part.start, anchor: isAtEnd ? .bottom : .top) }
        } label: {
            Image(systemName: isAtEnd ? "chevron.up" : "chevron.down")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isOff ? PageColor.off : PageColor.link)
                .frame(width: ClueBoxMetrics.circle, height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlButtonStyle())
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
        .buttonStyle(ControlButtonStyle())
        .accessibilityLabel("\(clue.kind.name) \(number) of \(session.clues.count): \(clue.text)")
        .accessibilityValue([clue.stateWord, clue.note].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Opens its section of the grid")
    }
}

/// The way to each section of a clue about several: every tap opens the next,
/// round and round. Never marks anything. Nothing for a clue about one section.
private struct ClueSectionButton: View {
    let session: GridPuzzleSession
    let clue: Clue
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        let sections = session.sections(of: clue)
        if sections.count > 1 {
            let place = sections.firstIndex(of: session.place.section)
            Button { session.openNextSection(of: clue) } label: {
                VStack(spacing: 1) {
                    Image(systemName: "square.grid.3x3").font(.system(size: 17, weight: .semibold))
                    Text(place.map { "\($0 + 1)/\(sections.count)" } ?? "\(sections.count)")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                }
                .foregroundStyle(isOff ? PageColor.off : PageColor.link)
                .frame(width: ClueBoxMetrics.button, height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
            }
            .buttonStyle(ControlButtonStyle())
            .accessibilityLabel("Next Section of This \(clue.kind.name)")
            .accessibilityValue(place.map { "\(session.definition.sectionName(sections[$0])), \($0 + 1) of \(sections.count)" }
                                ?? "\(sections.count) sections")
        }
    }
}

/// The circle under a clue, empty or ticked. A tap makes the clue done, or
/// not done again.
private struct ClueCircle: View {
    let session: GridPuzzleSession
    let clue: Clue
    let number: Int
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        Button {
            session.setClueState(clue.state == .done ? .notDone : .done, id: clue.id)
        } label: {
            ClueStateSymbol(state: clue.state.shown)
                .font(.title2)
                .grayscale(isOff ? 1 : 0)
                .frame(width: ClueBoxMetrics.circle, height: ClueBoxMetrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlButtonStyle())
        .changesPuzzle(session)
        .accessibilityLabel("Clue \(number) done")
        .accessibilityValue(clue.state.shown.word)
        .accessibilityAddTraits(clue.state == .done ? .isSelected : [])
    }
}
