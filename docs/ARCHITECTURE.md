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
  `seriesID` names the series it is in, if any. `formatVersion` says which
  version of the format it was saved in (`StoredFormat`).
- `SeriesRecord`: the saved series.
- `FolderRecord` and `TagRecord`: a folder of one series, and a tag of the
  whole app. A puzzle names its own in `folderID` and `tagIDs`.
- `PuzzleStore`: creates and deletes records, puts puzzles in and out of
  series, and organizes them.
- `LibraryContents`: every series, folder, puzzle and tag as plain values,
  with the rules for what is archived.
- `GridPuzzleSession`: one open puzzle. Views read its properties and
  change the puzzle only through its methods. See "Working on a puzzle".

## Walk-through tests

`PencilMarksUITests` runs the app with an empty in-memory store and goes
through making series and setting up puzzles. `AppDriver` holds the steps
and fails at the step after which the app stopped. The tests of the puzzle
screen start with a ready puzzle: `PuzzleSeed` goes to the app as JSON in
the environment, and `UITestingPuzzle` (debug builds only) saves it in the
in-memory store. `UITestingStore` can put the store on disk instead, for the
tests that start the app again (`AppDriver.startAgain`), and can make a save fail.
`UITestingPhotos` draws the pages that stand for photos, as a simulator has no camera.
It can also mark the puzzles or series as saved by a newer version of the app,
and save a change to the open puzzle that can't be read, through a context of
its own, as iCloud does (`OtherVersionWalkthroughTests`).
The guided photo import has no camera in a test: `UITestingGuided` hands out the pages the
test put in `UITESTING_GUIDED_PAGES`, each as the text a photo of it would give, and keeps the
unfinished puzzle in a folder of its own (`GuidedImportWalkthroughTests`).

## Series

A puzzle in a series keeps its own copy of every name. The series is only
a source of names to choose from when setting a puzzle up, so editing a
series never changes a saved puzzle or its marks. Deleting one deletes its
puzzles and folders too (see "Folders, tags and the Archive"). Names are matched ignoring case and
surrounding spaces, and the spelling already in the series wins. No
series sees another's names: when the setup form's series is changed,
`SetupForm.leave` clears the names it took from the first one.

Screens: the home screen (`LibraryScreen`) shows when the app was built
(`BuildTime`, written by the "Write Build Time" build phase), the field that
opens Search, Random, then the series (`LibrarySeriesSection`, with a + that
makes one), the saved puzzles that are in no series
(`LibraryPuzzleSections`), the Archive and the Privacy Policy. Options is in its title bar; `PencilMarksApp`
puts the light or dark chosen there (`Appearance`) on the whole app. The person's own puzzles are typed in or
imported from the Add Puzzle menu.

Tapping a series opens `SeriesDetailScreen`. A new series is guided
(`SeriesGuideSections`, from `SeriesSetupGuide`): how many of 3 categories
are ready, suggested ones, and one next step. The guide goes for good once
3 are ready or the series has had a puzzle, which `SeriesRecord.isSetUp`
remembers. Then New Puzzle is the main button, and from the first puzzle the
categories fold to a row that opens `CategoriesScreen`; more than 3 finished
puzzles fold to a row as well. The bar shows the series' name
(`SeriesBarTitle`) once the one on the page has scrolled away. The puzzles are
laid out as "The series' page" below says. New Puzzle opens
`NewPuzzleSheet`, which asks for the folder and who makes the puzzle: the app
(`MakeSeriesPuzzleScreen`, off until `SeriesPuzzleForm.whatIsMissing` is
nil), or the person, by typing or importing. `RootView` opens each of those
set to the series, and passes the folder's id along until the puzzle is
saved. Back from a puzzle goes to its series
(`RootRoute.path(toPuzzle:in:)`).

A category is added and changed in `CategorySheet`, a full sheet that saves
as it goes. `CategoryEditor` holds its rules: a new category is saved once
its name is good and the person leaves the name, taps Add Item or taps Done;
until then there is a Cancel. After that every item added, changed or
deleted is saved at once, and a deleted item can be put back with Undo.
Items are added in `AddingBox`, which stays open between names and takes a
pasted list (`AddingEntry` and `PastedNames` hold its rules), and changed in
`ItemPopup`. Both are a `SeriesBox`. It keeps its buttons above the keyboard
at every text size, but in `ItemPopup` the keyboard covers them. An open puzzle's More menu opens
`PuzzleSeriesSheet` to put it in a series, move it or take it out. These
screens save through `SeriesEditor`, which answers with the wording of
what went wrong; `SeriesNameEdit` is each edit that asks for one name and
`SeriesNameEntry` the rules for Return and Save in its sheet. The series sheet
of a puzzle stays open after each change and shows the result at the top.
Deleting a series from its own page goes back to the last page that is not
about it (`RootRoute.path(_:afterDeletingSeries:)`); archiving it there goes
to the home screen, whose Undo bar takes it back.

**Properties.** A category can have properties (`ItemProperty`, such as
"Eye color"), and each of its items a value for each: plain text in the
`SeriesList`, or nothing, which screens call "Not filled in". The app
offers names (`PropertySuggestions`), less those the person has removed
(`RemovedSuggestions`, for every series), but never a value. Puzzles keep
no copy; they show the series' current values, with the puzzle's own changes over them. A property is archived
rather than deleted (`ArchivedProperty`): its values stay in the
`SeriesList`, and puzzles made before the archiving still show them
(`SeriesList.archivedProperties(for:inPuzzleFrom:)`). The category sheet opens
`PropertiesPage`, and that a `PropertyPage` for each property, with every
item. `ValueRow` is the one place a value is typed, and `NameAndValue` how one is shown to read.
`PropertyOrderPage` sets the order, which is that of the `SeriesList` and so the same for every item.
`PropertyFillBox` fills in one item, or several in turn (`FillWalk`) right
after they were added. All of them save each change at once through
`ListEditor`; only `ItemPopup` keeps its changes until one of its buttons, or
Return on the keyboard, saves them.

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

