// What chooses the names or icons at the edges of a grid, and the way to a category's page.

import SwiftUI

/// Names and Icons for larger text, each on or off.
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
        let isOn = labels.contains(kind)
        Button { labels.formSymmetricDifference(kind) } label: {
            ControlLabel(title: title, symbol: symbol, isLarge: false)
                .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
                .controlBackground(isOn ? PageColor.shown : PageColor.card, isLarge: false)
                // An outline, so that being on doesn't depend on a shade of color.
                .overlay { if isOn { RoundedRectangle(cornerRadius: 10).strokeBorder(PageColor.shownText, lineWidth: 2.5) } }
        }
        .buttonStyle(ControlButtonStyle())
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
        .buttonStyle(ControlButtonStyle())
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
                    .buttonStyle(ControlButtonStyle())
                    .accessibilityLabel("Zoom in on \(session.definition.sectionName(session.place.section))")
            }
            SectionPad(definition: session.definition, from: session.place.section, size: CGSize(width: WholeGridRoom.largeRow, height: WholeGridRoom.largeRow),
                       onMove: session.open)
        }
        .frame(height: WholeGridRoom.largeRow)
        .padding(.horizontal, WholeGridRoom.margin)
    }

    private func button(_ title: String, _ kind: WholeGridLabels) -> some View {
        let isOn = labels.contains(kind)
        return Button { labels.formSymmetricDifference(kind) } label: { word(title, isOn: isOn) }
            .buttonStyle(ControlButtonStyle())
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
