// Where the page and the series say something else about an item of a
// category in the guided photo import: the person says which is right.

import SwiftUI

/// Every difference of one category with its answers. None is chosen until the person
/// chooses, and the dock's buttons wait until each has an answer.
struct GuidedDifferencesContent: View {
    let model: GuidedImportModel
    let id: GuidedCategory.ID

    var body: some View {
        if let category = model.work.category(id) {
            let series = model.seriesName
            GuidedTip(text: "The page and \(series) differ. Which is right?")
            ForEach(category.differences(from: model.list(for: category))) { difference in
                switch difference.kind {
                case .name(let conflict, let chosen):
                    section(Self.heading(for: conflict)) {
                        ForEach(conflict.choices, id: \.self) { choice in
                            answer(Self.text(for: choice, of: conflict, isPeople: PropertySuggestions.isPeople(category.name)), isChosen: chosen == choice) {
                                model.change { $0.edit(id) { $0.choose(choice, for: conflict) } }
                            }
                        }
                    }
                case .value(let conflict, let replaces):
                    section("\(conflict.property) for \(conflict.existing)") {
                        answer("Saved in \(series): \(conflict.old)", isChosen: replaces == false) {
                            model.change { $0.edit(id) { $0.choose(replaces: false, for: conflict) } }
                        }
                        answer("On the page: \(conflict.new)", isChosen: replaces == true) {
                            model.change { $0.edit(id) { $0.choose(replaces: true, for: conflict) } }
                        }
                    }
                }
            }
        }
    }

    /// "“Barnaby Quil” is much like “Barnaby Quill”"
    static func heading(for conflict: ItemConflict) -> String {
        conflict.name.nameKey == conflict.existing.nameKey
            ? "The page says “\(conflict.name)”, and the series “\(conflict.existing)”"
            : "“\(conflict.name)” is much like “\(conflict.existing)”"
    }

    /// What each answer does, in words that fit people and things alike.
    static func text(for choice: ItemConflict.Choice, of conflict: ItemConflict, isPeople: Bool) -> String {
        switch choice {
        case .keep: "\(isPeople ? "Same person" : "The same"): \(conflict.existing)"
        case .change: "Change the name to \(conflict.name)"
        case .addBoth: "Add as another item"
        }
    }

    private func section<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, GuidedSize.margin * 2)
                .accessibilityAddTraits(.isHeader)
            GuidedCard { rows() }
        }
    }

    private func answer(_ text: String, isChosen: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isChosen ? "largecircle.fill.circle" : "circle").font(.title3)
                    .foregroundStyle(isChosen ? PageColor.solid : PageColor.quietText)
                    .accessibilityHidden(true)
                Text(text).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, GuidedSize.margin)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
