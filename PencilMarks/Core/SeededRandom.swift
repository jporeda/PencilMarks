// The random numbers behind puzzle making. The same seed gives the same
// numbers on every device and every Swift version.

import Foundation

/// SplitMix64. Deliberately NOT a RandomNumberGenerator, so nobody passes it
/// to stdlib `random(in:using:)` / `shuffled(using:)`, whose algorithms may
/// change between Swift versions.
struct SeededRandom: Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    /// The next 64 random bits.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in 0..<bound. `bound` must be > 0.
    mutating func below(_ bound: Int) -> Int {
        precondition(bound > 0, "below(_:) needs a bound above zero")
        let range = UInt64(bound)
        // Values under `threshold` are thrown away so every result is equally likely.
        let threshold = (0 &- range) % range
        var value = next()
        while value < threshold { value = next() }
        return Int(value % range)
    }

    /// Fisher-Yates, from the last index down.
    mutating func shuffle<T>(_ items: inout [T]) {
        guard items.count > 1 else { return }
        for index in (1..<items.count).reversed() {
            items.swapAt(index, below(index + 1))
        }
    }

    /// The numbers 0..<count in a random order.
    mutating func shuffledIndices(_ count: Int) -> [Int] {
        var indices = Array(0..<count)
        shuffle(&indices)
        return indices
    }
}
