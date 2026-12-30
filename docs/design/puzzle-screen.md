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
menu: Edit Names, Add to a Series or Change Series, Folder and Tags (only Tags without a series), Name Angles, Mark as
Finished or In Progress, Restart Puzzle. Restart asks first; it clears the marks and sets the clues to not done,
and keeps the notes.

A puzzle saved by a newer version of the app has a line on top that says so (`PuzzleLockLine`), and what would
change it is dimmed.

## 3. The clue box

It has one of two parts, chosen with the buttons at the bottom: Clues or Notes. Matches, between them, opens a page (see 8).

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
- A puzzle without clues offers Type Clues and Paste Clues (`CluesEmptyView`).

**Notes** (`NotesEditor`) fill the box. With one section showing they take all the free height, and while they are typed
they take all the room.

## 4. One section's grid

**Section bar.** A small picture of the staircase (`StaircasePicture`) and the section's name. In the picture the open
section is blue, sections with a name of the clue have an orange outline, and sections where two of its names cross
are pink with a tint, so they can be told apart without color. Zoom Out is at the bar's right, a button of its own, 84 pt wide and as high as the bar. It opens the whole grid. It takes room from the
name, which gets smaller letters or two lines, and never makes the bar higher.

**Squares.** At least 38 pt wide (36 only when that brings every column into view), less the 24 pt that icons share out among the columns
(so 33 with 8 items), and 44 high (41 only where rows would otherwise scroll). At most 54 wide, or 78
with fewer than 5 items. Free height makes the rows taller: up to as high as wide before the section bar gets any, up to twice its height, and then the rest.

**Names.** Measured over the whole puzzle, so nothing shifts from one section to the next. At the side 15 pt, on up to two
lines and at most half the width, or on one where the squares have no use for the room. At the top 13 pt, all turned when one doesn't fit level.

**Icons** always stand beside the squares of a section, at the side and on top. Beside names they are 20 pt in a band of 24 pt, with the names
beyond them. Without names they are 30 pt. The names' room then goes to the squares.

**Leaning names** (`NameLean`), in both grids. Names over the columns that can't be level lean 30 degrees to the left from upright.
Names beside the rows lean up to 45 degrees from level, their beginning higher than their end, and give the width they save to the squares.
All of them read towards the squares, and each ends in the middle of its own column or row. Lines of one name are beside each other and all end at the squares.
- The strip that is tinted and takes taps is the column or row carried on along the lean. No strip lies over another, also not in the corner,
  which the first names of both edges reach over.
- They lean less where a name would touch its neighbor or leave the corner. All names of one edge have one angle.
- At the side one line or two are used, whichever makes the squares wider, and one where that is the same. No square is ever smaller than with level
  names. Letters are only smaller, down to 11 pt, where names could otherwise not lean at least 20 degrees, or
  as far as without titles and icons.
- On the whole grid the angle is decided once for a puzzle: as far as names lean by themselves, or a little less where that makes it the same with
  titles and icons too. Names lean less with those on only where rows under about 32 pt are too low for two lines.
- With one section names stay level where leaning gains no width, as with few items, where the squares are as wide as they get.
- Icons stand upright at the squares. Category titles stay straight.

**Name Angles** (`NameAnglesPanel`), in the More menu, but not at the largest text sizes. A panel in the clue box's place, and over nothing
else, with a slider for the top names (0 degrees is upright) and one for the side names (0 is level), "Best" and "Done".
- The grid follows the finger at once, without the switches' movement. "Best" moves it.
- A slider goes to 60 degrees, or ends at the largest angle there is room for in this grid (`NameAngleLimits`). An angle that was chosen for the
  other edge is kept, and one that wasn't gives way. Names that fit level over their columns have no angle: the slider is off and says "Level".
- One pair of angles counts for both views of every puzzle and is remembered on the device. Each grid uses the nearest there is room for. "Best"
  forgets them, so later defaults reach those who chose none.
