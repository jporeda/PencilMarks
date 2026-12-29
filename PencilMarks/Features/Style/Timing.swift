// How long everything on the screens takes or waits, in one place.

import SwiftUI

/// Every time in the app, in seconds, by the screen and by what the person does there.
///
/// Each number is used in one place, so that changing it changes only what its comment says. Screens take their times
/// from here and write none themselves, which `.swift-layers` checks. A group whose parts move at the same time says
/// so: numbers that differ there make the parts move apart.
///
/// `Animation.default` is the system's own movement. To give one of those a time, replace it with
/// `Animation.easeInOut(duration: 0.3)`, for example.
enum Timing {
    // MARK: The whole grid

    /// Titles, Icons or Names is switched on or off beside the whole grid, also when Name Angles opens or closes.
    /// The grid and the buttons move together: with other numbers they move apart.
    enum WholeGridSwitches {
        /// The grid grows or shrinks to its new size, with its titles, names and icons.
        static let gridMoves = 0.32
        /// The buttons glide to their new places.
        static let buttonsGlide = 0.32
        /// The small map in the empty corner of a large grid goes to its new place.
        static let mapMoves = 0.32
        /// With Reduce Motion: the old grid fades into the new one.
        static let gridFadesInstead = 0.15
        /// With Reduce Motion: the buttons fade in at their new places.
        static let buttonsFadeInstead = 0.2
        /// With Reduce Motion: the small map fades in at its new place.
        static let mapFadesInstead = 0.2
    }

    /// An angle of the names changes without a finger on the slider, as with Best. Under a finger all follows at once.
    /// The grid and the buttons move together: with other numbers they move apart.
    enum AnglesOfNames {
        /// The grid moves to make room for the names, in both views.
        static let gridMoves = 0.32
        /// The whole grid's buttons glide to their new places.
        static let buttonsGlide = 0.32
        /// With Reduce Motion: the buttons fade in at their new places. The grid changes at once.
        static let buttonsFadeInstead = 0.2
        /// The panel with the sliders fades in over the clue, and out.
        static let panelFades = 0.15
    }

    /// A large grid that slides by itself to show something.
    enum WholeGridSlides {
        /// To the square that was just marked, if part of it was out of view.
        static let toMarkedSquare = Animation.default
        /// To the squares that Undo would change.
        static let toUndo = Animation.default
        /// To another section that was opened, by an arrow, by a clue or on the small map.
        static let toOpenedSection = Animation.default
        /// To the open section when it is tapped on the small map after it slid out of view.
        static let backToOpenSection = Animation.default
    }

    // MARK: Zoom

    /// The Zoom button is tapped, and the sections light up to choose one.
    enum ZoomStarts {
        /// The sections light up, on a grid that is all in view.
        static let sectionsLightUp = 0.04
        /// A large grid shrinks until every section is in view.
        static let gridShrinks = 0.18
        /// How long the sections of a large grid wait before they light up. Shorter than the shrinking, they
        /// light up while the grid still moves.
        static let sectionsWaitForGrid = 0.09
        /// The sections of a large grid light up, after that wait.
        static let sectionsLightUpAfterWait = 0.08
        /// The small map of a large grid fades out.
        static let mapFades = 0.32
        /// With Reduce Motion: the old grid fades into the new one.
        static let gridFadesInstead = 0.15
        /// With Reduce Motion: the small map changes.
        static let mapFadesInstead = 0.2
        /// How long a second tap in the same place is taken for a double tap, and does nothing.
        static let doubleTap = 0.35
    }

    /// Zoom waits for a section, and is canceled.
    /// The grid and the sections' color go together: with other numbers they move apart.
    enum ZoomCanceled {
        /// The color of the sections fades out.
        static let sectionsFade = 0.08
        /// A large grid grows back to its size.
        static let gridGrowsBack = 0.32
        /// The small map of a large grid fades in.
        static let mapFades = 0.32
        /// With Reduce Motion: the old grid fades into the new one.
        static let gridFadesInstead = 0.15
        /// With Reduce Motion: the small map changes.
        static let mapFadesInstead = 0.2
        /// How long a second tap in the same place is taken for a double tap, and does nothing.
        static let doubleTap = 0.35
    }

    /// Zoom waits for a section, and the tap hits none: all sections blink twice.
    enum ZoomMissed {
        /// One change from dark to bright or back. A blink is two of them.
        static let halfABlink = 0.17
    }

