# Photos of a series

Pages to have at hand while solving, such as the story or the list of guests. They belong to the series. Letters name the screens of the mockup. iPhone, standard text size; only `PageColor` and `Corner`; buttons at least 44 pt.

## 1. Rules and data

- One shutter, one crop, one photo, with `PageCameraScreen` and `CropPage` as they are. The plain cropped picture is kept, not the one filtered for reading text. Pages photographed for an import aren't kept.
- In the order taken. No reordering, selecting, searching, or choosing from the library.
- Names are optional, may repeat, and wrap, never cut. Without one a photo is "Photo 2", by its place.
- A photo has an id, series id, name, date taken and JPEG; sort by date, then id. Saved at Accept, synced with the series. On this device: the photo last looked at, per series; its zoom only while the puzzle is open.

## 2. Series page (A to C)

A second row in the card of `SeriesCategoriesLink`, always 64 pt high: "Photos" over "6 photos", "1 photo" or "None yet" (`quietText`); the 2 newest, 33 x 44; an arrow. The row opens All Photos. It has no Take Photo (the owner): that is on the photos' own pages. During setup and without puzzles it is a card under the categories. While puzzles are selected it is off, at 0.4.

## 3. All Photos (D to G, J; from a puzzle S, T)

- Title "Photos", the series' name under it (13 pt, wraps).
- Two columns, 8 apart, rows 14 apart. The top of each page, 150 high, `Corner.field`; its number at the bottom left (13 pt on `card`); its name under it, 15 pt. A tap opens it at its usual size.
- Fixed at the bottom: "Take Photo" (solid). From a puzzle, two equal buttons: "Back to All Clues" (card), "Take Photo".
- Scrolling stops with a row right under the header, with room for that at the end, so no name is half hidden. Coming back from a photo, that one is in view.
- None: `EmptyMessage`, "No photos yet", "Photograph the pages you want at hand, such as the story or the list of guests. You can see them in every puzzle of Manor."

## 4. Taking a photo (H to K)

- Accept closes the camera and leads to All Photos, wherever it began, with the new photo in view and a 3 pt `link` line around it until the next tap. Back from there is the series page, or All Clues from a puzzle. The exceptions are Take Photo and Take Again on an open photo (section 5).
- Cancel goes back to where the camera was opened. Retake goes back to the camera.
- Camera off, shown in place of the camera: "The camera is off for Pencil Marks", "To take photos, open Settings and turn on Camera. You can still look at the photos you have." (last sentence only with photos), "Not Now", "Open Settings". Blocked: "The camera is blocked on this device, for example by Screen Time.", "OK".
- Not saved: "The photo couldn't be saved." The crop stays, to accept again.

## 5. One photo (L to P; from a puzzle R)

From the top:
1. "1 of 6" and "..."; from a puzzle also "All Photos" (card).
2. The name with a pencil, or "Add a Name"; both open the name box. Under it three card buttons of one width, 44 high: "Take Photo", "Markup", "Zoom" ("Zoom Out" while enlarged). After Accept the new photo shows here.
3. The whole photo, in the height that is left.
4. All photos in a sliding row, 42 x 56, 48 x 64 to tap; a `link` line around the current one.
5. Previous, the way back, next, as `CategorySteps`; the arrows go round, and are off with one photo. The way back is "Back to All Photos" from the series page (as the bar's arrow), "Back to All Clues" from a puzzle.

- Zoom doubles from the top left. Pinch: 1 to 5 times. A double tap zooms at the finger, and back. A drag moves an enlarged photo; at its usual size a sideways swipe goes to the next.
- "...": "Remove Markup" (only with markup), line, "Take Again" ("Replaces this photo"), line, "Delete Photo" (`problem`).
- **Markup:** draws on the photo, over the whole screen: Cancel, Undo, Redo, Done, "Draw with one finger. Move and zoom with two.", the page, the system's tools. The page is light in dark mode too. Saved at Done; Cancel asks "Throw away what you drew?" when something changed. The strokes are kept, so they can be erased or added to later. "Remove Markup" asks first and brings back the photo as it was taken. Every place shows the photo with its markup.
- **Take Again** drops the markup.
- **Take Again:** at Accept the new picture takes the old one's place and name, and this page shows it. Until then the old one stays.
- **Name:** `NameBox`, "Name This Photo" or "Rename Photo", field "Photo name", "Leave it empty for no name.", Cancel, Save (on when empty too).
- **Delete:** a question, no Undo. "Delete “The Guest List”?" or "Delete photo 2?", "This deletes the photo from the series Manor. You can't undo this.", "Delete Forever", "Cancel". Then the next photo shows, after the last one the first; with none left, All Photos.

## 6. From All Clues (Q to U)

- "..." in three groups: "Series Photos" (under it "6 photos kept in the series", "No photos yet" or "This puzzle is not in a series"); Type Clues, Paste Clues, "Import or Take Photo" ("Reads the clues on a page"); Type Statements, "Import Statements" ("Reads the statements on a page"). The words "Import or Take Photo" are the owner's; the line under them tells it from Series Photos.
- It opens the photo last looked at, with its zoom, or the first; without photos, All Photos.
- The pages lie over All Clues, as `NamePage` does, so the list stays where it was.
- No series: "This puzzle is not in a series", "Photos are kept in a series. You can see them in all its puzzles.", "Add to a Series" (soft, `PuzzleSeriesSheet`), "Back to All Clues" (solid). Once one is chosen, its photos show.

## 7. Other states

- **Archived series:** look, name, delete. No Take Photo or Take Again.
- **Series from a newer version:** `SeriesLockLine` on top; only looking works, the rest is off.
- **Picture not here yet, or unreadable:** a `card` tile with a photo symbol; "This photo isn't on this iPhone yet." or "This photo can't be shown."
- **Deleted on another device while open:** the next photo shows; without the series, the pages close.

## 8. Archiving and deleting

- Archiving a series and bringing it back keep its photos. Moving or deleting a puzzle changes none.
- Deleting a series deletes them, and `DeleteQuestion` counts them last: "..., its 3 categories and its 6 photos." For several things: "Their 6 photos go too." Nothing is said with none.
- Exports have no photos. `PrivacyPolicy.md` and its published copy must say, before release, that photos taken in a series are kept, also in the person's iCloud and backups, until they or the series are deleted.

## 9. VoiceOver

- "Photos, 6 photos"; "Take Photo"; "The Guest List, photo 1 of 6". After Accept, "Photo 7 added", with focus on it. After deleting, "Deleted The Guest List".
- An open photo is an image with the actions Next Photo, Previous Photo, Zoom, Take Again, Delete Photo. The sliding row is hidden. Arrows: "Previous Photo", "Next Photo", with the name as value. Escape is the way back.
- All Clues' "..." is "More", no longer "Add Clues or Statements".

## 10. To test

Names of 20 letters, also as one word, are whole everywhere. Two quick taps on Take Photo or Accept make one photo. All Clues keeps its scroll position. Cancel in Take Again keeps the old photo. 30 photos scroll smoothly (small pictures, not whole JPEGs).
