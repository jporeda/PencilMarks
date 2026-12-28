// The last import step for items: names that may be in the category
// already, and values that differ from the ones there.

import SwiftUI

/// Asks what to do with each of them. Keeping what is there is chosen to start with.
struct ItemConflictsView: View {
    @Binding var plan: CategoryImportPlan
    let category: String
    let problem: String?
    let onAdd: () -> Void

    var body: some View {
        Form {
            Section {
                Text(summary)
                if let problem { SeriesProblemLabel(problem: problem) }
            }
            ForEach($plan.names.conflicts) { $conflict in
                Section {
                    ForEach(conflict.choices, id: \.self) { choice in
                        row(conflict.text(for: choice), isChosen: conflict.choice == choice) { conflict.choice = choice }
                    }
                } header: {
                    header(conflict.name.nameKey == conflict.existing.nameKey
                           ? "\(category) has “\(conflict.existing)”. The page says “\(conflict.name)”."
                           : "“\(conflict.name)” is much like “\(conflict.existing)” in \(category).")
                }
            }
            ForEach($plan.values) { $conflict in
                if plan.isOpen(conflict) {
                    Section {
                        row("Keep: \(conflict.old)", isChosen: !conflict.replaces) { conflict.replaces = false }
                        row("Change to: \(conflict.new)", isChosen: conflict.replaces) { conflict.replaces = true }
                    } header: {
                        header("\(conflict.property) for \(conflict.existing)")
                    }
                }
            }
        }
        .navigationTitle("Check Conflicts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Add", action: onAdd) }
        }
    }

    private var summary: String {
        let new = plan.names.new.count == 1 ? "1 new item." : "\(plan.names.new.count) new items."
        let known = plan.names.knownCount == 0 ? "" : " \(plan.names.knownCount) already in \(category)."
        let alike = plan.names.conflicts.count
        let similar = alike == 0 ? "" : alike == 1 ? " 1 is like one that is there." : " \(alike) are like ones that are there."
        return new + known + similar + " Choose what to do where the page and \(category) differ."
    }

    private func header(_ words: String) -> some View {
        Text(words).textCase(nil).fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ text: String, isChosen: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(text)
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Always there, so the row stays the same size.
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint).opacity(isChosen ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 32)
            .contentShape(.rect)
        }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
