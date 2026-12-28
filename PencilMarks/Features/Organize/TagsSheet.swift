// The sheet with every tag: to filter by them, and to add, rename and delete them.

import SwiftData
import SwiftUI

/// Every tag with how much it is used. Ticking one filters the page behind.
/// A tag made here comes last until the sheet closes, so no row moves.
struct TagsSheet: View {
    let library: LibraryContents
    let seriesID: UUID?
    /// The tags the page behind is filtered by; nil when it isn't a list,
    /// and then there is nothing to tick.
    var chosen: Binding<Set<UUID>>?
    @Binding var undo: OrganizeUndo?

    @Environment(\.modelContext) private var modelContext
    @State private var order = KeptTagOrder()
    @State private var naming: NameBoxRequest?
    @State private var errorMessage: String?

    var body: some View {
        OrganizeSheet(title: "Tags", undo: $undo, isCovered: naming != nil) {
            List {
                Section {
                    Button("New Tag", systemImage: "plus") { naming = .init(kind: .newTag(on: [])) }
                        .foregroundStyle(PageColor.link)
                }
                Section {
                    ForEach(order.sorted(library.tagUses(in: seriesID))) { row($0) }
                } footer: {
                    Text(chosen == nil ? "All your series share these tags."
                         : "Tick tags to see only puzzles that have them. All your series share these tags.")
                }
            }
        }
        .onChange(of: library.tags.map(\.id), initial: true) { order.follow(library.tags) }
        .nameBox($naming) { undo = $0 }
        .background { ErrorAlert(message: $errorMessage) }
    }

    private func row(_ use: TagUse) -> some View {
        MoreRow(moreLabel: "More for \(use.tag.title)") {
            if let chosen {
                let isOn = chosen.wrappedValue.contains(use.id)
                Button { chosen.wrappedValue.formSymmetricDifference([use.id]) } label: {
                    HStack(spacing: 12) {
                        SelectionCircle(mark: isOn ? .all : .none)
                        words(use)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(use.tag.title)
                .accessibilityValue("\(use.detail), \(isOn ? "selected" : "not selected")")
                .accessibilityAddTraits(.isButton)
            } else {
                words(use).accessibilityElement(children: .combine)
            }
        } menu: {
            Button("Rename Tag", systemImage: "pencil") { naming = .init(kind: .renameTag(use.id)) }
            Divider()
            Button("Delete Tag", systemImage: "trash", role: .destructive) { delete(use.id) }
        }
    }

    private func words(_ use: TagUse) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(use.tag.title).font(.headline).fixedSize(horizontal: false, vertical: true)
            Text(use.detail).quietText()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    private func delete(_ id: UUID) {
        if let done = Organizing.run(in: modelContext, errorMessage: $errorMessage, { try $0.deleteTag(id) }) { undo = done }
    }
}
