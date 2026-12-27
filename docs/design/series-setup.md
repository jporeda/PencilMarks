# Series setup design (iPhone)

The owner chose "save as you go" (D5) on 2026-12-26.

## 2. Recommended whatever options are picked

- **R1. Letter icons for unknown names.** A name the app knows still gets its picture (Library = columns,
  Kitchen = stove). Any other name gets its first letter in a color: Nora = N. The letters are existing
  symbols (`n.square.fill`), so saved icons stay as they are. A name not starting with A to Z gets a tag
  symbol. Before typing: a grey tag, not a bathtub. Add missing words such as teapot, lantern, compass.
- **R2. Show what's inside.** Category rows show up to 5 item icons and the count: "5 items". If short:
  "2 items, add 1 more to use in a made puzzle". Show the icons in the Choose Names picker too.
- **R3. Pasting several lines adds several items,** skipping blanks and names already there, and says so:
  "Added 5. Skipped 1 already there."
- **R4. Visible Delete.** Edit Item gets a red "Delete Item"; Edit Category gets a red "Delete Category"
  as its last row, with today's question. Swipe left stays.
- **R5. A calmer icon chooser** (mockup 8): Suggested first, then groups, the color's name in words, and
  darker symbols on the tints so they reach 3:1.
- **R6. Say why.** Under the stepper: "Object has 4 items, so 4 is the most." At 6 categories: "6 is the
  most. Untick one to choose another."
- **R7. The series' name replaces "Series" in the bar** once the big name has scrolled away. The big name
  still wraps in full on the page.
- **R8. New Series: Save is off while the name is empty,** as Add Category already does.

## 6. After the dream team

This section replaces sections 2 to 5 wherever they differ. The testers reacted to drawings, not a running
app, and the text sizes below are worked out, not measured.

### Decisions

**D1. Adding: one box for both camps.** The cursor is in a name field, as the owner asked. Every name added
becomes its own row below, with its icon, newest first. Return adds and never closes. Pasting a list into the
same field adds every line. This gives the four list voters visible lines and paste, and gives one tester a full
name per row and buttons that never move. A free text list (1B) is dropped: it can't show icons or a repeat
until the end, and a wrapped name looks like two.
- Paste, only when the pasted text has line breaks: one name per line; bullets go; numbering such as "1." or
  "2)" goes; blank lines and repeats are left out. Pasted on one line with two or more commas: split at the
  commas. Typed commas are never touched, nor is a single pasted one ("Smith, John").
- After a paste: "Added 5. Left out 1 already here." with Undo, which removes just those 5.
- Words on screen never name the keyboard key; iOS may draw it as an arrow or a tick. The Add button says it.
- Done adds a name still in the field, then closes. If that name is a repeat, the box stays open and says so.

**D2. New series: merged, no choice of two paths.** The guided page stays, and takes from the steps the one
thing two testers valued: a single obvious next action, "Set Up People", then "Set Up Places", then "Set Up
Things". After each, the person is back on the page and can stop. Two paths would be twice the building and
testing, and one more question before starting. The guidance goes for good once 3 categories are ready
or the series has a puzzle.

**D3. Names under each category, instead of the row of icons.** Letters can't show "Kitchin". Names are separated
by commas and wrap between names, never inside one unless it is longer than the line. Up to 12 show; above
that, the first 10 "and 14 more". At accessibility text sizes: one per line, the first 5 "and 7 more". Icons
stay on item rows, where the name is always beside them. This replaces the icons in R2.

**D4. Letter icons, corrected.** The first capital letter in the name, or the first letter if there is none:
van Dijk = D, Ünal = Ü. Accents are kept. Two items in a category with the same letter start with different
colors while colors last. This means drawing a letter, not using a stored letter symbol as R1 said, so Morgan should
choose how it is stored.

**D5. Save as you go. This changes what Save and Cancel do today, so it needs the owner's yes.** Typed names
should not depend on a later Save (F13, two testers).
- A new category is first saved when its name is valid and the person leaves the name field, taps Add Item
  or taps Done. It is not saved letter by letter.
- Until then the sheet has Cancel, which discards only that name. After that Cancel is gone; Done remains.
- Add Item is off until the name is valid, with the reason shown. So there is never a list of names with
  nowhere to be saved. Items are still optional: Done works with none.
