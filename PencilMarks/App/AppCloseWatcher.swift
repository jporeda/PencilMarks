// Notices when the person closes the app in the app switcher, so that the
// next start is on the library instead of the puzzle that was open.

import UIKit

/// Forgets the open puzzle when the app is closed while it still runs. iOS
/// tells an app it has paused nothing: closing it then can't be told from
/// iOS closing it to free memory, and the puzzle opens again.
final class AppCloseWatcher: NSObject, UIApplicationDelegate {
    /// The saved id of the puzzle on screen, which `RootView` keeps.
    static let openPuzzleKey = "openPuzzle"

    /// Where the open puzzle is kept.
    var settings = UserDefaults.standard
    private var extraTime = UIBackgroundTaskIdentifier.invalid

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(wasLeft), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(isBack), name: UIApplication.willEnterForegroundNotification, object: nil)
        return true
    }

    func applicationWillTerminate(_ application: UIApplication) {
        settings.removeObject(forKey: Self.openPuzzleKey)
        // The app ends right after this, before a save in its own time.
        settings.synchronize()
    }

    /// Keeps running as long as iOS allows, about half a minute, to still hear of being closed.
    @objc private func wasLeft() {
        isBack()
        extraTime = UIApplication.shared.beginBackgroundTask(withName: "Notice closing") { [weak self] in self?.isBack() }
    }

    @objc private func isBack() {
        guard extraTime != .invalid else { return }
        UIApplication.shared.endBackgroundTask(extraTime)
        extraTime = .invalid
    }
}
