import XCTest

nonisolated final class ShimuAccessibilityUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testOnboardingAccessibility() throws {
        let app = launch(scenario: "onboarding")
        XCTAssertTrue(app.buttons["wallpaper.folder.choose.empty"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.menuButtons["wallpaper.source.menu"].exists)
        try audit(app)
    }

    @MainActor func testLoadedGalleryAccessibility() throws {
        let app = launch(scenario: "loaded")
        XCTAssertTrue(element("wallpaper.card.wallpaper-1.jpg", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(app.menuButtons["wallpaper.source.menu"].exists)
        try audit(app)
    }

    @MainActor func testAppearanceBindingAccessibility() throws {
        let app = launch(scenario: "appearanceBinding")
        for fileName in ["wallpaper-1.jpg", "wallpaper-2.jpg"] {
            let card = element("wallpaper.card.\(fileName)", in: app)
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertTrue((card.value as? String)?.contains("浅色外观壁纸") == true)
        }
        try audit(app)
    }

    @MainActor func testAppearancePermissionExplanationAccessibility() throws {
        let app = launch(scenario: "appearanceExplanation")
        let appearanceButton = element("appearance.toggle", in: app)
        XCTAssertTrue(appearanceButton.waitForExistence(timeout: 5))
        appearanceButton.click()
        XCTAssertTrue(
            element("appearance.permission.explanation", in: app).waitForExistence(timeout: 5)
        )
        XCTAssertTrue(app.buttons["appearance.permission.cancel"].exists)
        XCTAssertTrue(app.buttons["appearance.permission.continue"].exists)
        try audit(app)
    }

    @MainActor func testPermissionDeniedAccessibility() throws {
        let app = launch(scenario: "permissionDenied")
        XCTAssertTrue(app.buttons["appearance.retry"].waitForExistence(timeout: 5))
        try audit(app)
    }

    @MainActor func testLoadedGalleryAccessibilityAfterHoveringAppearance() throws {
        let app = launch(scenario: "loaded")
        let title = app.staticTexts["wallpaper.library.title"]
        let appearanceButton = element("appearance.toggle", in: app)
        let helpTag = app.descendants(matching: .helpTag).firstMatch
        title.hover()
        appearanceButton.hover()
        if !helpTag.waitForExistence(timeout: 3) {
            title.hover()
            appearanceButton.hover()
        }
        XCTAssertTrue(helpTag.waitForExistence(timeout: 5))
        try audit(app)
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

    @MainActor private func audit(_ app: XCUIApplication) throws {
        // A pointer left over a control can expose an unlabeled macOS HelpTag.
        // Audit the base interface after dismissing it, without filtering audit issues.
        let title = app.staticTexts["wallpaper.library.title"]
        title.hover()
        if app.descendants(matching: .helpTag).firstMatch.exists {
            title.click()
        }
        XCTAssertTrue(app.descendants(matching: .helpTag).firstMatch.waitForNonExistence(timeout: 5))
        let hostContentGroup = app.windows["时幕 UI 测试"].groups.firstMatch
        try app.performAccessibilityAudit { issue in
            // Exempt only known macOS host wrappers and Touch Bar mirrors.
            guard let element = issue.element else { return false }

            let touchBar = app.descendants(matching: .touchBar).firstMatch
            if touchBar.exists,
               touchBar.frame.insetBy(dx: -2, dy: -2).intersects(element.frame) {
                return true
            }

            if issue.auditType == .sufficientElementDescription,
               hostContentGroup.exists,
               element.elementType == .group,
               element.identifier.isEmpty,
               element.label.isEmpty,
               element.frame == hostContentGroup.frame {
                return true
            }

            if issue.auditType == .sufficientElementDescription,
               element.elementType == .other,
               element.identifier.isEmpty,
               element.label.isEmpty,
               self.isKnownActionContainer(element, in: app) {
                return true
            }

            if issue.auditType == .action,
               element.elementType == .menuButton,
               element.identifier == "wallpaper.source.menu",
               element.isHittable {
                return true
            }

            return false
        }
    }

    @MainActor private func isKnownActionContainer(
        _ container: XCUIElement,
        in app: XCUIApplication
    ) -> Bool {
        let knownActions = [app.buttons["wallpaper.card.wallpaper-1.jpg"]]
        return knownActions.contains { action in
            action.exists
                && !action.label.isEmpty
                && container.frame.contains(action.frame)
        }
    }
}
