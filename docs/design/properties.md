# Properties, the name page and the build date: spec

**Changed on 2026-12-27:** values are typed and never suggested. The value buttons (what other items have, and the built-in choices) described below are gone everywhere. Each suggested property has an "x" that removes it, and "Remove All Suggestions" is under them. A removed one is not suggested again in any series, until "Bring Back Removed Suggestions".

Built on 2026-12-27. Two differences: typed values are saved with every letter, so no way of leaving can lose one; and the row being typed in moves to the top of its box, which keeps its buttons in view.

Final design, by Rosie, after two rounds with the dream team. iPhone, portrait. On-screen words are in "quotes" and are exact.
`Manor`, `People`, `Ada`, `Eye color` stand for the real names.

## 0. Rules that hold everywhere

- A property belongs to one category of one series. It has a name and a place in the order.
- A value is plain text. There are no property types. A value not given is stored as nothing and shown as **"Not filled in"**
  (never "Unknown", a dash, or blank). The app never fills in, guesses or copies a value on its own.
- One set of values per item, kept in the series. Puzzles hold no copy: they always show the series' current values.
- Everything is saved as it is done, except in the Edit Item box (section 5). Every page and box has Cancel and Save: Cancel puts back what was there
  when it opened, and asks first when something changed. This replaces "Saved as you go." and Done in sections 2, 3, 6 and 7.
- Next, and Return, go from one value to the next: through the properties, then to the next item's first property, with the keyboard up. This holds in the
  fill box, in Edit Item (which saves the item first) and on a property's page (a bar above the keyboard, not at accessibility sizes).
- Every name, property name and value wraps and is never truncated or shrunk, up to the largest text size.
- Every tap target is at least 44 x 44 pt, including the clear "x" and the pencil. Neighbors are at least 8 pt apart.
- "Not filled in" uses the app's quiet text color (`PageColor.quietText`, or `Color.primary.opacity(0.7)` in series screens), not
  the system placeholder gray. A real value uses the primary color.

### Data
- `SeriesList` gains `properties: [ItemProperty]` (`id: UUID`, `name: String`) and values by item `nameKey`, then property id.
  Both decode as empty when absent, so earlier series open unchanged. They live in `listsData`, so the store's shape doesn't change.
- Property names: trimmed; not empty; unique in the category by `nameKey`. Problems, in words:
  "The property needs a name." / "The category already has a property with that name."
- Values: trimmed; line breaks become spaces; empty means not filled in. The spelling typed is kept.
- Renaming a property keeps its values (id). Reordering keeps values. Archiving puts it away with its values; Undo, "Bring Back" or adding its name again brings back name, place and values.
- Renaming an item moves its values with it, as with icons. `RemovedItem` also carries the values, so Undo restores them.
- `merge`, pasted lists and new items start with nothing filled in.
- `takeCategoryRename`, when another puzzle still uses the old category name and a new list is made: copy the old list's properties, and
  the values of items with the same names. Otherwise a corrected name would make its properties vanish.
- An item name added because another puzzle uses the old name (`takeItemRenames`) starts with nothing filled in.
- Deleting a category deletes its properties. It asks first when the category has items **or properties** (today: items only).

## 1. The category sheet (`CategorySheet`)

Order: Category name, **Properties**, Items, Delete Category. The Properties section is one row:

    Properties
    ┌──────────────────────────────────┐
    │ Age, Eye color, Hair color     > │
    └──────────────────────────────────┘

- With properties: their names in order, joined by ", ", all shown, wrapping. At accessibility sizes, one per line.
- With none, category is People-like (section 2): "Add age, eye color and more". Otherwise: "Add properties". Both in link color, with a plus.
- No section footer.
- Tapping commits the category name exactly as Add Item does, then pushes the Properties page in the sheet's own `NavigationStack`.
  Disabled in the same case as Add Item (name missing or taken).
