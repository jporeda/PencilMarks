// The box that adds items to a category, one name after another or a
// pasted list at once.

import SwiftUI

/// Opens with the cursor in the name. Return and Add add the name and stay;
/// Done adds a name still in the field and closes. Every name is saved as
/// it is added, and gets a row below.
struct AddingBox: View {
    let category: CategoryEditor
    let onClose: () -> Void

    @State private var entry = AddingEntry()
    /// The icon as it was before the icons were opened; nil while they are closed.
    @State private var iconBefore: IconBefore?
    @State private var isSearching = false
    /// The added items being filled in, once the person asks to.
    @State private var walk: FillWalk?
    @State private var scroll = ScrollPosition(edge: .top)
    @FocusState private var isTyping: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct IconBefore { let icon: ItemIcon? }

    var body: some View {
        if let walk {
            PropertyFillBox(editor: category.list, walk: walk) {
                self.walk = nil
                Task { isTyping = true }
            }
        } else {
            addingBox
        }
    }

    private var addingBox: some View {
        SeriesBox(isTyping: iconBefore == nil || isSearching) {
            if iconBefore != nil {
                iconChooser
            } else if typeSize.isAccessibilitySize {
                largeContent
            } else {
                regularContent
            }
        } buttons: {
            if let iconBefore {
                SeriesBoxButton(title: "Cancel") {
                    entry.chosenIcon = iconBefore.icon
                    closeIcons()
                }
                SeriesBoxButton(title: "Use Icon", isMain: true, action: closeIcons)
            } else {
                SeriesBoxButton(title: "Add") { add() }.disabled(entry.isEmpty)
                SeriesBoxButton(title: "Done", isMain: true, action: done)
            }
        }
        .onAppear { isTyping = true }
        .onChange(of: entry) { Task { entry.fieldWasRedrawn() } }
    }

    // MARK: Layouts

    private var regularContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            title
            HStack(spacing: 12) {
                iconTile
                nameField.padding(10).background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10))
            }
            // As tall as either, so a short message moves nothing.
            Group {
                if let problem = entry.problem { SeriesProblemLabel(problem: problem) } else { hint }
            }
            .frame(minHeight: 24)
            status
            ScrollView { rows }
                .scrollPosition($scroll)
                .scrollDismissesKeyboard(.never)
        }
    }

    /// Only the field stays put, with the whole width, so it and the
    /// buttons are always in view. The rest scrolls.
    private var largeContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            nameField
                .lineLimit(1...4)
                .padding(4)
                .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 10))
                .layoutPriority(1)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let problem = entry.problem { SeriesProblemLabel(problem: problem) }
                    if entry.paste != nil { status }
                    if entry.added.isEmpty { title } else { rows }
                    hint
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollPosition($scroll)
            .scrollDismissesKeyboard(.never)
        }
    }

    private var iconChooser: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ItemIconImage(icon: icon, name: entry.text)
                Text(entry.text).font(.headline).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            ItemIconChooser(icon: icon, name: entry.text, category: categoryName, isSearching: $isSearching) {
                entry.chosenIcon = $0
            }
        }
    }

    // MARK: Pieces

    private var title: some View {
        Text("Add to \(categoryName)")
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var hint: some View {
        Text("Add one name at a time, or paste a list.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var iconTile: some View {
        Button {
            iconBefore = IconBefore(icon: entry.chosenIcon)
            isTyping = false
        } label: {
            ItemIconImage(icon: icon, name: entry.text)
        }
        .buttonStyle(.plain)
        .disabled(entry.isEmpty)
        .accessibilityLabel(entry.isEmpty ? "Icon" : "Icon: \(icon.spokenName(for: entry.text))")
        .accessibilityHint("Shows icons and colors to choose from")
    }

    private var nameField: some View {
        TextField("Item name", text: editedText, axis: .vertical)
            .focused($isTyping)
            .submitLabel(.next)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .onSubmit { add() }
            .accessibilityLabel("Item name")
    }

    /// How many were added, or what came of a pasted list, with Undo.
    private var status: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Text(entry.paste?.text ?? entry.countText)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            if let paste = entry.paste, !paste.added.isEmpty {
                Button("Undo", action: undoPaste)
                    .accessibilityHint("Takes out the names just pasted")
            }
        }
    }

    private var rows: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if category.saved?.properties.isEmpty == false, !entry.added.isEmpty {
                Button { fill(startingAt: nil) } label: {
                    Label("Fill In Properties", systemImage: "square.and.pencil")
                        .fontWeight(.semibold)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                }
            }
            ForEach(entry.added, id: \.self) { name in
                VStack(alignment: .leading, spacing: 0) {
                    Divider()
                    if let detail = category.saved?.filledText(for: name) {
                        Button { fill(startingAt: name) } label: { row(name, detail: detail) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(name)
                            .accessibilityValue(detail)
                            .accessibilityHint("Fills in its properties")
                    } else {
                        row(name, detail: nil)
                    }
                }
            }
        }
    }

    private func row(_ name: String, detail: String?) -> some View {
        HStack(spacing: 12) {
            if !typeSize.isAccessibilitySize, let icon = category.saved?.icon(for: name) {
                ItemIconImage(icon: icon, name: name).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                if let detail {
                    Text(detail).font(.subheadline).foregroundStyle(Color.primary.opacity(0.7))
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            if detail != nil {
                Spacer(minLength: 0)
                RowChevron()
            }
        }
        .padding(.vertical, 3)
        .contentShape(.rect)
    }

    // MARK: Actions

    /// Goes through the items added since the box opened, oldest first. A
    /// name still in the field is added before that.
    private func fill(startingAt name: String?) {
        if !entry.isEmpty { add() }
        guard entry.isEmpty else { return }
        isTyping = false
        walk = FillWalk(entry.added.reversed(), in: category.saved, startingAt: name)
    }

    private var categoryName: String { category.saved?.name ?? category.name }

    private var icon: ItemIcon { entry.chosenIcon ?? category.suggestedIcon(for: entry.text) }

    private var editedText: Binding<String> {
        Binding { entry.text } set: { new in
            switch entry.edit(to: new) {
            case .typed: break
            case .pressedReturn where entry.isEmpty:
                // The field is cleared only when the text it was given changes,
                // so it gets its own line break first. Otherwise it keeps the
                // break, and loses the first letter of the next name with it.
                entry.keepLineBreak()
                Task { entry.dropLineBreak() }
            case .pressedReturn: add()
            case .pasted(let names):
                entry.take(category.addItems(names))
                announce(entry.problem ?? entry.paste?.text)
                scroll.scrollTo(edge: .top)
            }
        }
    }

    private func add() {
        let name = entry.add(suggesting: icon, category.addItem)
        announce(name.map { "Added \($0)" } ?? entry.problem)
        scroll.scrollTo(edge: .top)
        isTyping = true
    }

    private func done() {
        if !entry.isEmpty { add() }
        if entry.isEmpty { onClose() }
    }

    private func undoPaste() {
        entry.undoPaste(category.removeItems)
        announce(entry.problem ?? "Took out the pasted names")
    }

    private func closeIcons() {
        iconBefore = nil
        isSearching = false
        // Once the field is back in the box.
        Task { isTyping = true }
    }

    private func announce(_ words: String?) {
        if let words { AccessibilityNotification.Announcement(words).post() }
    }
}
