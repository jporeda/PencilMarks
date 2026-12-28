// Pages for the guided photo import in the walk-through tests, which have no
// camera and no photo library. Debug builds only.

#if DEBUG
import Foundation

/// What a walk-through test asked the guided photo import to "photograph".
@MainActor
enum UITestingGuided {
    /// A JSON list of pages, each the text a photo of it would give. One is handed out for
    /// every Take Photo or Choose Photo, in order; a page that starts with "+" comes in the
    /// same scan as the page before it.
    static let pagesKey = "UITESTING_GUIDED_PAGES"

    private static var pages: [String] = {
        guard let json = ProcessInfo.processInfo.environment[pagesKey] else { return [] }
        return (try? JSONDecoder().decode([String].self, from: Data(json.utf8))) ?? []
    }()

    private static var isAsked: Bool { ProcessInfo.processInfo.environment[pagesKey] != nil }

    /// Models that keep their files in a folder of their own, emptied at the app's start unless
    /// the test keeps its store, and that read a picture as the text it is made of. Nil when
    /// the app was started by a person. Made once, however often it is asked for.
    static func models() -> GuidedImportModels? { isAsked ? shared : nil }

    private static let shared: GuidedImportModels = {
        let root = URL.temporaryDirectory.appending(path: "UITestingGuided", directoryHint: .isDirectory)
        if !ProcessInfo.processInfo.arguments.contains(UITestingStore.keepArgument) { try? FileManager.default.removeItem(at: root) }
        return GuidedImportModels(root: root) { picture in
            // Long enough to see that a photo is being read.
            try? await Task.sleep(for: .milliseconds(300))
            return ImportReadResult(text: String(decoding: picture, as: UTF8.self))
        }
    }()

    /// The next page, and those scanned with it; nil when the app was started by a person.
    static var pictures: ((GuidedPhotoPurpose) -> [Data])? {
        guard isAsked else { return nil }
        return { _ in
            guard !pages.isEmpty else { return [] }
            var scan = [pages.removeFirst()]
            while let next = pages.first, next.hasPrefix("+") { scan.append(String(pages.removeFirst().dropFirst())) }
            return scan.map { Data($0.utf8) }
        }
    }
}
#endif
