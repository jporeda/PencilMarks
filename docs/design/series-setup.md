# Series setup (iPhone)

How a series gets its categories and items, and why it works this way. What a series' page shows once it has puzzles
is in `docs/design/organize.md`, and properties are in `docs/design/properties.md`. The code is in `PencilMarks/Features/Series/`
and `PencilMarks/Features/SeriesParts/`.

## 1. Decisions that hold

- **Save as you go** (the owner's choice). Typed names never depend on a later Save. A new category is saved when its name is valid and the person
  leaves the field, taps Add Item or taps Done; every item is saved as it is added, changed or deleted.
- **One guided page, no choice of two paths.** It has a single obvious next step, and the person can stop after each. Once the series was
  ready for a made puzzle, or had a puzzle, the guide never comes back (`isSetUp`).
- **Adding stays open.** Return adds a name and keeps the cursor. Each name gets its own row, so it is seen that it was kept.
- **Names, not icons, under a category,** since letters can't show "Kitchin". Icons are only where the name is beside them.
- **Letter icons.** A name the app knows gets a picture. Any other gets a drawn letter in a color: its first capital, or its first letter
  when there is none (van Dijk = D, Ünal = Ü). Items of one category with the same letter start with different colors while there are any.
- **"Items" is the word** for what is in a category; "name" is only what is typed.
- **No series sees another's names.** The owner decided this.
- Puzzles already saved keep the names they have.

## 2. A new series, guided (`SeriesGuideSections`)

The name box has Save off while the name is empty. Then the page has, from top to bottom:
1. The series' name, large, wrapping. It moves to the bar when it has scrolled away.
2. "Categories", "The app can make puzzles once 3 categories have at least 3 items each.", "1 of 3 categories ready", and a bar in three parts.
3. A row for each category: its names, "5 items", and whether it is ready ("2 items, 1 more needed").
4. The suggested ones that are missing: People, Places, Things. A tap opens Add Category with that name filled in; Cancel leaves nothing behind.
5. Add Category, and Import or Take Photo.
6. One solid button with the next step: "Set Up Places", or "Add Items to People" (`SeriesSetupGuide`).
7. "Puzzles", with New Puzzle: "Type one in or scan one now. Its names are added here."

Names under a category have commas and wrap between names, never inside one. Up to 12 show; of more, the first 10 "and 14 more" (`NameSummary`).

Once it is set up, New Puzzle is the solid button under the name. A series without puzzles lists its categories on its page; one with puzzles
has one line, "Categories", that opens a page of them (`CategoriesScreen`).

## 3. A category (`CategorySheet`)

- "Add Category" has Cancel until the category is saved, then only Done. Done works without items.
- The name, then Manage Category Properties, then Items with Add Item and Import or Take Photo. These are off until the name can be used:
  "Name the category first. Every category needs its own name."
- A tap on an item opens Edit Item. Swipe left deletes it at once, with "Deleted Ben" and Undo.
- Footer: "Saved. Everything here is kept as you add it."
- Changing the name to an empty or used one shows the reason, turns Done off and offers "Keep People".
- "Delete Category" is last. It asks first when the category has items or properties.

## 4. The adding box (`AddingBox`)

- Over the dimmed sheet, above the keyboard, in one size from the start, so nothing moves as names go in.
- "Add to People", an icon, the name field with the cursor, "Add one name at a time, or paste a list.", then "3 added" and the names, newest first.
- Fixed at the bottom: Add and Done. Done adds a name still in the field, then closes. When that name can't be used, the box stays open and says why.
- A repeat shows its reason in place of the hint, with the text kept.
- **Paste** (`PastedNames`): with line breaks, one name per line. On one line with two or more commas, split at the commas. Bullets, tick boxes and numbering
  go. Typed commas are never touched, nor is a single pasted one ("Smith, John"). Repeats are left out, and Undo takes out just what was pasted.
- A tap on the icon opens the icon chooser in the box, with Cancel and Use Icon.
- Filling in properties from here: `docs/design/properties.md`, section 6.

## 5. Edit Item and the icon chooser (`ItemPopup`, `ItemIconChooser`)

- Edit Item has the icon, the name, the values of its properties, and Delete Item. Return and two arrows are at its bottom, and each saves (`docs/design/properties.md`, section 6).
- The chooser: the color in words with 11 colors, "Search icons", then "Suggested" with the letter first, then Food, People, Animals, Places, Nature, Travel and Things.
  A search that finds nothing says so, and says what is used.

## 6. Left out

- One list with headings that fills every category at once.
- Reusing a category from another series.
- Selecting many items at once.
- iPad, for now.