    /// A section is chosen after Zoom, and the grid grows into it.
    /// All of it is one movement: the whole grid's parts go, the section's come, and the grid moves meanwhile.
    enum ZoomIntoSection {
        /// The grid grows until the section fills the screen.
        static let gridMoves = 0.32
        /// The whole grid's buttons and the sections' color fade out.
        static let wholeGridFades = 0.08
        /// How long the bar with the section's name waits before it comes.
        static let barWaits = 0.128
        /// The bar with the section's name fades in.
        static let barFades = 0.192
        /// How long the Names button waits before it comes.
        static let namesButtonWaits = 0.128
        /// The Names button fades in.
        static let namesButtonFades = 0.192
        /// How long the buttons and arrows under the grid wait before they come.
        static let controlsWait = 0.128
        /// The buttons and arrows under the grid fade in.
        static let controlsFade = 0.192
        /// With Reduce Motion: the whole grid fades into the section.
        static let gridFadesInstead = 0.15
        /// How long a second tap in the same place is taken for a double tap, and marks nothing in the section.
        static let doubleTap = 0.35
    }

    /// The Zoom button of the largest text sizes, which goes to the open section at once.
    /// All of it is one movement: the whole grid's parts go, the section's come, and the grid moves meanwhile.
    enum ZoomWithLargeText {
        /// The grid grows until the section fills the screen.
        static let gridMoves = 0.32
        /// The whole grid's buttons fade out. Also when notes start to be typed on the whole grid.
        static let wholeGridFades = 0.16
        /// How long the bar with the section's name waits before it comes.
        static let barWaits = 0.128
        /// The bar with the section's name fades in.
        static let barFades = 0.192
        /// How long what lies on the section's squares waits before it comes.
        static let squaresWait = 0.128
        /// What lies on the section's squares fades in.
        static let squaresFade = 0.192
        /// How long the buttons and arrows under the grid wait before they come.
        static let controlsWait = 0.128
        /// The buttons and arrows under the grid fade in.
        static let controlsFade = 0.192
        /// With Reduce Motion: the whole grid fades into the section.
        static let gridFadesInstead = 0.15
    }

    /// Zoom Out is tapped, and the section shrinks into its place.
    /// All of it is one movement: the section's parts go, the whole grid's come, and the grid moves meanwhile.
    /// The three that fade out take as long when notes start to be typed beside one section.
    enum ZoomOut {
        /// The section shrinks into its place in the whole grid.
        static let gridMoves = 0.32
        /// The bar with the section's name fades out.
        static let barFades = 0.16
        /// The Names button fades out.
        static let namesButtonFades = 0.16
        /// The buttons and arrows under the grid fade out.
        static let controlsFade = 0.16
        /// How long the whole grid's buttons wait before they come.
        static let wholeGridWaits = 0.128
        /// The whole grid's buttons fade in.
        static let wholeGridFades = 0.192
        /// With Reduce Motion: the section fades into the whole grid.
        static let gridFadesInstead = 0.15
    }

    // MARK: One section

    /// Titles or Names is switched on or off beside one section, also when Name Angles opens or closes.
    enum SectionSwitches {
        /// The grid grows or shrinks to its new size, with its titles and names.
        static let gridMoves = 0.32
        /// With Reduce Motion: the old grid fades into the new one.
        static let gridFadesInstead = 0.15
    }

    /// The squares of one section that is larger than its room slide by themselves.
    enum SectionSlides {
        /// To the square that was just marked, if part of it was out of view.
        static let toMarkedSquare = Animation.default
        /// To the first square that Undo would change.
        static let toUndo = Animation.default
    }

    // MARK: Around the grid

    /// Undo shows what it would change, and waits for its second tap.
    enum Undo {
        /// How long after a tap that cancels Undo a second one in the same place does nothing.
        static let doubleTap = 0.35
    }

    /// The clue box, and the messages over it.
    enum Clues {
        /// A long clue scrolls to its end or back, with the small arrow under it.
        static let scrollsToEndOrBack = Animation.default
        /// How long a check of the marks goes on before its message comes over the clue.
        static let checkMessageWaits = 0.5
        /// How long that message, once there, waits before it shows "Checking" and Cancel.
        static let checkWordsWait = 0.5
        /// How long after those words it adds that this takes longer than usual.
        static let slowCheckWaits = 9.5
        /// How long the message about a check that failed stays.
        static let failedCheckStays = 10.0
    }

    /// Notes are typed, which gives them the grid's room, and then the keyboard goes.
    /// All that comes back does so together: with other numbers the parts come one after the other.
    enum NotesTyped {
        /// How long the bar with the section's name waits before it comes back.
        static let barWaits = 0.128
        /// The bar with the section's name fades in.
        static let barFades = 0.192
        /// How long the Names button waits before it comes back.
        static let namesButtonWaits = 0.128
        /// The Names button fades in.
        static let namesButtonFades = 0.192
        /// How long the buttons and arrows under the grid wait before they come back.
        static let controlsWait = 0.128
        /// The buttons and arrows under the grid fade in.
        static let controlsFade = 0.192
        /// How long the whole grid's buttons wait before they come back.
        static let wholeGridWaits = 0.128
        /// The whole grid's buttons fade in.
        static let wholeGridFades = 0.192
    }

    /// A puzzle opens.
    enum PuzzleOpens {
        /// How long the app waits before it works out the whole grid in advance, so that the first look isn't slowed down.
        static let wholeGridIsPrepared = 0.6
    }

