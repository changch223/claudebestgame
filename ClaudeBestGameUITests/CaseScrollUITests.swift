import XCTest

/// 事件画面で、カードの上からでもスクロールでき、長押しドラッグでも結べること
final class CaseScrollUITests: XCTestCase {
    private func launch(_ id: String, size: String = "L") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestInMemory", "YES", "-AppleLanguages", "(ja)", "-UITestDate", "2026-12-24", "-UITestUnlockAll", "YES",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)", "-UITestScreen", "case:\(id)"]
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// カードの上（画面の中央）から 6 回動かし、毎回動くこと
    private func checkScroll(_ id: String, _ probe: String, size: String = "L") {
        let app = launch(id, size: size)
        let t = element(app, probe)
        XCTAssertTrue(t.waitForExistence(timeout: 30))
        let origin = app.coordinate(withNormalizedOffset: .zero)
        for round in 0..<3 {
            for (from, to) in [(650.0, 450.0), (450.0, 650.0)] {
                let before = t.frame.midY
                origin.withOffset(.init(dx: 200, dy: from)).press(forDuration: 0.02, thenDragTo: origin.withOffset(.init(dx: 200, dy: to)),
                                                                 withVelocity: 1000, thenHoldForDuration: 0)
                usleep(900_000)
                XCTAssertGreaterThan(abs(t.frame.midY - before), 60, "\(id) \(size) \(round) \(from)")
            }
        }
    }

    func testScrollFromCard31() { checkScroll("3-1", "カイは台所にいない") }
    func testScrollFromCard41() { checkScroll("4-1", "沢木は2階の棚にいなかった") }
    func testScrollFromCard56() { checkScroll("5-6", "使われたのは1脚") }
    func testScrollFromCard31Largest() { checkScroll("3-1", "カイは台所にいない", size: "AccessibilityXXXL") }

    /// 2-1 の「寝室にいたって」と「寝室の布団」は矛盾する
    func testLongPressDragConnects() {
        let app = launch("2-1")
        let a = element(app, "もう布団の中"), b = element(app, "寝室の布団")
        XCTAssertTrue(a.waitForExistence(timeout: 30))
        a.press(forDuration: 0.5, thenDragTo: b)
        XCTAssertTrue(element(app, "嘘つき 1/2").waitForExistence(timeout: 5))
    }

    func testTapTapConnects() {
        let app = launch("2-1")
        let a = element(app, "もう布団の中"), b = element(app, "寝室の布団")
        XCTAssertTrue(a.waitForExistence(timeout: 30))
        a.tap()
        b.tap()
        XCTAssertTrue(element(app, "嘘つき 1/2").waitForExistence(timeout: 5))
    }
}
