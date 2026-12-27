// The row where one property of one item is filled in: a text box, and
// buttons with values that other items have.

import SwiftUI

/// A value is typed, or chosen with one tap. `onChange` gets every change
/// as it is made, so nothing is lost however the page is left.
struct ValueRow: View {
    /// The words beside the box: the property's name, or the item's.
    let label: String
    let item: String
    let property: ItemProperty
    let value: String?
    @Binding var choices: ValueChoices
    let focusID: String
    var focus: FocusState<String?>.Binding
    let onChange: (String) -> Void
    let onReturn: () -> Void

    @State private var text: String
    /// True from the first letter typed until the cursor leaves, while the
    /// buttons are those that start with the text.
    @State private var isTyping = false
    @Environment(\.dynamicTypeSize) private var typeSize

    init(label: String, item: String, property: ItemProperty, value: String?, choices: Binding<ValueChoices>,
         focusID: String, focus: FocusState<String?>.Binding, onChange: @escaping (String) -> Void,
         onReturn: @escaping () -> Void) {
        self.label = label
        self.item = item
        self.property = property
        self.value = value
        _choices = choices
        self.focusID = focusID
        self.focus = focus
        self.onChange = onChange
        self.onReturn = onReturn
        _text = State(initialValue: value ?? "")
    }

    var body: some View {
        let buttons = choices.buttons(for: item, typing: isTyping ? text : nil)
        VStack(alignment: .leading, spacing: 8) {
            LabelAndBox(isStacked: typeSize.isAccessibilitySize) {
                Text(label)
                    .fontWeight(.medium)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                field
            }
            if !buttons.isEmpty {
                WrappingRow(spacing: 8) {
                    ForEach(buttons, id: \.nameKey, content: button)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Values for \(property.name)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: focus.wrappedValue) { old, new in
            if old == focusID, new != focusID { finishTyping() }
        }
        .onChange(of: value) { _, new in
            if (new ?? "") != text.trimmed { text = new ?? "" }
        }
    }

    private var field: some View {
        HStack(alignment: .center, spacing: 0) {
            SeriesNameField(name: ItemProperty.notFilledIn, label: "\(property.name) for \(item)",
                            text: typedText, submitLabel: .next) {
                finishTyping()
                onReturn()
            }
            .keyboardType(property.usesNumbers ? .numbersAndPunctuation : .default)
            .focused(focus, equals: focusID)
            .padding(.leading, 10)
            .padding(.vertical, 10)
            if !text.isEmpty {
                Button(action: clear) {
                    // One size at every text size, so it stays inside its part of the box.
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Color.primary.opacity(0.6))
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear \(property.name) for \(item)")
            }
        }
        .frame(minHeight: 44)
        .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10))
    }

    private func button(_ choice: String) -> some View {
        let isChosen = choice.nameKey == text.nameKey
        return Button { choose(choice) } label: {
            HStack(spacing: 6) {
                if isChosen { Image(systemName: "checkmark").fontWeight(.semibold) }
                Text(choice).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(isChosen ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .frame(minWidth: 44, minHeight: 44)
            .background(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.secondarySystemFill)),
                        in: .rect(cornerRadius: 22))
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityHint("Fills in \(property.name) for \(item)")
    }

    // MARK: Changes

    private var typedText: Binding<String> {
        Binding { text } set: { new in
            guard new != text else { return }
            // What was there first stays as a button.
            if !isTyping { choices.note(text, for: item) }
            isTyping = true
            text = new
            onChange(new)
        }
    }

    private func finishTyping() {
        guard isTyping else { return }
        isTyping = false
        choices.note(text, for: item)
    }

    private func choose(_ choice: String) {
        focus.wrappedValue = nil
        guard choice.nameKey != text.nameKey else { return }
        // A few typed letters are not a value to keep.
        if !isTyping { choices.note(text, for: item) }
        isTyping = false
        text = choice
        choices.note(choice, for: item)
        onChange(choice)
        announce("\(property.name): \(choice)")
    }

    private func clear() {
        choices.note(text, for: item)
        isTyping = false
        text = ""
        onChange("")
        announce("\(property.name) cleared")
    }

    private func announce(_ words: String) {
        AccessibilityNotification.Announcement(words).post()
    }
}

extension ItemProperty {
    /// The property after this one, or nil after the last.
    func next(in properties: [ItemProperty]) -> ItemProperty? {
        properties.firstIndex(of: self).flatMap { properties.indices.contains($0 + 1) ? properties[$0 + 1] : nil }
    }
}

extension ValueChoices {
    /// The buttons of every property of a category, as they start.
    static func all(in list: SeriesList?) -> [ItemProperty.ID: ValueChoices] {
        guard let list else { return [:] }
        return Dictionary(uniqueKeysWithValues: list.properties.map { ($0.id, ValueChoices(property: $0, in: list)) })
    }