What is changed about an item from an open puzzle stays in that puzzle and
never reaches its series. Names are the puzzle's own already
(`GridPuzzleSession.setNames`); an icon and values are kept as
`PuzzleItemEdits` in `PuzzleRecord.itemEditsData`, only where they differ,
and laid over the series when the item is shown
(`GridPuzzleSession.list(ofCategory:in:)`), so the rest still follows the
series. The edits remember what the series calls a renamed item or
category, which keeps its values. `PuzzleItemBox` is the box, opened from
`CategoryPage` and `NamePage`; it can't delete, as the grid keeps its size.
The edits are not in exported files.

The stored shape changes only in ways SwiftData migrates by itself (a new
optional field, a new record type). `SeriesMigrationTests` opens a store
saved in the earlier shape, `MadeCluesMigrationTests` one saved before
made clues and places were kept, `OrganizeMigrationTests` one saved
before folders, tags and the Archive, `FormatMigrationTests` one saved
before the format version, and `SeriesPhotoStorageTests` one saved before photos.

## Folders, tags and the Archive

`docs/design/organize.md` is the spec. The rules are pure and in `Core/`;
`PuzzleStore` reads the library once, asks the rules what changes, and saves
that in one step.

- **What is archived.** Archiving sets one date, on the thing itself. A
  puzzle is out of the usual lists when it, its folder or its series is
  archived: always ask `LibraryContents.isArchived(_:)`, never `archivedAt`
  alone. A folder or tag id that nothing has counts as none.
- **Actions.** `OrganizeActions.swift` turns each action into an
  `OrganizeChange`: what every thing was and what it becomes.
  `PuzzleStore+Organize.swift` saves it and answers with an `OrganizeUndo`,
  which is the change turned round and the words for the Undo bar. An action
  that finds nothing to do answers nil.
- **Undo** is done only when everything is still as the action left it
  (`OrganizeChange.problem(in:)`); otherwise an `OrganizeProblem` says why
  and nothing changes. An undo is never saved, so it is gone with the app.
- **Deleting** has no Undo, except for folders and tags, which keep their
  puzzles. `PuzzleStore+Delete.swift` deletes everything that belongs to a
  series, with its photos, or to an archived folder; `DeleteQuestion` is what to ask first.
- **Lists.** `SeriesPage` (folders, sorting, tag filter), `ArchivePage` and
  `TagUse` are made from a `LibraryContents`, by a screen from what it has
  queried or by `PuzzleStore.libraryContents()`.
- **Speed.** An action reads every puzzle and saves on the main thread. With
  150 worked-on puzzles each takes well under 0.1 seconds, which
  `LargeLibraryTests` prints.

### The series' page

`SeriesDetailScreen` queries all series, folders, puzzles and tags and makes a
`SeriesPage` from them each time it is drawn; it keeps no list of its own.

- `SeriesPuzzleSections` draws that page: folders that open in place, the
  puzzles in none, or one list. Every tap comes back as a `SeriesPageAction`,
  and `SeriesPageActions.swift` does it.
- `SeriesPageSettings` holds the sorting, what is open and what is ticked, for
  each series. A tag chosen is forgotten when the page is left. A tick hidden
  by a tag stays, but only puzzles on the page are counted and changed.
- The search field, `TagRow` and the three buttons are one row of the list, so
  the tags' sheet isn't closed when the list changes.
- Select and a filter move nothing over the list and no row: the three buttons
  and "New Puzzle in ..." are off but keep their room, a row is as tall with
  its circle as with "...", and Show All is in the heading of the filtered
  list. `ListHeading` has room for two lines whatever it says. When a filter
  makes the list short, `keepsPlace(when:)` leaves room under it, or the page
  would slide down. `SteadyLayoutWalkthroughTests` measures it.
- `SeriesTopSection` has New Puzzle and Continue side by side, as high with
  nothing to continue as with it. `SeriesCategoriesLink` is one line.
- Tags keep their places while a sheet is open and new ones come last
  (`KeptTagOrder`). `TagRow` stays as it was first shown until the page is
  left: a tag made since is only in the sheet. It keeps its order between
  visits too. Its last button always says More Tags, and is marked while a
  chosen tag has no bubble in the row.
- `openPlace` opens puzzles and Search. `onLeave` ends the page after its
  series was archived or deleted, with the Undo for the next screen.

### Parts any screen can use

`Features/Style/` has the look of every page and uses no other feature: the
colors (`PageColor`, whose `link` is also the asset AccentColor), `PageButtonStyle`
for wide and small buttons, `quietText()` for small grey words, `pageCard()`,
`SelectionCircle` and `ItemTickRow` for what can be chosen, `ItemIconTile` for an
item's icon, `CountStepper`, `EmptyMessage`, `DiscardAlert` and `PageAnnouncement`.
A screen uses these rather than drawing its own. `OrganizeWording.count` words
every "1 puzzle" and "3 puzzles".

