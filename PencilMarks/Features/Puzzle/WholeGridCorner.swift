// Every button of the whole grid, in the corners the grid leaves empty:
// how they fit there, and how they look.

import SwiftUI

/// Where the buttons go. They are square and in rows. Most are at the bottom
/// right, beside the staircase; when that is too small, the first ones are at
/// the top left, where the names down the side and across the top meet. Pure maths.
struct WholeGridCorner: Equatable {
    enum Control: CaseIterable {
        case names, icons, clues, matches, notes, select, highlight, tool
        /// Goes to the next section, where the four arrows have no room.
        case next
    }

    /// Which of the two corners.
    enum Corner { case topLeft, bottomRight }

    struct Slot: Equatable, Identifiable {
        let control: Control
        let corner: Corner
        /// Counted from the row and the column at the corner's own edges.
        let row: Int
        let column: Int
        var id: Control { control }
    }

    /// The room the grid leaves.
    struct Room {
        /// The side of a section, and how many are in the top row.
        var part: CGFloat
        var columns: Int
        /// The room at the right of the grid.
        var beside: CGFloat = 0
        /// The room above the names at the side.
        var topLeft = CGSize.zero
        /// How much higher the top left can be made, by moving the grid down.
        var spare: CGFloat = 0
    }

    /// The side of a button.
    let side: CGFloat
    /// Whether the four arrows are at the bottom right, as large as four buttons.
    let hasArrows: Bool
    /// In reading order.
    let slots: [Slot]

    static let between: CGFloat = 3
    /// The space between the buttons and the sections beside them.
    private static let clear: CGFloat = 3
    private static let leastSide: CGFloat = 41
    private static let mostSide: CGFloat = 64
    /// The largest buttons that the grid moves down for.
    private static let sideInSpare: CGFloat = 44

    var arrows: CGFloat { side * 2 + Self.between }

    /// The size of the buttons in a corner together.
    func size(of corner: Corner) -> CGSize {
        let inIt = slots.filter { $0.corner == corner }
        let least = hasArrows && corner == .bottomRight ? 2 : 0
        func length(_ last: Int?) -> CGFloat { max(0, CGFloat(max(least, (last ?? -1) + 1)) * (side + Self.between) - Self.between) }
        return CGSize(width: length(inIt.map(\.column).max()), height: length(inIt.map(\.row).max()))
    }

    private init(side: CGFloat, hasArrows: Bool, slots: [Slot]) {
        self.side = side
        self.hasArrows = hasArrows
        self.slots = slots
    }

    /// How far the grid moves down so that the buttons at the top left clear its side names.
    func above(head: CGFloat) -> CGFloat {
        let height = size(of: .topLeft).height
        return height > 0 ? max(0, height + Self.clear - head) : 0
    }

    /// The middle of a button, from the top left of its corner's `size`.
    func middle(of slot: Slot) -> CGPoint {
        let across = CGFloat(slot.column) * (side + Self.between) + side / 2
        let along = CGFloat(slot.row) * (side + Self.between) + side / 2
        guard slot.corner == .bottomRight else { return CGPoint(x: across, y: along) }
        let size = size(of: .bottomRight)
        return CGPoint(x: size.width - across, y: size.height - along)
    }

    /// The largest buttons that all fit, at the bottom right alone if they
    /// can be, or nil when they would be too small to hit or to read.
    ///
    /// `others` are the rooms with the other labels on. The buttons are then the
    /// same size in all of them, with Names and Icons in the same places, so a
    /// second tap never lands on something else. Others that don't fit are left out.
    init?(room: Room, others: [Room] = [], textScale: CGFloat) {
        let least = (Self.leastSide * max(1, textScale)).rounded(.up)
        guard least <= Self.mostSide else { return nil }
        let rooms = [room] + others
        // In a corner of one section the arrows would leave the buttons too small to read.
        for hasArrows in room.columns > 2 ? [true, false] : [false] {
            // At the bottom right alone, then above the side names, then with the grid moved down.
            for stage in 1...3 {
                for side in stride(from: stage == 3 ? max(least, Self.sideInSpare) : Self.mostSide, through: least, by: -1) {
                    let places = rooms.map { Self.places(side: side, room: $0, hasArrows: hasArrows) }
                    let shared = places[0].filter { place in places.allSatisfy { $0.contains(place) } }
                    guard shared.count > 1 else { continue }
                    let labels = Array(shared.suffix(2))
                    let slots = zip(rooms, places).map { room, places in
                        let heights = [0, room.topLeft.height, room.topLeft.height + room.spare].prefix(stage)
                        return heights.lazy.compactMap {
                            Self.slots(side: side, room: room, places: places, labels: labels, hasArrows: hasArrows, topLeft: $0)
                        }.first
                    }
                    guard let first = slots[0], !slots.contains(nil) else { continue }
                    self.init(side: side, hasArrows: hasArrows, slots: first)
                    return
                }
            }
        }
        guard !others.isEmpty else { return nil }
        self.init(room: room, textScale: textScale)
    }

