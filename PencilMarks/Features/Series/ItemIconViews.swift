// An item's icon as a picture, and the chooser for its symbol and color.

import SwiftUI

extension ItemIconColor {
    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .brown: .brown
        case .gray: .gray
        }
    }
}

extension ItemIcon {
    /// The icon of an item in words, such as "Star, blue" or "Letter A, blue".
    func spokenName(for name: String) -> String { "\(shape(for: name)), \(color.rawValue)" }

    /// What it shows: a symbol's name, or the letter.
    func shape(for name: String) -> String {
        picture != nil ? "Drawing from the page" : ItemIconBank.name(of: symbol) ?? "Letter \(Self.letter(in: name) ?? "")"
    }
}

/// What an icon shows: its symbol, or the name's letter, at any size, on a
/// tint of its own color. A letter with no name yet is a gray tag. Every
/// screen draws icons with this, so they look the same everywhere.
struct ItemIconTile: View {
    let icon: ItemIcon
    let name: String
    /// Two letters to draw in place of the icon, where another name has the same one.
    var letters: String?
    let fontSize: CGFloat
    let side: CGFloat
    let corner: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let letter = ItemIcon.letter(in: name)
        let color = icon.isLetter && letter == nil ? Color.gray : icon.color.color
        Group {
            if let letters {
                Text(letters).font(.system(size: fontSize * 0.85, weight: .bold)).fontWidth(.condensed).fixedSize()
            } else if let drawing = icon.picture.flatMap(UIImage.init(data:)) {
                Image(uiImage: drawing).renderingMode(.template).resizable().scaledToFit()
                    .frame(width: fontSize * 1.3, height: fontSize * 1.3)
            } else if !icon.isLetter {
                Image(systemName: icon.symbol)
            } else if let letter {
                Text(letter).fontWeight(.bold)
            } else {
                Image(systemName: "tag.fill")
            }
        }
        .font(.system(size: fontSize))
        // Darker than its tint (lighter in dark mode), so a yellow letter can be read.
        .foregroundStyle(color.mix(with: colorScheme == .dark ? .white : .black, by: 0.35))
        .frame(width: side, height: side)
        .background(color.opacity(0.18), in: .rect(cornerRadius: corner))
    }
}

/// An item's icon at the size used in lists and boxes, with room for a finger.
struct ItemIconImage: View {
    let icon: ItemIcon
    let name: String

    var body: some View {
        ItemIconTile(icon: icon, name: name, fontSize: 20, side: 40, corner: 10)
            .frame(width: 44, height: 44)
            .contentShape(.rect)
    }
}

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
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("Search icons", text: $search)
                .focused($hasCursor)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityLabel("Search icons")
        }
        .padding(10)
        .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10))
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
            .foregroundStyle(.secondary)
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
                    Button { onChoose(choice) } label: {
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
                if isChosen { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white) }
            }
            .frame(width: 44, height: 44)
            .overlay { Circle().strokeBorder(.tint, lineWidth: isChosen ? 3 : 0) }
            .contentShape(.rect)
    }

    private func ring(isOn: Bool) -> some View {
        RoundedRectangle(cornerRadius: 12).strokeBorder(.tint, lineWidth: isOn ? 3 : 0)
    }
}

extension ItemIconChooser where Footer == EmptyView {
    init(icon: ItemIcon, name: String, category: String, isSearching: Binding<Bool>,
         onChoose: @escaping (ItemIcon) -> Void) {
        self.init(icon: icon, name: name, category: category, isSearching: isSearching,
                  onChoose: onChoose) { EmptyView() }
    }
}
