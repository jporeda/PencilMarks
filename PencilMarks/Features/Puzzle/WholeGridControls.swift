// The whole grid's buttons, each in its place: in the empty corner of the
// grid, or under it.

import SwiftUI

/// Everything the whole grid's buttons need.
struct WholeGridControls: View {
    let session: GridPuzzleSession
    /// The places as they were arranged.
    let slots: [WholeGridCorner.Slot]
    let size: CGSize
    let choice: SectionChoice
    let nextUndo: UndoPreview
    /// The buttons glide when these change too.
    let angles: NameAngles
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onMatches: () -> Void

    /// Every control is off, for another reason than choosing a section.
    @Environment(\.areControlsOff) private var isOff

    private struct Change: Equatable {
        var labels: WholeGridLabels
        var angles: NameAngles
    }

    var body: some View {
        let buttons = WholeGridCorner.buttons(in: slots), words = SmallWords.each(of: buttons)
        // Placed from the bottom right, which stays where it is.
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(buttons) { slot in
                let place = slot.frame.offsetBy(dx: -size.width, dy: -size.height)
                MovingSlot(place, words: slot.control == .zoom ? nil : words[slot.control]) { size in
                    if slot.control == .zoom {
                        ChooseSectionButton(choice: choice, size: size).disabled(isOff)
                    } else {
                        button(slot.control, size: size)
                            .disabled(choice.isOn || (isOff && slot.control != .undo))
                            .overlay { ChoiceCover(choice: choice) }
                    }
                }
                // Each glides to its new place when the labels change.
                .modifier(MovesWithGrid(value: Change(labels: labels, angles: angles), place: place, times: times))
            }
        }
        .environment(\.areControlsOff, choice.isOn || isOff)
        .frame(width: 0, height: 0, alignment: .topLeading)
        .frame(width: size.width, height: size.height, alignment: .bottomTrailing)
        .accessibilityElement(children: .contain)
    }

    private func times(old: Change, new: Change) -> MoveTimes {
        old.labels == new.labels && old.angles != new.angles
            ? MoveTimes(moves: Timing.AnglesOfNames.buttonsGlide, fadesInstead: Timing.AnglesOfNames.buttonsFadeInstead)
            : MoveTimes(moves: Timing.WholeGridSwitches.buttonsGlide, fadesInstead: Timing.WholeGridSwitches.buttonsFadeInstead)
    }

    @ViewBuilder
    private func button(_ control: WholeGridCorner.Control, size: CGSize) -> some View {
        switch control {
        case .clues: PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
        case .matches: MatchesButton(action: onMatches)
        case .notes: PartButton(part: .notes, symbol: "note.text", tab: $tab)
        case .highlight: HighlightButton(session: session, isLarge: false)
        case .undo: UndoButton(session: session, nextUndo: nextUndo)
        case .tool: ToolMenu(session: session, isLarge: false)
        case .labels: WholeGridLabelsToggles(labels: $labels, size: size)
        case .category, .crossOut, .zoom: EmptyView()
        }
    }
}

/// Zoom, the largest button. A tap starts the choosing of a section, and while
/// that goes on it says so and a tap ends it. It keeps its size.
struct ChooseSectionButton: View {
    let choice: SectionChoice
    let size: CGSize

    /// Where the button is, for the second tap of a double tap.
    @State private var place = CGRect.zero
    @Environment(\.restingPlace) private var restingPlace
    @Environment(\.areControlsOff) private var areControlsOff

    /// 0 for a narrow button and 1 for a wide one. In between it changes little by little, as the button does.
    private var wideness: CGFloat { min(1, max(0, (size.width - 110) / 20)) }

    var body: some View {
        let isOn = choice.isOn, isOff = areControlsOff && !isOn
        Button { if isOn { choice.cancel(from: place) } else { choice.start(from: place) } } label: {
            Group { if isOn { choosing } else { zoom } }
                .padding(ZoomWords.around)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(isOn ? PageColor.solidText : isOff ? PageColor.off : PageColor.link)
                .background(isOn ? PageColor.solid : isOff ? PageColor.offBack : PageColor.card, in: .rect(cornerRadius: Corner.zoomButton))
                .contentShape(RestingShape(place: restingPlace))
        }
        .buttonStyle(ControlButtonStyle())
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SectionChoice.space)) } action: { place = $0 }
        .accessibilityLabel(isOn ? "Cancel Zoom" : "Zoom")
        .accessibilityInputLabels(isOn ? ["Cancel", "Cancel Zoom", "Zoom"] : ["Zoom"])
        .accessibilityHint(isOn ? "" : "Then choose a section")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }

    private var zoom: some View {
        ViewThatFits {
            VStack(spacing: 2) {
                Image(systemName: "plus.magnifyingglass").font(.system(size: 27 + 5 * wideness, weight: .semibold))
                word("Zoom", size: 17 + 3 * wideness)
            }
            HStack(spacing: 8) {
                Image(systemName: "plus.magnifyingglass").font(.system(size: 24, weight: .semibold))
                word("Zoom", size: 20)
            }
            // The narrowest, with long names in many categories.
            VStack(spacing: 2) {
                Image(systemName: "plus.magnifyingglass").font(.system(size: 22, weight: .semibold))
                word("Zoom", size: 13)
            }
            word("Zoom", size: 13)
        }
    }

    private var choosing: some View {
        let words = ZoomWords(button: size)
        let layout = words.isBeside ? AnyLayout(HStackLayout(spacing: words.gap)) : AnyLayout(VStackLayout(spacing: words.gap))
        return layout {
            VStack(spacing: 0) {
                ForEach(words.lines, id: \.self) { Text($0).font(Font(words.font)).lineLimit(1).fixedSize() }
            }
            Text(ZoomWords.cancel).font(Font(words.cancelFont)).lineLimit(1).fixedSize()
                .foregroundStyle(PageColor.solid)
                .frame(width: words.pill.width, height: words.pill.height)
                .background(PageColor.cancelOnSolid, in: .capsule)
        }
    }

    private func word(_ text: String, size: CGFloat) -> some View {
        Text(text).font(.system(size: size, weight: .semibold)).lineLimit(1).fixedSize()
    }
}
