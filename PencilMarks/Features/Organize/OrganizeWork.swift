// When organizing shows a wait. The store saves on the main thread, which
// is quick for all but very large jobs, so only those let the box show first.

import SwiftUI

/// Runs a job for the store, behind the blocking box when it is a large one.
enum OrganizeWork {
    /// From this many puzzles on, a job may take half a second on an older phone.
    static let largeCount = 200

    /// Does `job` at once, or, when it is large, once the box with `words` is
    /// on screen. The box then stays long enough not to flash.
    @MainActor
    static func run(_ words: String, puzzles: Int, wait: Binding<String?>,
                    startsAfter start: Double, staysFor least: Double, job: @escaping () -> Void) {
        guard puzzles >= largeCount else { return job() }
        guard wait.wrappedValue == nil else { return }
        wait.wrappedValue = words
        Task {
            // `waiting(_:)` shows its box after a moment.
            try? await Task.sleep(for: .seconds(start))
            let began = ContinuousClock.now
            job()
            let shown = ContinuousClock.now - began
            if shown < .seconds(least) { try? await Task.sleep(for: .seconds(least) - shown) }
            wait.wrappedValue = nil
        }
    }
}
