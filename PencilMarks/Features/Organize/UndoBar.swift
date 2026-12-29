// The bar at the bottom of a page that says what was just done and takes it back.

import SwiftData
import SwiftUI

extension View {
    /// Shows a bar while `undo` is not nil. It has no timer: it goes when it
    /// is used, when something else is done, when `isCovered` says that a box
    /// or sheet has opened over the page, or when the page is left. The
    /// page's list has the bar's room at its end from the start, so nothing
    /// is hidden and nothing moves when the bar comes.
    func undoBar(_ undo: Binding<OrganizeUndo?>, isCovered: Bool = false) -> some View {
        modifier(UndoBarModifier(undo: undo, isCovered: isCovered))
    }
}

/// The bar's sizes.
enum UndoBarSize {
    /// Between the bar and the bottom of the screen.
    static let bottom: CGFloat = 24
    static let least: CGFloat = 56

    /// How far above the safe area the bar stands. The strip for the home
    /// indicator counts as part of the 24 points; over the keyboard, or
    /// another bar at the bottom, it stands just clear.
    static func gap(over inset: CGFloat) -> CGFloat { inset > 40 ? 8 : bottom - inset }
}

private struct UndoBarModifier: ViewModifier {
    @Binding var undo: OrganizeUndo?
    let isCovered: Bool

    @Environment(\.modelContext) private var modelContext
    @State private var barHeight = UndoBarSize.least
    @State private var wait: String?
    @State private var problem: String?

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Only room: the bar itself is measured from the screen's edge.
                Color.clear.frame(height: undo == nil ? UndoBarSize.least : max(UndoBarSize.least, barHeight))
                    .accessibilityHidden(true).allowsHitTesting(false)
            }
            .overlay {
                GeometryReader { proxy in
                    if let undo {
                        UndoBar(message: undo.message) { run(undo) }
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
                            .padding(.horizontal, 12)
                            .padding(.bottom, UndoBarSize.gap(over: proxy.safeAreaInsets.bottom))
                            // One bar for each action, so each is read out.
                            .id(undo)
                            .accessibilitySortPriority(1)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    }
                }
            }
            .background { ErrorAlert(message: $problem) }
            .waiting(wait, after: Timing.Waiting.undoingShows)
            .onChange(of: isCovered) { if isCovered { undo = nil } }
            .onDisappear { undo = nil }
    }

    private func run(_ action: OrganizeUndo) {
        OrganizeWork.run("Undoing…", puzzles: action.puzzleCount, wait: $wait,
                         startsAfter: Timing.Waiting.undoingStarts, staysFor: Timing.Waiting.undoingStays) {
            // A second fast tap finds the bar gone or for something else.
            guard undo == action else { return }
            undo = nil
            do {
                try PuzzleStore(context: modelContext).undo(action)
                PageAnnouncement.say("Undone")
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}

/// The dark bar with its words and Undo. The words wrap.
struct UndoBar: View {
    let message: String
    let onUndo: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var isHeard: Bool

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Text(message)
                .font(.subheadline)
                .foregroundStyle(PageColor.undoBarText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityFocused($isHeard)
                .accessibilityIdentifier("Undo bar")
            Button(action: onUndo) {
                Text("Undo")
                    .font(.headline)
                    .foregroundStyle(PageColor.undoBarLink)
                    .fixedSize()
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
        .frame(minHeight: UndoBarSize.least)
        .background(PageColor.undoBar, in: RoundedRectangle(cornerRadius: Corner.card))
        .overlay { RoundedRectangle(cornerRadius: Corner.card).strokeBorder(PageColor.undoBarEdge, lineWidth: 1).allowsHitTesting(false) }
        .shadow(color: PageColor.undoBarShadow, radius: 8, y: 2)
        // Any larger, the bar would cover most of the page.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .accessibilityElement(children: .contain)
        .task {
            // VoiceOver reads the bar by moving to it, which also makes Undo
            // the next thing. A menu or sheet that is closing would take the focus back.
            try? await Task.sleep(for: .seconds(Timing.Organize.undoBarIsRead))
            isHeard = true
        }
    }
}
