// Puts the app's root in a real window to check where the navigation bar
// draws an open puzzle's name, which no pure test can see. The screenshot
// baselines show the name beside the Back button on iPhone and iPad.

import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct PuzzleTitleHostedTests {
    private func labels(in view: UIView) -> [UILabel] {
        ((view as? UILabel).map { [$0] } ?? []) + view.subviews.flatMap(labels(in:))
    }

    /// Run on an iPad as well as an iPhone: it is the iPad's bar that
    /// centres a name when the screen leaves the choice to the system.
    @Test func thePuzzleNameIsBesideBackNotCentred() async throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
        let title = record.title
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView: RootView(path: [.puzzle(record.id)]).modelContainer(container))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        // Wait for the name to be drawn in the bar and to stop moving.
        var frame = CGRect.null
        var stillFor = 0
        for _ in 0..<100 where stillFor < 6 {
            try await Task.sleep(for: .milliseconds(50))
            let found = labels(in: window).first { $0.text == title }
            let now = found.map { $0.convert($0.bounds, to: window) } ?? .null
            stillFor = (!now.isNull && now == frame) ? stillFor + 1 : 0
            frame = now
        }
        try #require(!frame.isNull, "the puzzle's name is in the navigation bar")
        #expect(frame.width > 100, "the name is drawn whole")
        #expect(frame.midX < window.bounds.midX - 20, "the name is on the Back button's side, not centred")
        #expect(frame.minX < 120, "the name starts just after the Back button")
    }
}
