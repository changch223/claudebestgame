import XCTest

/// 今日の事件の途中で別の事件のリンクを開いたとき、確認なしにやり直せないこと
final class LinkLeaveUITests: XCTestCase {
    private func launch(_ link: String = "wholies://d/5") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-UITestInMemory", "YES", "-UITestDate", "2026-12-24",
                               "-UITestScreen", "daily:2026-12-24", "-UITestLink", link]
        app.launch()
        return app
    }

    func testLeavingByLinkAsksFirst() {
        let app = launch()
        let leave = app.buttons["やめて迷宮入りにする"]
        XCTAssertTrue(leave.waitForExistence(timeout: 40))
        XCTAssertTrue(app.staticTexts["デイリー #24"].exists)
        leave.tap()
        XCTAssertTrue(app.staticTexts["デイリー #5"].waitForExistence(timeout: 20))
    }

    /// 「続ける」を選べば、そのまま解き続けられる
    func testKeepPlaying() {
        let app = launch()
        let keep = app.buttons["続ける"]
        XCTAssertTrue(keep.waitForExistence(timeout: 40))
        keep.tap()
        XCTAssertTrue(app.staticTexts["デイリー #24"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["やめて迷宮入りにする"].exists)
    }

    /// 壊れたリンクでは、離れるかを聞かない
    func testBrokenLinkDoesNotForfeit() {
        let app = launch("wholies://c/abc")
        XCTAssertTrue(app.staticTexts["このリンクは開けません"].waitForExistence(timeout: 40))
        XCTAssertFalse(app.buttons["やめて迷宮入りにする"].exists)
        app.buttons["OK"].tap()
        XCTAssertTrue(app.staticTexts["デイリー #24"].exists)
    }
}
