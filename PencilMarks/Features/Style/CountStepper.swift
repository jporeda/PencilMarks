// The stepper of the forms that make a puzzle. Its label wraps, so it is not cut off.

import SwiftUI

/// A labelled minus and plus. At accessibility text sizes the buttons move
/// under the label so the label has the whole width.
struct CountStepper: View {
    let label: String
    let value: Int
    let range: ClosedRange<Int>
    let onChange: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout())
        layout {
            Text("\(label): \(value)")
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            // Closures rather than `in:`, so an imported count outside the
            // range is shown as it is and can be stepped back into it.
            Stepper("\(label): \(value)",
                    onIncrement: value < range.upperBound ? { onChange(value + 1) } : nil,
                    onDecrement: value > range.lowerBound ? { onChange(value - 1) } : nil)
                .labelsHidden()
        }
    }
}
