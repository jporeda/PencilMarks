# Archive, folders, tags and search

How these work, and the rules to keep when changing them. Drawings from before it was built are the PNGs in `docs/design/mockups/organize/`; picture numbers are in brackets. Where a drawing differs, this text and the code are right. Why each thing is as it is: `docs/design/mockups/organize/rounds.md`.

## 1. Rules for everything here

1. **One size.** Sheets have one height. Boxes, menus and text fields never change size while open: not while typing, with the keyboard up, with a problem shown, or with an Undo bar. Room for a problem line and for the Undo bar is kept from the start. Lists scroll inside.
2. **Few screens.** Only two new pages: Search and Archive. Folders open in place on the series' page.
3. **Undo, not questions.** Everything that can be taken back happens at once and shows the Undo bar. Only Delete Forever asks.
4. **"..." always means more to do.** Every gesture (slide a row, long-press, drag) is also in "..." or a button.
5. **Names** wrap and are never cut, at any text size.
6. **Nothing over half a second is silent** (section 11).
7. Words: Archive (the button and the page), Archived (the state), Bring Back, Delete Forever, Not in a Folder, Undo. The same on the Properties page.

## 2. Data to store

All these fields have defaults or are optional, so older stores open without a migration step.

- `PuzzleRecord`: `folderID: UUID?`, `tagIDs: [UUID] = []`, `archivedAt: Date?`
- `SeriesRecord`: `archivedAt: Date?`
- `FolderRecord`: `id`, `seriesID`, `title`, `position: Int`, `createdAt`, `archivedAt: Date?`
- `TagRecord`: `id`, `title`, `createdAt`. Tags belong to the whole app, not to one series.
- Per series, on the device (`SeriesPageSettings`): sort choice, Show Folders, which folders are open.

Rules
- One level of folders. A puzzle is in at most one folder, always of its own series. Changing or leaving the series clears `folderID`.
- Folder names are unique in a series, tag names in the app, compared with the app's `nameKey`. Trimmed, not empty. Archived folders and series keep their names taken.
- A puzzle shows in normal lists only if neither it, its folder nor its series is archived. Archiving a folder or series sets only its own `archivedAt`; nothing inside changes, so all comes back as it was.
- Unknown ids (a folder or tag that is gone) are treated as none.
- Archiving never changes `updatedAt`.
- All writes go through `PuzzleStore`, one save per action.

## 3. Home (1, 31)

Order: title and Built line, search field, Random, Series, In Progress, Finished, Archive, Privacy Policy.
- Search field, 44 pt high, full width: "Search puzzles, clues, names". It is a button that opens Search; the field there has the same width, height and look.
- Loose puzzles get "..." (section 6). Finished folds to one row above 3, as in a series.
- Series rows: slide left or long-press: Archive, Delete.
- Always there: "Archive", detail "2 series, 1 folder, 2 puzzles" or "Nothing archived". Opens the Archive.
- Last row: "Privacy Policy" (`PrivacyPolicyLink`).
- In the bar: Options at the left (`OptionsMenu`: a line about iCloud, Appearance, and Clue Lines Before Scrolling), Import and Export, and Add Puzzle.
  Appearance is Follow iPhone, Light or Dark (`Appearance`), at first the iPhone's. It counts for the whole app at once and is
  remembered on this device.

## 4. Search (2 to 7, 40c)

