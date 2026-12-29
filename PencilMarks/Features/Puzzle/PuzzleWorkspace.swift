// The puzzle screen under its title bar: clue, section, grid, status row and
// controls, from top to bottom, laid out in the form that fits (see `PuzzleRoom`).

import SwiftUI
import UIKit

/// What the box above the grid can show.
enum PuzzleTab: String, CaseIterable {
    case clues = "Clues"
    case matches = "Matches"
    case notes = "Notes"
}

/// Everything a person plays with, in one column.
struct PuzzleWorkspace: View {
    let session: GridPuzzleSession
    let icons: PuzzleIcons
    @Binding var page: PuzzlePage?
    let choice: SectionChoice
    let nameAngles: NameAnglesChoice
    let nextUndo: UndoPreview

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var cache = PuzzleRoomCache()
    @State private var touch = BoardTouch()
    /// How far the whole grid has slid, kept while one section shows, and how far one section has.
    @State private var wholeScroll = WholeGridScroll()
    @State private var sectionScroll = BoardScrollState()
    @Environment(\.dismiss) private var dismiss
    @State private var tab: PuzzleTab
    /// The whole grid shows in place of the open section.
    @State private var showsWholeGrid = false
    /// What the parts around the grid come for, which says how long they take.
    @State private var sectionComes = FadeIn.SectionComes.chosen
    @State private var wholeGridComes = FadeIn.WholeGridComes.zoomedOut
    @AppStorage(SavedSetting.wholeGridShows) private var labels = WholeGridLabels.atFirst()
    /// Whether one section has only icons beside its squares, or names too.
    @AppStorage(SavedSetting.sectionShowsIcons) private var sectionShowsIcons = false
    /// Whether one section has its two categories' names at its edges.
    @AppStorage(SavedSetting.sectionShowsTitles) private var sectionShowsTitles = true
    /// The angles that were chosen for the names of every puzzle, if any were.
    @AppStorage(SavedSetting.topNamesAngle) private var topAngle: Double?
    @AppStorage(SavedSetting.sideNamesAngle) private var sideAngle: Double?
    @AppStorage(SavedSetting.clueLines) private var clueLines = ClueLines.usual
    private let opensNotes: Bool
    @State private var hasOpenedNotes = false
    @State private var keyboardHeight: CGFloat = 0
    /// The result to show on the "Not quite yet" card.
    @State private var card: CheckResult?

    init(session: GridPuzzleSession, icons: PuzzleIcons, page: Binding<PuzzlePage?>, choice: SectionChoice, nameAngles: NameAnglesChoice, nextUndo: UndoPreview,
         opensNotes: Bool = false) {
        self.session = session
        self.icons = icons
        _page = page
        self.choice = choice
        self.nameAngles = nameAngles
        self.nextUndo = nextUndo
        // With no clues in the app, the matches are what there is to see.
        _tab = State(initialValue: opensNotes ? .notes : session.clues.isEmpty ? .matches : .clues)
        self.opensNotes = opensNotes
    }

