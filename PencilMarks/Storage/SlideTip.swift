// Remembers that the tip on sliding along a row has been shown, so it is
// said once ever. Kept on this device only.

import Foundation

/// Whether the slide tip has been shown.
struct SlideTip {
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var wasShown: Bool { defaults.bool(forKey: SavedSetting.slideTipWasShown) }

    func remember() { defaults.set(true, forKey: SavedSetting.slideTipWasShown) }
}
