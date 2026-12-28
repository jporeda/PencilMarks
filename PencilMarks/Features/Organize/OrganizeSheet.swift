// What the sheets for folders and tags share: one height, a title that is
// never cut off, room for the Undo bar, and running an action.

import SwiftData
import SwiftUI

/// The frame of a sheet: its title, a line under it, one button that closes
/// it, and `content`, which scrolls.
struct OrganizeSheet<Content: View>: View {
    /// The button that closes the sheet: Done at the right, or Cancel at
    /// the left when nothing has been done yet.
    enum Closing { case done, cancel }

    let title: String
    var note: String?
    var closing = Closing.done
    /// What was done last in this sheet, for its Undo bar.
    @Binding var undo: OrganizeUndo?
    /// Whether a box or another sheet is open over it, which ends the Undo bar.
    var isCovered = false
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            header
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                // Kept free from the start, so the Undo bar covers nothing.
                .contentMargins(.bottom, OrganizeSheetMetrics.undoRoom, for: .scrollContent)
        }
        .background(PageColor.page.ignoresSafeArea())
        .undoBar($undo, isCovered: isCovered)
        .presentationDetents([.custom(OrganizeDetent.self)])
        .presentationSizing(.page)
    }

    private var header: some View {
        VStack(spacing: 8) {
            if typeSize.isAccessibilitySize {
                HStack {
                    if closing == .cancel { button }
                    Spacer(minLength: 0)
                    if closing == .done { button }
                }
                titleText
            } else {
                // The hidden button keeps the title in the middle.
                HStack(spacing: 8) {
                    if closing == .cancel { button } else { button.hidden() }
                    titleText.frame(maxWidth: .infinity)
                    if closing == .done { button } else { button.hidden() }
                }
            }
            if let note { Text(note).quietText().multilineTextAlignment(.center) }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    private var titleText: some View {
        Text(title)
            .font(.headline)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var button: some View {
        Button(closing == .done ? "Done" : "Cancel") { dismiss() }
            .buttonStyle(PageButtonStyle(kind: .white, isWide: false))
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }
}

/// Sizes the sheets share.
enum OrganizeSheetMetrics {
    /// Kept free at the bottom of a sheet for its Undo bar.
    static let undoRoom: CGFloat = 88
}

/// The one height of these sheets: 700 points, or all there is on a small phone.
struct OrganizeDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? { min(700, context.maxDetentValue) }
}

/// Runs one organizing action through `PuzzleStore`.
@MainActor
enum Organizing {
    /// Answers with what takes the action back: nil when nothing had to
    /// change, or when it failed, which `errorMessage` then says.
    static func run(in context: ModelContext, errorMessage: Binding<String?>,
                    _ action: (PuzzleStore) throws -> OrganizeUndo?) -> OrganizeUndo? {
        do {
            return try action(PuzzleStore(context: context))
        } catch {
            errorMessage.wrappedValue = error.localizedDescription
            return nil
        }
    }
}
