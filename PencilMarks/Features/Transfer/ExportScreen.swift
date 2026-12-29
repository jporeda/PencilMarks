// The sheet where the person picks what to export, and the share sheet
// that takes the files on.

import SwiftData
import SwiftUI
import UIKit

/// Offers the random puzzles and every series. A tap makes the files and opens the share sheet.
struct ExportScreen: View {
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var puzzles: [PuzzleRecord]
    @Query(sort: \SeriesRecord.title) private var series: [SeriesRecord]
    @State private var shared: SharedFiles?
    @State private var problem: String?
    @State private var isExporting = false

    var body: some View {
        NavigationStack {
            Form {
                if let problem { Section { SeriesProblemLabel(problem: problem) } }
                Section {
                    row("Random Puzzles", detail: OrganizeWording.count(looseCount, "puzzle"), .randomPuzzles)
                        .disabled(looseCount == 0)
                        .opacity(looseCount == 0 ? 0.45 : 1)
                } footer: {
                    Text("Every puzzle that is not in a series.")
                }
                if !series.isEmpty {
                    Section {
                        ForEach(series) { record in
                            row(record.title, detail: detail(of: record), .series(record.id))
                        }
                    } header: {
                        Text("Series").textCase(nil)
                    } footer: {
                        Text("One file has the series' items and properties. A second has its puzzles, if there are any.")
                    }
                }
            }
            .navigationTitle("Export CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", action: onClose) }
            }
            .sheet(item: $shared, onDismiss: SharedFiles.removeAll) { ShareSheet(files: $0) }
        }
        .waiting(isExporting ? "Making the files" : nil, after: Timing.Waiting.exportingShows)
    }

    private func row(_ title: String, detail: String, _ choice: ExportChoice) -> some View {
        Button { export(choice) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).foregroundStyle(Color.primary)
                    Text(detail).quietText()
                }
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "square.and.arrow.up").foregroundStyle(.tint).accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(title)
        .accessibilityValue(detail)
        .accessibilityHint("Exports it")
    }

    private var looseCount: Int { (try? PuzzleStore(context: modelContext).loosePuzzles().count) ?? 0 }

    private func detail(of record: SeriesRecord) -> String {
        let lists = (try? record.series())?.lists.count ?? 0
        let own = puzzles.count { $0.seriesID == record.id }
        return OrganizeWording.count(lists, "category", "categories") + ", " + OrganizeWording.count(own, "puzzle")
            + (record.archivedAt == nil ? "" : ". Archived")
    }

    private func export(_ choice: ExportChoice) {
        guard !isExporting else { return }
        isExporting = true
        Task {
            do {
                let files = try await PuzzleStore(context: modelContext).export(choice)
                shared = try await Task.detached { try SharedFiles(files) }.value
                problem = nil
            } catch {
                problem = "It couldn't be exported. \(error.localizedDescription)"
            }
            isExporting = false
        }
    }
}

/// Files written where the share sheet can read them. They go when it closes.
struct SharedFiles: Identifiable, Sendable {
    let id = UUID()
    let urls: [URL]
    private static let folder = URL.temporaryDirectory.appending(path: "Export", directoryHint: .isDirectory)

    static func removeAll() { try? FileManager.default.removeItem(at: folder) }

    init(_ files: [TransferFile]) throws {
        Self.removeAll()
        let folder = Self.folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        urls = try files.map { file in
            let url = folder.appending(path: file.name)
            try file.data.write(to: url, options: .completeFileProtection)
            return url
        }
    }
}

/// The system's share sheet, which can also save to Files.
private struct ShareSheet: UIViewControllerRepresentable {
    let files: SharedFiles

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: files.urls, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
