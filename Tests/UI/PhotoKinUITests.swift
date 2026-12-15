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
                    XCTFail("No match in the synthetic library. Visible text: \(app.staticTexts.allElementsBoundByIndex.map(\.label))")
                }
                app.navigationBars.buttons["Explore"].tap()
            }
        }

        app.staticTexts["About"].tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Inspired by Nicu"].exists)
    }
}