    /// How many buttons fit in each row at the bottom right, from the bottom
    /// up. A row is as wide as the staircase leaves at the row's top.
    private static func rows(side: CGFloat, room: Room) -> [Int] {
        var rows: [Int] = []
        while true {
            let top = CGFloat(rows.count + 1) * (side + between) - between + clear
            let free = room.columns - Int((top / room.part).rounded(.up))
            let count = Int(((room.part * CGFloat(max(0, free)) + room.beside - clear + between) / (side + between)).rounded(.down))
            guard free > 0, count > 0 else { return rows }
            rows.append(count)
        }
    }

    /// A place at the bottom right.
    private struct Place: Equatable {
        let row: Int
        let column: Int
    }

    /// The places at the bottom right, nearest the corner first; none when the arrows don't fit.
    private static func places(side: CGFloat, room: Room, hasArrows: Bool) -> [Place] {
        let rows = rows(side: side, room: room)
        if hasArrows, rows.count < 2 || rows[0] < 2 || rows[1] < 2 { return [] }
        return rows.enumerated().flatMap { row, count in
            (0..<count).filter { !(hasArrows && row < 2 && $0 < 2) }.map { Place(row: row, column: $0) }
        }
    }

    /// Names and Icons in the places of `labels`, and the others around them.
    private static func slots(side: CGFloat, room: Room, places: [Place], labels: [Place], hasArrows: Bool,
                              topLeft: CGFloat) -> [Slot]? {
        let controls = Control.allCases.filter { $0 != .names && $0 != .icons && ($0 != .next || !hasArrows) }
        let free = places.filter { !labels.contains($0) }
        var first: [Slot] = []
        if topLeft > 0 {
            func count(_ length: CGFloat) -> Int { max(0, Int(((length - clear + between) / (side + between)).rounded(.down))) }
            let columns = count(room.topLeft.width), missing = controls.count - free.count
            guard columns > 0, missing > 0 else { return nil }
            // Whole rows, so that none is left with one button.
            let filled = (missing + columns - 1) / columns
            guard filled <= count(topLeft) else { return nil }
            first = controls.prefix(filled * columns).enumerated().map { index, control in
                Slot(control: control, corner: .topLeft, row: index / columns, column: index % columns)
            }
        }
        let rest = controls.dropFirst(first.count)
        guard free.count >= rest.count else { return nil }
        // The last ones, used most, are the nearest to the thumb.
        let around = zip(rest.reversed(), free).map { Slot(control: $0, corner: .bottomRight, row: $1.row, column: $1.column) }
        let own = zip([Control.icons, .names], labels).map { Slot(control: $0, corner: .bottomRight, row: $1.row, column: $1.column) }
        return first + (around + own).sorted { ($1.row, $1.column) < ($0.row, $0.column) }
    }
}

/// The buttons in one of the corners, in their places.
struct WholeGridControls: View {
    let session: GridPuzzleSession
    let layout: WholeGridCorner
    let corner: WholeGridCorner.Corner
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onSelect: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear.allowsHitTesting(false)
            ForEach(layout.slots.filter { $0.corner == corner }) { slot in
                button(slot.control)
                    .frame(width: layout.side, height: layout.side)
                    .position(layout.middle(of: slot))
            }
            if layout.hasArrows, corner == .bottomRight {
                SectionPad(definition: session.definition, from: session.place.section, side: layout.arrows,
                           onMove: session.open)
            }
        }
        .environment(\.smallControlSide, layout.side)
        .frame(width: layout.size(of: corner).width, height: layout.size(of: corner).height)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func button(_ control: WholeGridCorner.Control) -> some View {
        switch control {
        case .names: WholeGridLabelButton(title: "Names", kind: .names, symbol: "textformat", labels: $labels)
        case .icons: WholeGridLabelButton(title: "Icons", kind: .icons, symbol: "star.square", labels: $labels)
        case .clues: PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
        case .matches: PartButton(part: .matches, symbol: "tablecells", tab: $tab)
        case .notes: PartButton(part: .notes, symbol: "note.text", tab: $tab)
        case .select: SelectSectionButton(session: session, action: onSelect)
        case .highlight: HighlightButton(session: session, isLarge: false)
        case .tool: ToolMenu(session: session, isLarge: false)
        case .next:
            Button { session.stepSection(by: 1) } label: {
                ControlLabel(title: "Next", symbol: "arrow.forward.square", isLarge: false)
                    .foregroundStyle(PageColor.link)
                    .controlBackground(PageColor.card, isLarge: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Next Section")
        }
    }
}

extension EnvironmentValues {
    /// The side of the small square buttons in the whole grid's corner; nil for buttons of the usual size.
    @Entry var smallControlSide: CGFloat?
}
