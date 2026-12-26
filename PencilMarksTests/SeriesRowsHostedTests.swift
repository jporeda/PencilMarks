// Lays out the rows that show series names to check what pure tests
// can't: that a 20-character name wraps onto as many lines as it needs at
// the largest text size, instead of being cut off.

import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct SeriesRowsHostedTests {
    private static let longName = "Wwwwwwwwwwwwwwwwwwww"

    /// The height a row takes in a 320-point-wide space at the largest text size.
    private func height(of row: some View) -> CGFloat {
        let host = UIHostingController(rootView: row.dynamicTypeSize(.accessibility5))
        return host.sizeThatFits(in: CGSize(width: 320, height: CGFloat.greatestFiniteMagnitude)).height
    }

    @Test func aSeriesNameWrapsInTheListOfSeries() {
        let short = height(of: SeriesRow(entry: SeriesEntry(id: UUID(), name: "W", puzzleCount: 1)))
        let long = height(of: SeriesRow(entry: SeriesEntry(id: UUID(), name: Self.longName, puzzleCount: 1)))
        #expect(long > short * 1.8, "the name took at least three more lines")
    }

    @Test func aNameWrapsOnTheSeriesScreen() {
        let short = height(of: SeriesEditableName(name: "W", font: .body))
        let long = height(of: SeriesEditableName(name: Self.longName, font: .body))
        #expect(long > short * 3.5, "the name took at least four lines")
    }

    @Test func aSeriesNameWrapsInTheLibrary() {
        func row(_ series: String) -> LibraryRow {
            LibraryRow(entry: LibraryEntry(id: UUID(), title: "T", summary: "S", updatedAt: Date(timeIntervalSince1970: 0),
                                           isFinished: false, seriesName: series))
        }
        let none = height(of: LibraryRow(entry: LibraryEntry(id: UUID(), title: "T", summary: "S",
                                                             updatedAt: Date(timeIntervalSince1970: 0),
                                                             isFinished: false, seriesName: nil)))
        let short = height(of: row("W"))
        let long = height(of: row(Self.longName))
        #expect(short > none, "the series has a line of its own")
        #expect(long - none > (short - none) * 3.5, "the series' name took at least four lines")
    }
}
