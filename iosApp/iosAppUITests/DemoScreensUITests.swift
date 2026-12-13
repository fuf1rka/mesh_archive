import XCTest

/// The simulator uses the repository's built-in demo. Never use a real school account here.
final class DemoScreensUITests: XCTestCase {
    private func snap(_ name: String) {
        let photo = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        photo.name = name
        photo.lifetime = .keepAlways
        add(photo)
    }

    private func tap(_ key: String, _ app: XCUIApplication) throws {
        let element = app.buttons[key].firstMatch
        guard element.waitForExistence(timeout: 12), element.isHittable else {
            snap("missing-" + key)
            XCTFail("Не найдена кнопка \(key)")
            throw NSError(domain: "archivemesh.ui", code: 1)
        }
        element.tap()
    }

    func testDemoModeScreens() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["diary.demo"].waitForExistence(timeout: 30))
        snap("00-login")
        try tap("diary.demo", app)
        XCTAssertTrue(app.buttons["lesson.0"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["balance"].exists)
        XCTAssertTrue(app.buttons["recent"].exists)
        snap("01-schedule")
        try tap("Следующая неделя", app)
        XCTAssertFalse(app.buttons["lesson.0"].exists)
        snap("02-empty-week")
        try tap("Сегодня", app)
        XCTAssertTrue(app.buttons["lesson.0"].waitForExistence(timeout: 4))
        try tap("recent", app)
        XCTAssertTrue(app.segmentedControls.firstMatch.waitForExistence(timeout: 5))
        snap("03-recent")
        try tap("tab.HOMEWORK", app)
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 5))
        snap("04-homework")
        try tap("tab.DASHBOARD", app)
        XCTAssertTrue(app.buttons["Питание и баланс"].waitForExistence(timeout: 5))
        snap("05-directory")
        app.swipeUp()
        snap("06-directory-scrolled")
        try tap("tab.SCHEDULE", app)
        XCTAssertTrue(app.buttons["lesson.0"].waitForExistence(timeout: 5))
        try tap("Обои", app)
        XCTAssertTrue(app.buttons["Выбрать фото"].waitForExistence(timeout: 5))
        snap("07-wallpaper")
        try tap("Отмена", app)
        try tap("lesson.0", app)
        XCTAssertTrue(app.buttons["lesson.materials"].waitForExistence(timeout: 10))
        snap("08-lesson")
        try tap("Назад", app)
        XCTAssertTrue(app.buttons["lesson.0"].waitForExistence(timeout: 5))
    }
}