    // MARK: Pages over the puzzle

    /// Hints and checks on the Help page.
    enum Help {
        /// How long a hint or a check goes on before the page says so, with Cancel.
        static let waitingShows = 0.5
        /// How long it goes on, from its start, before the page says that it takes longer than usual.
        static let slowShows = 10.0
    }

    /// All Clues.
    enum AllClues {
        /// The list scrolls to a clue that was just typed.
        static let scrollsToNewClue = Animation.default
    }

    // MARK: Search

    /// The Search page.
    enum Search {
        /// How long after the last letter the search starts.
        static let typingPause = 0.15
        /// How long a search goes on before the page shows that it is running.
        static let searchingShows = 0.5
    }

    // MARK: A series and its categories

    /// The page of a series.
    enum Series {
        /// A folder opens or closes.
        static let folderOpens = Animation.default
        /// The list of finished puzzles opens or closes.
        static let finishedOpens = Animation.default
        /// Select is tapped, and the circles to tick come.
        static let selectingStarts = Animation.default
        /// How long the page waits before it scrolls to a folder that was made, moved to or asked for: its row must be there.
        static let scrollToFolderWaits = 0.15
        /// The page scrolls to that folder.
        static let scrollsToFolder = Animation.default
        /// How long after a picture that couldn't be read the box for a new category comes: the sheet must be gone.
        static let newCategoryWaits = 0.6
        /// How long after the question about deleting a category a problem with it shows: the question must be gone.
        static let deleteProblemWaits = 0.5
    }

    /// The sheet of a category, with its items.
    enum Category {
        /// How long after a picture that couldn't be read the box to type items comes: the sheet must be gone.
        static let typingItemsWaits = 0.6
        /// How long a name's field may take to clear on a busy phone after Return, before what is in it counts as typed.
        static let fieldClears = 1.0
    }

    /// Values of properties.
    enum Properties {
        /// The page of a property scrolls to the value that is typed next.
        static let scrollsToValue = Animation.default
        /// How long the box with an item's values waits before it scrolls to the one being typed: the keyboard must be there.
        static let itemRowWaits = 0.35
        /// The box with an item's values scrolls to that one.
        static let scrollsToItemRow = Animation.default
        /// How long the box that fills in one property waits before it scrolls: the keyboard must be there.
        static let fillRowWaits = 0.35
        /// The box that fills in one property scrolls to the value being typed.
        static let scrollsToFillRow = Animation.default
    }

    // MARK: Moving, archiving and deleting

    /// What follows when puzzles, folders or series are moved, archived or deleted.
    enum Organize {
        /// How long a list keeps its place after a change before it takes away the room it no longer needs.
        static let listKeepsRoom = 0.7
        /// How long after the Undo bar comes VoiceOver goes to it: a menu that is closing would take it away again.
        static let undoBarIsRead = 0.6
        /// How long after the question about deleting a problem shows: the question must be gone.
        static let deleteProblemWaits = 0.5
    }

    // MARK: The photos of a series

    enum Photos {
        /// How long until a picture that iCloud had not brought yet is looked for again.
        static let looksAgain = 5.0
        /// The row of small photos slides to the one that shows.
        static let stripFollows = Animation.easeOut(duration: 0.2)
        /// How long after a new photo comes VoiceOver goes to it: the camera must be gone.
        static let newIsRead = 0.8
    }

    // MARK: Boxes that ask to wait

    /// The box that covers the screen during a large job. Each job has a wait before the box, so that a short one shows
    /// none. Where the job itself holds the screen still, its start waits a little longer than the box.
    enum Waiting {
        /// How long "Undoing…" waits before it shows.
        static let undoingShows = 0.3
        /// How long the undoing of many changes waits before it starts. Longer than the box waits.
        static let undoingStarts = 0.4
        /// How long "Undoing…" stays at least, so that it doesn't flash.
        static let undoingStays = 0.4
        /// How long "Deleting…" waits before it shows.
        static let deletingShows = 0.3
        /// How long the deleting of many puzzles waits before it starts. Longer than the box waits.
        static let deletingStarts = 0.4
        /// How long "Deleting…" stays at least, so that it doesn't flash.
        static let deletingStays = 0.4
        /// How long "Importing" waits before it shows.
        static let importingShows = 0.3
        /// How long the saving of a large import waits before it starts. Longer than the box waits.
        static let importingStarts = 0.4
        /// How long "Making the files" waits before it shows.
        static let exportingShows = 0.3
        /// How long the box of the guided import waits before it shows.
        static let guidedImportShows = 0.3
        /// How long "Taking the photo" and "Cropping the photo" wait before they show.
        static let pagePhotoShows = 0.5
        /// How long "Opening the photo" and "Saving the markup" wait before they show.
        static let markupShows = 0.4
    }

    // MARK: The guided import

    enum GuidedImporting {
        /// How long after Use All a second tap is taken for a double tap, and takes nothing out again.
        static let doubleTap = 0.35
    }
}
