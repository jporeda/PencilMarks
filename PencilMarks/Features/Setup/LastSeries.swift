// Remembers which series the last new puzzle was saved in, so the next
// new puzzle starts with the same one. Kept on this device only.

import Foundation

/// The series chosen for the last puzzle saved from the setup form: a
/// series' id, or nil for None.
struct LastSeries {
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The remembered series, or nil when the last puzzle was saved in
    /// none or nothing has been saved yet.
    var id: PuzzleSeries.ID? {
        defaults.string(forKey: SavedSetting.lastSeries).flatMap(UUID.init(uuidString:))
    }

    /// Remembers the series a puzzle was just saved in; nil for None.
    func remember(_ id: PuzzleSeries.ID?) {
        if let id {
            defaults.set(id.uuidString, forKey: SavedSetting.lastSeries)
        } else {
            defaults.removeObject(forKey: SavedSetting.lastSeries)
        }
    }
}
