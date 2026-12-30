// Walks from the home screen to the privacy policy and its link to the published copy.

import XCTest

@MainActor
final class PrivacyPolicyWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// The App Store asks for this link in the app. It isn't tapped, since it opens the browser.
    func testThePolicyEndsWithALinkToThePublishedCopy() {
        let driver = AppDriver.launch()
        driver.tap("Privacy Policy")
        let link = driver.app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "View on the Web"))
        XCTAssertTrue(link.firstMatch.waitForExistence(timeout: 10), "The policy has no link to the published copy")
        // The policy is several screens long, more than the driver scrolls to reach something.
        for _ in 0..<15 where !link.firstMatch.isHittable { driver.app.swipeUp() }
        XCTAssertTrue(link.firstMatch.isHittable, "The link can't be reached by scrolling")
        driver.tap("Done")
    }
}
