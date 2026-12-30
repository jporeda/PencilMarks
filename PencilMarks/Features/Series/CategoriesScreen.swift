// The categories of a series that has puzzles, on a page of their own.

import SwiftData
import SwiftUI

/// Lists a series' categories with the names in them, to add, change and delete.
struct CategoriesScreen: View {
    @Query private var records: [SeriesRecord]
    @State private var edit: CategoryEdit?
    @State private var pendingRemoval: SeriesList?

    init(seriesID: UUID) {
        _records = Query(filter: #Predicate<SeriesRecord> { $0.id == seriesID })
    }

    var body: some View {
        let series = try? records.first?.series()
        let isNewer = records.first?.isFromNewerVersion == true
        List {
            // A newer version of the app changed the series: it says so, and nothing is added here.
            if isNewer { Section { SeriesLockLine() } }
            Section {
                AddCategoryButton { edit = .new() }.disabled(isNewer)
                ImportCategoryButton { edit = .imported }.disabled(isNewer)
            } footer: {
                if series?.lists.isEmpty == true { Text(SeriesWording.whatACategoryIs) }
            }
            if let lists = series?.lists, !lists.isEmpty {
                Section {
                    CategoryRows(lists: lists, showsReadiness: false, onOpen: { edit = .existing($0.id) },
                                 onRemove: { pendingRemoval = $0 })
                }
            }
        }
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(CategoryDialogs(series: series, edit: $edit, pendingRemoval: $pendingRemoval))
    }
}
