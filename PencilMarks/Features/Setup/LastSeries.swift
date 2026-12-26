// Remembers which series the last new puzzle was saved in, so the next
// new puzzle starts with the same one. Kept on this device only.

import Foundation

/// The series chosen for the last puzzle saved from the setup form: a
/// series' id, or nil for None. Views read and write it through this type
/// so the key is spelled in one place.
struct LastSeries {
    /// The keys this type stores under. An enum so a key can't be mistyped.
    private enum Key: String {
        case lastSeriesID
    }

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The remembered series, or nil when the last puzzle was saved in
    /// none or nothing has been saved yet.
    var id: PuzzleSeries.ID? {
        defaults.string(forKey: Key.lastSeriesID.rawValue).flatMap(UUID.init(uuidString:))
    }

    /// Remembers the series a puzzle was just saved in; nil for None.
    func remember(_ id: PuzzleSeries.ID?) {
        if let id {
            defaults.set(id.uuidString, forKey: Key.lastSeriesID.rawValue)
        } else {
            defaults.removeObject(forKey: Key.lastSeriesID.rawValue)
        }
    }
}