`Features/Organize/` opens no other screen. Sheets are an `OrganizeSheet`: one
height, and room for the Undo bar from the start. `NameBox` asks for every
folder's and tag's name; it keeps room for two lines and a message, so it never
changes size. `PuzzleOrganizeSheet` is a puzzle's folder and tags,
`SelectionBar` acts on the ticked puzzles, `OrganizedPuzzleRow` is a puzzle in a
list and `Bubble` a choice that is as large chosen as not, with room for its
badge from the start.

A bar in a `safeAreaInset` must read its `sheet` state in its body, as
`SelectionBar` does. With only the binding passed on, SwiftUI doesn't open the
sheet. `OrganizeWalkthroughTests` opens both of them.

## Search

`PuzzleStore.searchIndex()` reads the store through a context of its own and
prepares a `SearchIndex` off the main thread; `SearchIndex.results(for:)` finds
a `SearchQuery` in it, also off the main thread. Both stop when their task is
cancelled. An index doesn't follow later saves, so a screen asks for a new one.
`FoldedText` is text without case and accents, compared as bytes.
`MarkedText` is text in pieces, with what was found marked. A puzzle is found
once, by the first of its places that has every word, in the order of
`SearchReason`; when the words are spread out, by the place with the most. The
person's notes come before clues, which many puzzles can share, and
`SearchResult.secondLine` shows the clue beside a note.

## Home, Search, the Archive and Undo

- **Ways between pages.** A page asks for an `OrganizePlace` through the
  environment value `openPlace`; `RootView` turns it into a `RootRoute` and
  puts it on top of the page that shows. So a result opens over Search, and
  Back finds the same words, results and place in the list. A clue result
  opens the puzzle at that clue, a note result with its notes. After a series
  was archived on its own page `leaveSeries` goes home, where the Undo bar is;
  after deleting, to the last page that was not about it.
- **`Features/Organize/`** has what several of these pages share and uses no
  other feature but `SeriesParts`, `Waiting` and `Style`.
  `organizing(_:undo:)` gives a page all of it: a puzzle's sheet, the question
  before deleting (`deleteQuestion`) and the `undoBar`. What was chosen in the
  sheet is done once the sheet has closed, or its alert would be dropped.
- **The Undo bar** has no timer. It goes when it is used, when something else
  is done, when a box or sheet opens (`isCovered`) or when the page is left. The
  list keeps room for it from the start, so its last rows scroll clear of it.
- **Home** (`LibraryScreen`): the search field is a button that opens Search
  without a slide. `ArchiveLinkRow` and then the Privacy Policy are always the last rows.
- **The Archive** (`ArchiveScreen`) shows an `ArchiveList`, which follows the
  library but keeps the place of a row that was brought back until the page is
  left. `ArchiveRow` lays out both states and hides one, so its height is fixed.
- **Search** (`SearchScreen`): `SearchModel` waits for a pause in typing, drops
  results for older words, holds new ones back while a finger is on the list,
  and says so when a search takes over half a second. It reads the library
  again each time the page is shown and after changes. `SearchMemory` is what
  survives iOS closing the app; it is cleared when Search is left.
- **Large jobs.** `OrganizeWork.run` lets the blocking box show first when a
  delete or an Undo is about 200 puzzles or more; smaller ones are done at once.

## Working on a puzzle

`GridPuzzleSession.swift` holds the state, saves it, and has the few
methods that may change it (`changeWork`, `changeClues`, `changePlace`).
What the person can do is in its extensions: `+Marks`, `+Clues`, `+Place`
and `+Check`. The rules and all wording are in `Core/`.

- **Marks.** `tap` does what the chosen `MarkTool` says: `everything` goes
  round cross, match and blank, the others do one thing until another is
  chosen. `slide` crosses out several squares. Every action sets `status` (`PuzzleStatus`), which
  is read to a person using VoiceOver; `isShown` says which few show. What a match crosses out joins the match's own `GridChange`.
  Crosses that "came with" a match are not recorded: they are the crosses
  in its row and column that no other match explains (`MarkRules`).
- **Restart** is a `GridChange` too, with the clue states and whether the
  puzzle was finished. No other step touches clues.
- **Clues.** `ClueState` is read from the two flags `Clue` stores.
  `ClueSubject` is the names in a clue and its places in the grid, from the
  made clue's data or else from its words (`NameFinder`).
- **Undo.** `UndoButton` taps `UndoPreview`, which first keeps the last step to
  show it and at the next tap calls `undo()`, if that is still the last step.
  `UndoPreviewOutlines` draws its squares in both grids. Meanwhile
  `areControlsOff` turns off every control but Undo, as for Zoom, and
  `HidesNextUndo` cancels at a tap elsewhere: `TapWatcher` hears every tap in the
  window, also on what is off, and takes only the second
  tap of a double tap (`ScreenTap`). Restart and clearing wrong matches
  (`OfferButton`) also ask first.
- **Partly done and redo have no controls.** `ClueState.partlyDone` and `redo()`
  work and are saved, but screens show partly done as not done (`ClueState.shown`).
- **A name's page.** "Find a Name" in
  All Clues opens `NamePage`: the name's properties from the series, or why
  there are none (`NameProperties`), then the clues with the name in their
  words.
- **Highlight.** `isHighlighting` can clear the marks of the clue being read:
  its names at the grid's edges and the sections they are in, in the small
  picture (`highlightedSections`), where sections in which two of them cross have another
  color (`crossingSections`). Reading a clue switches it on again.
