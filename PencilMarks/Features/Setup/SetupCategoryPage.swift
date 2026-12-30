// One category of a new puzzle on a page of its own: which category it is,
// and its items. Next goes to the following category without going back.

import SwiftData
import SwiftUI

/// Changes the form as the person chooses, so going back loses nothing.
struct SetupCategoryPage: View {
    @Binding var form: SetupForm
    @Binding var series: SetupSeries
    let category: Int
    @Binding var unfinishedName: String
    /// Goes to the next category, or back to the form after the last.
    let onNext: () -> Void

    @Environment(\.modelContext) private var modelContext
    @FocusState private var focus: SetupField?
    @State private var isImporting = false
    /// Where the next category read from a page goes, and what was filled already.
    @State private var landing: SetupImportLanding?

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                categorySection(proxy)
                if let list = series.list(for: category, in: form.draft) {
                    // A changed list starts again from the names in the form.
                    SetupNamesSections(list: list, form: $form, category: category, unfinishedName: $unfinishedName).id(list)
                } else {
                    itemsSection(proxy)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("Category \(category + 1) of \(form.categoryCount)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isLast ? "Done" : "Next", action: onNext)
            }
        }
        .onAppear {
            if series.typesName(of: category, in: form.draft), form.categoryName(category).trimmed.isEmpty {
                focus = .categoryName(category)
            }
        }
        .sheet(isPresented: $isImporting) {
            ImportPuzzleScreen(purpose: .category { series.selected?.lists ?? [] },
                               onFinish: { _ in isImporting = false }, onItems: take,
                               onCancel: { isImporting = false })
                .presentationSizing(.page)
        }
    }

    private var isLast: Bool { category + 1 >= form.categoryCount }

    private func categorySection(_ proxy: ScrollViewProxy) -> some View {
        Section {
            if series.offersCategories {
                SetupCategoryMenu(form: $form, series: $series, category: category, focus: $focus)
            }
            if series.typesName(of: category, in: form.draft) {
                SetupNameField(prompt: "Category name", accessibilityName: "Category \(category + 1) name",
                               text: Binding { form.categoryName(category) } set: { name in
                                   series.startTypingName(of: category)
                                   form.setCategoryName(name, category: category)
                               },
                               field: .categoryName(category), focus: $focus) {
                    proxy.advance($focus, to: .item(category: category, item: 0))
                }
                .font(.headline)
            }
            Button("Import or Take Photo", systemImage: "doc.viewfinder") {
                focus = nil
                landing = nil
                isImporting = true
            }
        } footer: {
            Text(SetupWording.importFooter(for: series))
        }
    }

    private func itemsSection(_ proxy: ScrollViewProxy) -> some View {
        Section("Items") {
            SetupItemFields(form: $form, category: category, focus: $focus) { field in
                let next = field.next(categoryCount: form.categoryCount, itemCount: form.itemCount)
                if case .item(category, _) = next { proxy.advance($focus, to: next) } else { onNext() }
            }
        }
    }

    // MARK: Import

    /// Takes one category from a page: into the series, when a saved one is
    /// chosen, and into the form. Returns what went wrong, or nil.
    private func take(_ plan: CategoryImportPlan) -> String? {
        var place = landing ?? SetupImportLanding(first: category)
        guard let target = place.next(in: form) else { return "This puzzle has no room for another category." }
        if let selected = series.selected {
            let name = plan.source.category.trimmed
            if let used = series.categoryUsing(listNamed: name, in: form.draft), used != target {
                return "\(name) is already category \(used + 1) of this puzzle."
            }
            var saved: PuzzleSeries?
            let problem = SeriesEditor(context: modelContext).change(seriesWithID: selected.id, { series in
                let id = try series.list(named: name)?.id ?? series.addList(named: name)
                try series.editList(id) { try plan.apply(to: &$0) }
            }, onSaved: { saved = $0 })
            if let problem { return problem }
            guard let saved, let list = saved.list(named: name) else { return SeriesProblem.notFound.errorDescription }
            series.update(saved)
            place.makeRoom(for: plan.itemNames(in: list).count, at: target, in: &form)
            series.choose(.existing(list.id), for: target, in: &form)
            form.fill(category: target, from: list, choosing: Set(plan.itemNames(in: list).prefix(form.itemCount)))
        } else {
            let names = plan.source.items.map(\.name.trimmed)
            guard names.count <= GridDefinition.itemCountRange.upperBound else {
                return "A category of a puzzle can have \(GridDefinition.itemCountRange.upperBound) items. Leave some out, or choose a series first, which can keep them all."
            }
            place.makeRoom(for: names.count, at: target, in: &form, needsAll: true)
            form.setCategoryName(plan.source.category.trimmed, category: target)
            for item in 0..<form.itemCount {
                form.setItemName(names.indices.contains(item) ? names[item] : "", category: target, item: item)
            }
        }
        landing = place
        return nil
    }
}

/// The item fields of a category whose names are typed.
struct SetupItemFields: View {
    @Binding var form: SetupForm
    let category: Int
    let focus: FocusState<SetupField?>.Binding
    let onReturn: (SetupField) -> Void

    var body: some View {
        // Positions are the identity: an item is "the third item".
        ForEach(0..<form.itemCount, id: \.self) { item in
            let field = SetupField.item(category: category, item: item)
            SetupNameField(prompt: "Item \(item + 1)",
                           accessibilityName: "\(SetupWording.categoryLabel(category, in: form.draft)) item \(item + 1)",
                           text: Binding { form.itemName(category: category, item: item) }
                               set: { form.setItemName($0, category: category, item: item) },
                           field: field, focus: focus) { onReturn(field) }
        }
    }
}