    /// One property's buttons out of those of a whole category.
    @MainActor
    static func binding(_ all: Binding<[ItemProperty.ID: ValueChoices]>, _ property: ItemProperty,
                        in list: SeriesList) -> Binding<ValueChoices> {
        Binding { all.wrappedValue[property.id] ?? ValueChoices(property: property, in: list) }
            set: { all.wrappedValue[property.id] = $0 }
    }
}

/// A label and a box beside it, which starts at the same place in every
/// row; or the label above the box, when it doesn't fit in its part.
struct LabelAndBox: Layout {
    /// Always one above the other, at the largest text sizes.
    let isStacked: Bool
    private static let share: CGFloat = 0.4
    private static let gap: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let (label, box) = sizes(subviews, width: width)
        let height = isBeside(subviews, width: width) ? max(label.height, box.height) : label.height + Self.gap + box.height
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (label, box) = sizes(subviews, width: bounds.width)
        if isBeside(subviews, width: bounds.width) {
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY - label.height / 2), proposal: .init(label))
            subviews[1].place(at: CGPoint(x: bounds.minX + bounds.width * Self.share + Self.gap,
                                          y: bounds.midY - box.height / 2), proposal: .init(box))
        } else {
            subviews[0].place(at: bounds.origin, proposal: .init(label))
            subviews[1].place(at: CGPoint(x: bounds.minX, y: bounds.minY + label.height + Self.gap), proposal: .init(box))
        }
    }

    private func isBeside(_ subviews: Subviews, width: CGFloat) -> Bool {
        !isStacked && subviews[0].sizeThatFits(.unspecified).width <= width * Self.share
    }

    private func sizes(_ subviews: Subviews, width: CGFloat) -> (label: CGSize, box: CGSize) {
        let boxWidth = isBeside(subviews, width: width) ? width * (1 - Self.share) - Self.gap : width
        let box = subviews[1].sizeThatFits(.init(width: boxWidth, height: nil))
        return (subviews[0].sizeThatFits(.init(width: width, height: nil)), CGSize(width: boxWidth, height: box.height))
    }
}

/// Views one after another, going on in a new line when one is full.
struct WrappingRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let places = places(of: subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? places.map(\.maxX).max() ?? 0, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, place) in zip(subviews, places(of: subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY), proposal: .init(place.size))
        }
    }

    private func places(of subviews: Subviews, width: CGFloat) -> [CGRect] {
        var places: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0
        for view in subviews {
            let ideal = view.sizeThatFits(.unspecified)
            let size = ideal.width <= width ? ideal : view.sizeThatFits(.init(width: width, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            places.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return places
    }
}

extension ScrollViewProxy {
    /// Puts a value row at the top once the keyboard has taken its room,
    /// so its buttons are in view too.
    @MainActor
    func showRow(_ id: String) {
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation { scrollTo(id, anchor: .top) }
        }
    }
}
