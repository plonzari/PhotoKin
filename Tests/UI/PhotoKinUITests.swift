import XCTest

final class PhotoKinUITests: XCTestCase {
    @MainActor
    func testColdLaunchTabsAndAbout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--sample-library"]
        app.launch()

        XCTAssertTrue(app.navigationBars["Clean"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Inspired by Nicu"].exists)

        for tab in ["Subjects", "Aesthetics", "Explore", "Settings"] {
            let button = app.tabBars.buttons[tab]
            XCTAssertTrue(button.exists, "Missing tab: \(tab)")
            button.tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))

            if tab == "Explore" {
                let sample = app.buttons["Mountain illustration"]
                XCTAssertTrue(sample.waitForExistence(timeout: 5))
                sample.tap()
                XCTAssertTrue(app.navigationBars["Similar Photos"].waitForExistence(timeout: 5))
                let slider = app.sliders.firstMatch
                XCTAssertTrue(slider.exists)
                let initialValue = slider.value as? String
                slider.adjust(toNormalizedSliderPosition: 0.70)
                XCTAssertNotEqual(slider.value as? String, initialValue)
                let match = app.descendants(matching: .any)["similar-photo-result-Mountain illustration copy"].firstMatch
                if !match.waitForExistence(timeout: 20) {
                    XCTFail("Synthetic match missing")
                }
                match.tap()
                XCTAssertTrue(app.navigationBars["Photo"].waitForExistence(timeout: 5))
                let removal = app.buttons["review-match"].firstMatch
                if !removal.exists { app.buttons["More"].firstMatch.tap() }
                XCTAssertTrue(removal.waitForExistence(timeout: 5))
                removal.tap()
                let toggle = app.switches["Select for removal"].firstMatch
                XCTAssertTrue(toggle.waitForExistence(timeout: 5))
                XCTAssertEqual(toggle.value as? String, "0")
                let delete = app.buttons["Delete selected (0)"].firstMatch
                if !delete.exists { app.swipeUp() }
                XCTAssertTrue(delete.waitForExistence(timeout: 5))
                XCTAssertFalse(delete.isEnabled)
            }
        }

        app.staticTexts["About"].tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Inspired by Nicu"].exists)
    }
}
