// The Help page of an open puzzle: places to look, a hint in three steps,
// a check of the marks, and the help that can be left on.

import SwiftUI

/// Everything the app offers to a person who is stuck. It says nothing
/// about the answer until a button asks.
struct HelpPage: View {
    let session: GridPuzzleSession
    /// Goes back to the grid. A place or a mark that was asked for is
    /// already open there, and a solved puzzle's check is in `session.check`.
    let onClose: () -> Void

    @State private var request = HelpRequest()
    @State private var card: HelpCardSubject?
    /// Set when a card's button leads to the grid. The page closes only
    /// once the card is gone, as closing both at once can leave one behind.
    @State private var isLeaving = false

    var body: some View {
        PuzzlePageFrame(title: "Help", onClose: onClose) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PlacesToLookList(places: session.placesToLook, open: open)
                    hintButton.padding(.top, 4)
                    checkButton
                    heading("While You Play").padding(.top, 8)
                    HelpSwitches(session: session)
                    Text("Tip: tap a square for a cross, again for a match, and again to clear it.").quietText()
                    Text("Tip: slide along a row to cross out several.").quietText()
                    Text("Tip: Undo first shows in red what it would change. Tap it again to do it, or anywhere else to cancel.").quietText()
                    Text("Tip: Name Angles in the More menu changes how far the names beside the grid lean.").quietText()
                }
                .padding(16)
            }
        }
        .sheet(item: $card, onDismiss: cardClosed) { subject in
            HelpCard(session: session, subject: subject) {
                isLeaving = true
                card = nil
            }
        }
        .onChange(of: request.phase) { _, phase in announce(phase) }
        .onDisappear(perform: cancel)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.title3.bold()).accessibilityAddTraits(.isHeader)
    }

    // MARK: Hint and check

    @ViewBuilder
    private var hintButton: some View {
        if isWaiting(for: .hint) {
            HelpWaitingRow(isSlow: request.phase == .slow, cancel: cancel)
        } else {
            Button("Give Me a Hint", systemImage: "lightbulb", action: askForHint)
                .buttonStyle(PageButtonStyle(kind: .white))
        }
    }

    @ViewBuilder
    private var checkButton: some View {
        if let blocker = session.checkBlocker {
            Text(blocker.text)
                .foregroundStyle(PageColor.quietText)
                .fixedSize(horizontal: false, vertical: true)
                .pageCard()
        } else if isWaiting(for: .check) {
            HelpWaitingRow(isSlow: request.phase == .slow, cancel: cancel)
        } else {
            Button("Check My Marks", systemImage: "magnifyingglass", action: check)
                .buttonStyle(PageButtonStyle(kind: .white))
        }
    }

    private func isWaiting(for kind: HelpRequest.Kind) -> Bool {
        request.kind == kind && request.phase != .quick
    }

    private func askForHint() {
        request.start(.hint) {
            await session.askForHint()
        } finish: {
            card = HelpCardSubject(session.hint, check: session.check)
        }
    }

    private func check() {
        request.start(.check) {
            await session.checkMarks()
        } finish: {
            if case let .done(result) = session.check, result.verdict == .solved {
                onClose()
            } else {
                card = HelpCardSubject(session.check)
            }
        }
    }

    private func cancel() {
        if request.cancel() { session.cancelCheck() }
    }

    private func announce(_ phase: HelpRequest.Phase) {
        switch phase {
        case .quick: break
        case .waiting: PageAnnouncement.say(HelpWaitingRow.checking)
        case .slow: PageAnnouncement.say(HelpWaitingRow.slow)
        }
    }

    // MARK: Leaving

    private func open(_ square: CellAddress) {
        session.open(square)
        onClose()
    }

    private func cardClosed() {
        guard isLeaving else { return }
        isLeaving = false
        onClose()
    }
}

/// "Checking..." with Cancel beside it, and a line above once it is slow.
struct HelpWaitingRow: View {
    static let checking = "Checking..."
    static let slow = "This is taking longer than usual."

    let isSlow: Bool
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isSlow { Text(Self.slow).fixedSize(horizontal: false, vertical: true) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    progress
                    Spacer(minLength: 0)
                    cancelButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    progress
                    cancelButton
                }
            }
        }
        .pageCard()
    }

    private var progress: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text(Self.checking).fontWeight(.semibold).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private var cancelButton: some View {
        Button("Cancel", action: cancel)
            .buttonStyle(PageButtonStyle(kind: .soft, isWide: false))
            .fixedSize()
    }
}

/// "Where to Look": what the person's own marks may still tell them.
private struct PlacesToLookList: View {
    let places: PlacesToLook
    let open: (CellAddress) -> Void

    /// How many places a group lists at first, so that the hint and the
    /// check under them stay near.
    private static let shortCount = 3

    @State private var showsAllSquares = false
    @State private var showsAllMatches = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Where to Look").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Text("Places where your own marks may tell you more. The app isn't checking whether they are right.")
                .quietText()
        }
        if places.isEmpty {
            Text("No places yet. They show here as you mark squares.")
                .fixedSize(horizontal: false, vertical: true)
                .pageCard()
        }
        if !places.oneSquareLeft.isEmpty {
            group("Only one square left") { rows(places.oneSquareLeft, showsAll: $showsAllSquares) }
        }
        if !places.moreCrosses.isEmpty {
            group("Matches that give you more crosses") { rows(places.moreCrosses, showsAll: $showsAllMatches) }
        }
    }

    private func group(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)
            rows()
        }
        .pageCard()
    }

    /// The places of a group; one more than fits the short list is shown, not hidden.
    @ViewBuilder
    private func rows(_ places: [PlacesToLook.Place], showsAll: Binding<Bool>) -> some View {
        let isShort = places.count > Self.shortCount + 1 && !showsAll.wrappedValue
        ForEach(isShort ? Array(places.prefix(Self.shortCount)) : places) { place in
            row(place.text) { open(place.square) }
        }
        if isShort {
            Divider()
            Button("Show All \(places.count)") { showsAll.wrappedValue = true }
                .foregroundStyle(PageColor.link)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
    }

    private func row(_ text: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Divider()
            Button(action: action) {
                HStack {
                    Text(text)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PageColor.quietText)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Goes to it in the grid")
        }
    }
}
