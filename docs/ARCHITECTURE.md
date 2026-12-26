# Pencil Marks: how the code is organized

Pencil Marks is a scratch pad for logic puzzles people bring themselves.
The first puzzle kind is the logic grid. The app never solves a puzzle;
help is opt-in and every kind of help starts off.

## Layers (enforced by `.swift-layers`)

| Folder | Layer | Holds |
|---|---|---|
| `PencilMarks/Core/` | Core | Pure Swift rules. No SwiftUI, no SwiftData. |
| `PencilMarks/Storage/` | Model | SwiftData storage and every rule for editing it. |
| `PencilMarks/Services/` | Services | System integrations (on-device text recognition). No UI imports. |
| `PencilMarks/Features/`, `PencilMarks/Shared/` | Views | SwiftUI screens, one folder per feature, and shared view pieces. |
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
- `PuzzleRecord`: the saved puzzle. Kind-specific parts are JSON `Data`.
- `PuzzleStore`: creates and deletes records.
- `GridPuzzleSession`: one open puzzle. Views read its properties and
  change the puzzle only through its methods.

## Rules for screens

- Views never insert, delete or save through a `ModelContext`; they call
  `PuzzleStore` or `GridPuzzleSession`.
- A name of 20 characters or fewer (puzzle, category, item) always shows
  in full, on every device size and at every text size. Wrap or give the
  name its own row; never truncate.
- Marks that help added look different from the person's own marks.

## Adding a puzzle kind

Add a `PuzzleKind` case, its Core rules, a session type in `Storage/`,
and a board in `Features/`. The library, clues, notes and import are shared.

## Build and test

```bash
xcodebuild test -project PencilMarks.xcodeproj -scheme PencilMarks -destination 'platform=iOS Simulator,name=iPhone 17e'
```
