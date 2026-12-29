// The panel over the clue box in which a person chooses how far the names beside the grid lean.

import Observation
import SwiftUI

/// Whether the angles are being chosen. Meanwhile the grid can be looked at and not marked, and every control
/// but the panel's is off.
@MainActor
@Observable
final class NameAnglesChoice {
    private(set) var isOn = false
    /// A finger is on a slider, and the grid follows it at once and not in a movement of its own.
    var isSliding = false

    func open() { isOn = true }
    func close() { (isOn, isSliding) = (false, false) }
}

extension EnvironmentValues {
    /// The grid's size follows a finger, so nothing around it glides or fades to its new place.
    @Entry var followsFinger = false
}

/// A slider for the names on top and one for those at the side. What they choose counts for every puzzle.
struct NameAnglesPanel: View {
    let choice: NameAnglesChoice
    /// What was chosen, for this puzzle or another. Nil is the best the app knows.
    @Binding var asked: NameAngles
    /// How the names lean now.
    let now: NameAngles
    /// Works out the largest angles for this puzzle.
    let limits: () -> NameAngleLimits

    /// Worked out when the panel opens and after each choice, as what one edge can do depends on the other.
    @State private var known: NameAngleLimits?
    /// The angle a finger on a row started from.
    @State private var start: Int?
    /// Also goes off when iOS takes the finger away, as for a call.
    @GestureState private var isDragging = false
    @State private var sliderWidth: CGFloat = 200

    var body: some View {
        HStack(spacing: 8) {
            VStack(spacing: 0) {
                row("Top names", .top)
                row("Side names", .side)
            }
            VStack(spacing: 0) {
                button("Best", isOn: asked != .best) { choose(.best) }
                    .accessibilityHint("Leans the names as the app thinks best")
                button("Done", isOn: true, action: choice.close)
            }
            .frame(width: Self.buttonWidth)
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PageColor.card, in: .rect(cornerRadius: Corner.anglesPanel))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Name Angles")
        .onAppear { known = limits() }
        .onChange(of: isDragging) { _, isDragging in
            choice.isSliding = isDragging
            guard !isDragging else { return }
            start = nil
            known = limits()
        }
    }

    private static let buttonWidth: CGFloat = 64
    /// The room for the words, as wide as the longer of the two.
    private static let words = BoardFonts.measurer(size: 15).wordWidth("Side names").rounded(.up) + 2
    /// The room for the angle, or for the longer word in its place.
    private static let angle = BoardFonts.measurer(size: 15).wordWidth("Level").rounded(.up) + 2
    private static let step = 5
    /// About the width of a slider's thumb, which stays within the slider.
    private static let thumb: CGFloat = 38

    @ViewBuilder
    private func row(_ title: String, _ edge: NameLean.Edge) -> some View {
        let most = known?[edge] ?? 0, value = known?.value(edge, asked: asked, now: now) ?? Int(now[edge] ?? 0)
        // Names that fit over their columns have no angle.
        let isLevel = now[edge] == nil
        HStack(spacing: 8) {
            Text(title).frame(width: Self.words, alignment: .leading)
            // It takes touches only on its thumb, which is less than a finger's height. So all of the row takes them for it.
            Slider(value: .constant(Double(value)), in: 0...Double(max(1, most))) { Text(title) }
                .allowsHitTesting(false)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { sliderWidth = $0 }
                .disabled(most == 0)
                .accessibilityValue(isLevel ? "Level" : "\(value) degrees")
                .accessibilityHint(isLevel ? "They fit without leaning here" : "")
                .accessibilityAdjustableAction { direction in
                    let next = value + (direction == .increment ? Self.step : -Self.step)
                    choose(min(most, max(0, next)), edge, from: value)
                    known = limits()
                }
            Text(isLevel ? "Level" : "\(value)°").monospacedDigit()
                .frame(width: Self.angle, alignment: .trailing)
                .accessibilityHidden(true)
        }
        .font(.system(size: 15, weight: .semibold))
        .lineLimit(1)
        .frame(height: 44)
        .contentShape(Rectangle())
        .gesture(drag(edge, value: value, most: most))
    }

    /// The thumb goes as far as the finger, from wherever that starts.
    private func drag(_ edge: NameLean.Edge, value: Int, most: Int) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { finger in
                let from = start ?? value
                start = from
                let moved = finger.translation.width / max(1, sliderWidth - Self.thumb) * CGFloat(most)
                choose(min(most, max(0, from + Int(moved.rounded()))), edge, from: value)
            }
    }

    private func button(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(isOn ? PageColor.link : PageColor.off)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlButtonStyle())
        .disabled(!isOn)
    }

    private func choose(_ degrees: Int, _ edge: NameLean.Edge, from value: Int) {
        guard degrees != value else { return }
        asked[edge] = CGFloat(degrees)
    }

    private func choose(_ angles: NameAngles) {
        asked = angles
        known = limits()
    }
}