- Meanwhile the names show, whatever is switched on. The grid can be slid and not marked, every other control is gray, and Back closes the
  panel. VoiceOver changes an angle by 5 degrees.

**When room is short,** in this order: the clue box gets smaller, the names shrink to 13 pt, the bars get
lower, the names shrink to 12 pt and rows to 41, and last the squares scroll under names that stay, with a row cut near its middle to show there is more.

**The corner over the side names** has one button, Names (`NamesButton`), filled while names show, the same for every puzzle on this device. It fits
the corner that icons leave without names, 40 x 38 pt, and has that size and place whatever is on: all looks of a grid are equally high, and leaning
names stay clear of it (`BoardLayout.freeCorner`). It takes touches in 44 x 44 pt, up to the screen's edge and the bar.

**Category titles** stand at the edges and are switched with Titles. On at first, and remembered. They are left out where they
would make the squares slide.

**What is marked on the grid.** Names in the clue are yellow and bold. The two names under the finger are blue and bold.
The square tapped last has a blue outline. A square shown as wrong has a red wash and a corner, so it isn't color alone.
Marks filled in by help are paler than the person's own.

Tapping a name opens its category (section 8).

## 5. Marking

- In one section a tap goes from cross to match to blank, always.
- On the whole grid `ToolMenu`, the solid blue button, says what a tap does: Cross, Match, Clear or Everything. Everything is the
  start, and does the same as in a section. The choice stays until it is changed, also while a section shows. A puzzle played whole and the
  largest text sizes have the menu too.
- The mark is made on lifting. The finger may roll 10 pt past its square; going 44 pt off the squares cancels.
- Sliding along a row or column crosses out its blank squares, in a section, or with Cross or Everything. Cross never changes a match.
- Highlight switches the marking of the clue's names. Reading another clue turns it on again.
- Undo (`UndoButton`) takes back one step: a mark, a slide, Clear Them or a restart. It is gray with nothing to take back.
  - It takes two taps. The first outlines in thick red (`PageColor.undo`) every square that would change, and changes none; the button is as red until the second,
    which takes the step back and ends the outline (`UndoPreview`). The next tap shows the step before. Two quick taps count as both.
  - The first tap opens the section of the change. A whole grid that slides goes there only when the change is out of view, and nowhere for
    a restart. The second tap moves nothing.
  - In between every other control is gray and off, in its place and size, as while Zoom waits for a section. Names keep their color, to be read.
    A tap anywhere but on Undo, or a slide over the squares, cancels and does nothing else, and the second tap of a double tap there neither
    (`HidesNextUndo`). Back leaves the puzzle. A change from another device ends it too. Sliding a large grid to look doesn't. There is no timer, and
    it is never saved. Zoom and Undo never wait at the same time.
  - With VoiceOver a scrub cancels, "Undo canceled", and the squares can be read meanwhile but not marked.
  - The outlined squares are those of the step itself. Crosses that help fills in from a match aren't, though they go with it.
  - The last 500 steps can be undone. A slide, Clear Them and a restart are one step each.
- The code for redo and partly done clues is kept (`redo()`, `ClueState.partlyDone`), with no button.

## 6. The bottom buttons

Two rows of three, at least 44 pt high, 4 pt apart, and the arrows in the right half (`ControlPanel`):

| | | | | | |
|---|---|---|---|---|---|
| Clues | Matches | Notes | left | up | right |
| Highlight | Undo | Titles | left | down | right |

Left and right are as high as both rows. Up and down share the middle, which is 1.5 times as wide (`ArrowPlaces`).
They move to the next section of the staircase. At its edges they are gray.

**A puzzle of 3 categories of 3** plays on the whole grid, which has squares of 44 pt there. It has no section bar and no
arrows: Clues, Matches and Notes, with an empty place beside them, and what taps do, Undo and Highlight under them. Names is in its corner as in a section.