- VoiceOver: label "Properties", value "Age, Eye color, Hair color" or "None yet", button, hint "Chooses what can be filled in for each item".

Item rows: when the category has properties, a second line under the name: "2 of 3 filled in" (subheadline, quiet), also for "0 of 3 filled in".
No second line without properties. VoiceOver value of the item button: the same words.

## 2. The Properties page (pushed; from a puzzle, a sheet)

Title "Properties" (inline). Back is the system's. When it is a sheet, it has its own `NavigationStack` and a "Done" button instead.

    Properties of People
    ┌──────────────────────────────────┐
    │ [ New property              ] Add│
    │ Age                3 of 8      > │
    │ Eye color          8 of 8      > │
    └──────────────────────────────────┘
    You can put the unit in the name, such as Height (cm). Everything is saved as you go.

    Suggestions                  Add All
    ┌──────────────────────────────────┐
    │ + Hair color                     │
    │ + Height                         │
    └──────────────────────────────────┘
    Only names. You fill in the values yourself.

- Header "Properties of People". The field is the first row, so the hint under the section is close to it; new properties go at the end of the list.
- The cursor is NOT put in the field on opening, so the keyboard doesn't cover the suggestions.
- Return and "Add" add the name, clear the field, and keep the cursor there. "Add" is disabled while the field is empty. A problem shows under
  the field with `SeriesProblemLabel`; the text stays. A pasted list works by the rules of `PastedNames`; repeats are left out silently.
- A good name still in the field when the page is left is added. A bad one is dropped with the page.
- A row: name, then "3 of 8" on the same line if it fits, else "3 of 8 filled in" under it. No count when the category has no items.
  Tap: the property's page (section 3).
- Swipe left: "Archive" (no full swipe, no question). Press and hold: "Move Up", "Move Down", "Archive". Drag to reorder works without an Edit button.
- After archiving, a bar at the bottom like the item one: "Archived Eye color" + "Undo", until another is archived or the page is left.
- "Archived", at the end when there are any: each property with "Bring Back" and "Delete Forever". The second asks first, and takes the values with it.
- A puzzle made before a property was archived still shows its value on the name's page, as "Eye color (archived)", to read only. One with no value isn't shown.
- VoiceOver row: label "Eye color", value "8 of 8 filled in", hint "Changes the property and fills it in", custom actions Move Up, Move Down, Archive.
  Announce "Added Eye color", "Archived Eye color", "Moved. Now 2 of 3."

Suggestions show only for these category names (whole name, by `nameKey`), without those the category already has. The section goes when none are left.

| Category name is one of | Suggested, in this order |
|---|---|
| people, person, persons, characters, character, suspects, suspect, guests, guest, friends, friend, family, players, player, cast, students, student, children, kids, neighbors, neighbours | Age, Eye color, Hair color, Height, Weight, Left- or right-handed |
| pets, pet, animals, animal, dogs, cats | Kind, Age, Color, Size |
| places, place, rooms, room, locations, location | Kind, Size, Indoors or outdoors |
| things, thing, items, objects, gifts, weapons | Color, Size, Weight, Made of |

- Tap one: added at the end of the list, leaves Suggestions. "Add All" (header, when 2 or more are left) adds all of them, in order.
  After Add All the bottom bar says "Added 6 properties" + "Undo", which takes out just those.
- VoiceOver: "Add Hair color"; "Add all 6 suggested properties".

## 3. A property's page (one property, every item)

Pushed from its row. Title: "Property" (the name itself is in the page, where it can wrap).

    Name
    [ Eye color                    ]
    Archive Property                       (archivebox)

    3 of 8 filled in. Saved as you go.
    Ada   [ Brown              (x) ]
          (✓ Brown) (Blue) (Green)
    Ben   [ Not filled in          ]
          (Brown) (Blue) (Green)

