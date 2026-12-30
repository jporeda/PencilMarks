// Tests that the names of saved settings stay as they are, as people's choices are stored under them.

import Foundation
@testable import PencilMarks
import Testing

struct SavedSettingTests {
    private static let id = UUID(uuidString: "0A1B2C3D-0000-4000-8000-00000000000F")!
    /// Written out here on purpose. Never change one to make this test pass: what people chose would be lost.
    private static let names: [(ours: String, stored: String)] = [
        (SavedSetting.appearance, "appearance"),
        (SavedSetting.clueLines, "clueLines"),
        (SavedSetting.openPuzzle, "openPuzzle"),
        (SavedSetting.homeShowsFinished, "showsFinished.home"),
        (SavedSetting.lastSeries, "lastSeriesID"),
        (SavedSetting.slideTipWasShown, "slideTipShown"),
        (SavedSetting.keyboardHeight, "keyboardHeight"),
        (SavedSetting.removedSuggestions, "removedPropertySuggestions"),
        (SavedSetting.markupTools, "markupTools"),
        (SavedSetting.wholeGridShows, "wholeGridShows"),
        (SavedSetting.earlierWholeGridShows, "wholeGridLabels"),
        (SavedSetting.sectionShowsIcons, "sectionShowsIcons"),
        (SavedSetting.sectionShowsTitles, "sectionShowsTitles"),
        (SavedSetting.topNamesAngle, "nameAngleTop"),
        (SavedSetting.sideNamesAngle, "nameAngleSide"),
        (SavedSetting.puzzleSort(series: id), "puzzleSort.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.showsFolders(series: id), "showsFolders.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.openFolders(series: id), "openFolders.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.openFinished(series: id), "openFinished.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.showsFinished(series: id), "showsFinished.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.tagOrder(series: id), "tagOrder.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.tagOrder(series: nil), "tagOrder.all"),
        (SavedSetting.lastPhoto(series: id), "lastPhoto.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.search, "search"),
        (SavedSetting.nameBoxDraft, "nameBoxDraft"),
        (SavedSetting.isSelecting(series: id), "isSelecting.0A1B2C3D-0000-4000-8000-00000000000F"),
        (SavedSetting.ticked(series: id), "ticked.0A1B2C3D-0000-4000-8000-00000000000F"),
    ]

    @Test func everyNameIsWhatPeoplesChoicesAreStoredUnder() {
        for name in Self.names { #expect(name.ours == name.stored) }
    }

    @Test func noTwoSettingsShareAName() {
        #expect(Set(Self.names.map(\.ours)).count == Self.names.count)
    }
}
