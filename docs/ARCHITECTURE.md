# Pencil Marks: how the code is organized

Pencil Marks is a scratch pad for logic puzzles people bring themselves.
The first puzzle kind is the logic grid. The app may solve a puzzle when
the person asks for it through a control, or while it is making one; it
never solves one unasked while the person is working on it. Help is
opt-in and every kind of help starts off.

## Layers (enforced by `.swift-layers`)

| Folder | Layer | Holds |
|---|---|---|
| `PencilMarks/Core/` | Core | Pure Swift rules. No SwiftUI, no SwiftData. |
| `PencilMarks/Storage/` | Model | SwiftData storage and every rule for editing it. |
| `PencilMarks/Services/` | Services | System integrations (on-device text recognition). No UI imports. |
| `PencilMarks/Features/` | Views | SwiftUI screens, one folder per feature. |
| `PencilMarks/App/` | App | Entry point and `RootView`, which wires screens together. |

Feature folders must not depend on each other in a loop. A screen that
leads to another screen takes a closure; `RootView` supplies it.

## Key types

- `GridDefinition`: categories and items, and the staircase layout
  (`rowCategories`, `columnCategories`, `blocks`).
- `CellAddress`: one square, the pairing of two `ItemRef`s.
- `GridWork`: the person's own marks with undo and redo.
- `HelpSettings`: the three kinds of help.
- `GridInference.evaluate`: the person's marks plus help marks, conflicts
  and whether the grid is filled, as a `GridEvaluation`.
- `PuzzleDraft`: a puzzle being typed in or imported; `problems` lists
  what stops it being saved.
- `PuzzleSeries` and `SeriesList`: a series' name and its lists of names
  (people, places, things), with the rules for editing them. A list may
  hold more names than one puzzle uses (up to 12 lists of 40 names).
  `PuzzleSeries.merge` takes in a saved puzzle's names;
  `PuzzleDraft.fill(category:from:choosing:)` fills a category from a list.
- `PuzzleGenerator.generate`: makes a puzzle from a `GeneratorRequest`
  (size, `PuzzleDifficulty`, seed, optional theme) as a `GeneratedPuzzle`:
  a `PuzzleDraft` plus its clues as data. See "Making a puzzle".
- `GridClue`: one clue as data; `GridShape`: a grid's size.
- `PuzzleGrader`: a clue list's level (`grade`) and whether a level's
  rules can finish it (`canSolve`). `GridSolver.solve` counts answers.
- `PuzzleTheme` and `ThemeBank`: the names and phrases made puzzles use.
- `PuzzleRecord`: the saved puzzle. Kind-specific parts are JSON `Data`.
  `seriesID` names the series it is in, if any.
- `SeriesRecord`: the saved series.
- `PuzzleStore`: creates and deletes records, and puts puzzles in and out
  of series.
- `GridPuzzleSession`: one open puzzle. Views read its properties and
  change the puzzle only through its methods.

## Series

A puzzle in a series keeps its own copy of every name. The series is only
a source of names to choose from when setting a puzzle up, so editing or
deleting a series never changes a saved puzzle or its marks; deleting one
leaves its puzzles in no series. Names are matched ignoring case and
surrounding spaces, and the spelling already in the series wins.

Screens: the library row names a puzzle's series, and its Series button
(shown once a series exists) opens `Features/Series/`: the list of
series, then one series to edit. An open puzzle's More menu opens
`PuzzleSeriesSheet` to put it in a series, move it or take it out. These
screens save through `SeriesEditor`, which answers with the wording of
what went wrong; `SeriesNameEdit` is each edit that asks for one name and
`SeriesNameEntry` the rules for Return, Save and Done in its sheet (the
sheet that adds names to a list stays open for several). The series sheet
of a puzzle stays open after each change and shows the result at the top.
Deleting a series from its own page goes back to the list of series, or
to the library when none is left (`RootRoute.path`).

Setting a puzzle up (`Features/Setup/`): `SetupSeriesSection` is the
Series row (none, a saved series, or a new one's name) and `SetupSeries`
its state. `SeriesPickerScreen` is the "Choose from Series" sheet for one
category and `SeriesPicker` its ticks, with "choose all" and "choose
none". A new puzzle starts in the series the last one was saved in
(`LastSeries`, in `UserDefaults`). `PuzzleSetupScreen` hands the
chosen series to `PuzzleStore.createGridPuzzle(from:in:)` through
`RootView`. With a series chosen, two categories may not share a name.

Editing a saved puzzle's names (`GridPuzzleSession.setNames`) calls
`PuzzleStore.namesChanged`, which uses `PuzzleSeries.takeRenames`. Only
names that changed, by position, reach the series: a corrected category
or item name is corrected in the series too, unless another puzzle of the
series still uses the old name, in which case the new name is added. A
name left as it was does nothing, even when the series no longer has it,
and a changed item whose category has no list does nothing. Names are
never removed from a series this way. If the series can't be updated the
puzzle's names are still saved and `saveError` says so.

The stored shape changes only in ways SwiftData migrates by itself (a new
optional field, a new record type). `SeriesMigrationTests` opens a store
saved in the earlier shape.

## Making a puzzle

All of it is in `Core/`, pure and synchronous (call it off the main
thread). `PuzzleGenerator.generate` draws names from
a `PuzzleTheme` (`PuzzleNaming`), then tries a few times
(`ClueSelection.attempt`): pick a random answer, draw true clues
(`CluePool`), add them until the level's rules finish the grid, then take
away every clue those rules can do without. The answer is not kept.

The rules work on a `CandidateGrid` (which pairings are still possible)
and come in three levels, which are also the three `PuzzleDifficulty`
values: `ClueRules.readFirst` with `GridRules.settle` (easy),
`ClueRules.reread` (medium) and `CombineRules` (hard). A made puzzle can
always be finished with these rules, so never needs guessing, and
`GridSolver` double-checks that it has exactly one answer.
`ClueWording` turns each `GridClue` into a sentence.

The same request gives the same puzzle everywhere: all randomness comes
from `SeededRandom`, and nothing on the way iterates a `Set` or
`Dictionary`, sorts by string, or uses floating point or a formatter.
The order of `ThemeBank.all`, of each theme's lists, and of the draws in
`CluePool` and `PuzzleNaming` is part of what a seed means.

The screen is `Features/Make/`: `MakePuzzleScreen` is the "Make a
Puzzle" sheet, `PuzzleMaker` its state (generates off the main thread,
saves once, holds back to say when the level came out different), and
`MakePuzzleForm` (Core) the choices. `PuzzleStore.createMadePuzzle` saves
the result, numbering a title the library already has (`MadeTitle`).

## Rules for screens

- Views never insert, delete or save through a `ModelContext`; they call
  `PuzzleStore` or `GridPuzzleSession`.
- A name of 20 characters or fewer (puzzle, category, item) always shows
  in full, on every device size and at every text size. Wrap or give the
  name its own row; never truncate.
- Marks that help added look different from the person's own marks.
- An open puzzle's name is drawn beside Back at every width
  (`.toolbarRole(.editor)`); `PuzzleTitleHostedTests` checks it, and
  should be run on an iPad simulator as well as an iPhone.
- Return in the setup and Edit Names forms moves on through
  `ScrollViewProxy.advance`, which scrolls the next field into view.

## Adding a puzzle kind

Add a `PuzzleKind` case, its Core rules, a session type in `Storage/`,
and a board in `Features/`. The library, clues, notes and import are shared.

## Build and test

```bash
xcodebuild test -project PencilMarks.xcodeproj -scheme PencilMarks -destination 'platform=iOS Simulator,name=iPhone 17e'
```
