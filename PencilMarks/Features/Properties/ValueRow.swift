// The row where one property of one item is filled in.

import SwiftUI

/// A label and a text box. `onChange` gets every change as it is made, so
/// nothing is lost however the page is left. No value is ever suggested.
struct ValueRow: View {
    /// The words beside the box: the property's name, or the item's.
    let label: String
    let item: String
    let property: ItemProperty
    let value: String?
    let focusID: String
    var focus: FocusState<String?>.Binding
    /// What the keyboard's Return key says.
    let submitLabel: SubmitLabel
    let onChange: (String) -> Void
    let onReturn: () -> Void

    @State private var text: String
    @Environment(\.dynamicTypeSize) private var typeSize

    init(label: String, item: String, property: ItemProperty, value: String?,
         focusID: String, focus: FocusState<String?>.Binding, submitLabel: SubmitLabel = .next, onChange: @escaping (String) -> Void,
         onReturn: @escaping () -> Void) {
        self.label = label
        self.item = item
        self.property = property
        self.value = value
        self.focusID = focusID
        self.focus = focus
        self.submitLabel = submitLabel
        self.onChange = onChange
        self.onReturn = onReturn
        _text = State(initialValue: value ?? "")
    }

    var body: some View {
        LabelAndBox(isStacked: typeSize.isAccessibilitySize, valueWidth: valueWidth) {
            Text(label)
                .fontWeight(.medium)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            field
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: value) { _, new in
            if (new ?? "") != text.trimmed { text = new ?? "" }
        }
    }

    private var field: some View {
        SeriesNameField(name: ItemProperty.notFilledIn, label: "\(property.name) for \(item)",
                        text: typedText, submitLabel: submitLabel, onReturn: onReturn)
        .keyboardType(property.usesNumbers ? .numbersAndPunctuation : .default)
        .focused(focus, equals: focusID)
        .padding(Self.padding)
        .frame(minHeight: 44)
        .background(PageColor.field, in: .rect(cornerRadius: Corner.field))
    }

    /// The space around the words in the box.
    private static let padding: CGFloat = 10

    /// What the box needs for the value on one line, with room for the cursor.
    private var valueWidth: CGFloat {
        guard !text.isEmpty else { return 0 }
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: .init(preferredContentSizeCategory: UIContentSizeCategory(typeSize)))
        return (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up) + Self.padding * 2 + 4
    }

    // MARK: Changes

    private var typedText: Binding<String> {
        Binding { text } set: { new in
            guard new != text else { return }
            text = new
            onChange(new)
        }
    }
}

extension ItemProperty {
    /// The property after this one, or nil after the last.
    func next(in properties: [ItemProperty]) -> ItemProperty? {
        properties.firstIndex(of: self).flatMap { properties.indices.contains($0 + 1) ? properties[$0 + 1] : nil }
    }
}

/// A label and a box beside it, which starts at the same place in every
/// row; or the label above the box, when it or the value doesn't fit in its part.
struct LabelAndBox: Layout {
    /// Always one above the other, at the largest text sizes.
    let isStacked: Bool
    /// The width of the box that shows its value on one line.
    var valueWidth: CGFloat = 0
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
            && valueWidth <= width * (1 - Self.share) - Self.gap
    }

    private func sizes(_ subviews: Subviews, width: CGFloat) -> (label: CGSize, box: CGSize) {
        let boxWidth = isBeside(subviews, width: width) ? width * (1 - Self.share) - Self.gap : width
        let box = subviews[1].sizeThatFits(.init(width: boxWidth, height: nil))
        return (subviews[0].sizeThatFits(.init(width: width, height: nil)), CGSize(width: boxWidth, height: box.height))
    }
}

extension ScrollViewProxy {
    /// Puts a value row at the top once the keyboard has taken its room.
    @MainActor
    func showRow(_ id: String, after wait: Double, with animation: Animation) {
        Task {
            try? await Task.sleep(for: .seconds(wait))
            withAnimation(animation) { scrollTo(id, anchor: .top) }
        }
    }
}
