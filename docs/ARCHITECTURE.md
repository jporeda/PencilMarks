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
- `GridWork`: the person's own marks with undo and redo. Each step is a
  `GridChange`: every square one Undo takes back together, and what it was.
- `HelpSettings`: the three kinds of help.
- `GridInference.evaluate`: the person's marks plus help marks, conflicts
  and whether the grid is filled, as a `GridEvaluation`.
- `PuzzleDraft`: a puzzle being typed in or imported; `problems` lists
  what stops it being saved.
- `ItemIcon`: the symbol and color of one name in a series, or the name's
  letter and a color. A letter is saved as `ItemIcon.letterSymbol` and always
  read from the name. `ItemIconBank` holds the symbols on offer, by group;
  a name none of their words match starts as a letter. `SeriesList` stores
  each item's icon by name.
- `PuzzleSeries` and `SeriesList`: a series' name and its lists of names
  (people, places, things), with the rules for editing them. A list may
  hold any number of names, and a series any number of lists. The person sees a list called a category.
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
  change the puzzle only through its methods. See "Working on a puzzle".

## Walk-through tests

`PencilMarksUITests` runs the app with an empty in-memory store and goes
through making series and setting up puzzles. `AppDriver` holds the steps
and fails at the step after which the app stopped. The tests of the puzzle
screen start with a ready puzzle: `PuzzleSeed` goes to the app as JSON in
the environment, and `UITestingPuzzle` (debug builds only) saves it in the
in-memory store.

## Series

A puzzle in a series keeps its own copy of every name. The series is only
a source of names to choose from when setting a puzzle up, so editing or
deleting a series never changes a saved puzzle or its marks; deleting one
leaves its puzzles in no series. Names are matched ignoring case and
surrounding spaces, and the spelling already in the series wins. No
series sees another's names: when the setup form's series is changed,
`SetupForm.leave` clears the names it took from the first one.

Screens: the home screen (`LibraryScreen`) shows when the app was built
(`BuildTime`, written by the "Write Build Time" build phase), Random, then
the series (`SeriesHomeSection`, with a + that makes one and
`SeriesHomeDialogs` for its sheet and delete alert), then the saved
puzzles that are in no series. The person's own puzzles are typed in or
imported from the Add Puzzle menu.

Tapping a series opens `SeriesDetailScreen`. A new series is guided
(`SeriesGuideSections`, from `SeriesSetupGuide`): how many of 3 categories
are ready, suggested ones, and one next step. The guide goes for good once
3 are ready or the series has had a puzzle, which `SeriesRecord.isSetUp`
remembers. Then New Puzzle is the main button, and from the first puzzle the
categories fold to a row that opens `CategoriesScreen`; more than 3 finished
puzzles fold to a row as well. The bar shows the series' name
(`SeriesBarTitle`) once the one on the page has scrolled away. The puzzles are listed with
`PuzzleListSections`, which the home screen also uses. New Puzzle opens
`NewPuzzleSheet`, which asks who makes the puzzle: the app
(`MakeSeriesPuzzleScreen`, off until `SeriesPuzzleForm.whatIsMissing` is
nil), or the person, by typing or importing. `RootView` opens each of those
set to the series. Back from a puzzle goes to its series
(`RootRoute.path(toPuzzle:in:)`).

A category is added and changed in `CategorySheet`, a full sheet that saves
as it goes. `CategoryEditor` holds its rules: a new category is saved once
its name is good and the person leaves the name, taps Add Item or taps Done;
until then there is a Cancel. After that every item added, changed or
deleted is saved at once, and a deleted item can be put back with Undo.
Items are added in `AddingBox`, which stays open between names and takes a
pasted list (`AddingEntry` and `PastedNames` hold its rules), and changed in
`ItemPopup`. Both are a `SeriesBox`, which keeps its buttons above the
keyboard at every text size. An open puzzle's More menu opens
`PuzzleSeriesSheet` to put it in a series, move it or take it out. These
screens save through `SeriesEditor`, which answers with the wording of
what went wrong; `SeriesNameEdit` is each edit that asks for one name and
`SeriesNameEntry` the rules for Return, Save and Done in its sheet. The series sheet
of a puzzle stays open after each change and shows the result at the top.
Deleting a series from its own page goes back to the home screen
(`RootRoute.path(_:afterDeletingSeries:)`).