    var body: some View {
        GeometryReader { proxy in
            let request = request(size: proxy.size)
            let room = cache.room(for: request)
            let whole = showsWholeGrid && !room.isWholeGrid ? cache.wholeGrid(for: request, labels: shownLabels, followsFinger: nameAngles.isSliding) : nil
            column(room, whole: whole,
                   clueHeight: room.form == .usual && tab == .clues && request.clue > 0 ? request.clue : .infinity,
                   bottomInset: proxy.safeAreaInsets.bottom, size: proxy.size)
                .background {
                    if !isTyping(room) {
                        GridStage(session: session, icons: icons, board: board(room), controls: room.controls, whole: whole,
                                  shows: .init(labels: shownLabels, sectionIcons: hasOnlyIcons, sectionTitles: sectionShowsTitles), angles: angles,
                                  choice: choice, wholeScroll: wholeScroll, sectionScroll: sectionScroll, touch: touch, nextUndo: nextUndo)
                    }
                }
                .frame(maxWidth: PuzzleRoom.widest)
                .frame(maxWidth: .infinity)
                .overlay { DoubleTapShield(choice: choice) }
                .coordinateSpace(.named(SectionChoice.space))
        }
        // VoiceOver's scrub leaves the puzzle, as everywhere, but first only what goes on in it.
        .accessibilityAction(.escape) {
            if nameAngles.isOn { nameAngles.close() } else if nextUndo.isReady { nextUndo.cancel() } else if choice.isOn { choice.cancel() } else { dismiss() }
        }
        .environment(\.followsFinger, nameAngles.isSliding)
        // The keyboard must not change which form fits. Notes make room for it themselves.
        .ignoresSafeArea(.keyboard)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { note in
            // The grid makes room for notes, and comes back after them.
            if tab == .notes { (sectionComes, wholeGridComes) = (.afterNotes, .afterNotes) }
            keyboardHeight = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect)?.height ?? 0
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardHeight = 0
        }
        // Works out the whole grid while the person looks at the section, so that zooming out starts at once.
        .task {
            try? await Task.sleep(for: .seconds(Timing.PuzzleOpens.wholeGridIsPrepared))
            _ = cache.wholeGrid(labels: labels)
        }
        .onChange(of: session.check) { _, check in checkChanged(check) }
        // The largest text sizes have no box for notes, only their page.
        .onAppear { if opensNotes, typeSize.isAccessibilitySize, !hasOpenedNotes { page = .allClues(.notes) }; hasOpenedNotes = true }
        // A clue opened from a page is what the person wants to see.
        .onChange(of: session.place.clueID) { tab = .clues }
        .sheet(isPresented: Binding { card != nil } set: { if !$0 { card = nil } }) {
            if let card { HelpCard(session: session, subject: .check(card)) { self.card = nil } }
        }
        .modifier(SpokenChanges(session: session, nextUndo: nextUndo, isQuiet: page != nil))
        .modifier(HidesNextUndo(session: session, nextUndo: nextUndo, touch: touch, page: page))
    }

    /// The controls are off for another reason than choosing a section.
    private var areControlsOff: Bool { nameAngles.isOn || nextUndo.isReady }

    private func request(size: CGSize) -> PuzzleRoomRequest {
        PuzzleRoomRequest(definition: session.definition, size: size, hasIcons: typeSize.isAccessibilitySize && !icons.own.isEmpty,
                          textScale: PuzzleText.scale(typeSize), isLargestText: typeSize.isAccessibilitySize,
                          clue: clueHeight(width: size.width), showsOnlyIcons: hasOnlyIcons, showsTitles: sectionShowsTitles, angles: angles)
    }

    // MARK: The names' angles

    private var angles: NameAngles { NameAngles(top: topAngle.map { CGFloat($0) }, side: sideAngle.map { CGFloat($0) }) }

    /// While the angles are chosen the names show, and what was switched on stays as it is.
    private var shownLabels: WholeGridLabels { nameAngles.isOn ? labels.union(.names) : labels }
    private var hasOnlyIcons: Bool { sectionShowsIcons && !nameAngles.isOn }

    /// In the clue box's place, so that all of the grid stays in view.
    @ViewBuilder
    private func anglesPanel(_ room: PuzzleRoom, whole: WholeGridRoom?, size: CGSize) -> some View {
        if nameAngles.isOn {
            NameAnglesPanel(choice: nameAngles, asked: Binding { angles } set: { (topAngle, sideAngle) = ($0.top.map(Double.init), $0.side.map(Double.init)) },
                            now: whole?.grid.angles ?? board(room).angles) {
                // Asked for just after a choice, before anything is drawn with it.
                let request = self.request(size: size)
                return cache.limits(for: request, whole: whole == nil ? nil : cache.wholeGrid(for: request, labels: shownLabels), section: session.place.section)
            }
                .padding(.horizontal, 8)
                .transition(.opacity.animation(.easeInOut(duration: Timing.AnglesOfNames.panelFades)))
        }
    }

    // MARK: The column

    private func column(_ room: PuzzleRoom, whole: WholeGridRoom?, clueHeight: CGFloat, bottomInset: CGFloat, size: CGSize) -> some View {
        // While notes are typed, everything else gives its room to them.
        let isTyping = isTyping(room), isOff = choice.isOn || areControlsOff
        return VStack(spacing: 0) {
            clues(room)
                .disabled(isOff)
                .environment(\.areControlsOff, isOff)
                .overlay { ChoiceCover(choice: choice) }
                .frame(maxHeight: clueHeight)
                .overlay(alignment: .bottom) {
                    if room.form == .usual, !isTyping {
                        FloatingStatus(session: session, touch: whole == nil ? nil : touch)
                            .disabled(nextUndo.isReady)
                            .padding(.horizontal, 8)
                            // Over the clue's words, never its buttons.
                            .padding(.bottom, tab == .clues && !session.clues.isEmpty ? ClueBoxMetrics.button : 0)
                    }
                }
                .accessibilityHidden(nameAngles.isOn)
                .overlay { anglesPanel(room, whole: whole, size: size) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.bottom, PuzzleRoom.gap)
            if !isTyping {
                Group {
                    if let whole {
                        wholeGrid(whole)
                            .fadesWithGrid(comes: wholeGridComes.buttons, goes: choice.isOn ? Timing.ZoomIntoSection.wholeGridFades : Timing.ZoomWithLargeText.wholeGridFades)
                    } else {
                        section(room)
                    }
                    controls(room, whole: whole).padding(.bottom, PuzzleRoom.gap)
                }
                .environment(\.areControlsOff, areControlsOff)
            }
        }
        .padding(.bottom, isTyping ? max(0, keyboardHeight - bottomInset) : 0)
    }

    private func isTyping(_ room: PuzzleRoom) -> Bool { room.form == .usual && tab == .notes && keyboardHeight > 0 && page == nil }

    /// How high the clue box is, where there is that much room: as high as the
    /// largest clue needs, up to the lines chosen on the home screen. Matches and notes take all the room, as they go on.
    private func clueHeight(width: CGFloat) -> CGFloat {
        guard !typeSize.isAccessibilitySize, !session.clues.isEmpty else { return 0 }
        let contents = session.clues.enumerated().map { index, clue in
            ClueBoxHeight.Content(clue, number: index + 1, count: session.clues.count)
        }
        return cache.clueHeight(for: ClueBoxHeight(contents: contents, width: min(width, PuzzleRoom.widest) - 16,
                                                   category: UIContentSizeCategory(typeSize), lines: clueLines.limit))
    }

    @ViewBuilder
    private func section(_ room: PuzzleRoom) -> some View {
        if !room.isWholeGrid {
            SectionBar(session: session, room: room, onWholeGrid: showWholeGrid)
                .frame(height: room.sectionBar)
                .padding(.bottom, PuzzleRoom.gap)
                .fadesWithGrid(comes: sectionComes.bar, goes: Timing.ZoomOut.barFades)
        }
        // What the person chose for the whole grid stays as it is, but where that shows no button for it, it doesn't count.
        GridBoard(session: session, layout: board(room), touch: touch, tool: room.form == .usual && !room.isWholeGrid ? .everything : nil,
                  scroll: sectionScroll, nextUndo: nextUndo, onName: open)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topLeading) {
                if room.form == .usual {
                    NamesButton(place: NamesButtonPlace(corner: room.board.freeCorner), areShown: Binding { !hasOnlyIcons } set: { sectionShowsIcons = !$0 })
                        .accessibilitySortPriority(1)
                }
            }
            .fadesWithGrid(comes: sectionComes.squares, goes: Timing.ZoomOut.namesButtonFades)
            .padding(.bottom, PuzzleRoom.gap)
    }

    /// VoiceOver reads the buttons before the squares, so nobody swipes through every square to them.
    private func wholeGrid(_ whole: WholeGridRoom) -> some View {
        VStack(spacing: PuzzleRoom.gap) {
            if whole.place == .row {
                WholeGridRow(session: session, labels: $labels, onZoom: { showSection(.withLargeText) }).disabled(areControlsOff)
            }
            LabeledGrid(session: session, layout: whole.grid, room: whole.most, touch: touch, slide: wholeScroll, isChoosing: choice.isOn,
                        nextUndo: nextUndo, onName: open, onTitle: { page = .category($0, first: nil) })
                .overlay {
                    if choice.isOn {
                        SectionChooser(session: session, layout: whole.grid(isChoosing: true, of: session.definition), choice: choice, onOpen: zoom,
                                       hasTitleButtons: whole.grid.labels == .titles)
                            .fadesWithGrid(comes: .sections(shrinks: whole.grid.slides(in: whole.grid.view(in: whole.most))), goes: Timing.ZoomCanceled.sectionsFade)
                    }
                }
                .frame(maxWidth: .infinity)
                .overlay(alignment: .bottomTrailing) {
                    if whole.place == .corner || whole.place == .stackedCorner {
                        WholeGridButtons(size: whole.button, isStacked: whole.place == .stackedCorner, labels: $labels)
                            .disabled(areControlsOff)
                            .padding(.trailing, WholeGridRoom.margin)
                            .accessibilitySortPriority(1)
                    }
                }
            if whole.place == .strip {
                WholeGridStrip(session: session, size: whole.button, labels: $labels).disabled(areControlsOff).accessibilitySortPriority(1)
            }
            if case let .panel(panel) = whole.place { Color.clear.frame(height: panel.size.height).accessibilityHidden(true) }
        }
        // The same buttons in the grid's corner and under it, so that they glide from one to the other.
        .overlay(alignment: .bottomTrailing) {
            switch whole.place {
            case let .all(corner): controls(corner.slots, size: corner.size)
            case let .panel(panel): controls(panel.slots, size: panel.size)
            default: EmptyView()
            }
        }
        .accessibilityElement(children: .contain)
        .padding(.bottom, PuzzleRoom.gap)
    }

    /// Opens a name's category, with the name on top.
    private func open(_ item: ItemRef) { page = .category(item.category, first: item.item) }

    /// Leaves the whole grid for a section that was chosen.
    private func zoom(to section: GridBlock) {
        // The section that was open already is read out here, as only a change is otherwise.
        if section == session.place.section {
            AccessibilityNotification.Announcement(session.definition.sectionName(section)).post()
        }
        session.open(section)
        showSection(.chosen)
    }

    /// Goes from the whole grid to the open section, scrolled to where it is wanted before anything moves.
    private func showSection(_ comes: FadeIn.SectionComes) {
        sectionComes = comes
        if let room = cache.lastRoom { sectionScroll.place(at: board(room).offset(showing: session.place.square, from: .zero)) }
        wholeScroll.state.leave()
        showsWholeGrid = false
    }

    /// Leaves one section for the whole grid, slid to where it is wanted before anything moves.
    private func showWholeGrid() {
        if let whole = cache.wholeGrid(labels: labels) {
            wholeScroll.comeBack(to: session.place.section, in: whole.grid, view: whole.grid.view(in: whole.most), of: session.definition)
        }
        sectionScroll.leave()
        wholeGridComes = .zoomedOut
        showsWholeGrid = true
    }

    private func controls(_ slots: [WholeGridCorner.Slot], size: CGSize) -> some View {
        WholeGridControls(session: session, slots: slots, size: size, choice: choice, nextUndo: nextUndo, angles: angles,
                          labels: Binding { shownLabels } set: { labels = $0 }, tab: $tab)
            .padding(.horizontal, WholeGridRoom.margin)
            .accessibilitySortPriority(1)
    }

    @ViewBuilder
    private func controls(_ room: PuzzleRoom, whole: WholeGridRoom?) -> some View {
        switch room.form {
        case .usual:
            if whole == nil || whole?.hasArrows == true {
                ControlPanel(session: session, height: room.controls, kind: whole != nil ? .wholeGrid : room.isWholeGrid ? .wholePuzzle : .section,
                             nextUndo: nextUndo, tab: $tab, titles: whole == nil && !room.isWholeGrid ? sectionTitles(room) : nil, onZoom: { showSection(.withLargeText) })
                    .fadesWithGrid(comes: sectionComes.controls, goes: Timing.ZoomOut.controlsFade)
            }
        case .card:
            MarkBar(session: session).frame(height: room.controls)
        }
    }

    /// Whether the section's categories show, and a way to change it where there is room for them.
    private func sectionTitles(_ room: PuzzleRoom) -> TitlesButton.Titles {
        let areShown = room.board.headTitleHeight > 0
        return .init(areShown: areShown, haveRoom: areShown || !sectionShowsTitles) { sectionShowsTitles.toggle() }
    }

    /// The grid's sizes with the squares of the section that is open.
    private func board(_ room: PuzzleRoom) -> BoardLayout {
        room.isWholeGrid ? room.board : room.board.showing(session.place.section, of: session.definition)
    }

    @ViewBuilder
    private func clues(_ room: PuzzleRoom) -> some View {
        switch room.form {
        case .usual: ClueBox(session: session, tab: tab, page: $page).padding(.horizontal, 8)
        case .card: ClueCard(session: session, page: $page)
        }
    }

    /// Shows what a check of a full grid found, with the clue that doesn't
    /// fit and its names in yellow. The Help page shows its own card.
    private func checkChanged(_ check: CheckState) {
        guard page == nil, case let .done(result) = check, result.verdict == .notSolved else {
            card = nil
            return
        }
        if let misfit = result.misfit { session.read(misfit.clueID) }
        card = result
    }
}

