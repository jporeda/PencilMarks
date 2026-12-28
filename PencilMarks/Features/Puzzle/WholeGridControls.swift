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
    let undone: UndoNotice
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab

    var body: some View {
        let buttons = WholeGridCorner.buttons(in: slots), words = SmallWords.each(of: buttons)
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(buttons) { slot in
                Group {
                    if slot.control == .zoom {
                        ChooseSectionButton(choice: choice, size: slot.frame.size)
                    } else {
                        button(slot.control, size: slot.frame.size)
                            .environment(\.smallWords, words[slot.control])
                            .disabled(choice.isOn)
                            .overlay { ChoiceCover(choice: choice) }
                    }
                }
                .frame(width: slot.frame.width, height: slot.frame.height)
                .offset(x: slot.frame.minX, y: slot.frame.minY)
            }
        }
        .environment(\.areControlsOff, choice.isOn)
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func button(_ control: WholeGridCorner.Control, size: CGSize) -> some View {
        switch control {
        case .clues: PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
        case .matches: PartButton(part: .matches, symbol: "tablecells", tab: $tab)
        case .notes: PartButton(part: .notes, symbol: "note.text", tab: $tab)
        case .highlight: HighlightButton(session: session, isLarge: false)
        case .undo: UndoButton(session: session, undone: undone)
        case .tool: ToolMenu(session: session, isLarge: false)
        case .labels: WholeGridLabelsSelect(labels: $labels, size: size)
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

    private var isNarrow: Bool { size.width < 120 }

    var body: some View {
        let isOn = choice.isOn
        Button { if isOn { choice.cancel(from: place) } else { choice.start(from: place) } } label: {
            Group { if isOn { choosing } else { zoom } }
                .padding(3)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(isOn ? Color.white : PageColor.link)
                .background(isOn ? PageColor.solid : PageColor.card, in: .rect(cornerRadius: 10))
                .contentShape(Rectangle())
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
                Image(systemName: "plus.magnifyingglass").font(.system(size: isNarrow ? 27 : 32, weight: .semibold))
                word("Zoom", size: isNarrow ? 17 : 20)
            }
            HStack(spacing: 8) {
                Image(systemName: "plus.magnifyingglass").font(.system(size: 24, weight: .semibold))
                word("Zoom", size: 20)
            }
            word("Zoom", size: 17)
        }
    }

    /// In the largest form there is room for, wide or high.
    private var choosing: some View {
        ViewThatFits {
            VStack(spacing: 7) {
                word("Tap a section", size: 20)
                pill(size: 15, height: 28)
            }
            VStack(spacing: 6) {
                VStack(spacing: 0) {
                    word("Tap a", size: 17)
                    word("section", size: 17)
                }
                pill(size: 14, height: 24)
            }
            HStack(spacing: 10) {
                word("Tap a section", size: 17)
                pill(size: 15, height: 28)
            }
            VStack(spacing: 2) {
                word("Tap a section", size: 14)
                pill(size: 12, height: 17)
            }
        }
    }

    private func word(_ text: String, size: CGFloat) -> some View {
        Text(text).font(.system(size: size, weight: .semibold)).lineLimit(1).fixedSize()
    }

    private func pill(size: CGFloat, height: CGFloat) -> some View {
        word("Cancel", size: size)
            .foregroundStyle(PageColor.solid)
            .padding(.horizontal, 12)
            .frame(height: height)
            .background(.white, in: .capsule)
    }
}
