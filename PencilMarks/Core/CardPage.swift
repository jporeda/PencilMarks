// Finds the cards on a page that describes the items of one category: each
// card has a drawing, the item's name in capitals, some sentences about it,
// and a line of values in capitals with dots between them. A page can also
// have cards with just a drawing and a name, or, often for people, cards with
// the drawing and the name under it on the left and the rest on the right.

import Foundation

/// A part of a page, in fractions of it measured from the top left corner.
struct PageArea: Hashable, Sendable {
    var minX: Double
    var minY: Double
    var maxX: Double
    var maxY: Double

    init(_ box: ImportTextBox) {
        minX = box.x
        minY = box.y
        maxX = box.maxX
        maxY = box.y + box.height
    }

    init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
        self.minX = minX
        self.minY = minY
        self.maxX = maxX
        self.maxY = maxY
    }

    mutating func include(_ other: PageArea) {
        minX = min(minX, other.minX)
        minY = min(minY, other.minY)
        maxX = max(maxX, other.maxX)
        maxY = max(maxY, other.maxY)
    }

    /// Whether some of it is above or below the other.
    func sharesColumn(with other: PageArea) -> Bool { min(maxX, other.maxX) > max(minX, other.minX) }
}

/// Words read from a page.
struct ReadText: Hashable, Sendable {
    var text: String
    /// The reading is likely wrong, so the person is asked.
    var isUnclear = false
    var area: PageArea
    /// What the page looks like there, as picture data.
    var picture: Data?
}

/// One item as described on a page.
struct PageCard: Hashable, Sendable {
    /// Empty and unclear when the page has none that can be read.
    var name: ReadText
    var notes: String
    var values: [ReadText]
    /// The part under the sentences, when no values were read there.
    var missingValues: ReadText?
    /// Where the drawing is. Without height: as high as wide, around that
    /// line. With height: a square that high, in the middle.
    var drawingArea: PageArea?
    /// The drawing, as a picture that is clear but for its lines.
    var drawing: Data?
}

/// The cards under one heading.
struct PageCards: Hashable, Sendable {
    /// The question or title over the cards, such as "WHERE WERE THEY?".
    var heading: ReadText?
    var cards: [PageCard]
    /// The cards have just names. Only the drawings tell them from a plain list.
    let hasNamesOnly: Bool

    /// The cards on a page, or nil when it isn't laid out in cards.
    init?(_ boxes: [ImportTextBox]) {
        var blocks: [Block] = []
        var question: [ImportTextBox] = []
        for box in boxes.sorted(by: { $0.midY < $1.midY }) where box.text.contains(where: { $0.isLetter || $0.isNumber }) {
            let area = PageArea(box)
            let above = blocks.indices.last { blocks[$0].area.sharesColumn(with: area) }
            guard Self.isCapitals(box.text) else {
                if let above, blocks[above].takesNote(box) {
                    blocks[above].addNote(box)
                } else {
                    // Sentences whose name couldn't be read.
                    blocks.append(Block(title: [], area: area, notes: [box]))
                }
                continue
            }
            if blocks.isEmpty, question.isEmpty ? Self.asks(box.text) : Block.isNext(box, after: question[question.count - 1]) {
                question.append(box)
                continue
            }
            if let above, blocks[above].takesValues(box) {
                blocks[above].addValues(box)
            } else if let above, blocks[above].continuesTitle(box) {
                blocks[above].title.append(box)
                blocks[above].area.include(area)
            } else if box.text.contains(Self.dots) {
                blocks.append(Block(title: [], area: area, values: [box]))
            } else {
                blocks.append(Block(title: [box], area: area))
            }
        }
        let hasNamesOnLeft = Self.joinNamesOnLeft(&blocks)
        // A page of clues can have words in capitals; only cards have lines of values under them.
        hasNamesOnly = !blocks.contains { !$0.values.isEmpty }
        if hasNamesOnly, blocks.contains(where: \.title.isEmpty) || blocks.contains(where: { !$0.notes.isEmpty }) { return nil }
        if !question.isEmpty {
            heading = Self.read(question)
        } else if let first = blocks.first, !first.title.isEmpty, first.values.isEmpty, blocks.dropFirst().allSatisfy({ $0.area.minY > first.titleArea.maxY }) {
            heading = Self.read(first.title)
            blocks.removeFirst()
        }
        if hasNamesOnly {
            guard blocks.count > 1 else { return nil }
            cards = Self.inRows(blocks).map { block in
                var card = block.card
                card.missingValues = nil
                card.drawingArea = Self.besideName(block, others: blocks)
                return card
            }
            return
        }
        cards = Self.inRows(blocks.filter { !$0.values.isEmpty || !$0.title.isEmpty && !$0.notes.isEmpty }).map { block in
            var card = block.card
            if hasNamesOnLeft { card.drawingArea = Self.overName(block) }
            return card
        }
        if !hasNamesOnLeft { placeDrawingsOfUnread(blocks) }
        if cards.isEmpty { return nil }
    }