## 7. The whole grid

It takes the place of the section and the section bar, on the same screen and with the same clue box, so the clue is still there
and marking works the same (`LabeledGrid`, `LabeledGridLayout`).

- It takes all the height under the clue box, so squares are higher than wide. 
- Three switches in one control choose what is beside the grid: Titles, Icons and Names (`WholeGridLabelsToggles`). Each goes on and off by itself, so all
  eight combinations are possible, and the grid gets the room of what is off. With icons and names both on the icon is at the squares and the name leans
  from it. The switches are side by side where the control is wider than high, and otherwise over each other, and all of it takes taps. Where the words
  would be under 8 pt there are only symbols. It starts with titles only, and the choice is remembered for every puzzle.
- A title is a button only while there are no names or icons, and with all three off nothing beside the grid can be tapped.
- When the squares change size, the same one stays at the top left.
- **The grid moves, it doesn't jump.** When Titles, Icons or Names goes on or off, in both views, the grid grows or shrinks to its new size in 0.32
  seconds, and its titles, names, icons and the buttons that change places go with it. So it does from the whole grid to a section and back: the
  section grows from its place. What comes or goes fades. Taps count at once, for what is there at the end. Going to another section with the arrows
  changes at once. With Reduce Motion nothing moves; one picture fades into the next.
- Names whose icons look the same get two letters in place of the icon (`IconLetters`).
- Marking a square makes its section the open one.
- When the squares would be too small to hit, the grid slides under names that stay, in whole squares only, and stops at the
  edges of sections. The empty corner then has a map (`StaircaseCornerMap`); tapping a section there goes to it. It moves by itself
  only when less than half of the open section is in view.
- No section stands out on the grid or on the map, as nothing there depends on which one is open.
- **Buttons** stand in the staircase's empty corner (`WholeGridCorner`), so they cost no height. The corner is cut into one large place and nine
  smaller ones, arranged for ten buttons (`Control`). `WholeGridPlaces.swift` says which button is where now:
  - Zoom has the three places farthest from the thumb, with the empty place beside them, as one large button. With 5 and 6 categories they make no
    rectangle, and Zoom has the two on the top step.
  - What taps do ("Everything"), Undo and Highlight share the large place: side by side where each is 44 pt wide, or else Undo and
    Highlight over "Everything", which has the longest word.
  - Notes is at the bottom right. The switches for titles, icons and names grow over the empty places beside them, and over the one that Zoom
    leaves with 5 and 6 categories (`WholeGridCorner.grown`). A tap on what is left empty does nothing.
  - What taps do and Highlight have words of their own size, down to 8 pt; where that doesn't fit there is only the symbol.
  - The switches move a little when they change the size of the grid, and more with long names. How the corner is cut is worked out for each puzzle, over all
  eight combinations at once, so nothing changes places. When the grid slides or the corner is too small, the buttons are under the grid
  (`WholeGridPanel`): two rows, with Zoom at the left of the upper one and Undo, Highlight and "Everything" as high as both at the right. Where only some combinations make a grid slide, or leave too small a corner, only those have the buttons there, with those three at the left.

On a phone 390 pt wide with titles only, Zoom is about 114 x 172 pt with 4 categories of 5, 85 x 127 with 5 of 5, and 151 x 44 under a grid of 6 categories of 8.
With 3 categories it is about 174 x 50, no larger than "Everything".
- All the small buttons share one size of words (`SmallWords`).

**Zoom: choosing a section** (`SectionChoice`, `SectionChooser`)
- A tap on Zoom turns every section into a button with its two categories, all alike. Pressing one
  lights its two titles, and a tap opens it as one section.
- Zoom is solid blue meanwhile, with "Tap a section" and Cancel, in the largest letters its shape has room for (`ZoomWords`). Every other control is gray, in its place and size, with Help and More
  too. A tap on any of them, on Zoom, on a name or on the clue only ends the choosing. Back leaves the puzzle. It is never saved.
