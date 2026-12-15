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
                XCTAssertTrue(app.sliders.firstMatch.exists)
                app.navigationBars.buttons["Explore"].tap()
            }
        }

        app.staticTexts["About"].tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Inspired by Nicu"].exists)
    }
}