- Opens over Home or a series page without a slide. Title "Search", or "Search in Manor". "Done" at the right goes back. The field is under the title and has the cursor. Keyboard key: Search. Autocorrect off.
- Under the field: the tag row (section 7). Tapping a tag filters at once, with or without words.
- Before typing: "Looks in series, folders, puzzles, tags, clues, names and your notes."
- Looks in: series names and their item names, folder names, puzzle names, tag names, names in puzzles, clue texts, notes. Ignores case and accents, finds parts of words; with several words, all must be in the same puzzle.
- Groups in this order, empty ones left out: Series, Folders, Puzzles. Series and Folders show 3, Puzzles 3, then "Show All 9", which replaces the page's list in place with a heading "9 puzzles for “lantern”" and "Select".
- Every puzzle appears once, with the first reason found: name, tag, note, note on a clue, clue, name in it. Puzzles are listed in that order too. A puzzle found by a note shows its clue as well, and one found by name or tag its note. Reason line: "Clue 4: Cy did not carry the Lantern.", "Note: “…”", "Has the name Lantern", "Tagged Hard"; found letters marked in yellow and bold. For long text, show the part around the match. Next line: "Manor, Chapter Two", plus ". Archived". Archived results come last in their group.
- Tap: a series opens its page; a folder opens its series with that folder open and in view; a clue result opens the puzzle at that clue (`PuzzlePlace.clueID`); a note result opens its Notes; others open the puzzle.
- Back from any result returns to the same words, tags, results and scroll position. So a result is pushed on top of Search, not opened with `RootRoute.path(toPuzzle:)`.
- In one series the last row is "Search All Series", which keeps the words.
- Nothing found: "Nothing for “lantrn”" / "Check the spelling, or try a shorter word."

## 5. Series page (9 to 16, 8)

Order
1. Name, then two equal buttons side by side: "New Puzzle", and "Continue" over the name of the puzzle last worked on that is not finished, on up to two lines. With nothing to continue, New Puzzle has the whole width and the same height.
2. "Categories", one line, with as many of their names as fit whole.
3. Search field "Search in Manor".
4. Tag row, only once a tag exists.
5. Three equal buttons, 44 pt: "New Folder", "Sort", "Select".
6. The folders, in one card, in their own order.
7. "Not in a Folder", with In Progress rows, then "Finished, 8 puzzles" folded above 3. Without any folder: In Progress and Finished sections.
No puzzles and no folders yet: items 2 to 5 give way to the categories themselves (`docs/design/series-setup.md`). One puzzle: everything shows.

**Folder row:** chevron, folder symbol, name, "4 puzzles, 2 in progress" / "8 puzzles, all finished" / "No puzzles yet", "...". Tapping the row opens or closes it in place; the row itself doesn't move. Open: "New Puzzle in Chapter Two" (over 20 characters: "New Puzzle in this Folder"), in progress, then finished, folded above 3. Several can be open; kept per series.

**Puzzle row:** name; "3 categories, 5 items each"; "Last worked on Dec 26 at 9:12 PM", in the phone's format, the year only when it isn't this year; tag line with a tag symbol. In a list without folders the second line is the folder's name.

**"..." button:** 34 pt grey circle, 44 pt to tap.

**Sort menu:** heading "Sort puzzles by"; Last Worked On (default), Name (numbers in order: 9 before 87), Date Made (newest first); line; Show Folders (ticked). It sorts puzzles inside folders; folders keep their own order. With Show Folders off: Last Worked On keeps In Progress and Finished; Name and Date Made give one list headed "150 puzzles", and finished ones say "Finished" in place of the date.

**Tag chosen (8):** folders give way to one list, "1 puzzle tagged Hard and Cozy", from every folder, with "Show All" in its heading; the three buttons stay as they are. Several tags: puzzles that have all of them; three or more are counted, "2 puzzles with all 3 tags". None: "No puzzle tagged Hard and Cozy", with "Show All" in the same place. The heading always has room for two lines, and the page stays where it is however short the list gets.

**"..." of the page:** Rename Series, Archive Series (Bring Back when it is archived), Delete Series.

## 6. A puzzle's sheet (18, 19)

