// An item's icon as a picture, the same on every screen.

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
        ItemIconTile(icon: icon, name: name, fontSize: 20, side: 40, corner: Corner.icon)
            .frame(width: 44, height: 44)
            .contentShape(.rect)
    }
}
