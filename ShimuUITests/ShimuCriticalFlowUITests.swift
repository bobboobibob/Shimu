import XCTest

nonisolated final class ShimuCriticalFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testAppearancePermissionExplanationFlow() {
        let app = XCUIApplication()
        app.launchEnvironment["SHIMU_UI_TEST_SCENARIO"] = "appearanceExplanation"
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["shimu.root"].waitForExistence(timeout: 5))

        let darkButton = app.buttons["appearance.dark"]
        XCTAssertTrue(darkButton.waitForExistence(timeout: 5))
        darkButton.click()

        let explanation = app.descendants(matching: .any)["appearance.permission.explanation"]
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appearance.permission.cancel"].exists)
        XCTAssertTrue(app.buttons["appearance.permission.continue"].exists)
        XCTAssertFalse(darkButton.isSelected)

        app.buttons["appearance.permission.cancel"].click()
        XCTAssertTrue(explanation.waitForNonExistence(timeout: 5))
        XCTAssertFalse(darkButton.isSelected)

        darkButton.click()
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        app.buttons["appearance.permission.continue"].click()
        XCTAssertTrue(explanation.waitForNonExistence(timeout: 5))
        XCTAssertTrue(darkButton.isSelected)

        let lightButton = app.buttons["appearance.light"]
        lightButton.click()
        XCTAssertTrue(lightButton.isSelected)
        XCTAssertFalse(explanation.exists)
    }

    @MainActor func testAppearanceCreateApplyEditAndDeleteFlow() {
        let app = XCUIApplication()
        app.launchEnvironment["SHIMU_UI_TEST_SCENARIO"] = "loaded"
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["shimu.root"].waitForExistence(timeout: 5))

        let darkButton = app.buttons["appearance.dark"]
        XCTAssertTrue(darkButton.waitForExistence(timeout: 5))
        darkButton.click()
        XCTAssertTrue(darkButton.isSelected)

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
}
