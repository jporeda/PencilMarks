// Whether the store is kept in iCloud: how it was opened, and the line the
// home screen's Options shows.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct CloudStateTests {
    @Test func theLinesAreAsDecided() {
        #expect(CloudState.on.line == "iCloud: on")
        #expect(CloudState.notSignedIn.line == "On this iPhone only: not signed in to iCloud")
        #expect(CloudState.noContainer.line == "On this iPhone only")
        #expect(CloudState.unavailable.line == "On this iPhone only: iCloud couldn't be used")
    }

    /// A build without an iCloud container never asks iCloud anything.
    @Test func aStoreWithoutICloudSaysSoAtOnce() async {
        let asked = Counter()
        let status = CloudStatus(store: .none) { _ in
            await asked.add()
            return .available
        }
        #expect(status.state == .noContainer)
        await status.refresh()
        #expect(status.state == .noContainer)
        #expect(await asked.count == 0)
    }

    @Test func aStoreThatFellBackSaysICloudCouldNotBeUsed() async {
        let status = CloudStatus(store: .failed) { _ in .available }
        #expect(status.state == .unavailable)
        await status.refresh()
        #expect(status.state == .unavailable)
    }

    @Test(arguments: [(CloudAccount.available, CloudState.on), (.noAccount, .notSignedIn), (.unknown, .unavailable)])
    func aStoreInICloudSaysWhatTheAccountAllows(account: CloudAccount, state: CloudState) async {
        let status = CloudStatus(store: .container("iCloud.example")) { name in
            #expect(name == "iCloud.example")
            return account
        }
        #expect(status.state == nil, "nothing is said before it is known")
        await status.refresh()
        #expect(status.state == state)
    }

    @Test func aStoreThatCannotOpenWithICloudOpensWithoutAndSaysSo() throws {
        var asked: [String?] = []
        let opened = try PuzzleStore.open(cloud: ModelConfiguration(cloudKitDatabase: .private("iCloud.example"))) { configuration in
            asked.append(configuration.cloudKitContainerIdentifier)
            if configuration.cloudKitContainerIdentifier != nil { throw CocoaError(.fileReadUnknown) }
            return try PuzzleStore.makeContainer(inMemory: true)
        }
        #expect(asked == ["iCloud.example", nil])
        #expect(opened.cloud == .failed)
    }

    @Test func aStoreOpenedWithICloudNamesItsContainer() throws {
        let opened = try PuzzleStore.open(cloud: ModelConfiguration(cloudKitDatabase: .private("iCloud.example"))) { _ in
            try PuzzleStore.makeContainer(inMemory: true)
        }
        #expect(opened.cloud == .container("iCloud.example"))
    }

    /// As in a build signed without iCloud: no container is named, and none is asked for.
    @Test func aBuildWithoutAContainerOpensOnTheDeviceOnly() throws {
        var asked: [String?] = []
        let opened = try PuzzleStore.open(cloud: ModelConfiguration(cloudKitDatabase: .none)) { configuration in
            asked.append(configuration.cloudKitContainerIdentifier)
            return try PuzzleStore.makeContainer(inMemory: true)
        }
        #expect(asked == [nil])
        #expect(opened.cloud == .none)
    }
}

private actor Counter {
    private(set) var count = 0
    func add() { count += 1 }
}