- The name is a visible text box, saved when the cursor leaves it, on Return, or on leaving the page. While it has a problem: the problem under it and
  "Keep Eye color", as for categories. Leaving with a problem keeps the old name.
- "Archive Property" is right under the name, so it isn't below a long list. It goes back to the Properties page at once, where Undo shows.
- Every item in the category's order, each a value row (section 4) labelled with the item's name (no icon).
- With no items: "People has no items yet." instead of the rows.
- No keyboard on opening. Return in an item's box saves and puts the cursor in the next item's box, scrolled into view above the keyboard;
  on the last item it closes the keyboard. (Known values: 1 tap per item. Typed values: 1 tap, then type and Return for each.)
- Rows are lazy: a category can have any number of items.

## 4. The value row (one component, used in sections 3, 5, 6 and 7)

- Label, text box, then value buttons. At regular sizes the label and the box share a line when the label fits in 40% of the width; else the label is above.
  At accessibility sizes always: label, box, buttons, one under the other, with 20 pt between rows so buttons clearly belong to their label.
- The box is a wrapping field with the prompt "Not filled in". Autocorrect off, sentence capitals. Return never adds a line break (reuse the
  handling in `SeriesNameField`). When it has text, a clear "x" (`xmark.circle.fill`, 44 x 44 area) at its end.
- **Buttons:** up to 6 values other items of the category have for this property, most used first (ties: in item order). If fewer than 6, then
  the built-in choices below. Values that differ only in capitals are one button, in the most used spelling.
  - The order is fixed when the page opens. While it is open, a newly typed value is added at the end for all rows if there are fewer than 6.
  - Any value this item has had while the page is open also stays as a button on its row, beyond the 6 if need be.
    So a clear or a wrong tap is taken back with one tap. (This replaces an Undo button.)
  - While typing in a box, its buttons are those, from all values, that start with the typed text, at most 6; none if nothing fits.
  - Capsules, body text, at least 44 pt high, 8 pt apart, wrapping onto new lines. Never a sideways scroll. A long value wraps in its capsule.
  - The chosen one is filled and has a tick. Tapping it again does nothing. Tapping another replaces the value. Both close the keyboard.
- **Built-in choices** (by property `nameKey`; only offered, never filled in):
  Left- or right-handed, Handedness, Handed: Left, Right. Eye color, Eye colour, Eyes: Brown, Blue, Green, Hazel, Gray.
  Hair color, Hair colour, Hair: Black, Brown, Blond, Red, Gray. Indoors or outdoors: Indoors, Outdoors. No others.
- **Keyboard:** `.numbersAndPunctuation` when the name's first word is Age, Height, Weight or Year, so digits, comma, point, quotes and Return are there.
  Otherwise the normal one. Any text is accepted either way.
- **Saving:** a button or the "x" at once; typed text on Return, when the cursor leaves, on Done or Next, when the page goes away and when the app goes to the background.
- **VoiceOver:** box label "Eye color for Ada", value the text or "Not filled in". "x": "Clear Eye color for Ada". Button: "Brown", selected trait when chosen,
  hint "Fills in Eye color for Ada". Group the row's buttons in a container labelled "Values for Eye color". Announce "Eye color: Brown" / "Eye color cleared".

## 5. Edit Item (`ItemPopup`)

- No properties in the category: unchanged, cursor in the name.
- With properties: opens **without** the keyboard. Under the icon and name: the heading "Properties", a value row per property, then Delete Item. All of that scrolls;
  Cancel and Save stay. The icon chooser replaces the properties while open, as it replaces the details now.
- Values are a draft with the name and icon: Save stores all in one save, Cancel drops all. Return in a value box goes to the next box, and closes the keyboard on the last;
  it never saves the item. Return in the name still saves.

## 6. Filling in while adding (`AddingBox`)

