// Tests for the import steps: results, failures, cancelling and keeping the newest request.

import Foundation
import Testing
@testable import PencilMarks

private let nothing: @Sendable () async throws -> ImportSource? = { .pictures([]) }

@MainActor
struct ImportModelTests {
    private func model(reading text: String) -> ImportModel {
        ImportModel(reader: { _, _ in ImportReadResult(text: text) })
    }

    @Test func readTextIsCleanedAndReviewed() async {
        let model = model(reading: "1. Ada likes tea.\n47")
        await model.start(nothing).value
        #expect(model.step == .reviewing)
        #expect(model.text == "1. Ada likes tea.")
        #expect(model.clueCount == 1)
        #expect(!model.hasEdits)
        model.text += "\n2. Ben does not."
        #expect(model.hasEdits)
        #expect(model.draft.clueTexts.count == 2)
    }

    @Test func junkOnlyMeansNoText() async {
        let model = model(reading: "12\n.")
        await model.start(nothing).value
        #expect(model.step == .noText)
    }

    @Test func nothingChosenReturnsToTheChoices() async {
        let model = model(reading: "unused")
        await model.start { nil }.value
        #expect(model.step == .choosing)
    }

    @Test func failureIsShownInWords() async {
        let model = ImportModel(reader: { _, _ in throw ImportReadError.lockedPDF })
        await model.start(nothing).value
        #expect(model.step == .failed(ImportReadError.lockedPDF.localizedDescription))
    }

    @Test func stoppingIgnoresTheLateResult() async {
        let model = model(reading: "1. Late.")
        let task = model.start(nothing)
        model.startOver()
        await task.value
        #expect(model.step == .choosing)
        #expect(model.text.isEmpty)
    }

    @Test func onlyTheNewestRequestCounts() async {
        let model = ImportModel(reader: { source, _ in
            guard case .pictures(let pictures) = source else { return ImportReadResult(text: "") }
            // The older, empty request finishes after the newer one.
            if pictures.isEmpty { try? await Task.sleep(for: .milliseconds(200)) }
            return ImportReadResult(text: "Picture count \(pictures.count)")
        })
        let older = model.start(nothing)
        let newer = model.start { .pictures([Data()]) }
        await newer.value
        await older.value
        #expect(model.text == "Picture count 1")
    }
}
