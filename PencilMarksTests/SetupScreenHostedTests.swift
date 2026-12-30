// Puts the form with every name on one page in a real window to check what pure tests can't:
// that Return in a wrapping name field moves on, and long names wrap.

import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

extension HostedWindowTests {
    @MainActor
    struct SetupScreenHostedTests {
        private static let longName = "Wwwwwwwwwwwwwwwwwwww"

        private func host(_ draft: PuzzleDraft, textSize: DynamicTypeSize = .large) throws -> UIWindow {
            let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(x: 0, y: 0, width: 375, height: 800)
            window.rootViewController = UIHostingController(
                rootView: EditNamesScreen(names: draft, onSave: { _ in true }, onCancel: {})
                    .dynamicTypeSize(textSize))
            window.makeKeyAndVisible()
            return window
        }

        private func textViews(in view: UIView) -> [UITextView] {
            if let textView = view as? UITextView { return [textView] }
            return view.subviews.flatMap(textViews(in:))
        }

        /// Waits for SwiftUI to catch up, up to fifteen seconds on a busy computer.
        private func wait(until done: () -> Bool) async throws {
            for _ in 0..<300 where !done() {
                try await Task.sleep(for: .milliseconds(50))
            }
        }

        @Test func returnMovesToTheNextFieldWithoutAddingALine() async throws {
            var draft = PuzzleDraft.blank()
            draft.title = "Trophy"
            let window = try host(draft)
            defer { window.isHidden = true }
            try await wait { !textViews(in: window).isEmpty }
            let title = try #require(textViews(in: window).first { $0.text == "Trophy" })
            #expect(title.becomeFirstResponder())
            try await Task.sleep(for: .milliseconds(300))
            title.insertText("\n")
            try await wait { !title.isFirstResponder }
            #expect(!title.isFirstResponder)
            #expect(title.text == "Trophy")
            #expect(textViews(in: window).contains { $0 !== title && $0.isFirstResponder })
        }

        /// With a keyboard that has real keys nothing is on screen to push the
        /// form up, so Return must itself bring the next field into view, and
        /// what is typed next must land in it.
        @Test func returnKeepsTheNextFieldInViewAndTypingGoesIntoIt() async throws {
            var draft = PuzzleDraft.blank()
            draft.title = "Trophy"
            let window = try host(draft)
            defer { window.isHidden = true }
            try await wait { !textViews(in: window).isEmpty }
            let title = try #require(textViews(in: window).first { $0.text == "Trophy" })
            #expect(title.becomeFirstResponder())
            try await Task.sleep(for: .milliseconds(300))

            func focused() -> UITextView? { textViews(in: window).first(where: \.isFirstResponder) }
            func isInView(_ field: UITextView) -> Bool {
                let frame = field.convert(field.bounds, to: window)
                return frame.minY >= 90 && frame.maxY <= window.bounds.height - 20
            }
            // Every category name and item after the puzzle's name.
            let steps = draft.categories.count * (1 + draft.categories[0].items.count)
            for step in 0..<steps {
                let current = try #require(focused(), "a field has the keyboard before Return \(step + 1)")
                current.insertText("\n")
                try await wait { focused().map { $0 !== current && isInView($0) } ?? false }
                let next = try #require(focused(), "Return \(step + 1) moved the keyboard to a field")
                #expect(next !== current)
                #expect(isInView(next), "the field after Return \(step + 1) is in view")
                next.insertText("N\(step)")
                #expect(next.text == "N\(step)", "typing after Return \(step + 1) lands in the field")
            }
        }

        @Test func longNameWrapsAtTheLargestTextSize() async throws {
            var draft = PuzzleDraft.blank()
            draft.title = Self.longName
            let window = try host(draft, textSize: .accessibility5)
            defer { window.isHidden = true }
            try await wait { textViews(in: window).contains { $0.text == Self.longName } }
            let title = try #require(textViews(in: window).first { $0.text == Self.longName })
            let font = try #require(title.font)
            func needed() -> CGFloat { title.sizeThatFits(CGSize(width: title.bounds.width, height: .greatestFiniteMagnitude)).height }
            try await wait { title.bounds.height >= needed() - 1 && title.bounds.height > font.lineHeight * 1.5 }
            #expect(title.bounds.height >= needed() - 1, "every line of the name is showing")
            #expect(title.bounds.height > font.lineHeight * 1.5, "it wrapped onto more than one line")
        }
    }
}
