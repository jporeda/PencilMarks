# Puzzle screen (iPhone)

What the puzzle screen is now, with the sizes and rules to keep when changing it. How it got here is in
git and in `TEAM_DECISIONS.md`. The code is in `PencilMarks/Features/Puzzle/`, `PencilMarks/Features/Board/`
and `PencilMarks/Features/PuzzlePages/`.

iPhone in portrait at the standard text size is what is supported now. The forms for accessibility text
sizes are kept in the code; section 9 lists them.

**Sizes to design for:** 3 to 6 categories (at most 5 sections across and 5 down) with 3 to 8 items each. The app itself
makes and imports puzzles of up to 8 items (`GridDefinition.itemCountRange`). Anything larger must open safely, no more.

## 1. Rules that hold everywhere

- **The grid comes first.** Room goes to the squares, then to the names, then to buttons.
- **Nothing moves by itself.** The clue box keeps one height for every clue, squares stay in place from
  section to section, and messages lie over the clue box instead of pushing the grid.
- **A tap must hit the square that is meant.** That is why squares have least sizes, and why a mark is made on lifting the
  finger. Undo takes back what went wrong; there is no Redo button.
- **A name of 20 characters or fewer shows in full.** Only longer ones may shrink.
- **Marks say nothing.** Only what the person must know gets a message.
- **The app never gives the answer away unasked.** It doesn't store one, and help goes in steps.
- Pale blue means shown or on. Solid blue is only the button for what taps do.

## 2. The parts

From top to bottom (`PuzzleWorkspace`): the clue box (`ClueBox`), the section bar (`SectionBar`), the grid
(`GridBoard`) and two rows of buttons (`ControlPanel`), 4 pt apart and at most 600 pt wide (`PuzzleRoom.widest`).
`PuzzleRoom` works out the sizes.

**Title bar** (`GridPuzzleScreen`): Back, the puzzle's name on up to two lines (`PuzzleTitle`), Help, and a "More"
menu: Edit Names, Add to a Series or Change Series, Folder and Tags (only Tags without a series), Mark as
Finished or In Progress, Restart Puzzle. Restart asks first; it clears the marks and sets the clues to not done,
and keeps the notes.

A puzzle saved by a newer version of the app has a line on top that says so (`PuzzleLockLine`), and what would
change it is dimmed.

## 3. The clue box

It has one of three parts, chosen with the buttons at the bottom: Clues, Matches or Notes.

**Height.** As high as the puzzle's longest clue needs (`ClueBoxHeight`), but at most 3 lines (`ClueLines.usual`), and
the same for every clue. "Clue Lines Before Scrolling" in Options on Home changes the 3 to 2 to 6 lines, or to the whole clue,
for every puzzle on this device. A longer clue scrolls.

**One clue at a time.** The words over the full width, and one row of buttons under them, so no clue is given room that
only another needs.
- "3/5" in bold, the clue in 17 pt, and the person's note under it. Tapping the words opens the clue's section on the grid.
- The row, from the left: a circle to tap when the clue is done; for a clue about several sections, the way to them
  (`ClueSectionButton`, "2/3"), where each tap opens the next, round and round, and never marks; at the right, for the thumb,
  All Clues, previous, next.
- A longer clue has a chevron at the bottom right of the words, which scrolls to its end and back.
- Done clues are passed over. Ticking the open clue goes to the next one. A done clue tapped on All Clues still
  shows, since it was asked for. When all are done: "Every clue is done."
- A statement comes after the last clue and goes on with its number: "11/15 Statement: …". True and False are where the circle
  is (`StatementButtons`). The chosen one is blue; a second tap takes the mark away. It is
  never done, hidden or passed over, so with statements "Every clue is done." doesn't show.
- A puzzle without clues offers Type Clues and Paste Clues (`CluesEmptyView`), and opens on Matches.

**Matches** (`MatchesTable`) and **Notes** (`NotesEditor`) fill the box. With one section showing they take all the free
height, and while notes are typed they take all the room.

## 4. One section's grid

**Section bar.** A small picture of the staircase (`StaircasePicture`) and the section's name. In the picture the open
section is blue, sections with a name of the clue have an orange outline, and sections where two of its names cross
are pink with a tint, so they can be told apart without color. Undo is at the bar's right. It takes room from the name, which gets
smaller letters or two lines, and never makes the bar higher.

**Squares.** At least 38 pt wide (36 only when that brings every column into view) and 44 high. At most 54 wide, or 78
with fewer than 5 items. Free height makes the rows taller: up to as high as wide before the section bar gets any, up to twice its height, and then the rest.

**Names.** Measured over the whole puzzle, so nothing shifts from one section to the next. At the side 15 pt, on up to two
lines and at most half the width; at the top 13 pt, all turned when one doesn't fit level.

