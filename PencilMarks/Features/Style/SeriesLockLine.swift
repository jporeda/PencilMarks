// The line that says why a series can be looked at but not changed.

import SwiftUI

/// For a series that a newer version of the app changed.
struct SeriesLockLine: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lock.fill").accessibilityHidden(true)
            Text(StoredFormat.seriesMessage).fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(Color.primary)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("seriesLock")
    }
}