- Every item added, changed or deleted is saved at once. Swipe Delete shows "Deleted Ben" with Undo.
- Changing an existing category's name to an empty or used one: the reason shows, Done is off, and "Keep People" puts
  the old name back. The saved name stays "People" throughout.
- "Delete Category" is the last row. It asks first, except when the category has no items.
- The Edit Item box keeps Cancel and Save: it is one small change, and Save there stores it at once.
- Saved puzzles keep their own names, as now.
If the owner says no: keep Save and Cancel, and change Cancel's question to "Discard 5 new names?".

**D6. "Items" stays,** as the owner's word and the one used in puzzle setup and making. The box avoids the
question: its title is "Add to People". "Name" is used only for what is typed. One tester's preference isn't
enough to rename it across the app.

**D7. Series page: folded (4 to 1).** Finished also folds to one row with its count once there are more than
3. The switch is dropped.

**D8. Dates need no change.** `PuzzleRows.swift` uses the system's date format, so they follow the phone's region.
The mockups show US style only as an example.

**Not now**
- One Notes list with headings filling every category. Good idea, but its own feature; paste per category first.
- Reusing a category from another series. The owner has decided no series sees another's names.
- Selecting many items at once; searching puzzles (worth it from about 20 in a series).
- Continue for the last puzzle: on the series page it is already one tap away at the top of In Progress.
  Worth raising for the home screen.
- iPad.

**Taps to the first puzzle:** still 17, plus 15 Returns, against 29 today. Three category names need no typing.
Each category: Set Up, Add Item, Done (box), Done (sheet).

### Revised mockups (6)

Same frame, style and data as section 4. The keyboard's key is drawn as a plain return arrow, with no word.
Keep Main.png as "Today". All other drawings are replaced or dropped.

#### R-A. New series, guided
Replaces NewSeriesGuided and NewSeriesSteps. Label: "New series: one next step".
1. Bar: Back, "Series", options (...).
2. Card: "Manor", large bold.
3. Heading "Categories". Text, 15 pt: "The app can make puzzles once 3 categories have at least 3 items each."
4. "1 of 3 categories ready", bold, with a three-part bar, one part green.
5. Card rows:
   - "People"; below it "Ada, Ben, Cy, Dot, Alexandra Montgomery"; "5 items"; green tick and "Ready"; chevron.
     The names have the full row width; the tick sits on the "5 items" line. Tap: Edit Category.
   - "Places", grey "Suggested. You can change the name." Tap: Add Category with "Places" filled in and
     selected, cursor in the name.
   - "Things", the same grey line. Tap: the same, with "Things".
   - "Add Category", + , blue. Tap: Add Category, empty.
6. Solid blue full-width button "Set Up Places". Tap: same as the Places row.
7. Heading "Puzzles". Row "New Puzzle", ordinary weight, grid symbol, grey detail "Type one in or scan one now.
   Its names are added here." Tap: the New Puzzle sheet.
States: 0 ready, the button says "Set Up People". A category with 2 items says "2 items, 1 more needed"
and the button says "Add Items to People". 3 ready: items 3, 4 and 6 go, and New Puzzle becomes the solid blue
button under "Manor", as in R-E. Opening a suggestion and tapping Cancel leaves nothing behind.

#### R-B. Add Category, saved as you go
Replaces nothing; new, to show D5. Label: "Every name is kept as you add it".
1. Full sheet. Bar: no left button; title "Add Category"; "Done", blue, at the right.
2. "Category name": field "People".
3. "Items": Add Item, +, blue. Tap: the box in R-C.
4. Rows, icon then name then pencil: Ada (A, blue), Ben (B, orange), Cy (C, purple), Dot (D, teal), Alexandra
   Montgomery (A, pink). Tap a name: Edit Item. Tap an icon: R-F. Swipe left: Delete.
5. Footer with a small green tick: "Saved. Everything here is kept as you add it."
6. Separate card: "Delete Category", red.
Small inset beside it, the first moment: "Cancel" at the left, Done grey, empty name field with cursor, Add
Item grey, footer "Name the category first. Every category needs its own name."

#### R-C. The adding box
Replaces AddStaysOpen and AddAsList. Label: "Type or paste; each name gets its own row".
1. White box over the dimmed R-B sheet, from y 62 to 12 pt above the keyboard. Its size is fixed from the start,
   so nothing moves as names go in.
