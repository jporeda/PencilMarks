# Puzzle screen (iPhone)

What the puzzle screen is now, with the sizes and rules to keep when changing it. How it got here is in
git and in `TEAM_DECISIONS.md`. The code is in `PencilMarks/Features/Puzzle/`, `PencilMarks/Features/Board/`
and `PencilMarks/Features/PuzzlePages/`.

iPhone in portrait at the standard text size is what is supported now. The forms for accessibility text
sizes are kept in the code; section 9 lists them.

## 1. Rules that hold everywhere

- **The grid comes first.** Room goes to the squares, then to the names, then to buttons.
- **Nothing moves by itself.** The clue box keeps one height for every clue, squares stay in place from
  section to section, and messages lie over the clue box instead of pushing the grid.
- **There is no Undo button,** so a tap must hit the square that is meant. That is why squares have least sizes,
  and why a mark is made on lifting the finger.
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
are pink with a tint, so they can be told apart without color.

**Squares.** At least 38 pt wide (36 only when that brings every column into view) and 44 high. At most 54 wide, or 78
with fewer than 5 items. Free height makes the rows taller: up to as high as wide before the section bar gets any, up to twice its height, and then the rest.

**Names.** Measured over the whole puzzle, so nothing shifts from one section to the next. At the side 15 pt, on up to two
lines and at most half the width; at the top 13 pt, all turned when one doesn't fit level.

**When room is short,** in this order: the clue box and bars get smaller, icons beside the names go, the names shrink to
13 pt, and last the squares scroll under names that stay, with a row cut near its middle to show there is more.

**The corner over the side names** (`BoardCorner`) has a switch for Names and Icons (`LabelsSwitch`): always one of them, the
same for every puzzle on this device. With icons only, the squares get the room of the names. Highlight is there too when both have 40 pt; otherwise it is
beside Cross Out.

**Category titles** stand at the edges and are switched with Titles. On at first, and remembered. They are left out where they
would make the squares slide.

**What is marked on the grid.** Names in the clue are yellow and bold. The two names under the finger are blue and bold.
The square tapped last has a blue outline. A square shown as wrong has a red wash and a corner, so it isn't color alone.
Marks filled in by help are paler than the person's own.

Tapping a name opens its page (section 8).

## 5. Marking

- `ToolMenu`, the solid blue button, says what a tap does: Cross, Match, Clear or Everything. Everything is the
  start, and goes from cross to match to blank. The choice stays until it is changed.
- The mark is made on lifting. The finger may roll 10 pt past its square; going 44 pt off the squares cancels.
- Sliding along a row or column crosses out its blank squares, only with Cross or Everything. Cross never changes a match.
- Cross Out (`CrossOutButton`) shows how many blank squares the person's matches rule out, and crosses them all out. It is off at 0.
- Highlight switches the marking of the clue's names. Reading another clue turns it on again.
- The code for undo, redo and partly done clues is kept (`undo()`, `redo()`, `ClueState.partlyDone`), with no button on this screen.

## 6. The bottom buttons

Two rows of six, at least 44 pt high, 4 pt apart (`ControlPanel`):

| | | | | | |
|---|---|---|---|---|---|
| Clues | Matches | Notes | Category | up | Whole Grid |
| what taps do | Cross Out | Titles, or Highlight with it | left | down | right |

The arrows stand as on a keyboard and move to the next section of the staircase. At its edges they are gray.

**A puzzle of 3 categories of 3** plays on the whole grid, which has squares of 44 pt there. It has no section bar and no
arrows: Clues, Matches, Notes and Category, with the marking buttons under them.

## 7. The whole grid

It takes the place of the section and the section bar, on the same screen and with the same clue box, so the clue is still there
and marking works the same (`LabeledGrid`, `LabeledGridLayout`).

- It takes all the height under the clue box, so squares are higher than wide. Category titles always show.
- Names and Icons are two buttons, with at most one on. It starts with neither, and the choice is remembered for every puzzle.
  Names at the side take two lines where that makes the squares clearly wider.
- Names whose icons look the same get two letters in place of the icon (`IconLetters`).
- Marking a square makes its section the open one. The arrows move that section, and Zoom goes back to it.
- When the squares would be too small to hit, the grid slides under names that stay, in whole squares only, and stops at the
  edges of sections. The empty corner then has a map (`StaircaseCornerMap`); tapping a section there goes to it.
- **Buttons** stand in the staircase's empty corner (`WholeGridCorner`), so they cost no height. They keep the same
  places whichever names are on, with those used most nearest the thumb. The arrows are at the bottom right, with Icons and Zoom on
  either side of the up arrow. When the grid slides or the corner is too small, they are in two rows of seven under the grid (`WholeGridPanel`).
- All the small buttons share one size of words (`SmallWords`).

## 8. Messages and pages over the puzzle

**Messages** (`FloatingStatus`) lie over the clue's words, never its buttons, and can be closed. They are only for: a full grid, with Check My Marks (or
Mark as Finished when the app can't check); wrong matches, with Clear Them, which asks first; a check that takes over half a
second, with Cancel; a check that failed; and, on the whole grid, the two names under the finger. VoiceOver reads every status.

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
- One category at a time, opening at the people when there are any, with "1 of 3" and buttons for the previous and next, going round.
- The items share the height, in the largest words that stay on one line, with their values. It scrolls only when the usual size doesn't fit.
- Tapping an item opens the item box.

**Name page** (`NamePage`), from a name at the grid's edge or from Find a Name
- The item's properties, with a pencil on each row and Edit Item over them, in at most half the room.
- Under them the clues that mention the name. From Find a Name it goes back to All Clues.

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
of the two rows, `WholeGridRow` and `SectionPad` over the whole grid.
