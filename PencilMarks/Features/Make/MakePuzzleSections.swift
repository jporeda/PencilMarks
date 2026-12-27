// The stepper the make forms use. Its label wraps, so it is not cut off.

import SwiftUI

/// A labelled minus and plus. At accessibility text sizes the buttons move
/// under the label so the label has the whole width.
struct MakeCountStepper: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout())
        layout {
            Text("\(label): \(value)")
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            Stepper("\(label): \(value)", value: $value, in: range)
                .labelsHidden()
        }
    }
}
