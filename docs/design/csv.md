# CSV files

What the app exports and imports. Written by `SeriesCSV` and `PuzzleCSV`,
planned and saved by `PuzzleStore+Transfer.swift`, shown by the screens in
`PencilMarks/Features/Transfer/`.

Files are UTF-8 with a byte order mark, commas and quotes. Import also reads
semicolons, tabs, UTF-16 and Excel's older Windows encoding. Which of the two
tables a file has is told from its first row, never from its name.

## A series: `Manor.csv`

| Series | Category | Item | Eye color | Age |
|---|---|---|---|---|
| Manor | People | | Property | Property |
| Manor | People | Ada | Brown | 34 |
| Manor | People | Ben | | |

- One row for each item, and a column for every property of any category.
- A category's own row, without an item, says which properties it has, in order.
- Import knows columns by name, in any order. Only Category and Item are needed;
  without Series, the file's name is the series' name. Any other column is a property.
- Names match ignoring capitals and spaces around them. A value in the file
  replaces the one in the app, an empty cell changes nothing, and nothing is deleted.
- Icons are not in the file. New items get the icon they would start with.

## Puzzles: `Manor Puzzles.csv` and `Random Puzzles.csv`

The columns are Series, Number, Puzzle, Part and then details. Each puzzle has several rows:

| Part | Details |
|---|---|
| Category | its name, then its items |
| Clue | words, Not done / Partly done / Done, note, the number of its Clue data |
| Statement | words, Not marked / True / False, note |
| Clue data | words, number, the clue as JSON: lets the app check a puzzle it made |
| Match, Cross | category, item, category, item |
| Help | the switches that are on |
| Notes | the notes |
| Finished | Yes |

- The rows of one puzzle share Number and Puzzle, so they may be sorted.
- A puzzle with the same series, name, items and clues as one in the app is left out,
  so the marks in the app are never replaced.
- Undo history and the place last looked at are not in the file. Nor are icons and values
  changed from the puzzle; a name changed there is, as the puzzle's own name for the item.
- Archived puzzles are in the file like the others. Folders, tags and what is
  archived are not, so nothing is archived after an import. A series that is
  archived in the app stays so when a file changes it, and the sheet says it is.

## Importing

Nothing is saved until Import is tapped on the sheet that lists the changes, and
then everything is saved in one step. A file that can't be used stops the whole
import, with the file, the row and the reason.
