<!-- check:history -->
# Team decisions

Newest first. Each entry: date, who, decision, why.

- 2026-12-26, lead: A saved puzzle's names (its own, its categories', its items') can be edited from the More menu; the grid's size cannot. Why: a typo should not mean retyping a puzzle, and a fixed size means no mark is ever lost. Items are known by position, so renaming keeps every mark.
- 2026-12-26, Rosie: Nothing above the board may appear or disappear in a way that moves the squares (hint, Finished badge). Why: the second tap of "twice for a dot" landed on the next row.
- 2026-12-26, Rosie: Large test puzzles are put into the simulator's test store by script, not typed. Why: tool typing dropped letters and ran fields together.
- 2026-12-26, Rosie: Screenshot baselines live in `docs/baselines/` as `<device>-<page>.png`, 1000px long side, sample or made-up names only.
- 2026-12-26, Morgan: Board names are held in place over the scrolling squares; they scroll with the squares only when fewer than two squares would show beside them. Why: names must stay readable, but squares must stay reachable.
- 2026-12-26, Morgan: A board that must scroll uses the name wrapping that keeps the most squares in view. Why: held names take room from the squares.
- 2026-12-26, Morgan: A block is called a "section" in everything seen or heard; code keeps "block". Why: testers did not understand "block".
- 2026-12-26, Morgan: An open section fits the width without scrolling even if its squares are under 44pt (37pt for 8 items with 20-character names). Why: a hidden column is worse than a smaller square. Open for the owner to overrule.
- 2026-12-26, lead: iPhone is portrait only in version 1; iPad rotates. Why: in landscape the bars left room for only two rows of the grid.
- 2026-12-26, lead: On narrow screens the clues panel is part of the puzzle screen (closed, lower 45%, or full), not a sheet. Why: a second sheet (Help, Restart) could not open over the clues sheet and left the app stuck, and the sheet covered undo and redo.
- 2026-12-26, Rosie: Testers running in parallel attach to a simulator by name, one each. Why: attaching without a name gave two testers the same device.
- 2026-12-26, lead: The clues panel sits beside the grid only when the screen is at least 1000pt wide; narrower screens (iPhone, iPad portrait, Split View) give the grid the full width and show the panel in a pull-up sheet. Why: beside a 360pt panel an iPad in portrait left too little room, so even a small grid scrolled sideways.
- 2026-12-26, Morgan: Board names scale with Dynamic Type only up to accessibility1 (focus bar up to accessibility3). Why: beyond that, names left almost no room for squares; names still show in full.
- 2026-12-26, Morgan: A square's state is its accessibility value, with the two item names as the label. Why: VoiceOver reads "Ada, Library, cross" and state changes are announced as value changes.
- 2026-12-26, Morgan: Minimum squares are 30pt on regular width and 36pt on compact; small puzzles show the whole grid on iPhone when they fit at 36pt.
- 2026-12-26, Morgan: No pinch zoom on the board, scrolling only. Why: simpler, and zoom fixes have multiplied in earlier projects.
- 2026-12-26, Riley: Name fields in setup use a vertical-axis text field through `SetupNameField`, so long names wrap. Why: Return adds a line break in such a field instead of submitting, so reuse the component, which handles that.
- 2026-12-26, owner: All help is off by default. The three kinds (fill in crosses, flag mistakes, carry matches across) are separate switches per puzzle.
- 2026-12-26, owner: Photo import is in version 1. Text is read on the device; the person checks it before saving.
- 2026-12-26, lead: Only the person's own marks are stored. Help marks are worked out from them each time, so turning help off removes exactly what help added and undo stays simple.
- 2026-12-26, lead: The app never solves a puzzle and does not store answers, including for the sample puzzle.
