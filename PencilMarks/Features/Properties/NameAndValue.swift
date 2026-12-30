// A property and its value, to read.

import SwiftUI

/// The value on the property's line, at its right end. When they don't fit on one line, the property is above
/// and the value under it, both from the left, with all the width there is.
struct NameAndValue: View {
    let name: Text
    let value: Text

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                name.fixedSize()
                Spacer(minLength: 0)
                value.fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                name
                value
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
