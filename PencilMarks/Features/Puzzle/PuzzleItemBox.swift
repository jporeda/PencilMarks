// The box that changes one item of an open puzzle, in that puzzle only.

import SwiftUI

/// The item to change, and the value to start at.
struct PuzzleItemRequest: Identifiable, Hashable {
    let id = UUID()
    let item: ItemRef
    var property: ItemProperty.ID?
}

/// The box for an item that a series has too, without a way to delete it:
/// a puzzle's grid keeps its size.
struct PuzzleItemBox: View {
    let session: GridPuzzleSession
    let request: PuzzleItemRequest
    let onClose: () -> Void

    @State private var series: PuzzleSeries?

    init(session: GridPuzzleSession, request: PuzzleItemRequest, onClose: @escaping () -> Void) {
        self.session = session
        self.request = request
        self.onClose = onClose
        _series = State(initialValue: try? session.readSeries())
    }

    private var category: Int { request.item.category }

    var body: some View {
        ItemPopup(request: ItemPopupRequest(request.item.item, in: session.list(ofCategory: category, in: series)),
                  onSave: save, onNext: { index in
                      let list = session.list(ofCategory: category, in: series)
                      return list.items.indices.contains(index + 1) ? ItemPopupRequest(index + 1, in: list) : nil
                  },
                  onDelete: nil, onClose: onClose, note: "Changes stay in this puzzle.", opensAt: request.property)
    }

    private func save(_ old: String, to name: String, icon: ItemIcon, values: [ItemProperty.ID: String]) -> String? {
        guard let item = session.definition.categories[category].items.firstIndex(of: old) else { return "This item has changed. Close the box and open it again." }
        return session.changeItem(ItemRef(category: category, item: item), to: name, icon: icon, values: values, in: series)
    }
}