With no properties in the category the box is unchanged. With properties:
- Typing, Return, Add, paste and Done work as today. Skipping costs no tap.
- As soon as the box has an added name, typed or pasted, the first row of the scrolling list is a button "Fill In Properties" (`square.and.pencil`), above the newest name.
- Each added row has the second line "0 of 3 filled in" and a chevron, and opens the fill box at that name.
- A name still in the field when "Fill In Properties" or a row is tapped is added first (as Done does). If it has a problem, stay and show it.

**The fill box** is the same `SeriesBox`, its content changed in place, as for the icon chooser:

    Ada
    2 of 8. Next: Ben
    Saved as you go.
    <a value row for each property>
    [ Done ]   [ Next ]

- It goes through the names added since the box opened, oldest first. "Fill In Properties" starts at the first with nothing filled in, or at the first of all.
- "Next" (main button) goes to the next name, scrolled to the top. On the last name the line is "8 of 8. This is the last." and Next is disabled.
  With only one name: no such line, and only a wide "Done".
- "Done" goes back to the adding box, with everything it listed and the cursor in the name field. Then Done there closes, as today.
- **Cursor:** on opening and after Next, if the first property not filled in has no buttons, or uses the number keyboard, the cursor goes in its box. Otherwise there is no keyboard.
  Return goes to the next property's box, and closes the keyboard on the last.
- `SeriesBox(isTyping:)` is true only while a box has the cursor. Its top never moves.
- Accessibility sizes: heading and lines scroll with the rows; while the keyboard is up, Done and Next are hidden and come back when it closes
  (Return on the last box, a swipe down on the content, or a value button closes it).
- VoiceOver: heading "Ada", header trait; focus goes to it after Next. "Next" has the label "Next: Ben".

## 7. The name page in a puzzle (`NamePage`, opened from a name at the grid's edge)

    Ada                                 [Back to Grid]

    Properties
    ┌──────────────────────────────────┐
    │ Age                 34         ✎ │
    │ Eye color           Brown      ✎ │
    │ Hair color          Not filled in✎│
    └──────────────────────────────────┘
    2 clues mention Ada
    ┌──────────────────────────────────┐
    │ ○ 3. No two of these ...       … │
    │ ✓ 5. Ada goes with Attic.      … │
    └──────────────────────────────────┘
    [              Return             ]

**Frame.** `PuzzlePageFrame` as now, "Back to Grid" and the bottom "Return" both kept. Title is the item's name alone. **"Show All 12" is removed.**

**Properties.** Header "Properties". Label at the left, value at the right of the same line, or under the label when they don't both fit. A pencil at the end. The whole row is the button.
Last thing inside the scroll, quiet: "Kept in the series Manor. These are not clues."
- Tap a row: the fill box (section 6) for this item over the page, scrolled to that property, with only a wide "Done", and under the name instead of the
  counting line: "Changes here apply to every puzzle in Manor. Saved as you go." The cursor goes in the tapped box only if it has no buttons. Done returns to this page, showing the new values.
- VoiceOver: "Eye color", value "Brown" / "Not filled in", button, hint "Fills in or changes it".

**Clues.** Header "2 clues mention Ada" / "1 clue mentions Ada" / "No clues mention Ada". These are `session.clues(about:)`: clues whose own words have the name.
Not clues that only imply it, and not notes. Rows are the present `ClueListRow`, unchanged: the text opens the clue at the grid, the circle marks it done, "..." has the rest. The "Bring It Back" bar stays.
With no such clues, only the header. (If the puzzle has no clues at all: "This puzzle has no clues yet.")

**Room.** Two lists, one above the other, never one inside the other. Properties take their own height, at most half the room between the title and Return, and scroll within it. Clues have the rest and scroll.
When properties scroll, end the card near the middle of a row, so it shows there is more, and flash the indicators on appearing.
At accessibility sizes: one scroll for the whole page, both sections in full.

**When there is nothing to show** (the Properties section is always there, as quiet text on its card):

