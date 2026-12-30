// The page that puts a category's properties in another order.

import SwiftUI

/// Every property with an arrow up and down, and three lines to drag it by. The order belongs to the category,
/// so every item shows its values in it. It is pushed from `PropertiesPage`, whose Cancel puts the old order back.
struct PropertyOrderPage: View {
    let editor: ListEditor
    @State private var failure: String?

    var body: some View {
        let properties = editor.list?.properties ?? []
        List {
            Section {
                if let failure { SeriesProblemLabel(problem: failure) }
                ForEach(Array(properties.enumerated()), id: \.element.id) { index, property in
                    HStack(spacing: 0) {
                        Text(property.name)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        arrow("chevron.up", "Move \(property.name) up", from: index, to: index - 1).disabled(index == 0)
                        arrow("chevron.down", "Move \(property.name) down", from: index, to: index + 1)
                            .disabled(index == properties.count - 1)
                    }
                    .buttonStyle(.borderless)
                }
                .onMove { source, place in
                    guard let from = source.first else { return }
                    move(from: from, to: place > from ? place - 1 : place)
                }
            } header: {
                Text("Properties of \(editor.list?.name ?? "")").textCase(nil)
            } footer: {
                Text("Tap the arrows, or drag the three lines. Every item shows its properties in this order.")
            }
        }
        // Shows the three lines.
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Property Order")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func arrow(_ symbol: String, _ label: String, from index: Int, to place: Int) -> some View {
        Button { move(from: index, to: place) } label: {
            Image(systemName: symbol).fontWeight(.semibold).frame(minWidth: 44, minHeight: 44).contentShape(.rect)
        }
        .accessibilityLabel(label)
    }

    private func move(from index: Int, to place: Int) {
        guard index != place else { return }
        failure = editor.changeList { try $0.moveProperty(from: index, to: place) }
        let words = failure ?? "Moved. Now \(place + 1) of \(editor.list?.properties.count ?? 0)."
        AccessibilityNotification.Announcement(words).post()
    }
}