**Properties.** A category can have properties (`ItemProperty`, such as
"Eye color"), and each of its items a value for each: plain text in the
`SeriesList`, or nothing, which screens call "Not filled in". The app
offers names (`PropertySuggestions`), less those the person has removed
(`RemovedSuggestions`, for every series), but never a value. Puzzles keep
no copy; they show the series' current values. A property is archived
rather than deleted (`ArchivedProperty`): its values stay in the
`SeriesList`, and puzzles made before the archiving still show them
(`SeriesList.archivedProperties(for:inPuzzleFrom:)`). The category sheet opens
`PropertiesPage`, and that a `PropertyPage` for each property, with every
item. `ValueRow` is the one place a value is typed.
`PropertyFillBox` fills in one item, or several in turn (`FillWalk`) right
after they were added. All of them save each change at once through
`ListEditor`; only `ItemPopup` keeps its changes until Save.

The property pages save each change as it is made. `SaveOrCancel` gives them
Cancel, which puts back the copy of the category taken when the page opened
(`ListEditor.putBackProperties(of:)`).

Folders: `Features/SeriesParts/` has what the series screens and the
properties share, `Features/Properties/` is used by both `Features/Series/`
and `Features/PuzzlePages/`.

Setting a puzzle up (`Features/Setup/`): `SetupSeriesSection` is the
Series row (none, a saved series, or a new one's name) and `SetupSeries`
its state. `SetupCategoriesSection` has a button for each category, which
opens its `SetupCategoryPage`; Next there goes to the following one. When the
series has lists, `SetupCategoryMenu` sets the category to one of them or to a
new one, and `SetupNamesSections` offers only that list's names and takes new
ones; `SeriesPicker` is its ticks, with "choose all" and "choose none". Each
tick is in the `SetupForm` at once. A category read from a page goes into the
saved series and the form; `SetupImportLanding` says where it lands and how
many items the puzzle then has. Clues read from a page join those in the clue
box. `SeriesPuzzleForm.draft(withClues:)` starts the form from
`MakeSeriesPuzzleScreen` with the chosen categories and the items the clues name. A new puzzle starts in the series the last one was saved in
(`LastSeries`, in `UserDefaults`), or in the series it was started from. `PuzzleSetupScreen` hands the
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
saved in the earlier shape, and `MadeCluesMigrationTests` one saved before
made clues and places were kept.

## Working on a puzzle

`GridPuzzleSession.swift` holds the state, saves it, and has the few
methods that may change it (`changeWork`, `changeClues`, `changePlace`).
What the person can do is in its extensions: `+Marks`, `+Clues`, `+Place`
and `+Check`. The rules and all wording are in `Core/`.

- **Marks.** `tap` does what the chosen `MarkTool` says: `everything` goes
  round cross, match and blank, the others do one thing until another is
  chosen. `slide` crosses out several squares. Every action sets `status` (`PuzzleStatus`), the one
  line above the bottom bar, with at most one button (`PuzzleOffer`, done by
  `accept`). What a match crosses out joins the match's own `GridChange`.
  Crosses that "came with" a match are not recorded: they are the crosses
  in its row and column that no other match explains (`MarkRules`).
- **Restart** is a `GridChange` too, with the clue states and whether the
  puzzle was finished. No other step touches clues.
- **Clues.** `ClueState` is read from the two flags `Clue` stores.
  `ClueSubject` is the names in a clue and its places in the grid, from the
  made clue's data or else from its words (`NameFinder`).
- **Partly done and undo have no controls.** `ClueState.partlyDone`, `undo()`
  and `redo()` work and are saved, but screens show partly done as not done
  (`ClueState.shown`) and offer no Undo. Restart and clearing wrong matches
  (`OfferButton`) ask first.
- **A name's page.** Tapping a name at the grid's edge, or "Find a Name" in
  All Clues, opens `NamePage`: the name's properties from the series, or why
  there are none (`NameProperties`), then the clues with the name in their
  words.
- **Highlight.** `isHighlighting` can clear the marks of the clue being read:
  its names at the grid's edges and the sections they are in, in the small
  picture. Reading a clue switches it on again.
- **Moving between sections.** `SectionPad` has four arrows at the bottom
  right of the puzzle screen, for one section and for the whole grid.
  `GridDefinition.section(_:of:)` says what is beside a section in the
  staircase.
- **Whole grid.** `PuzzleWorkspace` shows `LabeledGrid` in place of
  `GridBoard`, with the same clue box, status row and controls
  (`WholeGridRoom` shares out the height and places Names and Icons). Both use `BoardSquares`, so marking
  is the same. The open section follows the last marked square, and Select
  goes back to it.
- **Names and icons on the whole grid.** `WholeGridLabels` is what shows at
  its edges, remembered for every puzzle. `LabeledGridLayout` picks sizes:
  the whole grid if it can be read at the page's width, or else larger
  squares that slide. `LabeledGrid` keeps titles and names in place.
- **Place.** `PuzzlePlace` is the section, clue and square the person was at.
  Saving it leaves `PuzzleRecord.updatedAt` alone.
- **Checking.** A made puzzle's clues are kept as `MadeClue`s in
  `PuzzleRecord.madeCluesData`, written once, so deleting a clue loses
  nothing. `CheckBlocker` says why a puzzle can't be checked. When the
  person asks, `AnswerKey` solves the clues off the main thread and
  `MarkCheck` compares; the answer stays in memory and is never saved. A
  result goes when a mark or a clue changes, also while it is worked out.
- **Hints.** `HintFinder` gives the easiest next mark from the marks and
  the made clues, never from the answer. `PlacesToLook` uses the marks only.

A history saved before `GridChange` existed has one square per step;
`GridChange.init(from:)` reads both shapes.

## Making a puzzle

All of it is in `Core/`, pure and synchronous (call it off the main
thread). `PuzzleGenerator.generate` draws names from
a `PuzzleTheme` (`PuzzleNaming`), then tries a few times
(`ClueSelection.attempt`): pick a random answer, draw true clues
(`CluePool`), add them until the level's rules finish the grid, then take
away every clue those rules can do without. The answer is not kept; the
clues are, as data.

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

A series' puzzle goes through the same steps from a
`SeriesGeneratorRequest`. Nothing is known of how its categories relate or
whether one is in order, so its clues say only what goes with what, there
are no comparison clues, and it is made easy or hard, never medium (whose
rules re-read comparisons).

The screens are in `Features/Make/`: `MakePuzzleScreen` is the "Random
Puzzle" sheet and `MakeSeriesPuzzleScreen` the one for a series. Both are a
`MakeSheet`, with `PuzzleMaker` as its state (generates off the main thread,
saves once), and `MakePuzzleForm` (Core) the choices: how many categories
and how many items. The seed draws the level and the theme. `PuzzleStore.createMadePuzzle` saves
the result, numbering a title the library already has (`MadeTitle`).

## The puzzle screen

`GridPuzzleScreen` (`Features/Puzzle/`) is the title bar, its menu and the
page that is open (`PuzzlePage`, one full-screen cover whose content
changes in place, without animation). `PuzzleWorkspace` is everything
under the bar, in one column at most 600 points wide.

- From the top: the box with one clue, the matches or the notes (`ClueBox`),
  `SectionBar`, the grid, `StatusRow` and `ControlPanel` (two rows of three
  buttons beside `SectionPad`). What a thumb needs is at the bottom.
- `PuzzleRoom.fit` shares out the height. Its form is `.usual`, or `.card` at
  the accessibility text sizes (`ClueCard` and `MarkBar`). When the squares
  would scroll, the bars and the clue box get lower first. Room that is left
  goes to the section bar, up to twice its least height, once the clue has
  two lines. 3 categories of 3
  are played as a whole grid.
- `BoardLayout` (`Features/Board/`) sizes the squares and the names around
  them from measured words. It measures every name of the puzzle, so each
  section has the same sizes; `showing(_:of:)` gives it the open section's
  squares. Icons go first when room is short, then the text gets smaller,
  and only then do the squares scroll under their names.
  Squares are 38 points wide or more, or 36 when that keeps every column in
  view. When rows scroll, the last one is cut near its middle on purpose.
- `GridBoard` draws it. `BoardSquares` is one drawing plus an
  accessibility element for each square. `BoardTouch` holds the finger in
  an object of its own, so a slide redraws the names, the pressed squares
  and the status row only.
- `BoardTouchTracker` decides what a finger means, as pure maths.
  `SquareTouchRecognizer` takes a touch as soon as it lands, so sliding
  right never swipes back, and gives a drag along a scrolling axis to the
  scroll view.
- `StatusRow` says one thing at a time: the square under the finger, a
  check that is running, or `session.status` with at most one button. A
  full grid that is wrong shows a `HelpCard`; a solved one opens
  `SolvedPage`.

## The puzzle's pages

`Features/PuzzlePages/` holds the pages over the grid. Each is given the
`GridPuzzleSession` and an `onClose` closure; a page that leads somewhere
in the grid opens it through the session first, then closes. The folder
depends on no other feature.

- `HelpPage`: `PlacesToLook`, a hint, a check, and `HelpSwitches`.
  `HelpRequest` times the wait and drops cancelled results. What was found
  shows on a `HelpCard`; `HelpCardContent` is its words and buttons at each
  step, as data. A solved puzzle closes the page and has no card.
- `AllCluesPage`: tabs for the clues (`ClueList`), `MatchesTable` and
  `NotesEditor`. `NamePage` (one name) also opens over it.
- `ClueDetailPage`: one clue; with `onOpenAllClues` it is also the "More"
  page of the largest text sizes.

A page speaks its own results to VoiceOver (`PageAnnouncement`), so the
screen under it should not speak `session.status` while a page is open.

## Rules for screens

- Views never insert, delete or save through a `ModelContext`; they call
  `PuzzleStore` or `GridPuzzleSession`.
- A name of 20 characters or fewer (puzzle, category, item) always shows
  in full, on every device size and at every text size. Wrap or give the
  name its own row; never truncate.
- Marks that help added look different from the person's own marks.
- An open puzzle's name is a `PuzzleTitle` beside Back, not the system's
  title, so it can take two lines. A title bar holds its own text size
  down, so what is in it is told about the largest text sizes.
- Return in the setup and Edit Names forms moves on through
  `ScrollViewProxy.advance`, which scrolls the next field into view.

## Adding a puzzle kind

Add a `PuzzleKind` case, its Core rules, a session type in `Storage/`,
and a board in `Features/`. The library, clues, notes and import are shared.

## Build and test

```bash
xcodebuild test -project PencilMarks.xcodeproj -scheme PencilMarks -destination 'platform=iOS Simulator,name=iPhone 17e'
```

## Opening where the person left off

`RootView` keeps the id of the puzzle on screen in the user defaults and opens
it at launch. `AppCloseWatcher` removes it when the person closes the app in
the app switcher. iOS says so only while the app runs, so the watcher asks for
extra time after the app is left; closed after that, the app opens the puzzle.

## Import and export

`docs/design/csv.md` describes the files. `CSVText` reads and writes tables,
`SeriesCSV` and `PuzzleCSV` turn them into values, and
`PuzzleStore+Transfer.swift` works out an `ImportPlan` and saves it in one step.
The sheets are in `Features/Transfer/`.

## Reading a category from a page

`TextRecognizer` gives the lines of a picture and, for a page laid out in
cards, a `PageCards` (`Core/CardPage.swift`): the heading, and for each card its
name, sentences and line of values. A page can also have cards
with just a drawing and a name, or with the drawing and name to the left of the
text. `PagePictures` cuts out the drawings, which
become an `ItemIcon.picture`, and the words that are unclear. A line is unclear when a second reading
differs, or when `KnownWords` lacks one of its words. `CategoryImport`
makes names and values of them with the rules in `CardWords`, and lists what to
ask. `CardImportView` asks (`ImportQuestionView`), shows everything to correct,
and goes to `ItemConflictsView` when the category has something else already.
`CategoryImportPlan` holds those choices and adds the items in one save. A page
without cards is a plain list of names and takes the same way from there.

## Waiting

Work that may take over half a second runs off the main thread and shows a
wait: a `ProgressView` in the place its result will be, or `waiting(_:)`
(`Features/Waiting/WaitOverlay.swift`), which blocks the controls when the
person can't go on until it is done. SwiftData saves are on the main thread; a
large one starts only once the wait shows.