"..." on a puzzle opens a sheet 700 pt high (at most the screen less 60), title the puzzle's name, "Done". On top: "Tap to change. Saved right away."
- **Folder** (only in a series): one bubble each for "Not in a Folder", the folders, "New Folder". The current one is filled and ticked. Over 6 folders: Not in a Folder, the current one, the 3 used last, "All 12 Folders", which opens the Move sheet, then New Folder.
- **Tags**, with "Edit Tags" (opens the Tags sheet): one bubble each, then "New Tag".
- "Rename" opens the name box with the puzzle's name; the bar in the sheet has Undo. Not in the open puzzle's own sheet: its "..." has Edit Names.
- "Archive", "Out of the way. You can bring it back."; "Delete", red. Archive closes the sheet and shows the bar on the page.
- 88 pt at the bottom are kept free for the Undo bar.
- Bubbles 40 pt high, 8 pt apart. The tick is a badge on the corner, with its room kept free of letters, so a bubble never changes size.
- Slide a row left: Archive, Delete. Long-press: Folder and Tags, Rename (in a series), Archive, Delete.
- In the open puzzle, the "..." menu gets "Folder and Tags" (only "Tags" without a series), the same sheet without Archive and Delete.

## 7. Tags

- **Tag row** (one line, 36 pt, never slides): the first time the tags used most here, only as many as fit whole, then "More Tags". The row stays as it is until the page is left: tags keep their places, chosen or not, and one made meanwhile is only in the sheet. The order is kept between visits, new tags last. The last button always says "More Tags"; it is filled and ticked while a chosen tag isn't in the row.
- **Tags sheet (27, 28)**, 700 pt: "New Tag"; each tag with a circle, name, "3 here, 12 in all" (from Home "12 puzzles", or "Not used"), and "..." with Rename Tag, Delete Tag. Ticking filters the page behind. Text: "Tick tags to see only puzzles that have them. All your series share these tags." From "Edit Tags" there are no circles, and the text is "All your series share these tags."
- New Tag from a puzzle's sheet also puts the tag on that puzzle.
- Deleting takes it off every puzzle, no question: "Deleted the tag Rainy day. Its 3 puzzles are still there." Undo.

## 8. The name box (20, 40)

One box for New Folder, Rename Folder, New Tag, Rename Tag; look and place as the box for adding items. 361 x 210 pt, top at 66 pt, over a dimmed page. Title, field with the cursor, two lines kept for a message, Cancel, and Add or Save.
- The button is off while the name is empty or used. Messages: "Manor already has a folder called Chapter One.", "You already have a tag called Hard.", for an archived one "... It is in the Archive."
- Keyboard key: Done; same as the button. Renaming starts with the old name selected. A tap outside does nothing.

## 9. Folders

- **"..." (25):** New Puzzle Here, Rename Folder, Change Order, Archive Folder, line, Delete Folder (red).
- **Change Order (26):** sheet "Folder Order", 700 pt. Arrows up and down, 44 pt each, and three lines to drag. New folders go last.
- **Delete Folder:** no question. Puzzles stay, not in a folder. The page scrolls so "Not in a Folder" is in view and open. "Deleted the folder Chapter One. Its 8 puzzles are now in “Not in a Folder”." Undo puts back the folder, its place and its puzzles.
- **Archive Folder:** "Chapter One and its 8 puzzles are in the Archive." Undo.
- **New Puzzle sheet (17):** first a row "Put it in" with a button showing the folder, a menu of Not in a Folder, the folders, New Folder. The button has room for two lines of a name, so choosing one moves nothing. Set to the folder it was started from, otherwise Not in a Folder. The folder must be carried through all four ways of making a puzzle, and the sheet that makes one names it. Full height, as the sheets it leads to have, so it doesn't grow.

## 10. Several at once (21 to 24, 36c)

- "Select": bar "Select All" (then "Select None"), "3 selected", "Done". Circles at the right of puzzles and folders. The three buttons are off but keep their room, so no row moves; the bottom bar has Move, Tags, Archive, Delete, off while nothing is selected.
- Tapping a row ticks it. A folder's circle takes all its puzzles, finished ones too; its arrow still opens it. Select All takes only what the chosen tags or search show, including closed folders.
- Also in Search after Show All. Puzzles of different series: Move is off, and says "Choose puzzles of one series to move them."
- **Move (22):** sheet "Move 3 Puzzles", "Tap where they go.": New Folder, Not in a Folder, the folders. One tap moves, closes and ends selecting: "Moved 3 puzzles to Lantern Nights." Undo.
- **Tags (23, 24):** sheet "Tags for 3 Puzzles". Tick: all have it. Dash: some do; a line under the title says so. Tapping a dash gives it to all; tapping a tick removes it. Line below: "Hard is on all 3. Cozy is on 1 of 3." "Removed the tag Hard from 3 puzzles." Undo restores exactly who had it.
- **Archive:** "3 puzzles are in the Archive." Undo. **Delete:** asks.
- Ticks, half-typed names and search words survive leaving the app and an interruption (`@SceneStorage`).

