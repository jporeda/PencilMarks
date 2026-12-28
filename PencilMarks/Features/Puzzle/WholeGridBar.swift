// What chooses the names or icons at the edges of the whole grid.

import SwiftUI

/// Names and Icons, of which at most one is on.
struct WholeGridButtons: View {
    let size: CGSize
    let isStacked: Bool
    @Binding var labels: WholeGridLabels

    var body: some View {
        let stack = isStacked ? AnyLayout(VStackLayout(spacing: WholeGridRoom.between))
            : AnyLayout(HStackLayout(spacing: WholeGridRoom.between))
        stack {
            Group {
                WholeGridLabelButton(title: "Names", kind: .names, labels: $labels)
                WholeGridLabelButton(title: "Icons", kind: .icons, symbol: "star.square", labels: $labels)
            }
            .frame(width: size.width, height: size.height)
        }
    }
}

/// Names or Icons, filling the room it is given.
struct WholeGridLabelButton: View {
    let title: String
    let kind: WholeGridLabels
    /// Names is only its word.
    var symbol: String?
    @Binding var labels: WholeGridLabels

    var body: some View {
        let isOn = labels == kind
        Button { labels = labels.tapping(kind) } label: {
            ControlLabel(title: title, symbol: symbol, isLarge: false)
                .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
                .controlBackground(isOn ? PageColor.shown : PageColor.card, isLarge: false)
                // An outline, so that being on doesn't depend on a shade of color.
                .overlay { if isOn { RoundedRectangle(cornerRadius: 10).strokeBorder(PageColor.shownText, lineWidth: 2.5) } }
        }
        .buttonStyle(.plain)
        .labelsAccessibility(title, isOn: isOn)
    }
}

/// A switch between names and icons for one section, where one of them always
/// shows. A tap anywhere on it slides it to the other side. Its sides are one
/// over the other, so it takes no more room than a button.
struct LabelsSwitch: View {
    @Binding var labels: WholeGridLabels
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let showsIcons = labels == .icons
        Button { labels = showsIcons ? .names : .icons } label: {
            VStack(spacing: 0) {
                side("Names", isOn: !showsIcons)
                side("Icons", isOn: showsIcons)
            }
            .background {
                GeometryReader { proxy in
                    RoundedRectangle(cornerRadius: 8)
                        .fill(PageColor.shown)
                        // An outline, so that being on doesn't depend on a shade of color.
                        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(PageColor.shownText, lineWidth: 2) }
                        .frame(height: proxy.size.height / 2)
                        .offset(y: showsIcons ? proxy.size.height / 2 : 0)
                        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: showsIcons)
                }
            }
            .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Names or Icons")
        .accessibilityValue(showsIcons ? "Icons" : "Names")
        .accessibilityInputLabels(["Names", "Icons", "Names or Icons"])
        .accessibilityAddTraits(.isToggle)
        .accessibilityHint("Switches what is beside the squares")
    }

    private func side(_ title: String, isOn: Bool) -> some View {
        ControlLabel(title: title, symbol: nil, isLarge: false)
            .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
    }
}

/// Opens the page about one category.
struct CategoryButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ControlLabel(title: "Category", symbol: "person.text.rectangle", isLarge: false)
                .foregroundStyle(PageColor.link)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("View Category")
        .accessibilityInputLabels(["Category", "View Category"])
        .accessibilityHint("Shows the items of a category and their values")
    }
}

/// One of the whole grid's buttons, filling the room it is given.
struct WholeGridControlButton: View {
    let control: WholeGridCorner.Control
    let session: GridPuzzleSession
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onCategory: () -> Void
    let onZoom: () -> Void

    var body: some View {
        switch control {
        case .names: WholeGridLabelButton(title: "Names", kind: .names, labels: $labels)
        case .icons: WholeGridLabelButton(title: "Icons", kind: .icons, symbol: "star.square", labels: $labels)
        case .clues: PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
        case .matches: PartButton(part: .matches, symbol: "tablecells", tab: $tab)
        case .notes: PartButton(part: .notes, symbol: "note.text", tab: $tab)
        case .category: CategoryButton(action: onCategory)
        case .zoom: ZoomButton(session: session, action: onZoom)
        case .highlight: HighlightButton(session: session, isLarge: false)
        case .tool: ToolMenu(session: session, isLarge: false)
        case .crossOut: CrossOutButton(session: session)
        }
    }
}

