// Remembers that the tip on sliding along a row has been shown, so it is
// said once ever. Kept on this device only.

import Foundation

/// Whether the slide tip has been shown.
struct SlideTip {
    /// The keys this type stores under. An enum so a key can't be mistyped.
    private enum Key: String {
        case slideTipShown
    }

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var wasShown: Bool { defaults.bool(forKey: Key.slideTipShown.rawValue) }

    func remember() { defaults.set(true, forKey: Key.slideTipShown.rawValue) }
}
