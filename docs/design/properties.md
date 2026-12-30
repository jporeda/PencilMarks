# Properties, the name page and the build date

What a series can keep about its items, such as an eye color for each of the People, and where it is filled in.
iPhone, portrait. On-screen words are in "quotes" and are exact. `Manor`, `People`, `Ada` and `Eye color` stand for the
real names. The pages are in `PencilMarks/Features/Properties/`, and the rules in Core.

## 1. Rules that hold everywhere

- A property belongs to one category of one series. It has a name and a place in the order.
- **Values are typed and never suggested.** The app never fills in, guesses or copies one, and never offers what other items have.
  Only property names are suggested (section 3).
- A value is plain text. There are no property types. One not given is stored as nothing and shown as "Not filled in"
  (`ItemProperty.notFilledIn`), never "Unknown", a dash or a blank.
- The series keeps one set of values per item, and its puzzles show them. A name, icon or value changed from a puzzle stays in
  that puzzle (`PuzzleItemEdits`); what wasn't changed still follows the series.
- A value is saved with every letter, so no way of leaving can lose one. The properties pages and the fill box have Cancel and Save
  (`SaveOrCancel` on the pages): Cancel puts back what was there when it opened, and asks first when something changed.
  The item box saves with each of its buttons and with the keyboard's Return key.
- Next, and Return, go from one value to the next, and then to the next item, with the keyboard up.
- Every name and value wraps and is never cut off. Everything to tap is at least 44 x 44 pt, with the pencil.
- "Not filled in" is quiet text, not the system's placeholder gray; a real value has the primary color.

### Data
- `SeriesList` has the properties (`ItemProperty`: an id and a name) and the values, by item and property. They are in `listsData`,
  and decode as empty when absent, so earlier series open unchanged.
- Property names are trimmed, not empty, and unique in the category by `nameKey`.
- Values are trimmed, and line breaks become spaces. The spelling typed is kept.
- Renaming or moving a property keeps its values. Archiving puts it away with them (`ArchivedProperty`); Undo, "Bring Back" or adding the name
  again brings back name, place and values.
- Renaming an item moves its values with it. Undo of a deleted item restores them (`RemovedItem`).
- New and pasted items start with nothing filled in.
- Deleting a category deletes its properties. It asks first when the category has items or properties.

## 2. The category sheet (`CategorySheet`)

