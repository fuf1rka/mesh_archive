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
        XCTAssertTrue(app.buttons["lesson.0"].label.contains("№ 244"))
        snap("01-schedule")
        try tap("Следующая неделя", app)
        XCTAssertFalse(app.buttons["lesson.0"].exists)
        snap("02-empty-week")
        try tap("Сегодня", app)
        XCTAssertTrue(app.buttons["lesson.0"].waitForExistence(timeout: 4))
        try tap("recent", app)
        XCTAssertTrue(app.segmentedControls["marks.mode"].waitForExistence(timeout: 5))
        snap("03-recent")
        try tap("mark.row", app)
        XCTAssertTrue(app.staticTexts["Оценка"].waitForExistence(timeout: 5))
        snap("03-mark")
        try tap("Назад", app)
        try tap("tab.HOMEWORK", app)
        let filters = app.segmentedControls["homework.filter"]
        XCTAssertTrue(filters.waitForExistence(timeout: 5))
        snap("04-homework")
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "assignment.")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        XCTAssertTrue(app.staticTexts["Домашнее задание"].waitForExistence(timeout: 5))
        snap("04-assignment")
        try tap("Назад", app)
        filters.buttons["ЦДЗ"].tap()
        snap("04-digital")
        try tap("tab.DASHBOARD", app)
        XCTAssertTrue(app.buttons["Питание и баланс"].waitForExistence(timeout: 5))
        snap("05-directory")
        try tap("Питание и баланс", app)
        XCTAssertTrue(app.staticTexts["Питание и баланс"].waitForExistence(timeout: 5))
        snap("05-meals")
        try tap("Назад", app)
        app.swipeUp()
        snap("06-directory-scrolled")
        try tap("tab.SCHEDULE", app)
        XCTAssertTrue(app.buttons["lesson.0"].waitForExistence(timeout: 5))
        try tap("lesson.0", app)
        XCTAssertTrue(app.buttons["Назад"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Домашнее задание"].waitForExistence(timeout: 5))
        snap("07-lesson")
        try tap("Назад", app)
        XCTAssertTrue(app.buttons["lesson.0"].waitForExistence(timeout: 5))
        try tap("Обои", app)
        XCTAssertTrue(app.buttons["Выбрать фото"].waitForExistence(timeout: 5))
        snap("08-wallpaper")
    }
}
