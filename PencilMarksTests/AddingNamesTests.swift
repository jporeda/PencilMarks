// Tests adding names to a category: reading a pasted list, and the rules
// of the adding box for Return, repeats, paste, Undo and Done.

import Testing
@testable import PencilMarks

struct AddingNamesTests {
    // MARK: Reading a pasted list

    /// The field may clear its line break late, and put it after the next letter.
    @Test(arguments: ["\nB", "B\n"]) func aLeftoverLineBreakIsNoReturn(late: String) {
        for isDropped in [false, true] {
            var entry = AddingEntry()
            #expect(entry.edit(to: "\n") == .pressedReturn && entry.isEmpty)
            entry.keepLineBreak()
            if isDropped { entry.dropLineBreak() }
            #expect(entry.edit(to: late) == .typed && entry.text == "B")
            #expect(entry.edit(to: "Be") == .typed && entry.text == "Be")
            #expect(entry.edit(to: "Be\n") == .pressedReturn && entry.text == "Be", "a later Return counts again")
        }
    }

    @Test func aPastedListHasOneNamePerLine() {
        #expect(PastedNames.names(in: "Ada\nBen\r\n\n  Cy  \n") == ["Ada", "Ben", "Cy"])
        #expect(PastedNames.names(in: "Smith, John\nDoe, Jane, Dr") == ["Smith, John", "Doe, Jane, Dr"])
    }

    @Test func bulletsBoxesAndNumbersGo() {
        let list = "• Ada\n- Ben\n* Cy\n1. Dot\n2) Eve\n- [ ] Flo\n[x] Gus\n•Hal\n12. Ida\n3.Jo\n-\n4."
        #expect(PastedNames.names(in: list) == ["Ada", "Ben", "Cy", "Dot", "Eve", "Flo", "Gus", "Hal", "Ida", "Jo"])
    }

    @Test func namesThatOnlyLookNumberedStayWhole() {
        let names = ["7.30 PM", "-5", "3 Bears", "2nd Floor", "1999. A Year", "Anne-Marie", "*NSYNC"]
        #expect(PastedNames.names(in: names.joined(separator: "\n")) == names)
    }

    @Test func oneLineIsAListOnlyWithTwoCommas() {
        #expect(PastedNames.names(in: "Ada, Ben,Cy, ") == ["Ada", "Ben", "Cy"])
        #expect(PastedNames.names(in: "Smith, John") == nil)
        #expect(PastedNames.names(in: "Ada") == nil)
    }

    @Test func whatAnEditPutInIsFound() {
        #expect(PastedNames.inserted(from: "Do", to: "DoAda\nBen") == "Ada\nBen")
        #expect(PastedNames.inserted(from: "Do", to: "Ada\nBenDo") == "Ada\nBen")
        #expect(PastedNames.inserted(from: "Do", to: "DX\nYo") == "X\nY")
        #expect(PastedNames.inserted(from: "Dot", to: "Do") == "")
    }

    // MARK: The box

    /// A box on a category, saving the way the sheet does.
    private struct Box {
        var entry = AddingEntry()
        var list = SeriesList(name: "People", items: ["Zed"])

        /// One edit of the field, acted on as the box does.
        mutating func edit(_ text: String, redrawn: Bool = true) {
            defer { if redrawn { entry.fieldWasRedrawn() } }
            switch entry.edit(to: text) {
            case .typed: break
            case .pressedReturn: add()
            case .pasted(let names):
                let added = list.addItems(names)
                entry.take(PasteOutcome(added: added, leftOutCount: names.count - added.count, problem: nil))
            }
        }

        mutating func add() {
            _ = entry.add(suggesting: list.suggestedIcon(for: entry.text)) { name, icon in
                if list.index(ofItem: name) != nil { return "taken" }
                do { try list.addItem(name, icon: icon); return nil } catch { return error.localizedDescription }
            }
        }
    }

    @Test func returnAddsClearsAndPutsTheNewestFirst() {
        var box = Box()
        box.edit("Ada")
        box.edit("Ada\n")
        box.edit(" Ben ")
        box.add()
        #expect(box.entry.text.isEmpty && box.entry.problem == nil)
        #expect(box.entry.added == ["Ben", "Ada"])
        #expect(box.entry.countText == "2 added")
        #expect(box.list.items == ["Zed", "Ada", "Ben"])
    }

    @Test func aReturnReportedTwiceAddsOnce() {
        var box = Box()
        box.edit("Ada")
        box.add()
        // The field has not been redrawn, so it still reports the old text.
        box.edit("Ada\n")
        #expect(box.list.items == ["Zed", "Ada"])
        #expect(box.entry.problem == nil && box.entry.text.isEmpty)
        box.edit("\n")
        #expect(box.list.items.count == 2, "Return in an empty field adds nothing")
    }

    @Test func keysPressedBeforeTheFieldIsRedrawnAreKept() {
        var box = Box()
        for text in ["Ada", "Ada\n", "Ada\n\n", "Ada\n\nB", "Ada\n\nBe"] { box.edit(text, redrawn: false) }
        #expect(box.entry.added == ["Ada"] && box.entry.text == "Be")
        box.entry.fieldWasRedrawn()
        box.edit("Ben\n")
        #expect(box.entry.added == ["Ben", "Ada"])
    }

    @Test func aPastedListMayStartWithTheNameJustAdded() {
        var box = Box()
        box.edit("Ada")
        box.edit("Ada\n")
        box.edit("Ada\nBen")
        #expect(box.entry.paste?.text == "Added 1. Left out 1 already here.")
    }

    @Test func aNameWithOneLetterCanBeTypedAgain() {
        var box = Box()
        box.edit("A")
        box.add()
        box.entry.fieldWasRedrawn()
        box.edit("A")
        #expect(box.entry.text == "A")
    }

    @Test func aRepeatKeepsTheTextUntilItIsChanged() {
        var box = Box()
        box.edit("zed")
        box.add()
        #expect(box.entry.problem == "taken" && box.entry.text == "zed" && box.entry.added.isEmpty)
        box.edit("zeda")
        #expect(box.entry.problem == nil)
    }

    @Test func aPastedListIsAddedAndUndoTakesOutOnlyIt() {
        var box = Box()
        box.edit("Ada")
        box.add()
        box.edit("Do")
        box.edit("DoBen\n- zed\nCy\nben")
        #expect(box.entry.text == "Do", "what was typed stays")
        #expect(box.entry.added == ["Cy", "Ben", "Ada"])
        #expect(box.entry.paste?.text == "Added 2. Left out 2 already here.")
        box.entry.undoPaste { box.list.removeItems(named: $0); return nil }
        #expect(box.list.items == ["Zed", "Ada"])
        #expect(box.entry.added == ["Ada"] && box.entry.paste == nil)
    }

    @Test func typedCommasAreNeverSplit() {
        var box = Box()
        for end in 1..."a, b, c".count { box.edit(String("a, b, c".prefix(end))) }
        #expect(box.entry.text == "a, b, c")
        box.edit("")
        box.edit("a, b, c")
        #expect(box.entry.added == ["c", "b", "a"], "pasted at once, it is a list")
    }

    @Test func theChosenIconIsUsedOnce() {
        var box = Box()
        box.edit("Ada")
        box.entry.chosenIcon = ItemIcon(symbol: "star.fill", color: .red)
        box.add()
        #expect(box.list.icon(for: "Ada").symbol == "star.fill")
        #expect(box.entry.chosenIcon == nil)
    }
}