- **Moving between sections.** Four `SectionArrow` buttons fill the right half of
  the bottom rows (`ArrowPlaces`), for one section only. The largest text sizes have `SectionPad`, a cross.
  `GridDefinition.section(_:of:)` says what is beside a section in the
  staircase.
- **Buttons.** The grid's size comes first; buttons are as large as what is left
  allows. For one section, `ControlPanel` has two rows of three buttons beside the arrows, and
  `NamesButton` is in the empty corner over the side names. Icons always show beside the squares
  (`BoardLayout.icons`), and it adds the names or takes them away
  (`BoardLayout.withOnlyIcons` gives their room to the squares). All looks of a section are equally
  high, so `BoardLayout.freeCorner`, and with it the button, is the same in all of them.
  `TitlesButton` shows or hides the two categories' names at the section's edges;
  `BoardLayout.section` leaves them out where they would make the squares slide.
- **Whole grid.** `PuzzleWorkspace` shows `LabeledGrid` in place of
  `GridBoard`, with the same clue box. `WholeGridRoom` shares
  out the height: the grid takes all of it under the clue box, so its squares can be
  higher than wide. `WholeGridCorner` cuts the corner the staircase leaves empty into
  one large block and nine cells, in the way whose smallest cell is largest, and `WholeGridCorner.buttons` gives them to the buttons.
  A grid that slides has the buttons of `WholeGridPanel` below, two rows of the least height, and
  `StaircaseCornerMap` is a map to tap in the empty corner.
  The largest text sizes keep the usual controls below. Both grids use `BoardSquares` for touches. It has a
  `tool` for one section, where taps always do everything in turn, and otherwise uses the one the person chose. The open section follows the last marked square.
- **Drawing and moving the grid.** One `GridPicture` draws the grid of both views: squares, titles, names and icons. `GridStage` puts it
  behind the column of the puzzle's screen. `GridBoard`, `LabeledGrid` and `SectionChooser` lie over it, draw nothing of the grid, and are at once
  where it ends up, so a tap during a movement counts. `GridPose` turns a layout into a `GridMoment`, which is every number the picture is drawn
  by; SwiftUI goes from one moment to the next, and no layout is worked out in between. `GridLooks` are the two looks that take turns, for what
  can't change little by little, such as a name in one line or two. `GridEvent` is what moved the grid, such as a switch or a section that was chosen, and each event has its own times: buttons glide by
  `MovingSlot` and `MovesWithGrid`, and what appears or goes fades by `fadesWithGrid`. Where a grid slides to is decided before
  anything changes (`WholeGridScroll`), as a change halfway would jump. `BoardSquares.bleed` is how far the lines go past the squares.
- **Choosing a section.** `SectionChoice` is whether Zoom waits for a section.
  `GridPuzzleScreen` owns it, since it turns off the title bar's buttons too, and it is never saved.
  While it is on, `areControlsOff` in the environment draws controls grey, they are disabled, and a
  `ChoiceCover` over each takes the tap that ends it. `SectionChooser` lies over the grid with a button
  on each section, and `SectionTargets` says what a tap means, as pure maths. The grid under it stays as it is, so
  its scroll position does too; the picture of a grid that slides goes to `LabeledGridLayout.everySection` meanwhile.
  `BoardScrollState` keeps where the whole grid was while one section shows.
- **Choosing the names' angles.** `NameAnglesChoice` is whether the panel is open, and a finger on a slider. The angles are two optional numbers in the
  app's settings (`SavedSetting.topNamesAngle` and `sideNamesAngle`), and part of `PuzzleRoomRequest`. `PuzzleRoomCache` keeps `PuzzleRoom.Upright`, which is the
  same for every angle, and under a finger works out only the grid that shows where the buttons can't move (`WholeGridRoom.leaning`), so
  each step fits in a frame or two. All combinations are worked out when the finger lifts. `followsFinger` turns off the movements meanwhile.
- **Names and icons on the whole grid.** `WholeGridLabels` is what shows at
  its edges, any of titles, icons and names, remembered for every puzzle; `WholeGridLabelsToggles` has a switch for each.
  `WholeGridRoom.each` works out the room for all eight combinations at once, as they share one arrangement of the buttons. `WholeGridPlaces.swift` says which button is in which place of `WholeGridCorner`. `LabeledGridLayout` picks sizes:
  the whole grid if it can be read at the page's width, with rows high
  enough to fill the height, or else larger squares that slide. `LabeledGrid` keeps titles and names in place.
  Names at the side wrap on two lines where the rows are high enough and the
  squares gain by it (`BoardTextFitting.lines` breaks them). `NameLean` is how the names on both edges lean in both
  grids, as pure maths, with the best angles in `bestAtTop` and `bestAtSide`; `NameStrip` is where one takes taps. `IconLetters` gives two letters to names whose icons
  look the same, and `SmallWords` one size of words to all the small buttons.
- **Clue box.** `ClueBoxHeight` measures the largest clue, and the box is that
  high for every clue. With one section, notes take all the free room.
- **Done clues** are passed over above both grids (`openClue(by:)`), and
  `place.clueID` is nil once all are done. All Clues lists every clue, and one
  tapped there shows above the grid even if it is done.
- **Category page.** `CategoryPage` shows one category's items with the values the
  series has for them (`CategoryFacts`). A name beside a grid opens it. The
  items are always in the puzzle's order, and a page that scrolls opens at that name. With titles only on the whole grid, a title opens it. Return is
  between the arrows to the other categories.
  The items share the page's height, in the largest size whose words stay on one line. Only the pencil on a card opens `PuzzleItemBox`.
  `NamePage`, with a name's clues, opens from All Clues.
