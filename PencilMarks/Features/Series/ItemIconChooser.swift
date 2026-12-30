// The chooser for an item's symbol and color.

import SwiftUI

/// The colors, a search field, then the symbols: suggested ones first, then
/// by group. While searching, the colors make way for the keyboard. `footer`
/// comes last in the part that scrolls.
struct ItemIconChooser<Footer: View>: View {
    let icon: ItemIcon
    let name: String
    let category: String
    @Binding var isSearching: Bool
    let onChoose: (ItemIcon) -> Void
    @ViewBuilder let footer: Footer

    @State private var search = ""
    @FocusState private var hasCursor: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private let columns = [GridItem(.adaptive(minimum: 44), spacing: 8)]

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // The box scrolls all of it at these sizes.
                VStack(alignment: .leading, spacing: 12) { choosers; symbols }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    choosers
                    ScrollView { symbols }.scrollIndicatorsFlash(onAppear: true)
                }
            }
        }
        .buttonStyle(.plain)
        .onChange(of: hasCursor) { _, typing in isSearching = typing }
    }

    @ViewBuilder private var choosers: some View {
        if !isSearching {
            heading("Color: \(icon.color.rawValue.capitalized)")
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(ItemIconColor.allCases, id: \.self) { color in
                    Button { onChoose(ItemIcon(symbol: icon.symbol, color: color, picture: icon.picture)) } label: { swatch(color) }
                        .accessibilityLabel(color.rawValue.capitalized)
                        .accessibilityAddTraits(color == icon.color ? .isSelected : [])
                }
            }
        }
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(PageColor.quietText).accessibilityHidden(true)
            TextField("Search icons", text: $search)
                .focused($hasCursor)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityLabel("Search icons")
        }
        .padding(10)
        .background(PageColor.field, in: .rect(cornerRadius: Corner.field))
    }

    private var symbols: some View {
        VStack(alignment: .leading, spacing: 12) {
            if search.trimmed.isEmpty {
                let suggested = ItemIconBank.suggestions(for: name, inCategory: category)
                grid("Suggested", [ItemIcon.letterSymbol] + suggested.map(\.symbol))
                ForEach(ItemIconBank.groups, id: \.name) { grid($0.name, $0.choices.map(\.symbol)) }
            } else {
                let found = ItemIconBank.search(search)
                if found.isEmpty {
                    Text(nothingFound).fixedSize(horizontal: false, vertical: true)
                } else {
                    grid("Found", found.map(\.symbol))
                }
            }
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var nothingFound: String {
        let shape = icon.shape(for: name)
        return "No icon for that. " + (icon.isLetter ? "The letter\(shape.dropFirst(6)) is used." : "\(shape) is kept.")
    }

    private func heading(_ words: String) -> some View {
        Text(words)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(PageColor.quietText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func grid(_ title: String, _ choices: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(title)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(choices, id: \.self) { symbol in
                    let choice = ItemIcon(symbol: symbol, color: icon.color)
                    let isChosen = icon.picture == nil && (symbol == icon.symbol || (choice.isLetter && icon.isLetter))
                    Button {
                        onChoose(choice)
                        // The keyboard of the search covers the box's buttons.
                        hasCursor = false
                    } label: {
                        ItemIconImage(icon: choice, name: name).overlay { ring(isOn: isChosen) }
                    }
                    .accessibilityLabel(choice.shape(for: name))
                    .accessibilityAddTraits(isChosen ? .isSelected : [])
                }
            }
        }
    }

    private func swatch(_ color: ItemIconColor) -> some View {
        let isChosen = color == icon.color
        return Circle()
            .fill(color.color)
            .frame(width: 34, height: 34)
            .overlay {
                if isChosen {
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .bold))
                        .foregroundStyle(PageColor.iconColorCheck(on: color.color))
                }
            }
            .frame(width: 44, height: 44)
            .overlay { Circle().strokeBorder(.tint, lineWidth: isChosen ? 3 : 0) }
            .contentShape(.rect)
    }

    private func ring(isOn: Bool) -> some View {
        RoundedRectangle(cornerRadius: Corner.iconChoice).strokeBorder(.tint, lineWidth: isOn ? 3 : 0)
    }
}

extension ItemIconChooser where Footer == EmptyView {
    init(icon: ItemIcon, name: String, category: String, isSearching: Binding<Bool>,
         onChoose: @escaping (ItemIcon) -> Void) {
        self.init(icon: icon, name: name, category: category, isSearching: isSearching,
                  onChoose: onChoose) { EmptyView() }
    }
}
