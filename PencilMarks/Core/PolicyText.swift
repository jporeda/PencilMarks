// Reads the few kinds of Markdown the privacy policy uses, for showing it in the app.

import Foundation

/// The privacy policy as blocks to show one under another.
struct PolicyText: Equatable, Sendable {
    /// One heading, paragraph or bullet. Its text may have links and bold words in Markdown.
    enum Block: Hashable, Sendable {
        case heading(String)
        case paragraph(String)
        case bullet(String)
    }

    /// Where the same policy is published, for reading it in a browser.
    static let webAddress = URL(string: "https://github.com/jporeda/privacy-policies/blob/main/Pencil-Marks-Privacy.md")!

    /// The first heading.
    private(set) var title = ""
    private(set) var blocks: [Block] = []

    /// Reads Markdown whose lines may be wrapped anywhere. An empty line,
    /// a heading or a new bullet ends the block before it.
    init(markdown: String) {
        var open: Block?
        func close(_ next: Block?) {
            if let open { blocks.append(open) }
            open = next
        }
        for line in markdown.components(separatedBy: .newlines).map(\.trimmed) {
            if line.isEmpty {
                close(nil)
            } else if line.hasPrefix("# ") {
                title = String(line.dropFirst(2))
            } else if line.hasPrefix("## ") {
                close(.heading(String(line.dropFirst(3))))
                close(nil)
            } else if line.hasPrefix("- ") {
                close(.bullet(String(line.dropFirst(2))))
            } else {
                switch open {
                case .bullet(let text): open = .bullet(text + " " + line)
                case .paragraph(let text): open = .paragraph(text + " " + line)
                default: open = .paragraph(line)
                }
            }
        }
        close(nil)
    }

    /// The policy that comes with the app, or nil when the file is missing.
    static func bundled(in bundle: Bundle = .main) -> PolicyText? {
        bundle.url(forResource: "PrivacyPolicy", withExtension: "md")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            .map(PolicyText.init(markdown:))
    }
}