## 11. Waiting

- Organizing saves on the main thread, which is quick for all but very large jobs. Reading and searching for Search runs off it.
- **Search never blocks typing.** Build an index of plain text once in the background when Search opens; refresh it after saves. Search 150 ms after the last letter, cancel the search before, and drop results that aren't for the words now in the field. Results are swapped only while no finger is on the list. After half a second: the magnifying glass turns into a small spinner of the same size in the same place, and the old results fade to 45 %; they stay tappable (4). VoiceOver says "Searching" once, then "9 puzzles found".
- **Blocking box (36), the shared overlay:** "Deleting Manor…", "Bringing back Garden Party…", "Archiving Manor…", "Moving 60 puzzles…", "Changing tags…", "Undoing…". It shows only for jobs of about 200 puzzles or more (`OrganizeWork`), and then before the job starts. It says only the words, has no Cancel, keeps one size, and once shown stays at least 0.4 s so it doesn't flash. The Undo bar comes after it.
- If it fails: nothing is changed, and the app's "Something went wrong" says what couldn't be done.

## 12. Undo bar

Dark bar, 12 pt from the sides, 24 pt above the bottom, at least 56 pt high, over the content; the list gets that much room at its end so nothing is hidden. Text and "Undo", 44 pt to tap. No timer: it goes when something else is changed, a box or sheet opens, or the page is left. One step only. After archiving or deleting a series the bar is on Home. Undo of something no longer possible (a name used since) says why.

## 13. Archive (33 to 36b, 40d)

- Title "Archive", "Select" at the right. Groups Series, Folders, Puzzles, newest first. Rows: name; "9 puzzles, 2 folders" / "From Manor, 6 puzzles" / "From Manor, Chapter One" / "Not in a series"; "Bring Back"; "...": Open, Delete Forever.
- Only the outermost thing is listed: what is inside an archived series isn't listed again.
- **Bring Back:** the row stays where it is, says "Back in Manor, Chapter One" ("Back on the home screen"), and its button becomes "Undo", until the page is left. Row height is the larger of both states from the start (lay out both, hide one).
- A puzzle whose folder is gone or archived comes back Not in a Folder, and says so.
- Tap a row: opens it. A series page then has "Archived" under its name and "Bring Back" in place of New Puzzle; no New Folder or Select. An archived folder opens its series page. Puzzles can be played and stay archived.
- Select: Bring Back, Delete Forever. A tap anywhere in a row ticks it, up to its edges, as in a series and in Search (`SelectableRowTaps`).
- Empty (35): "Nothing in the Archive" / "Archive puts a series, a folder or a puzzle out of the way. It keeps everything, and you can bring it back here."

## 14. Deleting

**Deleting a series deletes everything in it:** its categories, its folders and its puzzles with the work on them, also those in the Archive (`deleteForever(_:)`). There is no Undo, so it always asks. The words come from `DeleteQuestion`. Tags stay, as they belong to the whole app.

A folder that isn't archived is never deleted forever: Delete Folder keeps its puzzles (`deleteFolder(_:)`, section 9).

| What | Title | Text | Buttons |
|---|---|---|---|
| Series (30) | Delete “Manor”? | This deletes the series, its 20 puzzles and your work on them, its 4 folders and its 3 categories, including 1 folder and 7 puzzles in the Archive. Your tags stay. You can’t undo this. / Archive puts it away and keeps everything. | Delete Forever, Archive Instead, Cancel |
| Puzzle | Delete “Manor 14”? | This deletes the puzzle and all your work on it. You can’t undo this. | the same three |
| Several | Delete 3 puzzles? | This deletes them and all your work on them. You can’t undo this. With series or folders among them: This deletes them, the 12 puzzles in them and all your work on them. | the same three |
| In the Archive (36b) | the same | without the line about Archive | Delete Forever, Cancel |
| Archived folder | Delete “Chapter Zero”? | This deletes the folder, its 6 puzzles and your work on them. Your tags stay. You can’t undo this. | Delete Forever, Cancel |

