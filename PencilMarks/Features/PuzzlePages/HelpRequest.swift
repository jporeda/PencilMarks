// A hint or a check being worked out: when the Help page says that it is
// waiting, when it says that it is slow, and dropping the
// result of a request that was cancelled.

import Observation

/// One piece of work the person asked for on the Help page.
@MainActor
@Observable
final class HelpRequest {
    /// What was asked for.
    enum Kind: Equatable {
        case hint
        case check
    }

    /// How long it has taken so far, as the page shows it.
    enum Phase: Equatable {
        /// Too short to be worth showing.
        case quick
        /// "Checking..." with Cancel.
        case waiting
        /// The same, with "This is taking longer than usual."
        case slow
    }

    private(set) var kind: Kind?
    private(set) var phase = Phase.quick

    @ObservationIgnored private let waitingAfter: Duration
    @ObservationIgnored private let slowAfter: Duration
    @ObservationIgnored private var clock: Task<Void, Never>?
    /// Goes up with every start and cancel, so an earlier result is known to be old.
    @ObservationIgnored private var turn = 0

    init(waitingAfter: Duration = .seconds(Timing.Help.waitingShows), slowAfter: Duration = .seconds(Timing.Help.slowShows)) {
        self.waitingAfter = waitingAfter
        self.slowAfter = slowAfter
    }

    /// Runs `work`, then `finish`. A second request while one is running is
    /// ignored; after `cancel`, `finish` is never called.
    func start(_ newKind: Kind, work: @escaping @MainActor () async -> Void,
               finish: @escaping @MainActor () -> Void) {
        guard kind == nil else { return }
        turn += 1
        let mine = turn
        kind = newKind
        phase = .quick
        startClock()
        Task {
            await work()
            guard mine == turn else { return }
            stop()
            finish()
        }
    }

    /// Drops the request. Returns false when nothing was running.
    @discardableResult
    func cancel() -> Bool {
        guard kind != nil else { return false }
        turn += 1
        stop()
        return true
    }

    private func startClock() {
        let (first, second) = (waitingAfter, slowAfter)
        clock = Task { [weak self] in
            try? await Task.sleep(for: first)
            guard !Task.isCancelled else { return }
            self?.phase = .waiting
            try? await Task.sleep(for: second - first)
            guard !Task.isCancelled else { return }
            self?.phase = .slow
        }
    }

    private func stop() {
        clock?.cancel()
        clock = nil
        kind = nil
        phase = .quick
    }
}