- **Messages.** Marks show none. `FloatingStatus` is a card over the clue box for what ends a
  puzzle, a check that is running or failed, and on the whole grid the square under the finger.
- **Saving.** One thing the person does is one save: a method of
  `GridPuzzleSession` that changes several things does so inside `asOneSave`.
  Only the `PuzzleParts` that differ from the record are encoded, and a change
  that changes nothing isn't saved. `StoredPuzzleParts` tells what another device
  changed, part by part, as iCloud may bring a part without its date. Typed text is saved with every letter, so
  none is lost.
- **The history.** `GridWork.undoStack` is a list with a `GridChange` for each step, saved
  whole with the marks. Undo removes its last one, and the first goes when there are over 500 (`mostUndoSteps`).
- **Icons of an open puzzle.** `PuzzleIconCache` works them out again only when
  the series' lists, the names or the puzzle's own item changes differ, since
  every mark draws the screen again.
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

In a series the person ticks categories, and on `MakeItemsPage` the items that
must be in the puzzle. `SeriesPuzzleForm` holds both and fills the other places
at random. Clues read from a page there open the typing form with those
categories and the items the clues name (`SeriesPuzzleForm.draft(withClues:)`).

## The puzzle screen

`GridPuzzleScreen` (`Features/Puzzle/`) is the title bar, its menu and the
page that is open (`PuzzlePage`, one full-screen cover whose content
changes in place, without animation). `PuzzleWorkspace` is everything
under the bar, in one column at most 600 points wide.

- From the top: the box with one clue or the notes (`ClueBox`),
  `SectionBar`, the grid and `ControlPanel`. What a thumb needs is at the bottom.
- `PuzzleRoom.fit` shares out the height. Its form is `.usual`, or `.card` at
  the accessibility text sizes (`ClueCard` and `MarkBar`). When the squares
  would scroll, the bars and the clue box get lower first. Room that is left
  makes the rows up to as high as wide, then the section
  bar up to twice its least height, and then the rows again. 3 categories of 3
  are played as a whole grid.
- `BoardLayout` (`Features/Board/`) sizes the squares and the names around
  them from measured words. It measures every name of the puzzle, so each
  section has the same sizes; `showing(_:of:)` gives it the open section's
  squares. Icons go first when room is short, then the text gets smaller,
  and only then do the squares scroll under their names.
  Squares are 38 points wide or more, or 36 when that keeps every column in
  view. When rows scroll, the last one is cut near its middle on purpose.
- `GridBoard` takes its touches and slides it; `GridPicture` draws it. `BoardSquares` has an
  accessibility element for each square, and `BoardPainter` draws them all. `BoardTouch` holds the finger in
  an object of its own, so a slide redraws the names, the pressed squares
  and the card over the clue box only.
- `BoardTouchTracker` decides what a finger means, as pure maths.
  `SquareTouchRecognizer` takes a touch as soon as it lands, so sliding
  right never swipes back, and gives a drag along a scrolling axis to the
  scroll view.
- `StatusRow`, the words on that card, says one thing at a time: the square under the finger, a
  check that is running, or `session.status` with at most one button. A
  full grid that is wrong shows a `HelpCard`; a solved one opens
  `SolvedPage`.

## The puzzle's pages

`Features/PuzzlePages/` holds the pages over the grid. Each is given the
`GridPuzzleSession` and an `onClose` closure; a page that leads somewhere
in the grid opens it through the session first, then closes. The folder
uses `Style`, `Import`, for adding clues from a photo or a file, and `Photos`,
for the photos of the series.

- `HelpPage`: `PlacesToLook`, a hint, a check, and `HelpSwitches`.
  `HelpRequest` times the wait and drops cancelled results. What was found
  shows on a `HelpCard`; `HelpCardContent` is its words and buttons at each
  step, as data. A solved puzzle closes the page and has no card.
- `AllCluesPage`: tabs for the clues (`ClueList`), `MatchesTable` and
  `NotesEditor`. `NamePage` (one name) also opens over it.
- `MatchesTable`: the matches, with one category in the lead. `ResultsSummary` is what it says, for any lead, and
  `MatchesLayout` its sizes, as pure maths. `MatchesPage` in `Features/Puzzle/` is the page of its own, with a button for each
  category (`CategoryButtonsLayout`) and the row at the bottom it shares with `CategoryPage`, in `CategorySteps.swift`.
- `ClueDetailPage`: one clue; with `onOpenAllClues` it is also the "More"
  page of the largest text sizes.

A page speaks its own results to VoiceOver (`PageAnnouncement`), so the
screen under it should not speak `session.status` while a page is open.

## Times

`Features/Style/Timing.swift` holds every duration, delay and wait of the screens, in seconds, in a group for each screen or event. Each has a comment that says
what the person sees.
- One number has one use. None is shared and none is worked out from another, also where two are equal today.
- A screen writes no time itself, also not `Animation.default`: the check of `.swift-layers` finds those that do.
- Parts that move in one event have a number each. Their group says when different numbers would make them move apart.
- A view that leaves fades as was decided when it was last drawn, so where it can't be known what makes it leave, one number serves both. Its comment says so.

## Colors, corners and saved settings

