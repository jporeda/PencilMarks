// Whether the saved puzzles are kept in iCloud: how the store was opened,
// and what the person's iCloud account allows. `PuzzleStore.open` says the
// first; `CloudStatus` asks iCloud the second, away from the main thread.

import CloudKit
import Foundation
import Observation
import SwiftData

/// How the app's store was opened.
enum StoreCloud: Hashable, Sendable {
    /// On the device only: this build has no iCloud container, or the store is a test's.
    case none
    /// With the iCloud container of this name.
    case container(String)
    /// On the device only, because opening it with iCloud failed.
    case failed
}

/// What iCloud says about the person's account.
enum CloudAccount: Sendable {
    case available
    case noAccount
    /// Restricted, not to be reached at the moment, or iCloud gave no answer.
    case unknown
}

/// The app's store, and whether it was opened with iCloud.
struct OpenedStore {
    let container: ModelContainer
    let cloud: StoreCloud
}

/// The state of iCloud for the home screen's Options. Made once, when the
/// app starts; `refresh()` asks iCloud again.
@MainActor
@Observable
final class CloudStatus {
    /// Nil until iCloud has answered, so nothing untrue is shown meanwhile.
    private(set) var state: CloudState?
    @ObservationIgnored private let store: StoreCloud
    @ObservationIgnored private let account: @Sendable (String) async -> CloudAccount

    /// `account` answers for the iCloud container of a name. It is only asked
    /// for a store opened with one: without the entitlement CloudKit must not be touched.
    init(store: StoreCloud, account: @escaping @Sendable (String) async -> CloudAccount = CloudStatus.account(of:)) {
        self.store = store
        self.account = account
        switch store {
        case .none: state = .noContainer
        case .failed: state = .unavailable
        case .container: state = nil
        }
    }

    /// Asks iCloud whether the person is signed in. Does nothing for a store that is not in iCloud.
    func refresh() async {
        guard case let .container(name) = store else { return }
        switch await account(name) {
        case .available: state = .on
        case .noAccount: state = .notSignedIn
        case .unknown: state = .unavailable
        }
    }

    /// Asks iCloud whenever the person signs in or out, until the task is cancelled.
    func follow() async {
        await refresh()
        for await _ in NotificationCenter.default.notifications(named: .CKAccountChanged).map({ _ in () }) {
            await refresh()
        }
    }

    /// The account's state from CloudKit. Only for a container named in the app's entitlements.
    nonisolated static func account(of container: String) async -> CloudAccount {
        do {
            switch try await CKContainer(identifier: container).accountStatus() {
            case .available: return .available
            case .noAccount: return .noAccount
            default: return .unknown
            }
        } catch {
            PuzzleStore.log.error("iCloud account state not known: \((error as NSError).domain, privacy: .public) \((error as NSError).code, privacy: .public)")
            return .unknown
        }
    }
}
