// Pieces every page of the guided photo import is made of: the bar at the
// top, the dock at the bottom, the page between them, and its cards.

import SwiftUI

/// Sizes the pages share, so the same thing has the same frame on each.
enum GuidedSize {
    /// The room for the dock's message: two lines of its text.
    static let message: CGFloat = 40
    static let mainButton: CGFloat = 50
    static let smallButton: CGFloat = 46
    /// The width of the tick at the start of an item's row.
    static let tick: CGFloat = 42
    static let margin: CGFloat = 16
}

/// A button of the top bar: words in a white capsule.
struct GuidedBarButton: View {
    let title: String
    var isMain = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .foregroundStyle(isMain ? PageColor.solidText : Color.primary)
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(minHeight: 38)
                .background(isMain ? PageColor.solid : PageColor.card, in: .capsule)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// The bar at the top of a page: Close or Back, the page's name over the series and folder,
/// and at most one button. The name is the page's heading, and takes two lines before it
/// is cut, since it stands between two buttons.
struct GuidedTopBar: View {
    let title: String
    var subtitle = ""
    /// Goes back a page; nil on the first page, which has Close.
    var onBack: (() -> Void)?
    let onClose: () -> Void
    var trailing: (title: String, action: () -> Void)?
    /// False keeps the room of the button at the end without showing it, so the title stays where it is.
    var showsTrailing = true
    /// Where VoiceOver starts on a new page.
    var heading: AccessibilityFocusState<Bool>.Binding?

    var body: some View {
        HStack(spacing: 8) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.backward").font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 38, height: 38)
                        .background(PageColor.card, in: .circle)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            } else {
                GuidedBarButton(title: "Close", action: onClose)
            }
            words.frame(maxWidth: .infinity)
            if let trailing {
                let button = GuidedBarButton(title: trailing.title, action: trailing.action)
                if showsTrailing { button } else { button.hidden() }
            }
        }
        .padding(.horizontal, GuidedSize.margin)
        .padding(.vertical, 6)
    }

    @ViewBuilder private var words: some View {
        let name = VStack(spacing: 1) {
            Text(title).font(.headline).lineLimit(2)
            if !subtitle.isEmpty { Text(subtitle).font(.caption).foregroundStyle(PageColor.quietText).lineLimit(2) }
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.8)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        if let heading { name.accessibilityFocused(heading) } else { name }
    }
}

/// One page: the top bar, what scrolls, and the dock, which stays at the bottom also when
/// the keyboard shows, so that it never rides up over the rows.
struct GuidedPage<Content: View>: View {
    let bar: GuidedTopBar
    /// Why the unfinished puzzle couldn't be kept; shown until it can.
    var fileProblem: String?
    let dock: GuidedDock
    let perform: (GuidedAction) -> Void
    /// The `id` of something in the content to open the page at; nil for its top.
    var scrollTo: String?
    /// Asks to start the puzzle over, in a row after everything else; nil where a button of the page does that.
    var onStartOver: (() -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            bar
            if let fileProblem {
                SeriesProblemLabel(problem: fileProblem).font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, GuidedSize.margin + 4)
                    .padding(.bottom, 6)
            }
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 12) {
                        content
                        if let onStartOver {
                            SeriesDestructiveButton(title: "Start Over", systemImage: "arrow.counterclockwise", action: onStartOver)
                                .frame(minHeight: 44)
                                .padding(.top, 12)
                        }
                    }
                        .padding(.top, 2)
                        .padding(.bottom, 16)
                }
                .scrollDismissesKeyboard(.interactively)
                .onAppear {
                    if let scrollTo { scroller.scrollTo(scrollTo, anchor: .center) }
                }
            }
            GuidedDockView(dock: dock, perform: perform)
        }
        .background(PageColor.page)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

/// The dock: a message of at most two lines, the main button and two smaller ones, each
/// always in the same frame. A button that can't be used is dimmed and stays.
struct GuidedDockView: View {
    let dock: GuidedDock
    let perform: (GuidedAction) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Text(dock.message)
                .font(.subheadline.weight(dock.isProblem ? .semibold : .regular))
                .foregroundStyle(dock.isProblem ? PageColor.problem : Color.primary)
                .multilineTextAlignment(.center)
                // A third line and smaller letters before a long name is cut.
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .frame(height: GuidedSize.message)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .accessibilityIdentifier("guided.message")
            button(dock.main, isMain: true).accessibilityIdentifier("guided.main")
            HStack(spacing: 10) {
                button(dock.first, isMain: false).accessibilityIdentifier("guided.first")
                button(dock.second, isMain: false).accessibilityIdentifier("guided.second")
            }
            .padding(.top, 10)
        }
        .padding(.horizontal, GuidedSize.margin)
        .padding(.bottom, 13)
        .background(PageColor.page)
        .onChange(of: dock.message) { _, message in
            AccessibilityNotification.Announcement(message).post()
        }
    }

    private func button(_ button: GuidedDockButton, isMain: Bool) -> some View {
        Button {
            perform(button.action)
        } label: {
            HStack(spacing: isMain ? 8 : 6) {
                if let symbol = button.symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(button.title).lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(isMain ? .body.weight(.semibold) : .callout.weight(.semibold))
            .foregroundStyle(isMain ? PageColor.solidText : PageColor.link)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: isMain ? GuidedSize.mainButton : GuidedSize.smallButton)
            .background(isMain ? PageColor.solid : PageColor.soft, in: .capsule)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!button.isOn)
        .opacity(button.isOn ? 1 : 0.4)
        .accessibilityHint(button.reason ?? "")
    }
}

/// A white card with rows in it.
struct GuidedCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(PageColor.card, in: .rect(cornerRadius: Corner.card))
            .clipShape(.rect(cornerRadius: Corner.card))
            .padding(.horizontal, GuidedSize.margin)
    }
}

/// The line between two rows of a card.
struct GuidedRowLine: View {
    var body: some View {
        Divider().padding(.leading, GuidedSize.margin)
    }
}

/// A few quiet words under the cards.
struct GuidedTip: View {
    let text: String
    var symbol: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
        .foregroundStyle(PageColor.quietText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, GuidedSize.margin * 2)
    }
}

/// A small button at the end of a row: "Use All 4", "Skip Clues".
struct GuidedPill: View {
    let title: String
    var isMain = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .foregroundStyle(isMain ? PageColor.solidText : PageColor.link)
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(minHeight: isMain ? 40 : 36)
                .background(isMain ? PageColor.solid : PageColor.smallButton, in: .capsule)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// A page with nothing to list: a symbol, a heading and what to do.
struct GuidedMessage: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundStyle(PageColor.quietText).accessibilityHidden(true)
            Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Text(text).foregroundStyle(PageColor.quietText)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 40)
        .padding(.top, 100)
    }
}