What several screens name but one file decides, as with the times:
- **Colors:** `PageColor` for every page and `BoardColor` for the grid and its small maps, both in `Features/Style/`. A screen writes no color itself, neither
  one of the system's by name nor how much shows through one of these. `.primary`, `.secondary`, `.tint` and materials are no colors in this sense. The colors of
  icons are in `ItemIconTile.swift`, whose tile makes its own tints of them.
  Words are in one red, `problem`, whether something is wrong or is deleted; other reds only fill something. `ContrastTests` holds words to 4.5:1 and
  signs and edges to 3:1, in light and dark. Every box over a page has one dimming behind it, `boxDimming`.
- **Corners:** `Corner` in `Features/Style/`, by what has them. Every box over a page has `box` and every card `card`, which is less round, since
  cards are in boxes. A small shape whose size changes works its corners out from that.
- **Saved settings:** `SavedSetting` in `Core/` has the name of everything in `UserDefaults` and of what a window keeps (`SceneStorage`), and what is stored there.
  `SavedSettingTests` holds each name to the letter, as people's choices are stored under them.

An entry has one meaning and serves every place that means it. Two that mean different things stay two, also where they are equal. `.swift-layers` finds
a color, a corner or a setting's name that is written elsewhere.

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
Tools/test.sh                    # every test, on an iPhone 17e simulator
Tools/test.sh unit               # the unit tests
Tools/test.sh PropertyWalk       # walk-throughs whose class or name has these letters
SIMS="iPhone 17e,iPhone 17" Tools/test.sh    # dealt out to two simulators
```

`Tools/test.sh` builds once and deals the walk-throughs out by how long each took
the last time. `REPEAT=5` runs each five times, to see that a test doesn't fail at
random. The tests at the largest text size are skipped there and in the scheme.

What keeps a test from failing at random: it waits for the thing itself (a search's
task, a field's cursor), never for a time; `AppDriver` types only once the field has
the cursor; and unit tests that show a window are in `HostedWindowTests`, one at a
time, since only one window has the keyboard.

## Opening where the person left off

`RootView` keeps the id of the puzzle on screen in the user defaults and opens
it at launch. `AppCloseWatcher` removes it when the person closes the app in
the app switcher. iOS says so only while the app runs, so the watcher asks for
extra time after the app is left; closed after that, the app opens the puzzle.

## When a change can't be saved

Every change to an open puzzle is saved at once. `GridPuzzleSession.saveError`
says why the last save failed; what wasn't saved goes with the next one. A
screen that is covered can't show an alert, so the grid and the pages over it
each have `saveErrorAlert(for:isCovered:)`. Anything new that covers the puzzle
needs it too, or must be counted in `isCovered`.

## What another device or a newer version saved

Two devices can run different versions of the app, and a part that is
saved is written whole, so an older version would erase what a newer one added.
Two things stop that. Both make the puzzle one that can be looked at and not
changed: `GridPuzzleSession.lock` is set, every method that changes the puzzle
asks `canChange()` first and does nothing, and nothing is written, the place
included. Looking around still works, in memory only.

- **A format version.** `PuzzleRecord.formatVersion` and
  `SeriesRecord.formatVersion` are optional numbers; none means the first
  format. `StoredFormat.current` is what this version reads and writes. A
  higher number (`isFromNewerVersion`) means a newer version saved it. For a
  puzzle it covers the encoded parts, the title, notes, finished flag and
  series: the session locks (`.newerVersion`), and `PuzzleStore.add(_:to:)`
  and `removeFromSeries` refuse. The folder, tags and Archive are separate
  fields that are written one by one and never encoded with the rest, so
  organizing and deleting still work. For a series it covers the name and
  lists: `updateSeries`, `merge` (when the puzzle would add a
  name) and the import refuse, with `StoredFormat.seriesMessage`. This
  version never sets the number. **The version of the app that first changes
  the format must raise `StoredFormat.current` and set the field to it
  wherever it writes the covered fields**, with a test that walks those places.
- **A change that can't be read.** When another device changes the open
  puzzle and its data can't be decoded, `takeChangesFromOtherDevices()` keeps
  what was on screen and locks the session (`.unreadableChange`). `canChange()`
  takes in what the other device saved before it answers, since a tap can come
  before `PuzzleHost` has heard of the change. A later change that can be read
  is shown and unlocks the puzzle.

`PuzzleLockLine` shows `PuzzleLock.message` in a row of its own above the
puzzle and above each page over it, so nothing is under it, and the puzzle
fits itself into the room that is left. A control that changes the puzzle has
`changesPuzzle(_:)`, which dims it and tells VoiceOver. A new control that
changes the puzzle needs it too; the session refuses the change either way. A
series from a newer version shows `SeriesLockLine` on its page and its
categories' page, and each edit answers with the same words.

`OtherVersionTests` covers both through a second `ModelContext`
(`OtherDevice`), for every `SessionChange`, comparing every stored property
of the session (`SessionFields`, by `Mirror`) and every field of the record
(`RecordFields`). `FormatMigrationTests` opens a store saved before the field.

## Import and export

`docs/design/csv.md` describes the files. `CSVText` reads and writes tables,
`SeriesCSV` and `PuzzleCSV` turn them into values, and
`PuzzleStore+Transfer.swift` works out an `ImportPlan` and saves it in one step.
An export has archived puzzles too. An import into an archived series leaves it archived and says so.
The sheets are in `Features/Transfer/`.

## Reading a category from a page

`TextRecognizer` gives the lines of a picture and, for a page laid out in
cards, a `PageCards` (`Core/CardPage.swift`): the heading, and for each card its
name, sentences and line of values. A page can also have cards
with just a drawing and a name, with the drawing and name to the left of the
text, or with everything one under another: drawing, name, values, sentences.
`PageCards.withoutNextPage` leaves out what shows of the facing page of a book.
The last often has no dots, so `findValuesUnderNames` tells the values from the
name's last line by their words, or by their smaller letters. `PagePictures` cuts out the drawings, which
become an `ItemIcon.picture`, and the words that are unclear. A line is unclear when a second reading
differs, and then only the values that reading lacks (`ImportTextBox.otherReading`), or when `KnownWords` lacks one of its words. `CategoryImport`
makes names and values of them with the rules in `CardWords`, and lists what to
ask. `CardImportView` asks (`ImportQuestionView`), shows everything to correct,
and goes to `ItemConflictsView` when the category has something else already.
`CategoryImportPlan` holds those choices and adds the items in one save. No
choice is made for the person: `ItemConflict.choice` and `ValueConflict.replaces`
are nil until chosen, and `apply` throws `ImportChoiceProblem.notChosen` and
changes nothing while one is. A page
without cards is a plain list of names and takes the same way from there.
The question about values the page doesn't name gets its words from
`ImportQuestionWording`, for this import and the guided one. `ImportCamera.swift`
says why the camera can't be used, for both too.

`PageCameraScreen` takes the photos for both imports. It isn't the system's document camera, which
takes a photo by itself and can't be told not to. `PageCamera` takes one only when the shutter is
tapped; `PagePhoto` turns it upright, finds the page, cuts it out straight and cleans it of shadows; `CropPage` lets the
person move the corners (`PageCorners`), with Accept and Retake. Accept closes the camera and hands the
page to whoever asked for it. When that can't save it, `PageCameraScreen` says so and the crop stays.
A photo kept in a series is cut out but not cleaned (`isForReading`).

## Photos of a series

`docs/design/photos.md` is the spec. `SeriesPhotoRecord` is one photo: the id of its series, a name,
when it was taken and the picture, which SwiftData keeps in a file beside the store. All changes are in
`PuzzleStore+Photos.swift`; an archived series takes no new ones, and one from a newer version of the app
changes none. Only deleting a series for good deletes its photos.

- `SeriesPhotos` (`Core/`) is the photos as values: their order, what each is called, which one the
  arrows lead to and which shows after one is deleted.
- `SeriesPhotoPictures` reads the pictures, away from the main thread and with a store context of its own:
  small ones for lists, which it remembers, and whole ones. A picture that iCloud has not brought yet is
  looked for again while it is on screen. `PencilMarksApp` makes the one there is.
- `Features/Photos/` has the pages. `SeriesPhotosReader` gives each the photos and what may be done
  (`PhotosOfSeries`). `AllPhotosPage` and `PhotoPage` are the same from both places: `AllPhotosScreen` and
  `PhotoScreen` are pushed from the series' page, and `PuzzlePhotos` lies over All Clues.
- `SeriesPhotoCamera` is behind each page that can take a photo: it asks for the camera, opens it and saves.
- `MarkupScreen` draws on a photo with PencilKit. The record keeps three things: `picture` with the ink on it, which
  every page shows, `unmarkedPicture` and the strokes (`markup`). A change starts from the last two, so the page never
  loses sharpness. `MarkupDrawing` keeps strokes on a page `SeriesPhoto.markupWidth` wide, whatever the screen.
- `PhotoRows` (`Core/`) works out where scrolling stops, so a row is always right under the title. It needs
  every row's height, so names are measured before they are drawn; only pictures near the screen are read.
- `ZoomablePhoto` is the system's scroll view. `PhotoZoom` remembers how the photo is enlarged:
  `GridPuzzleScreen` keeps one while the puzzle is open.

## Reading clues from a page

`ClueSplit` is what starts a clue: a number, a bullet, a new line, a sentence or
an empty line. In one import all clues start the same way. `ClueSplit.found(in:)`
picks one, and `ClueSplitMenu` lets the person change it, which
`ImportDraftBuilder` applies to the text again.

### Statements

A statement is what someone in the puzzle says, which is true or false. It is a
`Clue` whose `truth` (`StatementTruth`) isn't nil, so every list, the box, the
highlight, notes and search treat it as they do a clue. What differs:

- `Clue.inOrder` keeps statements after the clues, in one numbered list. The
  session applies it to every change, so no other code has to.
- It is stored apart, in `PuzzleRecord.statementsData`. A version of the app that
  doesn't know the field shows the puzzle without them and leaves them alone, so
  `StoredFormat.current` stays as it is.
- Its `state` is always not done. So it is never hidden, passed over or counted
  as done. `StatementButtons` stands where a clue has its circle.
- In text it is a line that starts with "Statement:" (`Clue.init(line:)`,
  `Clue.shownText`). `PuzzleDraft.clueTexts`, the clue box of the forms and the
  guided import hold such lines, so none of them needs a second list.

`PageParts` cuts a text at the headings "Clues" and "Statements", and
`PageContents` is what the page is taken to be, which the person can change.
Statements are told apart by `ClueSplit.names`: a name and a colon at the start
of a line. In a CSV file a statement has rows of its own part, Statement, with
True, False or Not marked.

## Putting a puzzle together from photos (guided import)

"Photograph Step by Step" on a series' New Puzzle screen (`NewPuzzleSheet`; `PhotosRow` is its
words, "Continue with Photos" when a puzzle was started). It is not offered outside a series.
A started puzzle can be thrown away, after a question, from every page of the import but Clues as Text,
and from New Puzzle with "Start Over with Photos".

- `GuidedImport` (`Core/GuidedImport.swift`, `Core/GuidedImportReady.swift`) is the unfinished puzzle
  of one series, as a value: name, folder, categories, clues, the photos that wait and the page
  that is open. `blocks(lists:)` says what stops saving and `nextStep(lists:)` what comes next:
  the categories, the clues, the statements. The person can go to the clues from the first category; what is
  left of the categories then comes after the statements. `CategoryImport.skipQuestions(from:lists:)` goes on
  without answers: values stay blank, and only a name with nothing read is still asked for.
- `GuidedCategory` is one category: what was read (`CategoryImport`, which the category import in
  the typing form uses too), ticks, items left out, and the choices made where the series says
  something else. `GuidedDifference` has no choice until the person makes one, and
  `GuidedCategory.plan(into:)` gives no `CategoryImportPlan` before that.
- `GuidedClues`, `GuidedRead` (what kind of page a photo is) and `GuidedPlace` are in
  `Core/GuidedClues.swift`; `LastPuzzleChoices` is "Same as the last puzzle".
- `PuzzleStore.saveGuidedPuzzle(_:inSeriesWithID:)` saves the puzzle and what it adds to the series
  in one save, or nothing. It finds the series by id and takes its lists as they are then
  (`GuidedImport.applied(to:)`).
- `GuidedImportFile` (Services) keeps the unfinished puzzle of each series in Application Support:
  a JSON file with a `version`, and a `Waiting` folder, left out of backups, with the photos not
  read yet and the pictures of unclear words. It is not in SwiftData or iCloud. A file that can't
  be read, or has a higher version, is never written over. Changing a stored property of
  `GuidedImport` or of what it holds (`CategoryImport` too) changes this file's shape:
  `GuidedImportFileTests.aFileWrittenByVersionOneIsStillRead` fails when old files stop being read.
- `GuidedImportModel` (`Features/GuidedImport/`) is what the screens use: `change` edits the puzzle
  and writes the file away from the main thread, `add(_:for:)` takes photos, which are read one
  after the other away from the main thread and deleted once read, and `save()` saves. A reading
  that ends after its photo stopped waiting changes nothing. `GuidedImportModels` gives one model
  for each series, so reading goes on when the screen closes, and removes the files of series
  that are gone; `PencilMarksApp` asks it to at launch and when the app goes to the background.
  `RootView` makes the app's only `GuidedImportModels` and calls `keepAllNow()` when the app
  goes to the background. `GuidedImportHost` (App) gets the series' model from it for the sheet.
- What a page shows is worked out in Core, so it is tested without a simulator: `GuidedDock`
  (`Core/GuidedDock.swift`) is the message and the three buttons at the bottom for a place and
  state, always three, dimmed with a reason and never removed; `GuidedImport.puzzleRows(lists:)`
  is the puzzle page's rows; `GuidedBox` is the box that asks for a name or a clue. A button
  carries a `GuidedAction`, and `GuidedImportScreen.perform` is the only place that does them.
- The page shown is `GuidedImport.shownPlace` (the stored `place`, or the nearest page when what
  it names is gone). An open box and what is half typed are in `GuidedImport.typed`, so they
  are in the file and come back after the app was ended. `go(to:)` changes page.
- `GuidedImportScreen` (`Features/GuidedImport/`) picks the page; `GuidedPage` in
  `GuidedParts.swift` is the bar, the scrolling content and `GuidedDockView`, which doesn't move
  with the keyboard. The pages are `GuidedPuzzleContent`, `GuidedCategoryContent`,
  `GuidedDifferencesContent`, `GuidedCluesContent`, `GuidedSavedContent`, and `GuidedQuestionPage`,
  which shows the category import's `ImportQuestionView`. Inside `model.change { }` use only the
  closure's value; reading `model.work` there is an overlapping access and stops the app.
- Two names of a page both kept as one item of the series are a problem shown on the differences
  page (`GuidedCategory.sharedItemProblem(in:)`); nothing is added and nothing saved before one changes.

## iCloud

`PuzzleStore.open` opens the store with SwiftData's CloudKit support, or
without it when the app is signed without iCloud, and says which
(`StoreCloud`). A store that can't be opened with iCloud opens on the device
only, and the reason is logged (`PuzzleStore.log`: the error's domain and
code, nothing the person typed). `CloudStatus`, made by `PencilMarksApp` and
passed down in the environment, turns that into a `CloudState` for the line
at the top of the home screen's Options. Only for a store opened with a
container does it ask CloudKit whether the person is signed in, away from the
main thread and again when the account changes; without the entitlement
CloudKit is never touched, since `CKContainer` would stop the app. "iCloud:
on" means the store is in iCloud and the person is signed in, not that the
last sync worked.

Every stored field is optional or has a default, and none is unique
(`CloudTests`). `PuzzleHost` has an open puzzle take changes from another
device (`GridPuzzleSession.takeChangesFromOtherDevices()`), and says so when
the puzzle was deleted there. `CloudTests` makes each `SessionChange` through
a second context and compares everything the session holds with the puzzle
opened afresh; see also "What another device or a newer version saved". A new record type or field must be deployed to
CloudKit's production schema before a release that uses it.

## Waiting

Work that may take over half a second runs off the main thread and shows a
wait: a `ProgressView` in the place its result will be, or `waiting(_:)`
(`Features/Waiting/WaitOverlay.swift`), which blocks the controls when the
person can't go on until it is done. SwiftData saves are on the main thread; a
large one starts only once the wait shows.