    /// A card whose name couldn't be read has its drawing where the others have theirs.
    private mutating func placeDrawingsOfUnread(_ blocks: [Block]) {
        let known = blocks.compactMap { block -> (side: Double, up: Double)? in
            guard let area = block.card.drawingArea, let note = block.notes.first else { return nil }
            return (area.maxX - area.minX, note.y - area.minY)
        }
        guard !known.isEmpty else { return }
        let side = known.map(\.side).reduce(0, +) / Double(known.count), up = known.map(\.up).reduce(0, +) / Double(known.count)
        for index in cards.indices where cards[index].name.text.isEmpty {
            guard let block = blocks.first(where: { $0.title.isEmpty && $0.titleArea == cards[index].name.area }),
                  let note = block.notes.first else { continue }
            let middle = note.y - up
            cards[index].drawingArea = PageArea(minX: block.area.minX, minY: middle, maxX: block.area.minX + side, maxY: middle)
        }
    }

    /// Gives sentences without a name the name to the left of them. Returns whether the page has such cards.
    private static func joinNamesOnLeft(_ blocks: inout [Block]) -> Bool {
        var names = blocks.filter { !$0.title.isEmpty && $0.notes.isEmpty && $0.values.isEmpty }
        var bodies = blocks.filter { $0.title.isEmpty || !$0.notes.isEmpty || !$0.values.isEmpty }
        var column: PageArea?
        for index in bodies.indices where bodies[index].title.isEmpty {
            let body = bodies[index].area
            func shared(_ name: Block) -> Double { min(name.area.maxY, body.maxY) - max(name.area.minY, body.minY) }
            guard let own = names.indices.filter({ names[$0].area.maxX < body.minX && shared(names[$0]) > 0 })
                .max(by: { shared(names[$0]) < shared(names[$1]) }) else { continue }
            let name = names.remove(at: own)
            bodies[index].title = name.title
            if column == nil { column = name.area } else { column?.include(name.area) }
        }
        guard let column else { return false }
        for index in bodies.indices where bodies[index].title.isEmpty {
            let body = bodies[index].area
            bodies[index].missingTitle = PageArea(minX: column.minX, minY: body.minY, maxX: column.maxX, maxY: body.maxY)
        }
        blocks = names + bodies
        return true
    }

    /// Where the drawing over a name is: from the top of the sentences to the
    /// name. It takes in the top of the letters, which are then cut off at the
    /// edge, so they can be told from the drawing.
    private static func overName(_ block: Block) -> PageArea? {
        guard let line = block.title.first else { return nil }
        let name = block.titleArea
        let middle = (name.minX + name.maxX) / 2, room = max(block.area.minX - middle, 0)
        let area = PageArea(minX: max(middle - room, 0), minY: max(block.area.minY - line.height * 0.5, 0),
                            maxX: middle + room, maxY: line.y + line.height * 0.25)
        return area.maxY - area.minY > line.height ? area : nil
    }

    /// Where the drawing of a card with just a name is: on the left, up to the
    /// next column. Lines of the card's border in it do no harm.
    private static func besideName(_ block: Block, others: [Block]) -> PageArea? {
        let name = block.titleArea
        let middle = (name.minY + name.maxY) / 2
        let edge = others.map(\.titleArea.maxX).filter { $0 < name.minX }.max() ?? 0
        let left = max(name.minX - 0.15, edge, 0)
        return name.minX - left > 0.04 ? PageArea(minX: left, minY: middle, maxX: name.minX, maxY: middle) : nil
    }

    /// Row by row, each from left to right. A photo is never quite straight,
    /// so titles in one row are not at quite the same height.
    private static func inRows(_ blocks: [Block]) -> [Block] {
        var rows: [[Block]] = []
        for block in blocks.sorted(by: { $0.titleArea.minY < $1.titleArea.minY }) {
            if let first = rows.last?.first, !block.area.sharesColumn(with: first.area),
               block.titleArea.minY - first.titleArea.minY < 0.04 {
                rows[rows.count - 1].append(block)
            } else {
                rows.append([block])
            }
        }
        return rows.flatMap { $0.sorted { $0.area.minX < $1.area.minX } }
    }

    /// Marks what has a word that `isKnown` doesn't have as unclear. When it
    /// lacks many of the page's words, as in another language, that says nothing.
    mutating func markUnknownWords(_ isKnown: (String) -> Bool) {
        func unknown(_ text: String) -> [Substring] {
            text.split { !$0.isLetter && !"'’".contains($0) }.filter { $0.count > 2 && !isKnown(String($0)) }
        }
        let all = cards.flatMap { [$0.name.text] + $0.values.map(\.text) }.joined(separator: " ")
        guard unknown(all).count * 3 <= all.split(separator: " ").count else { return }
        // People's names are often not in a dictionary.
        let arePeople = heading.flatMap { CardWords.category(for: $0.text) } == "People"
        func mark(_ text: inout ReadText) { if !unknown(text.text).isEmpty { text.isUnclear = true } }
        for index in cards.indices {
            if !arePeople { mark(&cards[index].name) }
            for value in cards[index].values.indices { mark(&cards[index].values[value]) }
        }
    }