/// The person's text size as a number.
enum PuzzleText {
    /// How much larger than usual text is at a size; 1 is usual.
    static func scale(_ size: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        return UIFontMetrics(forTextStyle: .subheadline).scaledValue(for: 15, compatibleWith: traits) / 15
    }
}

/// Reads out what changed: the section that opened and the status row.
private struct SpokenChanges: ViewModifier {
    let session: GridPuzzleSession
    let nextUndo: UndoPreview
    /// While a page covers the screen, the page speaks for itself.
    let isQuiet: Bool

    private struct Heard: Equatable {
        var section: GridBlock
        var status: PuzzleStatus?
        /// Two in a row can say the same.
        var taken: Int
        var shown: Int
    }

    func body(content: Content) -> some View {
        content.onChange(of: Heard(section: session.place.section, status: session.status, taken: nextUndo.taken, shown: nextUndo.shown)) { old, new in
            var parts: [String] = []
            if old.section != new.section { parts.append(session.definition.sectionName(new.section) + ".") }
            if old.shown != new.shown, let change = nextUndo.change {
                parts.append(PuzzleWording(definition: session.definition).willUndo(change))
            } else if old.status != new.status || old.taken != new.taken, let status = new.status {
                parts += [status.title, status.text, status.isShown ? status.offer.map { "Button: \($0.title)." } : nil].compactMap { $0 }
            }
            guard !isQuiet, !parts.isEmpty else { return }
            Spoken.say(parts.joined(separator: " "))
        }
    }
}