/// The buttons and arrows under a grid that slides, or has very small sections:
/// two rows of seven places of one size, as low as a finger allows, so the grid keeps its height.
struct WholeGridPanel: View {
    let session: GridPuzzleSession
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onCategory: () -> Void
    let onZoom: () -> Void

    static let height: CGFloat = 44 * 2 + WholeGridCorner.between

    /// The width of each button.
    static func button(width: CGFloat) -> CGFloat {
        ((width - ControlPanelMetrics.margin * 2 - WholeGridCorner.between * 6) / 7).rounded(.down)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = Self.button(width: proxy.size.width + ControlPanelMetrics.margin * 2)
            VStack(spacing: WholeGridCorner.between) {
                HStack(spacing: WholeGridCorner.between) {
                    ForEach([WholeGridCorner.Control.clues, .matches, .notes, .category, .icons], id: \.self, content: button)
                    arrow(.up)
                    button(.zoom)
                }
                HStack(spacing: WholeGridCorner.between) {
                    ForEach([WholeGridCorner.Control.highlight, .crossOut, .names, .tool], id: \.self, content: button)
                    ForEach([SectionDirection.left, .down, .right], id: \.self, content: arrow)
                }
            }
            .environment(\.smallWords, SmallWords(buttons: WholeGridCorner.Control.allCases.map { ($0, width) }))
        }
        .frame(height: Self.height)
        .padding(.horizontal, ControlPanelMetrics.margin)
    }

    private func button(_ control: WholeGridCorner.Control) -> some View {
        WholeGridControlButton(control: control, session: session, labels: $labels, tab: $tab, onCategory: onCategory, onZoom: onZoom).frame(maxWidth: .infinity)
    }

    private func arrow(_ direction: SectionDirection) -> some View {
        SectionArrow(direction: direction, definition: session.definition, from: session.place.section, onMove: session.open).frame(maxWidth: .infinity)
    }
}

/// The row under a grid with no room for the buttons in its corner. The
/// small picture says which section is open, which may be out of view.
struct WholeGridStrip: View {
    let session: GridPuzzleSession
    let size: CGSize
    @Binding var labels: WholeGridLabels

    var body: some View {
        HStack(spacing: 0) {
            StaircasePicture(definition: session.definition, open: session.place.section,
                             highlighted: session.highlightedSections, crossing: session.crossingSections)
                .frame(width: size.height, height: size.height)
            Spacer(minLength: 0)
            WholeGridButtons(size: size, isStacked: false, labels: $labels)
        }
        .padding(.horizontal, WholeGridRoom.margin)
    }
}

/// Names, Icons, Zoom and the arrows at the largest text sizes, whose
/// bottom bar has no room for them.
struct WholeGridRow: View {
    let session: GridPuzzleSession
    @Binding var labels: WholeGridLabels
    let onZoom: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    button("Names", .names)
                    button("Icons", .icons)
                }
                Button(action: onZoom) { word("Zoom", isOn: false) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Zoom in on \(session.definition.sectionName(session.place.section))")
            }
            SectionPad(definition: session.definition, from: session.place.section, size: CGSize(width: WholeGridRoom.largeRow, height: WholeGridRoom.largeRow),
                       onMove: session.open)
        }
        .frame(height: WholeGridRoom.largeRow)
        .padding(.horizontal, WholeGridRoom.margin)
    }

    private func button(_ title: String, _ kind: WholeGridLabels) -> some View {
        let isOn = labels == kind
        return Button { labels = labels.tapping(kind) } label: { word(title, isOn: isOn) }
            .buttonStyle(.plain)
            .labelsAccessibility(title, isOn: isOn)
    }

    private func word(_ title: String, isOn: Bool) -> some View {
        HStack(spacing: 6) {
            if isOn { Image(systemName: "checkmark").accessibilityHidden(true) }
            Text(title).lineLimit(1).minimumScaleFactor(0.6)
        }
        .font(.system(size: 24, weight: .semibold))
        .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .controlBackground(isOn ? PageColor.shown : PageColor.card, isLarge: false)
    }
}

private extension View {
    func labelsAccessibility(_ title: String, isOn: Bool) -> some View {
        accessibilityLabel(title)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .accessibilityHint(isOn ? "Hides them" : "Shows \(title.lowercased()) beside the grid")
    }
}
