// Light, dark or as the device is: a choice from the home screen's options,
// for the whole app on this device.

import SwiftUI

/// Whether the app is light or dark.
enum Appearance: String, CaseIterable, Identifiable, Sendable {
    /// Goes along with the device, also when that changes by itself at night.
    case device, light, dark

    /// Where the choice is remembered.
    static let key = "appearance"
    static let usual = Appearance.device

    var id: String { rawValue }

    var title: String {
        switch self {
        case .device: "Follow iPhone"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// Nil leaves it to the device.
    var colorScheme: ColorScheme? {
        switch self {
        case .device: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
