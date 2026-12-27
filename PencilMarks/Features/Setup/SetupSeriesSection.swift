// The Series row at the top of the setup form: none, a saved series, or
// the name of a new one.

import SwiftUI

/// A menu for choosing the puzzle's series, and a name field for a new one.
struct SetupSeriesSection: View {
    @Binding var series: SetupSeries
    let focus: FocusState<SetupField?>.Binding

    var body: some View {
        Section {
            Menu {
                Picker("Series", selection: $series.choice) {
                    Text("None").tag(SeriesChoice.none)
                    // Above the saved series, so a long list of them at a
                    // large text size never pushes it out of reach.
                    Text("New Series…").tag(SeriesChoice.new)
                    ForEach(series.all) { saved in
                        Text(saved.name).tag(SeriesChoice.existing(saved.id))
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                SetupMenuRow(title: "Series", value: series.label)
            }
            .accessibilityLabel("Series")
            .accessibilityValue(series.label)
            .onChange(of: series.choice) { _, choice in
                if choice == .new { focus.wrappedValue = .seriesName }
            }
            if series.choice == .new {
                SetupNameField(prompt: "Series name", accessibilityName: "Series name",
                               text: $series.newName, field: .seriesName, focus: focus) {
                    focus.wrappedValue = SetupField.seriesName.next(categoryCount: 0, itemCount: 0)
                }
            }
        } footer: {
            Text(SetupWording.seriesFooter(for: series))
        }
    }
}

/// A menu's row: what it sets and what it is set to, side by side, or one
/// above the other when a long name or large text needs the width, so the
/// name is never cut off.
struct SetupMenuRow: View {
    let title: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(title).foregroundStyle(Color.primary)
                Spacer(minLength: 12)
                Text(value)
                Image(systemName: "chevron.up.chevron.down").imageScale(.small)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).foregroundStyle(Color.primary)
                Text(value)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .multilineTextAlignment(.leading)
    }
}