- The sections light up at once, within 0.05 seconds of the tap. A grid that slides shrinks to show every section, and they light up within 0.2. After Cancel it grows back to where it was.
- A tap up to 13 pt beside a section counts as that section, except on a control or a name. Farther off, the sections blink. A drag of more than
  8 pt opens nothing.
- The second tap of a double tap does nothing after the choosing began or ended (`DoubleTapShield`): it is taken only where the first
  one was, for 0.35 seconds, so a quick tap somewhere else still counts.
- With VoiceOver each section is one button, "People and Rooms, 3 of 25 squares marked", and a scrub cancels.

## 8. Messages and pages over the puzzle

**Messages** (`FloatingStatus`) lie over the clue's words, never its buttons, and can be closed. They are only for: a full grid, with Check My Marks (or
Mark as Finished when the app can't check); wrong matches, with Clear Them, which asks first; a check that takes over half a
second, with Cancel; a check that failed; and, on the whole grid, the two names under the finger. VoiceOver reads every status.

**Pages** (`PuzzlePage`) cover the whole screen without sliding in. Back to Grid is at the top and a wide Return at the bottom.

**All Clues** (`AllCluesPage`)
- Tabs for Clues, Matches and Notes. The clues are in number order.
- "..." at the top opens the photos of the puzzle's series (Series Photos, see `docs/design/photos.md`), and under a line adds clues: Type Clues, Paste Clues, Import or Take Photo, and under a line Type Statements and Import
  Statements. Find a Name opens a name's page. Done clues can be
  hidden, with their count on the button.
- A row has the circle, the words (a tap opens the clue at the grid), the note, and "...": Edit Clue, Add or Edit Note, Move Up,
  Move Down, Delete Clue. The clue being read is yellow.
- A statement's row has True and False under its words, always. Clues and statements are each moved among themselves.
- Rows can be dragged while no clue is hidden. A deleted clue has Bring It Back.

**Category** (`CategoryPage`)
- With titles only on the whole grid, a category's title opens it, in the usual order. All of the band beside its sections takes the tap.
- Opens from a name or icon beside a grid. The items are always in the grid's order. When they don't all fit, the page opens
  scrolled to that item, its name near the middle, and does so again after going round.
- One category at a time, with "1 of 3" and buttons for the previous and next, going round.
- The items share the height, in the largest words that stay on one line, with their values. It scrolls only when the usual size doesn't fit.
  Values are under the icon and name, across the whole card. One that doesn't fit beside its property is under it, from the left.
- Only the pencil of an item opens the item box. It has 44 pt and makes no card higher.

**Matches** (`MatchesPage`), from Matches in both views
- On top a button for each category (`CategoryButtonsLayout`), 44 high, 8 apart, the chosen one solid: 3 in one row, 4 as two and two,
  5 as three and two, 6 as three and three. Each row is as wide as the page. All names have letters of one size, 17 pt or as small as the
  longest needs. No heading, no count of categories and no words about the matches.
- The usual answer table (`MatchesTable`): the items of the chosen category down the side, a column for each other category, and in each
  place the match or a thin line. The row at the bottom is that of the category page (`CategorySteps`); its arrows go round. The others stay
  in the puzzle's order. It opens on the first.
- Every place has one size, the headings and the names at the side too, and the table fills the page (`MatchesLayout`). Names wrap at words
  on up to 3 lines, then all letters go from 24 pt down to 13, then narrow ones from 15 down to 11, then a single long name by itself down
  to 8. Only when it still doesn't fit do the columns slide, beside names that stay.
- A match goes to its square, an empty place to its section. The view stays: from the whole grid it is the whole grid. Return goes back to
  what was there; Matches is never lit.
- A match between two names that no row shows together, such as "Lantern and Walnut", isn't said: it shows once one of its categories is
  chosen. Help's matches are lighter and italic, with a note under the table.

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
