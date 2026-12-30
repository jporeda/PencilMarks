// The page that makes one property of two.

import SwiftUI

/// Ticks two properties, chooses the name that stays, and asks what to keep for each item where they differ.
/// It is pushed from the Properties page. Nothing changes until Combine.
struct CombinePropertiesPage: View {
    let list: SeriesList
    /// Returns what went wrong, or nil.
    let onCombine: (PropertyCombination) -> String?
    let onClose: () -> Void

    @State private var ticked: Set<ItemProperty.ID>
    @State private var combination: PropertyCombination?
    @State private var problem: String?

    init(list: SeriesList, onCombine: @escaping (PropertyCombination) -> String?, onClose: @escaping () -> Void) {
        self.list = list
        self.onCombine = onCombine
        self.onClose = onClose
        // With only two there is nothing to tick.
        let ticked = list.properties.count == 2 ? Set(list.properties.map(\.id)) : []
        _ticked = State(initialValue: ticked)
        _combination = State(initialValue: PropertyCombination(ticked, in: list))
    }

    var body: some View {
        Form {
            tickSection
            if let combination {
                nameSection(combination)
                if combination.conflicts.count > 1 { allSection(combination) }
                ForEach(combination.conflicts) { conflictSection($0, combination) }
            }
        }
        .navigationTitle("Combine")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onClose) }
            ToolbarItem(placement: .confirmationAction) {
                Button("Combine", action: combine)
                    .disabled(combination?.openCount != 0)
                    .accessibilityHint(hint)
            }
        }
    }

    // MARK: Parts

    private var tickSection: some View {
        Section {
            ForEach(list.properties) { property in
                let isTicked = ticked.contains(property.id)
                Button { toggle(property) } label: {
                    HStack(spacing: 12) {
                        SelectionCircle(mark: isTicked ? .all : .none)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(property.name).foregroundStyle(Color.primary)
                            if let count = list.filledText(of: property.id) { Text("\(count) filled in").quietText() }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 32)
                    .contentShape(.rect)
                }
                // Two are enough: untick one to tick another.
                .disabled(!isTicked && ticked.count == 2)
                .opacity(!isTicked && ticked.count == 2 ? 0.4 : 1)
                .accessibilityAddTraits(isTicked ? .isSelected : [])
            }
        } header: {
            header("Choose two properties of \(list.name) that mean the same")
        }
    }

    private func nameSection(_ combination: PropertyCombination) -> some View {
        Section {
            ForEach([combination.first, combination.second]) { property in
                row(property.name, isChosen: combination.kept == property.id) { self.combination?.kept = property.id }
            }
            if let problem { SeriesProblemLabel(problem: problem) }
        } header: {
            header("Name to keep")
        } footer: {
            Text(footer(combination))
        }
    }

    private func allSection(_ combination: PropertyCombination) -> some View {
        Section {
            Button("Use \(combination.first.name) for All") { self.combination?.chooseForAll(.first) }
            Button("Use \(combination.second.name) for All") { self.combination?.chooseForAll(.second) }
            Button("Use Both for All") { self.combination?.chooseForAll(.both) }
        } header: {
            header("\(combination.conflicts.count) items have something different in each")
        }
    }

    private func conflictSection(_ conflict: PropertyCombination.Conflict, _ combination: PropertyCombination) -> some View {
        Section {
            ForEach(PropertyCombination.Choice.allCases, id: \.self) { choice in
                row(conflict.value(for: choice), isChosen: conflict.choice == choice) { choose(choice, for: conflict) }
                    .accessibilityLabel(label(choice, conflict, combination))
            }
        } header: {
            header(conflict.item)
        }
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

    // MARK: Words

    private func footer(_ combination: PropertyCombination) -> String {
        let archived = "\(combination.archived.name) goes to Archived, with what is filled in for it."
        switch combination.openCount {
        case 0: return archived
        case 1: return "\(archived) 1 item below still needs a choice."
        default: return "\(archived) \(combination.openCount) items below still need a choice."
        }
    }

    private var hint: String {
        guard let combination else { return "Choose two properties first" }
        return combination.openCount == 0 ? "" : "Choose one for each difference first"
    }

    private func label(_ choice: PropertyCombination.Choice, _ conflict: PropertyCombination.Conflict, _ combination: PropertyCombination) -> String {
        let value = conflict.value(for: choice)
        return switch choice {
        case .first: "\(value), from \(combination.first.name)"
        case .second: "\(value), from \(combination.second.name)"
        case .both: "Both: \(value)"
        }
    }

    // MARK: Changes

    private func toggle(_ property: ItemProperty) {
        if ticked.remove(property.id) == nil { ticked.insert(property.id) }
        combination = PropertyCombination(ticked, in: list)
        problem = nil
    }

    private func choose(_ choice: PropertyCombination.Choice, for conflict: PropertyCombination.Conflict) {
        guard let index = combination?.conflicts.firstIndex(where: { $0.id == conflict.id }) else { return }
        combination?.conflicts[index].choice = choice
    }

    private func combine() {
        guard let combination else { return }
        problem = onCombine(combination)
        if problem == nil { onClose() }
    }
}
