// The bar at the bottom while puzzles are being selected.

import SwiftData
import SwiftUI

/// Move, Tags, Archive and Delete for the selected puzzles. `onDone` is
/// called after Move and Archive, which end the selecting. Tags leaves the
/// ticks for the next action; its sheet has its own Undo, and `onTagged` gets
/// the last thing done there once it closes.
struct SelectionBar: View {
    let library: LibraryContents
    let puzzleIDs: Set<UUID>
    let onDone: (OrganizeUndo) -> Void
    let onTagged: (OrganizeUndo) -> Void
    let onDelete: () -> Void

    private enum Sheet: Identifiable {
        case move(series: UUID), tags
        var id: String { if case .move = self { "move" } else { "tags" } }
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: Sheet?
    @State private var tagUndo: OrganizeUndo?
    @State private var errorMessage: String?

    var body: some View {
        let target = Self.commonSeries(of: puzzleIDs, in: library)
        // Read here on purpose. The bar stands in a safe area inset, and there SwiftUI
        // opens a sheet only when this body runs again; the binding alone doesn't do that.
        let shown = sheet
        buttons(target: target)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .background { Rectangle().fill(.bar).ignoresSafeArea(edges: .bottom) }
            .overlay(alignment: .top) { Divider() }
            // Over the bar rather than in it, so the bar keeps its height.
            .overlay(alignment: .top) {
                if target == nil, !puzzleIDs.isEmpty {
                    Text(OrganizeProblem.severalSeries.errorDescription ?? "")
                        .quietText()
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: .rect(cornerRadius: Corner.barMessage))
                        .fixedSize(horizontal: false, vertical: true)
                        // No height of its own, so all of it stands above the bar.
                        .frame(height: 0, alignment: .bottom)
                        .offset(y: -8)
                }
            }
            .sheet(item: Binding { shown } set: { sheet = $0 }, onDismiss: tagged) { sheet in
                switch sheet {
                case .move(let series): MoveSheet(library: library, seriesID: series, puzzleIDs: puzzleIDs, onDone: onDone)
                case .tags: SelectionTagsSheet(library: library, puzzleIDs: puzzleIDs, undo: $tagUndo)
                }
            }
            .background { ErrorAlert(message: $errorMessage) }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Selected puzzles")
    }

    /// The one series all these puzzles are in. Nil for several or none:
    /// folders belong to a series, so there is nowhere to move them.
    static func commonSeries(of ids: Set<UUID>, in library: LibraryContents) -> UUID? {
        let owners = Set(library.puzzles.filter { ids.contains($0.id) }.map { library.series($0.seriesID)?.id })
        return owners.count == 1 ? owners.first ?? nil : nil
    }

    @ViewBuilder private func buttons(target: UUID?) -> some View {
        let isOff = puzzleIDs.isEmpty
        let move = button("Move", symbol: "folder") { target.map { sheet = .move(series: $0) } }.disabled(isOff || target == nil)
        let tags = button("Tags", symbol: "tag") { sheet = .tags }.disabled(isOff)
        let archive = button("Archive", symbol: "archivebox", action: archive).disabled(isOff)
        let delete = button("Delete", symbol: "trash", color: PageColor.delete, action: onDelete).disabled(isOff)
        if typeSize.isAccessibilitySize {
            Grid(horizontalSpacing: 8, verticalSpacing: 0) {
                GridRow { move; tags }
                GridRow { archive; delete }
            }
        } else {
            HStack(spacing: 0) { move; tags; archive; delete }
        }
    }

    private func button(_ title: String, symbol: String, color: Color = PageColor.link, action: @escaping () -> Void) -> some View {
        SelectionBarButton(title: title, symbol: typeSize.isAccessibilitySize ? nil : symbol, color: color, action: action)
    }

    private func tagged() {
        if let tagUndo { onTagged(tagUndo) }
        tagUndo = nil
    }

    private func archive() {
        let done = Organizing.run(in: modelContext, errorMessage: $errorMessage) { try $0.archive(LibrarySelection(puzzles: puzzleIDs)) }
        if let done { onDone(done) }
    }
}

/// One button of the bar, grey while it is off.
private struct SelectionBarButton: View {
    let title: String
    let symbol: String?
    let color: Color
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).font(.title3).frame(height: 26) }
                Text(title).font(symbol == nil ? .body.weight(.semibold) : .footnote.weight(.semibold)).fixedSize()
            }
            .foregroundStyle(isEnabled ? color : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 50)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityLabel(title)
    }
}
