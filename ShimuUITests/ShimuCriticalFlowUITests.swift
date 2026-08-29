import XCTest

nonisolated final class ShimuCriticalFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testAppearancePermissionExplanationFlow() {
        let app = XCUIApplication()
        app.launchEnvironment["SHIMU_UI_TEST_SCENARIO"] = "appearanceExplanation"
        app.launch()
        XCTAssertTrue(element("shimu.root", in: app).waitForExistence(timeout: 5))

        let darkButton = element("appearance.dark", in: app)
        XCTAssertTrue(darkButton.waitForExistence(timeout: 5))
        darkButton.click()

        let explanation = element("appearance.permission.explanation", in: app)
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appearance.permission.cancel"].exists)
        XCTAssertTrue(app.buttons["appearance.permission.continue"].exists)
        assertNotSelected(darkButton)

        app.buttons["appearance.permission.cancel"].click()
        XCTAssertTrue(explanation.waitForNonExistence(timeout: 5))
        assertNotSelected(darkButton)

        darkButton.click()
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        app.buttons["appearance.permission.continue"].click()
        XCTAssertTrue(explanation.waitForNonExistence(timeout: 5))
        assertSelected(darkButton)

        let lightButton = element("appearance.light", in: app)
        lightButton.click()
        assertSelected(lightButton)
        XCTAssertFalse(explanation.exists)
    }

    @MainActor func testSwitchesBetweenWallpaperAndSceneSections() {
        let app = launch(scenario: "loaded")
        let wallpaperCard = app.buttons["wallpaper.card.wallpaper-1.jpg"]
        let sceneCard = app.buttons["scene.card.00000000-0000-0000-0000-000000000001"]
        let sourceMenu = app.menuButtons["wallpaper.source.menu"]

        assertSelected(element("menubar.section.wallpapers", in: app))
        XCTAssertTrue(wallpaperCard.waitForExistence(timeout: 5))
        XCTAssertTrue(sourceMenu.waitForExistence(timeout: 5))
        XCTAssertFalse(sceneCard.exists)

        element("menubar.section.scenes", in: app).click()
        XCTAssertTrue(sceneCard.waitForExistence(timeout: 5))
        XCTAssertTrue(sourceMenu.exists)
        XCTAssertFalse(wallpaperCard.exists)

        element("menubar.section.wallpapers", in: app).click()
        XCTAssertTrue(wallpaperCard.waitForExistence(timeout: 5))
        XCTAssertTrue(sourceMenu.exists)
        XCTAssertFalse(sceneCard.exists)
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

    @MainActor func testEmptySceneSectionReturnsToWallpaperLibrary() {
        let app = launch(scenario: "onboarding")

        element("menubar.section.scenes", in: app).click()
        let openWallpapersButton = app.buttons["scene.empty.open-wallpapers"]
        XCTAssertTrue(openWallpapersButton.waitForExistence(timeout: 5))

        openWallpapersButton.click()
        XCTAssertTrue(
            app.buttons["wallpaper.folder.choose.empty"].waitForExistence(timeout: 5)
        )
        assertSelected(element("menubar.section.wallpapers", in: app))
    }

    @MainActor func testAppearanceCreateApplyEditAndDeleteFlow() {
        let app = XCUIApplication()
        app.launchEnvironment["SHIMU_UI_TEST_SCENARIO"] = "loaded"
        app.launch()
        XCTAssertTrue(element("shimu.root", in: app).waitForExistence(timeout: 5))

        let darkButton = element("appearance.dark", in: app)
        XCTAssertTrue(darkButton.waitForExistence(timeout: 5))
        darkButton.click()
        assertSelected(darkButton)

        let wallpaperButton = app.buttons["wallpaper.card.wallpaper-1.jpg"]
        XCTAssertTrue(wallpaperButton.waitForExistence(timeout: 5))
        wallpaperButton.click()
        XCTAssertTrue(wallpaperButton.isSelected)

        let createButton = app.buttons["wallpaper.scene.create.wallpaper-1.jpg"]
        XCTAssertTrue(createButton.waitForExistence(timeout: 5))
        createButton.click()

        let nameField = app.textFields["scene.editor.name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        XCTAssertEqual(nameField.value as? String, "wallpaper-1")
        app.buttons["scene.editor.save"].click()

        element("menubar.section.scenes", in: app).click()
        XCTAssertTrue(app.buttons["wallpaper-1"].waitForExistence(timeout: 5))
        app.buttons["wallpaper-1"].click()

        let knownSceneID = "00000000-0000-0000-0000-000000000001"
        let sceneMenu = app.menuButtons["scene.menu.\(knownSceneID)"]
        XCTAssertTrue(sceneMenu.waitForExistence(timeout: 5))
        sceneMenu.click()
        app.menuItems["编辑组合"].click()
        XCTAssertTrue(app.textFields["scene.editor.name"].waitForExistence(timeout: 5))
        app.buttons["scene.editor.cancel"].click()

        sceneMenu.click()
        app.menuItems["删除组合"].click()
        let deleteButton = app.sheets.firstMatch.buttons["删除“工作”"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 5))
        deleteButton.click()
        XCTAssertFalse(app.buttons["scene.card.\(knownSceneID)"].exists)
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

    @MainActor private func assertSelected(
        _ element: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(String(describing: element.value ?? ""), "1", file: file, line: line)
    }

    @MainActor private func assertNotSelected(
        _ element: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(String(describing: element.value ?? ""), "0", file: file, line: line)
    }
}
