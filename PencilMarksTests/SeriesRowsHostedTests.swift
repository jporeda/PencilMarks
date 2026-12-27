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

    /// How much taller the whole long name is than one letter, with nothing cut off.
    private func extraHeight(in font: Font) -> CGFloat {
        func text(_ name: String) -> some View {
            Text(name).font(font).fixedSize(horizontal: false, vertical: true)
        }
        let extra = height(of: text(Self.longName)) - height(of: text("W"))
        #expect(extra > 50, "the long name takes more than one line")
        return extra
    }

    @Test func theChooseNamesRowShowsTheItemsIconAndItsWholeName() throws {
        func row(_ name: String, _ color: ItemIconColor) -> SeriesPickerRow {
            let picker = SeriesPicker(list: SeriesList(name: "People", items: [name]), category: 0, in: .blank())
            return SeriesPickerRow(name: name, icon: ItemIcon(symbol: "star.fill", color: color), picker: .constant(picker))
        }
        func picture(_ color: ItemIconColor) throws -> Data {
            try #require(ImageRenderer(content: row("Ada", color).frame(width: 300)).uiImage?.pngData())
        }
        #expect(try picture(.red) == picture(.red))
        #expect(try picture(.red) != picture(.blue), "the icon is drawn")
        #expect(height(of: row(Self.longName, .red)) > height(of: row("W", .red)) * 3.5, "the name took at least four lines")
    }

    @Test func aSeriesNameWrapsInTheListOfSeries() {
        let short = height(of: SeriesRow(title: "W", detail: "1 finished"))
        let long = height(of: SeriesRow(title: Self.longName, detail: "1 finished"))
        #expect(long > short * 1.8, "the name took at least three more lines")
    }

    @Test func aNameWrapsOnTheSeriesScreen() {
        let short = height(of: SeriesEditableName(name: "W", font: .body))
        let long = height(of: SeriesEditableName(name: Self.longName, font: .body))
        #expect(long > short * 3.5, "the name took at least four lines")
    }

    @Test func anItemNameWrapsBesideItsIcon() {
        func row(_ name: String) -> ItemRow {
            ItemRow(name: name, icon: .suggested(for: name), onOpen: {}, onIcon: {})
        }
        #expect(height(of: row(Self.longName)) > height(of: row("W")) * 3.5, "the name took at least four lines")
    }

    @Test func aCategorysNameAndTheNamesUnderItWrap() {
        func row(_ name: String, _ item: String) -> CategoryRow {
            CategoryRow(list: SeriesList(name: name, items: [item]), showsReadiness: true)
        }
        let short = height(of: row("W", "W"))
        #expect(height(of: row(Self.longName, "W")) - short >= extraHeight(in: .body) - 1)
        #expect(height(of: row("W", Self.longName)) - short >= extraHeight(in: .subheadline) - 1)
    }

    @Test func aNextStepWithALongNameWraps() {
        func button(_ name: String) -> some View { SeriesMainButton {} label: { Text("Add Items to \(name)") } }
        #expect(height(of: button(Self.longName)) > height(of: button("W")) * 1.4)
    }

    @Test func aPuzzleTitleWrapsInItsRow() {
        func row(_ title: String) -> PuzzleRow {
            PuzzleRow(entry: PuzzleEntry(id: UUID(), title: title, summary: "S",
                                         updatedAt: Date(timeIntervalSince1970: 0), isFinished: false))
        }
        #expect(height(of: row(Self.longName)) - height(of: row("W")) >= extraHeight(in: .headline) - 1)
    }

    @Test func aSeriesNameWrapsOnItsPage() {
        func section(_ name: String) -> some View {
            VStack { SeriesTopSection(name: name, onNewPuzzle: {}) }
        }
        #expect(height(of: section(Self.longName)) - height(of: section("W"))
                >= extraHeight(in: .title2.weight(.bold)) - 1)
    }
}
