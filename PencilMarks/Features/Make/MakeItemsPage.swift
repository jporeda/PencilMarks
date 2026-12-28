// The items of one category to put in a puzzle the app makes. Next goes to
// the following category without going back.

import SwiftUI

/// Ticks items straight into the form. Places left over are filled at random.
struct MakeItemsPage: View {
    @Binding var form: SeriesPuzzleForm
    @State private var list: SeriesList
    @Environment(\.dismiss) private var dismiss

    init(form: Binding<SeriesPuzzleForm>, start: SeriesList) {
        _form = form
        _list = State(initialValue: start)
    }

    var body: some View {
        let picked = form.pickedItems(in: list)
        let next = form.list(after: list)
        List {
            Section {
                // Always present, so the names below never move.
                Button("All at Random", systemImage: "dice") { form.pickNone(in: list) }
                    .disabled(picked.isEmpty)
                    .foregroundStyle(picked.isEmpty ? Color.secondary : PageColor.link)
                ForEach(list.items, id: \.self) { item in
                    MakeItemRow(name: item, icon: list.icon(for: item), isPicked: form.isPicked(item, in: list)) {
                        form.pick(item, in: list)
                    }
                    .disabled(!form.canPick(item, in: list))
                }
            } header: {
                Text("\(picked.count) picked, \(form.itemCount - picked.count) at random").textCase(nil)
            } footer: {
                if let limit = form.pickLimitText(for: list) { Text(limit) }
            }
        }
        // Starts at the top for each category.
        .id(list.id)
        .navigationTitle(list.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(next == nil ? "Done" : "Next") {
                    if let next { list = next } else { dismiss() }
                }
            }
        }
    }
}

/// One item with its tick and icon. The whole row is the button and the name wraps.
private struct MakeItemRow: View {
    let name: String
    let icon: ItemIcon
    let isPicked: Bool
    let toggle: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isPicked ? Color.accentColor : Color.secondary)
                ItemIconImage(icon: icon, name: name)
                Text(name)
                    .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(name)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}