    /// Whether a line in capitals is a question over the whole page.
    private static func asks(_ text: String) -> Bool {
        text.contains("?") || text.lowercased().contains(#/^(where|who|what|why|when|how|which)\b/#)
    }

    private static var dots: Regex<Substring> { #/\s*[•·●∙‧・|]\s*|\s+[*.+\-–]\s+/# }

    private static func isCapitals(_ text: String) -> Bool {
        text.contains(where: \.isLetter) && !text.contains(where: \.isLowercase)
    }

    fileprivate static func read(_ boxes: [ImportTextBox]) -> ReadText {
        var area = PageArea(boxes[0])
        for box in boxes.dropFirst() { area.include(PageArea(box)) }
        let text = boxes.map(\.text).joined(separator: " ").trimmed
        return ReadText(text: text, isUnclear: boxes.contains(where: \.isUnclear) || hasDigitInWord(text), area: area)
    }

    /// A number between letters ("ENTR4NCE") is a letter read wrong.
    private static func hasDigitInWord(_ text: String) -> Bool { text.contains(#/\p{L}\d+\p{L}/#) }

    /// A title and what is under it. The title is empty when it couldn't be read.
    private struct Block {
        var title: [ImportTextBox]
        var area: PageArea
        var notes: [ImportTextBox] = []
        var values: [ImportTextBox] = []
        /// Where the title is when it couldn't be read, if the page's other cards tell.
        var missingTitle: PageArea?

        var titleArea: PageArea {
            guard let first = title.first else {
                if let missingTitle { return missingTitle }
                // Where a title is: a little over the first line.
                let height = (notes.first ?? values.first)?.height ?? 0
                return PageArea(minX: area.minX, minY: max(area.minY - height * 3.2, 0), maxX: area.maxX, maxY: area.minY - height * 0.4)
            }
            return title.dropFirst().reduce(into: PageArea(first)) { $0.include(PageArea($1)) }
        }

        /// Whether a sentence is this card's. One far below the last line is another card's.
        func takesNote(_ box: ImportTextBox) -> Bool {
            guard values.isEmpty, let last = notes.last ?? title.last else { return false }
            return box.y - (last.y + last.height) < max(box.height, last.height) * 3
        }

        mutating func addNote(_ box: ImportTextBox) {
            notes.append(box)
            area.include(PageArea(box))
        }

        mutating func addValues(_ box: ImportTextBox) {
            values.append(box)
            area.include(PageArea(box))
        }

        /// Whether a line in capitals is this card's line of values, or goes on from it.
        func takesValues(_ box: ImportTextBox) -> Bool {
            if let last = values.last {
                // After a dot at the end of a line there is more.
                let goesOn = last.text.trimmed.last.map { "•·●∙‧・|".contains($0) } == true
                return Self.isNext(box, after: last) || goesOn && box.y - (last.y + last.height) < last.height * 1.5
            }
            return box.text.contains(PageCards.dots)
        }

        /// Whether a line in capitals is the title's next line.
        func continuesTitle(_ box: ImportTextBox) -> Bool {
            guard notes.isEmpty, values.isEmpty, let last = title.last else { return false }
            // Large names can have more room between their lines, which then start at the same place.
            return Self.isNext(box, after: last)
                || abs(box.x - last.x) < 0.03 && box.y - (last.y + last.height) < min(box.height, last.height) * 1.5
        }

        static func isNext(_ box: ImportTextBox, after last: ImportTextBox) -> Bool {
            box.y - (last.y + last.height) < min(box.height, last.height) * 0.9
        }

        var card: PageCard {
            let name = titleArea
            let side = title.isEmpty ? 0 : name.minX - area.minX
            let middle = (name.minY + name.maxY) / 2
            let line = values.isEmpty ? nil : PageCards.read(values)
            let parts = (line?.text ?? "").split(separator: PageCards.dots).map(String.init)
                .filter { $0.contains(where: { $0.isLetter || $0.isNumber }) }
            return PageCard(
                name: title.isEmpty ? ReadText(text: "", isUnclear: true, area: name) : PageCards.read(title),
                notes: Self.sentences(notes),
                values: parts.compactMap { part in line.map { ReadText(text: part.trimmed, isUnclear: $0.isUnclear, area: $0.area) } },
                missingValues: line == nil ? ReadText(text: "", isUnclear: true, area: areaBelow) : nil,
                // Without room for a drawing the name starts where the other lines do.
                drawingArea: side > 0.04 ? PageArea(minX: area.minX, minY: middle, maxX: name.minX, maxY: middle) : nil)
        }

        private var areaBelow: PageArea {
            PageArea(minX: area.minX, minY: area.maxY, maxX: area.maxX, maxY: min(area.maxY + (notes.last?.height ?? 0.02) * 6, 1))
        }

        /// The lines as running text. A word split at the end of a line is joined.
        private static func sentences(_ lines: [ImportTextBox]) -> String {
            lines.reduce(into: "") { text, line in
                if text.isEmpty {
                    text = line.text
                } else if text.contains(#/\p{L}-$/#), line.text.first?.isLowercase == true {
                    text = text.dropLast() + line.text
                } else {
                    text += " " + line.text
                }
            }
        }
    }
}