"Your tags stay." is there only when a puzzle that goes with a series or folder has tags. The line about Archive comes last, on a line of its own. Parts that are 0 are left out, and one is "1 puzzle" or "1 folder". A series that can't be read can still be deleted, and archived.

## 15. Taps (typing not counted)

From Home: play the last puzzle of a series 2; archive a series 3 (slide its row: 1 slide, 1 tap); delete a series 4; bring back 2; delete from the Archive 4; search 1.
On the series page: archive a puzzle 2; archive a folder 2; make a folder 2; rename one 3; move it one place 4; delete it 2; move one puzzle 3; move 5 puzzles 8; move everything with a tag 5; new puzzle in a folder 2 (then its own steps); tag a puzzle 3; tag 5 puzzles 9; make a tag 4; rename a tag 4; delete a tag 3; filter by a tag 1; one A to Z list 4, then kept.

## 16. Accessibility

Only the standard text size is supported and tested now. The forms for the largest text are kept in the code.

- **Largest text** (accessibility sizes; 37 to 40d): one tag button "More Tags"; New Folder, Sort, Select under each other; folder rows have two word buttons, Open or Close, and More; puzzle rows have More; Archive rows have Bring Back and More; one bubble per line. Puzzle rows show name, date without "Last worked on", and tags. The name box is 361 x 444 pt with a two-line field; its message may use three lines at a capped size. In Select, "3 selected" is a heading over the list, not in the bar, and the bottom bar is two rows of two words. Menus scroll. Toolbars don't pass on these sizes, so pass the size in.
- **VoiceOver:** folder "Chapter Two, folder, 4 puzzles, 2 in progress", value Open or Closed; puzzle "Manor 14, 3 categories, 5 items each, last worked on …, tags Hard, With Ash". "..." says "More for Manor 14". Its choices are also custom actions on the row, as are Move Up and Move Down. Bubbles are toggles: selected, not selected, "on 1 of 3". The tick badge is hidden. The Undo bar is announced and is next after the control that caused it. Group titles are headings. After a result list changes, say the count.
- Selected things have a tick or circle as well as color. Text at least 4.5:1: use `PageColor.link`, `quietText` and `solid`, not the drawn blue `0088FF` with white, which has about 3.5:1.
- Reduce Motion: folders open without sliding.

## 17. Edge cases to test

- Archive or delete a series while it, or a puzzle in it, is on screen, or is the puzzle to be reopened at launch.
- `reopenPuzzle` with an archived puzzle: opens it. With a deleted one: Home.
- New puzzle name numbers count archived puzzles too, so "Manor 3" isn't made twice.
- Delete a folder while its rows are ticked, while its menu is open, twice fast.
- Undo after the app was closed: gone, without a trace.
- 150 puzzles in 14 folders: scrolling, search, Select All with closed folders, Undo of mixed tags.
- Heights before and after: tapping a bubble, a problem in the name box, the Undo bar, Bring Back, the keyboard. These should be automated tests.
- CSV import into an archived series: updates it and says "Manor is in the Archive." Export lists archived series with "Archived". Folders and tags are not in the CSV yet.
- The setup and series pickers leave archived series out.

## 18. Left out, and why

- Folders inside folders: Jason and Ash both said no; tags cover it. One optional field could add it later.
- Dragging a puzzle onto a folder (Ash), sliding down the circles to select a run (Jason): good next steps; Select already covers both.
- Colors for tags, tags on series, folders on Home, joining two tags, saved searches, emptying the whole Archive at once, deleting by itself after some days, iPad layout, sharing.
- Select on Home itself: use Search, then Show All.