| Case | Words | Button |
|---|---|---|
| Puzzle in no series, or its series is gone | "This puzzle is not in a series, so its names have no properties." | none |
| Category has no properties | "People has no properties yet." | "Add Properties": the Properties page (2) as a sheet; Done returns here |
| Series has no category of that name | "The series Manor has no category called People." | none |
| Category doesn't have the item | "Ada is not in People in the series Manor." | none |
| The series can't be read | "The properties couldn't be read." | none |

Match category and item by name as elsewhere (`list(named:)`, `index(ofItem:)`). App-made puzzles in a series work the same; Random and sample puzzles are the first case.
The page must follow the series live. If saving fails, show the reason in the fill box with `SeriesProblemLabel` and keep the text.

**Find a Name in All Clues.** Choosing a name opens this same page over All Clues. Its top button is then "All Clues" and both it and "Return" go back to All Clues at the same scroll position.
A clue tapped there still opens at the grid. This replaces the filtered list, so its "Show All" goes too. All Clues itself is still reached from the clue box.

## 8. Build date on the home screen

- Directly under the large title "Pencil Marks", above Random: "Built Dec 27, 2026 at 2:05 PM".
- "Built " + `date.formatted(date: .abbreviated, time: .shortened)`: the phone's own language, order, 12 or 24 hours, and time zone. No seconds, no version number.
- Footnote, quiet text, leading edge in line with the title. It is the list's first row, clear background, no separator, little space above and below; it wraps and scrolls away with the list. Not tappable.
- The time is when that build was made. Not the install or launch time, and not a file date that installing can change. Every build must renew it, incremental ones too. Suggested: write it into the built app's Info.plist in a
  build step (script sandboxing is on: declare inputs and outputs). Morgan's call. If the value is missing, show no row.
- Tests and baselines need a fixed date passed in.

## 9. Tap counts (3 properties, 8 people)

| Job | Taps |
|---|---|
| Add 8 people, no properties filled in | same as today (0 extra) |
| Give People the 6 suggested properties | 2 (Properties, Add All) |
| Give People 1 suggested property | 2 |
| Fill in 8 people just added, values known | 1 + 24 values + 7 Next + 1 Done = 33 |
| A property added later, filled in for 8 people from the category sheet | 2 to open + 8 = 10 (24 people: 26) |
| One value for one person, category sheet | 3 (item, value, Save) |
| One value from the grid, back on the grid | 5 (name, row, value, Done, Return); to read only: 1, and Return |

## 10. Checks for Morgan, Riley and Jordan

- Structure: `Features/PuzzlePages` and `Features/Series` may not use each other in a loop. The value row, the fill box and the Properties page fit a folder of their own that both use.
  Rules (button order, counts, suggestions, the walk through names) go in Core and are unit tested. All saves go through `SeriesEditor`.
- Unit: a series saved before this opens; rename, archive, undo and reorder keep the right values; item rename, delete and undo carry values; category rename copies them; button order frozen, capped, grouped by capitals; nothing is ever filled in unasked;
  each row of the table in section 7; clue header wording for 0, 1 and 2.
- UI: type a value and close by each way out (Done, Next, back, swipe down, going to the background): it is saved. Cancel in Edit Item drops it. A clear, then the old value's button, restores it. Fast letters after Return aren't lost.
- Layout, iPhone 17e, usual and largest text: a 20-character item, property and value together on every screen here; 10 properties and 10 clues on the name page; 0 and 1 of each; keyboard up in the fill box; label and buttons never overlap.
- Baselines that change on purpose: library, category sheet, edit category, item popup, adding box, name clues; "Find a Name" result. New: Properties page, a property's page, fill box. Anything else that changes is a failure.
- A real phone: tapping value buttons with a thumb, and the two scrolling halves.

## 11. Left out on purpose

Pasting names with values ("Ada, 34, Brown": can't be told from a list of names), one table, setting one value for many names at once, property types and units, photos, copying to another series, using properties in made clues.
