// The generator's random numbers must be the same on every device and Swift
// version, so they are pinned to values worked out apart from the app.

import Foundation
import Testing
@testable import PencilMarks

struct SeededRandomTests {
    @Test(arguments: [
        (UInt64(0), [UInt64(0xE220_A839_7B1D_CDAF), 0x6E78_9E6A_A1B9_65F4, 0x06C4_5D18_8009_454F]),
        (UInt64(42), [UInt64(0xBDD7_3226_2FEB_6E95), 0x28EF_E333_B266_F103, 0x4752_6757_130F_9F52])
    ])
    func matchesTheSplitMix64CheckValues(seed: UInt64, expected: [UInt64]) {
        var random = SeededRandom(seed: seed)
        #expect([random.next(), random.next(), random.next()] == expected)
    }

    @Test(arguments: [1, 2, 3, 5, 8, 100])
    func belowStaysInRangeAndReachesEveryValue(bound: Int) {
        var random = SeededRandom(seed: 7)
        let drawn = (0..<(bound * 40)).map { _ in random.below(bound) }
        #expect(drawn.allSatisfy { (0..<bound).contains($0) })
        #expect(Set(drawn).count == bound)
    }

    /// Worked out by hand from the rule: reject x below (2^64 mod n), then x mod n.
    @Test(arguments: [3, 7, 10, 1000, Int.max / 2 + 2])
    func belowFollowsTheStatedRejectionRule(bound: Int) {
        var raw = SeededRandom(seed: 42)
        var random = SeededRandom(seed: 42)
        let limit = (0 &- UInt64(bound)) % UInt64(bound)
        for _ in 0..<50 {
            var x = raw.next()
            while x < limit { x = raw.next() }
            #expect(random.below(bound) == Int(x % UInt64(bound)))
        }
    }

    @Test func shuffleIsFisherYatesFromTheLastIndexDown() {
        var shuffled = Array(0..<20)
        var random = SeededRandom(seed: 5)
        random.shuffle(&shuffled)

        var expected = Array(0..<20)
        var same = SeededRandom(seed: 5)
        for index in stride(from: 19, through: 1, by: -1) { expected.swapAt(index, same.below(index + 1)) }
        #expect(shuffled == expected)
        #expect(shuffled != Array(0..<20))
        #expect(random.next() == same.next(), "shuffle drew a different number of values")
    }

    @Test func shufflingNothingOrOneThingDrawsNothing() {
        var random = SeededRandom(seed: 9)
        var none: [Int] = []
        var one = [4]
        random.shuffle(&none)
        random.shuffle(&one)
        var fresh = SeededRandom(seed: 9)
        #expect(one == [4])
        #expect(random.next() == fresh.next())
    }
}
