// The sheet that adds or changes a category and the alert that deletes
// one, for the screens that list categories.

import SwiftData
import SwiftUI

/// What the category sheet is opened for.
enum CategoryEdit: Identifiable, Hashable {
    /// A new category, whose name starts as the one given.
    case new(suggestion: String = "")
    case existing(SeriesList.ID)
    /// A category from a photo, a scan or a file.
    case imported

    var listID: SeriesList.ID? {
        guard case .existing(let id) = self else { return nil }
        return id
    }

    var suggestion: String {
        guard case .new(let suggestion) = self else { return "" }
        return suggestion
    }

    var id: Self { self }
}

/// Shows the category sheet and asks before a category with items is deleted.
struct CategoryDialogs: ViewModifier {
    let series: PuzzleSeries?
    /// The category being added or changed, if any.
    @Binding var edit: CategoryEdit?
    /// The category the person asked to delete.
    @Binding var pendingRemoval: SeriesList?

    @Environment(\.modelContext) private var modelContext
    @State private var asking: SeriesList?
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            // Separate views, so they do not compete with the screen's own sheets and alerts.
            .background { sheetHost }
            .background { alertHost }
            .background { ErrorAlert(message: $errorMessage) }
            .onChange(of: pendingRemoval) { _, list in
                guard let list else { return }
                pendingRemoval = nil
                // An empty category holds nothing to lose, so it goes at once.
                if list.items.isEmpty, list.properties.isEmpty { remove(list) } else { asking = list }
            }
    }

    private var sheetHost: some View {
        Color.clear.sheet(item: $edit) { wanted in
            if let series {
                Group {
                    if wanted == .imported {
                        ImportPuzzleScreen(purpose: .category(currentLists), onFinish: { _ in typeCategory() },
                                           onItems: take, onCancel: { edit = nil })
                    } else {
                        CategorySheet(editor: SeriesEditor(context: modelContext), series: series, edit: wanted) { edit = nil }
                    }
                }
                .presentationDetents([.large])
                .presentationSizing(.page)
            }
        }
    }

    private func currentLists() -> [SeriesList] { series?.lists ?? [] }

    /// Adds a category read from a page, or its items to the category that has its name.
    private func take(_ plan: CategoryImportPlan) -> String? {
        guard let series else { return SeriesProblem.notFound.errorDescription }
        return SeriesEditor(context: modelContext).change(seriesWithID: series.id, { series in
            let name = plan.source.category.trimmed
            let id = try series.list(named: name)?.id ?? series.addList(named: name)
            try series.editList(id) { try plan.apply(to: &$0) }
        }, onSaved: { _ in })
    }

    /// For a page that couldn't be read. The new category opens once the sheet is gone.
    private func typeCategory() {
        edit = nil
        Task {
            try? await Task.sleep(for: .seconds(Timing.Series.newCategoryWaits))
            edit = .new()
        }
    }

    private var alertHost: some View {
        Color.clear.categoryDeletion(of: $asking, onDelete: remove)
    }

    private func remove(_ list: SeriesList) {
        guard let series else { return }
        let problem = SeriesEditor(context: modelContext)
            .change(seriesWithID: series.id, { try $0.removeList(list.id) }, onSaved: { _ in })
        guard let problem else { return }
        Task {
            // SwiftUI drops an alert asked for while another is still closing.
            try? await Task.sleep(for: .seconds(Timing.Series.deleteProblemWaits))
            errorMessage = problem
        }
    }
}

extension View {
    /// Asks before the category is deleted. Nil asks nothing.
    func categoryDeletion(of asking: Binding<SeriesList?>, onDelete: @escaping (SeriesList) -> Void) -> some View {
        alert("Delete the category “\(asking.wrappedValue?.name ?? "")”?",
              isPresented: Binding { asking.wrappedValue != nil } set: { if !$0 { asking.wrappedValue = nil } },
              presenting: asking.wrappedValue) { list in
            Button("Delete", role: .destructive) { onDelete(list) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(SeriesWording.deleteCategoryMessage)
        }
    }
}