**When room is short,** in this order: the clue box and bars get smaller, icons beside the names go, the names shrink to
13 pt, and last the squares scroll under names that stay, with a row cut near its middle to show there is more.

**The corner over the side names** (`BoardCorner`) has a switch for Names and Icons (`LabelsSwitch`): always one of them, the
same for every puzzle on this device. With icons only, the squares get the room of the names. Highlight is there too when both have 40 pt; otherwise it is
in the row with Titles.

**Category titles** stand at the edges and are switched with Titles. On at first, and remembered. They are left out where they
would make the squares slide.

**What is marked on the grid.** Names in the clue are yellow and bold. The two names under the finger are blue and bold.
The square tapped last has a blue outline. A square shown as wrong has a red wash and a corner, so it isn't color alone.
Marks filled in by help are paler than the person's own.

Tapping a name opens its category (section 8).

## 5. Marking

- `ToolMenu`, the solid blue button, says what a tap does: Cross, Match, Clear or Everything. Everything is the
  start, and goes from cross to match to blank. The choice stays until it is changed.
- The mark is made on lifting. The finger may roll 10 pt past its square; going 44 pt off the squares cancels.
- Sliding along a row or column crosses out its blank squares, only with Cross or Everything. Cross never changes a match.
- Highlight switches the marking of the clue's names. Reading another clue turns it on again.
- Undo (`UndoButton`) takes back one step: a mark, a slide, Clear Them or a restart. It is gray with nothing to take back.
  - It opens the section of the change. On a whole grid that slides, it goes there only when the change is out of view.
  - The changed squares have a blue outline for 3 seconds, and what came back is over the clue for 4 (`UndoNotice`), or until the next
    thing the person does. Nothing moves or changes size for it.
- The code for redo and partly done clues is kept (`redo()`, `ClueState.partlyDone`), with no button.

## 6. The bottom buttons

Two rows of six, at least 44 pt high, 4 pt apart (`ControlPanel`):

| | | | | | |
|---|---|---|---|---|---|
| Clues | Matches | Notes | (empty) | up | Whole Grid |
| what taps do | (empty) | Titles, or Highlight with it | left | down | right |

The arrows stand as on a keyboard and move to the next section of the staircase. At its edges they are gray.

**A puzzle of 3 categories of 3** plays on the whole grid, which has squares of 44 pt there. It has no section bar and no
arrows: Clues, Matches and Notes, with the marking buttons and Undo under them.

The two empty places keep their size until the owner decides what goes there. A tap there does nothing.

## 7. The whole grid

It takes the place of the section and the section bar, on the same screen and with the same clue box, so the clue is still there
and marking works the same (`LabeledGrid`, `LabeledGridLayout`).

- It takes all the height under the clue box, so squares are higher than wide. Category titles always show.
- One control chooses what is beside the grid: Titles, Icons or Names, always with the titles (`WholeGridLabelsSelect`). All three are
  in view, with the one that shows filled. A tap chooses one, and a tap on the one that shows goes to the next. They are side by side
  where the control is wider than high, and otherwise over each other, and all of it takes taps. Where the words would be under 8 pt there are
  only symbols. It starts with titles only, and the choice is remembered for every puzzle.
  Names at the side take two lines where that makes the squares clearly wider. When the squares change size, the same one stays at the top left.
- Names whose icons look the same get two letters in place of the icon (`IconLetters`).
- Marking a square makes its section the open one.
- When the squares would be too small to hit, the grid slides under names that stay, in whole squares only, and stops at the
  edges of sections. The empty corner then has a map (`StaircaseCornerMap`); tapping a section there goes to it. It moves by itself
  only when less than half of the open section is in view.
- No section stands out on the grid or on the map, as nothing there depends on which one is open.
- **Buttons** stand in the staircase's empty corner (`WholeGridCorner`), so they cost no height. Zoom is by far the largest and nine
  other places share the rest. They are arranged for ten buttons (`Control`); `Control.held` says which button is in each now.
  - What taps do and Clues have changed places, and so have Undo and Matches. Notes is at the bottom right, where names and icons were
    arranged, Highlight is in the place of Notes, and the choice of names and icons in that of Highlight.
  - Two places have no button, those arranged for Cross Out and Category. The choice of names and icons grows over the ones that make a
    rectangle with its own (`WholeGridCorner.grown`). A tap on what is left empty does nothing.
  - What taps do and Highlight have words of their own size, down to 8 pt; where that doesn't fit there is only the symbol.
  - The choice moves a little when names change the size of the grid, and more with long names. How the corner is cut is worked out for each puzzle, over all three
  kinds of labels at once, so nothing changes places. When the grid slides or the corner is too small, the buttons are under the grid
  (`WholeGridPanel`): two rows, with Zoom as high as both at the right. Where only names make a grid slide, Zoom is at the left there.

