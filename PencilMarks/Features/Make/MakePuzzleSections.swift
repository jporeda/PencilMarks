// The sections of the "Make a Puzzle" form: grid size, level and theme.
// Every label wraps, so no name is ever cut off.

import SwiftUI

/// Steppers for the number of categories and of items in each.
struct MakeSizeSection: View {
    @Binding var form: MakePuzzleForm

    var body: some View {
        Section("Grid size") {
            MakeCountStepper(label: "Categories", value: $form.categoryCount,
                             range: GridDefinition.categoryCountRange)
            MakeCountStepper(label: "Items in each", value: $form.itemCount,
                             range: GridDefinition.itemCountRange)
        }
    }
}

/// Easy, Medium or Hard. Hard is off at sizes that have no hard puzzles.
struct MakeLevelSection: View {
    @Binding var form: MakePuzzleForm

    var body: some View {
        Section {
            ForEach(PuzzleDifficulty.allCases, id: \.self) { level in
                MakeChoiceRow(title: MakePuzzleForm.name(of: level),
                              isChosen: form.level == level) { form.choose(level) }
                    .disabled(!form.canChoose(level))
            }
        } header: {
            Text("Level")
        } footer: {
            // Always present, so the form doesn't jump.
            Text(MakePuzzleForm.hardNote)
        }
    }
}

/// "Surprise me" or one of the themes.
struct MakeThemeSection: View {
    @Binding var form: MakePuzzleForm

    var body: some View {
        Section("Theme") {
            MakeChoiceRow(title: MakePuzzleForm.surpriseName,
                          isChosen: form.themeID == nil) { form.themeID = nil }
            ForEach(ThemeBank.all) { theme in
                MakeChoiceRow(title: MakePuzzleForm.name(of: theme),
                              isChosen: form.themeID == theme.id) { form.themeID = theme.id }
            }
        }
    }
}

/// One choice of a list, ticked when chosen.
private struct MakeChoiceRow: View {
    let title: String
    let isChosen: Bool
    let choose: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: choose) {
            HStack {
                Text(title)
                    .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isChosen {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// A labelled minus and plus. At accessibility text sizes the buttons move
/// under the label so the label has the whole width.
private struct MakeCountStepper: View {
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
