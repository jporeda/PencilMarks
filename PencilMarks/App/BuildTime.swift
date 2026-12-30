// When this copy of the app was built, for the home screen.

import Foundation

/// Reads the time that the "Write Build Time" build phase puts in the app.
/// It is not a file's date, which installing can change.
enum BuildTime {
    static let value: Date? = {
        #if DEBUG
        // The walk-through tests and pictures ask for a fixed time.
        if let fixed = ProcessInfo.processInfo.environment["UITESTING_BUILD_TIME"] { return date(from: fixed) }
        #endif
        guard let file = Bundle.main.url(forResource: "BuildTime", withExtension: "txt") else { return nil }
        return (try? String(contentsOf: file, encoding: .utf8)).flatMap(date)
    }()

    /// Seconds since 1970, in digits.
    static func date(from text: String) -> Date? {
        TimeInterval(text.trimmed).map(Date.init(timeIntervalSince1970:))
    }
}