On a phone 390 pt wide with titles only, Zoom is about 155 x 120 pt with 4 categories of 5, and 91 x 91 under a grid of 6 categories of 8.
- All the small buttons share one size of words (`SmallWords`).

**Zoom: choosing a section** (`SectionChoice`, `SectionChooser`)
- A tap on Zoom turns every section into a button with its two categories, all alike. Pressing one
  lights its two titles, and a tap opens it as one section.
- Zoom is solid blue meanwhile, with "Tap a section" and Cancel. Every other control is gray, in its place and size, with Help and More
  too. A tap on any of them, on Zoom, on a name or on the clue only ends the choosing. Back leaves the puzzle. It is never saved.
- A grid that slides is drawn small enough to show every section. After Cancel it is where it was.
- A tap up to 13 pt beside a section counts as that section, except on a control or a name. Farther off, the sections blink. A drag of more than
  8 pt opens nothing.
- The second tap of a double tap does nothing after the choosing began or ended (`DoubleTapShield`): it is taken only where the first
  one was, for 0.35 seconds, so a quick tap somewhere else still counts.
- With VoiceOver each section is one button, "People and Rooms, 3 of 25 squares marked", and a scrub cancels.

## 8. Messages and pages over the puzzle

**Messages** (`FloatingStatus`) lie over the clue's words, never its buttons, and can be closed. They are only for: a full grid, with Check My Marks (or
Mark as Finished when the app can't check); wrong matches, with Clear Them, which asks first; a check that takes over half a
second, with Cancel; a check that failed; what Undo brought back; and, on the whole grid, the two names under the finger. VoiceOver reads every status.

**Pages** (`PuzzlePage`) cover the whole screen without sliding in. Back to Grid is at the top and a wide Return at the bottom.

**All Clues** (`AllCluesPage`)
- Tabs for Clues, Matches and Notes. The clues are in number order.
- "..." at the top adds clues: Type Clues, Paste Clues, Import or Take Photo, and under a line Type Statements and Import
  Statements. Find a Name opens a name's page. Done clues can be
  hidden, with their count on the button.
- A row has the circle, the words (a tap opens the clue at the grid), the note, and "...": Edit Clue, Add or Edit Note, Move Up,
  Move Down, Delete Clue. The clue being read is yellow.
- A statement's row has True and False under its words, always. Clues and statements are each moved among themselves.
- Rows can be dragged while no clue is hidden. A deleted clue has Bring It Back.

**Category** (`CategoryPage`)
- With titles only on the whole grid, a category's title opens it, in the usual order. All of the band beside its sections takes the tap.
- Opens from a name or icon beside a grid. That item is on top, then the others in the puzzle's order; it is still on top after going round.
- One category at a time, with "1 of 3" and buttons for the previous and next, going round.
- The items share the height, in the largest words that stay on one line, with their values. It scrolls only when the usual size doesn't fit.
- Only the pencil of an item opens the item box. It has 44 pt and makes no card higher.

**Name page** (`NamePage`), from Find a Name on All Clues
- The item's properties, with a pencil on each row and Edit Item over them, in at most half the room.
- Under them the clues that mention the name. It goes back to All Clues.

**Item box** (`PuzzleItemBox`), from both pages
- Changes the name, icon and values in this puzzle only (`PuzzleItemEdits`), and says "Changes stay in this puzzle." What wasn't changed still
  follows the series. It can't delete an item or add a property; that is done in the series.
- `docs/design/properties.md` has more on properties.

**Help** (`HelpPage`)
- Where to Look: up to 3 places, then Show All.
- Give Me a Hint: one step at a time, and marks only when asked with Mark It for Me.
- Check My Marks: says how many are wrong, then which section, then the mark itself.
- While You Play: switches to fill in crosses, show mistakes and copy marks between matches.
- With a full grid that is wrong it first shows a clue that doesn't fit, and only then the wrong matches and Clear Them, since one
  slip can make several matches wrong.
- Puzzles that were typed in, made before the app kept its clues, or whose clue words were changed can't be checked; the page says why (`CheckBlocker`). Adding, moving or
  deleting a clue doesn't stop checking.

**Solved** (`SolvedPage`): the table of matches, New Puzzle in the same series, and Look at My Grid. A right check moves the puzzle to
Finished.

## 9. Kept for the largest text

Not supported or tested now, but the code stays: `ClueCard` with `ClueDetailPage` in place of the clue box, `MarkBar` in place
of the two rows, `WholeGridRow` and `SectionPad` over the whole grid. There, and at the larger standard sizes, Names and Icons are
two buttons, and Zoom goes to the open section without choosing.