Category name, Manage Category Properties (the owner's words), Items, Delete Category. The second is one row, which opens the page:
- With properties: their names in order, with commas, all shown and wrapping.
- With none: "Add properties", or "Add age, eye color and more" while every name suggested for people is still offered.
- It is off while the category's name is missing or taken, as Add Item is.

When the category has properties, each item row has a second line: "2 of 3 filled in".

## 3. The Properties page (`PropertiesPage`)

Title "Properties", with Cancel and Save. From top to bottom:

**"Properties of People"**
- The first row is the field "New property" with "Add". The cursor is not put there on opening, so the keyboard doesn't cover the
  suggestions. Return and Add keep the cursor there for the next name. A pasted list adds each name. A problem shows under the field.
- Then a row per property: its name and "3 of 8 filled in". A tap opens its page (section 4).
- Swipe left: Archive, without a question. Press and hold: Move Up, Move Down, Archive. Rows can also be dragged.
- With two or more, "Change Order" opens `PropertyOrderPage`: each property with arrows up and down and three lines to drag. The order is the
  category's, so every item follows it. "Combine Two Properties" is the last row (section 3a).
- Under it: "You can put the unit in the name, such as Height (cm)."

**"Archived"**, when there are any: each with "Bring Back" and "Delete Forever". The second asks first, since the values go too.
A puzzle made before a property was archived still shows its value.

**"Suggestions"**
- Only names, and only for categories with one of the names below (`PropertySuggestions`), without those the category has.
- A tap adds one at the end of the list. "Add All" is in the header.
- Each has an "x" that removes it, and "Remove All Suggestions" is under them when there are several. A removed one isn't
  suggested again in any series, for that kind of category (`RemovedSuggestions`).
- "Bring Back Removed Suggestions" brings them all back.

| Category name is one of | Suggested, in this order |
|---|---|
| people, person, persons, characters, character, suspects, suspect, guests, guest, friends, friend, family, players, player, cast, students, student, children, kids, neighbors, neighbours | Age, Eye color, Hair color, Height, Weight, Left- or right-handed |
| pets, pet, animals, animal, dogs, cats | Kind, Age, Color, Size |
| places, place, rooms, room, locations, location | Kind, Size, Indoors or outdoors |
| things, thing, items, objects, gifts, weapons | Color, Size, Weight, Made of |

A bar at the bottom offers Undo after archiving, Add All and removing suggestions.

### 3a. Combining two (`CombinePropertiesPage`)

For two names of the same thing, as from two photos. Title "Combine", with Cancel and Combine. Nothing changes until Combine.
- "Choose two properties of People that mean the same": every property with a circle. With only two, both are ticked. The others are off once two are.
- "Name to keep": the two names, the first chosen. Under it: "Eyes goes to Archived, with what is filled in for it."
- What only one has is taken over; the same in both, capitals aside, stays. For each item with something different in each: the one,
  the other, or both with a comma. None is chosen to start with, and Combine waits for all.
- With several of those: "Use Eye color for All", "Use Eyes for All" and "Use Both for All".
- Undo, at the bottom of the Properties page, takes them apart again (`PropertyCombination`).

## 4. A property's page (`PropertyPage`)

Title "Property"; the name itself is in the page, where it can wrap.
- The name in a text box, with "Keep Eye color" while what is typed can't be used.
- "Archive Property" right under it, so it isn't below a long list. Then: "Archiving keeps what is filled in. Puzzles you have now still show it."
- "3 of 8 filled in", then a value row for every item, labelled with the item's name.
- No keyboard on opening. While typing, a bar above the keyboard has "Next: Ben".

## 5. The value row (`ValueRow`)

One component for the property's page, the fill box and the item box: a label and a text box, and nothing else.
- They share a line when the label fits in 40 % of the width and the value in one line of the rest (`LabelAndBox`); otherwise the label is
  above, at the left, and the box has the whole width.
- Where a value is only read (`NameAndValue`), it is at the right end of the property's line, or under it from the left when they don't fit.
- The box wraps, with the prompt "Not filled in". It has no button to clear it: that is what the keyboard is for.
- The number keyboard comes up when the name starts with Age, Height, Weight or Year (`usesNumbers`). Any text is accepted either way.
- The row being typed in is brought into view above the keyboard.

## 6. Filling in

**While adding items** (`AddingBox`): once a name was added to a category with properties, "Fill In Properties" is the first row of the list, and each
added name has "0 of 3 filled in" and opens the fill box. Skipping it costs no tap.

**The fill box** (`PropertyFillBox`) goes through the names just added, oldest first, starting at the first with nothing filled in.
- The item's name, then "2 of 8. Next: Ben" or "This is the last."
- A value row per property. The cursor starts in the first that is not filled in.
- Cancel, Next and Save.

**The item box** (`ItemPopup`), with the name, icon and values of one item
- In a category with properties it opens without the keyboard, unless it was opened at one value.
- At the bottom, left to right: Return, left arrow, right arrow. Return goes back, the arrows to the item before and after; each is off when
  there is none. Every one of them saves first. The keyboard's own Return key accepts: it saves, closes the keyboard and stays on the item.
- While typing the box keeps its size and place. The keyboard covers the buttons, and the list scrolls clear of the keyboard.
- What can't be saved, such as a name another item has, says so and stays. Return then asks whether to discard it.
- Without properties there is no list of values, and the cursor is in the name.
- "Delete Item" is in it in the series, not in a puzzle.

## 7. The name page in a puzzle (`NamePage`)

Opened from a name at the grid's edge, or with Find a Name in All Clues. The title is the item's name.

**Properties**, with "Edit Item" beside the heading
- Each row has the property, its value and a pencil. A tap opens the item box at that value.
- They take at most half the room and scroll in it. An archived one shows as "Eye color (archived)", to read only.
- Under them: "Changes stay in this puzzle. These are not clues."

**Clues:** "2 clues mention Ada", then those clues: only the ones whose own words have the name. A puzzle without any says "This puzzle has no clues yet."

When there are no properties to show, a sentence says why (`NameProperties`):

| Case | Words |
|---|---|
| Puzzle in no series, or its series is gone | "This puzzle is not in a series, so its names have no properties." |
| Category has no properties | "People has no properties yet." They are added in the series. |
| Series has no category of that name | "The series Manor has no category called People." |
| Category doesn't have the item | "Ada is not in People in the series Manor." |
| The series can't be read | "The properties couldn't be read." |

## 8. Build date on the home screen

- The first row under the title: "Built Dec 27, 2026 at 2:05 PM", quiet, in the phone's own format. It scrolls away with the list and can't be tapped.
- It is when that build was made, not when it was installed (`BuildTime`, written by the "Write Build Time" build phase). Without a time there is no row.
- Tests and baselines pass in a fixed time.

## 9. Left out on purpose

Suggested values, pasting names with values ("Ada, 34, Brown" can't be told from a list of names), one table to fill in, setting one value for many items at once, property
types and units, photos, copying to another series, using properties in made clues.
