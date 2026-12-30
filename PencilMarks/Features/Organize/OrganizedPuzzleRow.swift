// One puzzle in a list, with "..." or, while selecting, a circle.

import SwiftUI

/// The puzzle's name, a line about it, when it was last worked on and its
/// tags. Everything wraps. At the largest text sizes the second line is
/// only spoken, and "..." is a wide "More".
struct OrganizedPuzzleRow: View {
    let item: PuzzleListItem
    /// Its size, or its folder in a list without folders.
    let secondLine: String?
    /// Whether it is ticked; nil when puzzles are not being selected.
    var isSelected: Bool?
    /// Says "Finished" in place of the date, in a list that mixes finished puzzles with others.
    var saysFinished = false
    let onOpen: () -> Void
    let onMore: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        let layout = isLarge && isSelected == nil ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))
        layout {
            Button(action: onOpen) {
                HStack(spacing: 4) {
                    words(isLarge: isLarge)
                    // As wide as "...", so the words wrap the same and the row keeps its height.
                    if let isSelected { SelectionCircle(mark: isSelected ? .all : .none).frame(minWidth: 44) }
                }
                .contentShape(.rect)
            }
            .accessibilityLabel(spokenLabel)
            .accessibilityValue(isSelected.map { $0 ? "Selected" : "Not selected" } ?? "")
            if isSelected == nil {
                Button(action: onMore) { MoreButtonLabel() }.accessibilityLabel("More for \(item.puzzle.title)")
            }
        }
        .modifier(SelectableRowTaps(isSelecting: isSelected != nil))
    }

    private func words(isLarge: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.puzzle.title).font(.headline).foregroundStyle(Color.primary)
            if let secondLine, !isLarge { Text(secondLine).quietText() }
            Text(isLarge && !showsFinished ? PuzzleDate.text(item.puzzle.updatedAt) : dateLine).quietText()
            if !item.tagTitles.isEmpty {
                // In the words themselves, so a second line starts under the symbol.
                Text("\(Image(systemName: "tag")) \(item.tagTitles.joined(separator: ", "))").quietText()
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var showsFinished: Bool { saysFinished && item.puzzle.isFinished }

    private var dateLine: String {
        showsFinished ? "Finished" : "Last worked on \(PuzzleDate.text(item.puzzle.updatedAt))"
    }

    private var spokenLabel: String {
        let tags = item.tagTitles.isEmpty ? nil : "tags " + item.tagTitles.joined(separator: ", ")
        return [item.puzzle.title, secondLine, showsFinished ? "finished" : "last worked on \(PuzzleDate.text(item.puzzle.updatedAt))", tags]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// When a puzzle was worked on, in the phone's own format.
enum PuzzleDate {
    /// "Dec 26 at 9:12 PM", with the year only when it isn't this year.
    static func text(_ date: Date, now: Date = Date(), calendar: Calendar = .current, locale: Locale = .current) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day().hour().minute()
        if !calendar.isDate(date, equalTo: now, toGranularity: .year) { style = style.year() }
        return date.formatted(style)
    }
}

extension View {
    /// The other ways to a puzzle's choices: sliding its row left, holding
    /// it, and VoiceOver's actions. Off while puzzles are being selected.
    @ViewBuilder
    func puzzleActions(isOn: Bool = true, onMore: @escaping () -> Void, onRename: @escaping () -> Void,
                       onArchive: @escaping () -> Void, onDelete: @escaping () -> Void) -> some View {
        if isOn {
            swipeActions(edge: .trailing, allowsFullSwipe: false) {
                // Not a destructive role: that removes the row before the person answers.
                Button("Delete", systemImage: "trash", action: onDelete).tint(PageColor.deleteSwipe)
                Button("Archive", systemImage: "archivebox", action: onArchive).tint(PageColor.solid)
            }
            .contextMenu {
                Button("Folder and Tags", systemImage: "folder", action: onMore)
                Button("Rename", systemImage: "pencil", action: onRename)
                Button("Archive", systemImage: "archivebox", action: onArchive)
                Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
            }
        } else {
            self
        }
    }
}