2. Title "Add to People".
3. Icon tile D (teal) and field "Dot" with cursor. Tap the tile: the icon chooser, R-F.
4. Grey 13 pt: "Add one name at a time, or paste a list."
5. "3 added", bold; then a scrolling list with thin dividers, one per row, newest first: C Cy, B Ben, A Ada.
6. Fixed at the bottom, equal width: "Add" (grey fill, blue words) and "Done" (solid blue).
Taps: Return or Add = adds, clears, keeps the cursor, puts a row on top. Done = as D1. Rows are for reading;
corrections are made in the sheet. Tapping the dimmed area does nothing.
States: empty = grey tag icon, "No names added yet", Add off, Done on. Repeat = red warning and "People
already has Ben." in place of line 4, text kept. After paste = line 5 says "Added 5. Left out 1 already
here." with "Undo".

#### R-D. The adding box at the largest text size
Same replacements as R-C. Label: "Largest text: Add and Done always in view".
1. Same box area. Body text 53 pt. No icon tile beside the field, so the name has the full width.
2. Field at the top: "Alexandra" / "Montgomery" on two lines, cursor at the end. If "Montgomery" doesn't fit
   on one line, reduce the box's side padding, never the name.
3. Scrolling part: "Dot", divider, the top of "Cy" partly showing. One name per block, a clear divider between,
   so a wrapped name can't look like two. The title, the hint and the icons scroll with this part.
4. Fixed at the bottom, side by side: "Add", "Done", text capped at 40 pt so both fit, at least 60 pt tall.
States: a repeat's message shows directly under the field and the list gives up the room.
Note: this must be measured in the running app; it is the tightest screen in the set.

#### R-E. A series in use
Replaces SeriesFolded, SeriesSwitchPuzzles and SeriesSwitchCategories. Label: "Playing first, setup one tap away".
1. Bar: Back, "Series", options (...).
2. Card: "Manor", large bold; solid blue "New Puzzle" button with grid symbol.
3. Card, one row: "Categories", detail "People, Rooms, Things", chevron. Tap: the Categories page.
4. "In Progress": Manor 14 and Manor 13, each "3 categories, 5 items each" and "Last worked on Dec 26, 2026 at 9:12 AM"
   / "Dec 24, 2026 at 8:40 PM".
5. Card, one row: "Finished", "12 puzzles", chevron pointing down. Tap: opens in place; it stays as left.
Small inset beside it, the Categories page: Back, "Categories"; Add Category; then People, Rooms, Things, each
with its names under it (Rooms: "Library, Kitchen, Attic, Cellar, Hall") and "5 items". Swipe left: Delete.

#### R-F. Icon and color
Replaces IconAndColor. Label: "Search, or scroll by group". Box over the dimmed sheet, no keyboard.
1. "Edit Item"; icon tile A (purple); field "Alexandra Montgomery".
2. "Color: Purple" and 11 circles, in the app's order: red, orange, yellow, green, teal, blue, indigo, purple,
   pink, brown, gray. (The first drawing has no brown and an extra blue-green.) Purple ringed, with a tick.
3. Search field, magnifying glass, "Search icons". Tap: the keyboard comes up and the colors make way;
   typing "coffee" shows Cup. Nothing found: "No icon for that. The letter A is used."
4. "Suggested": A (ringed), Person, Crown.
5. "Food": Cup, Wine glass, Fork and knife, Cake, Carrot. Then "People", its icons cut through the middle
   at the edge, with the scroll bar visible, so it is clear there is more.
   Later groups: Animals, Places, Nature, Travel, Things.
6. Fixed at the bottom: "Cancel", "Save". "Delete Item", red, is last in the scrolling part.

### The owner's choices
1. D5: save as you go, with no Save or Cancel once a category has its name. My recommendation is yes.
2. D1: Return keeps the box open. Replaces the lead's Add Another decision.
3. D2 and D7 follow the votes; only a "no" is needed.

### Order for building
1. R-C and R-D with paste, plus the letter icons (D4). Met on every item.
2. D5 and R-B, once the owner agrees. Morgan first: when to write, Undo, and Done with a bad name.
3. R-A and R-E together, since they are one page before and after its first puzzle, with the names (D3).
4. R-F, then the small ones: R6, R7, R8.
Jordan: Return reported twice; quick Returns; Done with a name in the field; paste with bullets, numbers, commas
and repeats; app closed halfway through a category; R-D at the largest text size.
