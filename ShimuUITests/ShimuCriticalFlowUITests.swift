import XCTest

nonisolated final class ShimuCriticalFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testAppearancePermissionExplanationFlow() {
        let app = launch(scenario: "appearanceExplanation")
        let appearanceButton = element("appearance.toggle", in: app)
        assertValue("浅色模式", on: appearanceButton)
        appearanceButton.click()

        let explanation = element("appearance.permission.explanation", in: app)
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appearance.permission.cancel"].exists)
        XCTAssertTrue(app.buttons["appearance.permission.continue"].exists)
        assertValue("浅色模式", on: appearanceButton)

        app.buttons["appearance.permission.cancel"].click()
        XCTAssertTrue(explanation.waitForNonExistence(timeout: 5))
        assertValue("浅色模式", on: appearanceButton)

        appearanceButton.click()
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        app.buttons["appearance.permission.continue"].click()
        XCTAssertTrue(explanation.waitForNonExistence(timeout: 5))
        assertValue("深色模式", on: appearanceButton)

        appearanceButton.click()
        assertValue("浅色模式", on: appearanceButton)
        XCTAssertFalse(explanation.exists)
    }

    @MainActor func testOpensWallpaperLibraryWithoutSceneControls() {
        let app = launch(scenario: "loaded")
        let wallpaperCard = app.buttons["wallpaper.card.wallpaper-1.jpg"]
        let sourceMenu = app.menuButtons["wallpaper.source.menu"]

        XCTAssertTrue(app.staticTexts["wallpaper.library.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(wallpaperCard.waitForExistence(timeout: 5))
        XCTAssertTrue(sourceMenu.isHittable)
        XCTAssertTrue(app.buttons["wallpaper.library.refresh"].isHittable)
        XCTAssertFalse(element("menubar.section.picker", in: app).exists)
        XCTAssertFalse(element("menubar.section.scenes", in: app).exists)
        XCTAssertFalse(app.buttons["wallpaper.scene.create.wallpaper-1.jpg"].exists)

        wallpaperCard.hover()
        XCTAssertFalse(app.buttons["wallpaper.scene.create.wallpaper-1.jpg"].exists)

        sourceMenu.click()
        XCTAssertTrue(app.menuItems["选择壁纸文件夹"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.menuItems["选择单张图片"].exists)
        app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor func testWallpaperCardUsesSixteenByNineFrame() {
        let app = launch(scenario: "loaded")
        let wallpaperCard = app.buttons["wallpaper.card.wallpaper-1.jpg"]
        XCTAssertTrue(wallpaperCard.waitForExistence(timeout: 5))

        let expectedAspectRatio = CGFloat(16.0 / 9.0)
        let actualAspectRatio = wallpaperCard.frame.width / wallpaperCard.frame.height
        XCTAssertEqual(actualAspectRatio, expectedAspectRatio, accuracy: 0.05)
    }

    @MainActor func testQuitTerminatesApplication() {
        let app = launch(scenario: "loaded")
        let quitButton = element("app.quit", in: app)

        XCTAssertTrue(quitButton.waitForExistence(timeout: 5))
        quitButton.click()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
    }

    @MainActor func testOnboardingOpensWallpaperLibraryDirectly() {
        let app = launch(scenario: "onboarding")

        XCTAssertTrue(app.staticTexts["wallpaper.library.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["wallpaper.folder.choose.empty"].isHittable)
        XCTAssertTrue(app.menuButtons["wallpaper.source.menu"].isHittable)
        XCTAssertFalse(app.buttons["wallpaper.library.refresh"].isEnabled)
        XCTAssertFalse(element("menubar.section.picker", in: app).exists)
    }

    @MainActor func testAppliesWallpaperAndAppearanceIndependently() {
        let app = launch(scenario: "loaded")
        let appearanceButton = element("appearance.toggle", in: app)
        assertValue("浅色模式", on: appearanceButton)
        appearanceButton.click()
        assertValue("深色模式", on: appearanceButton)

        let wallpaperButton = app.buttons["wallpaper.card.wallpaper-1.jpg"]
        XCTAssertTrue(wallpaperButton.waitForExistence(timeout: 5))
        wallpaperButton.click()
        let selection = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "selected == true"),
            object: wallpaperButton
        )
        XCTAssertEqual(XCTWaiter.wait(for: [selection], timeout: 5), .completed)
        assertValue("深色模式", on: appearanceButton)

        appearanceButton.click()
        assertValue("浅色模式", on: appearanceButton)
        XCTAssertTrue(wallpaperButton.isSelected)
    }

    @MainActor private func launch(scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SHIMU_UI_TEST_SCENARIO"] = scenario
        app.launch()
        XCTAssertTrue(element("shimu.root", in: app).waitForExistence(timeout: 5))
        return app
    }

    @MainActor private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    @MainActor private func assertValue(
        _ value: String,
        on element: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", value),
            object: element
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [expectation], timeout: 5),
            .completed,
            file: file,
            line: line
        )
    }
}
