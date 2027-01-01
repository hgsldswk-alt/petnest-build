import CoreGraphics
import Foundation
import XCTest

final class FlowUITests: XCTestCase {
    @MainActor func testEnglishScreens() {
        captureFlow(language: "en", locale: "en_US", prefix: "store-")
    }

    @MainActor func testChineseScreens() {
        captureFlow(language: "zh-Hans", locale: "zh_CN", prefix: "store-zh-")
    }

    @MainActor private func captureFlow(language: String, locale: String, prefix: String) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                               "-petnest-screenshots", "YES"]
        app.launch()
        defer { app.terminate() }
        let chinese = language == "zh-Hans"

        @MainActor func element(_ identifier: String) -> XCUIElement {
            let item = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 12), identifier)
            return item
        }

        @MainActor func message(_ expected: String) {
            let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", expected),
                                                   object: app.staticTexts["nest.message"])
            wait(for: [match], timeout: 10)
        }

        @MainActor func shot(_ page: String) {
            Thread.sleep(forTimeInterval: 0.7)
            XCTAssertFalse(app.alerts.firstMatch.exists)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = prefix + page
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        XCTAssertTrue(app.buttons["nest.leave"].waitForExistence(timeout: 60))
        XCTAssertEqual(element("nest.title").label, chinese ? "团子的小窝" : "Dumpling's Nest")
        let kitten = element("nest.pet")
        shot("01-home")

        let start = kitten.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.15, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -210)))
        let resume = element("nest.toss")
        message(chinese ? "团子飞向灵动岛！" : "Off to the Dynamic Island!")
        shot("02-toss")

        resume.tap()
        let recall = element("nest.recall")
        let feed = element("walk.feed")
        XCTAssertFalse(element("walk.return").label.isEmpty)
        message(chinese ? "实时活动预览" : "Live Activity preview")
        shot("03-walk")

        feed.tap()
        message(chinese ? "团子吃饱了！" : "Dumpling is full!")
        XCTAssertTrue(recall.isHittable)
        shot("04-feed")

        recall.tap()
        message(chinese ? "团子回到小窝了。" : "Dumpling is home.")
        XCTAssertTrue(kitten.waitForExistence(timeout: 10))
        shot("05-return")

        element("nest.widgets").tap()
        let done = element("widgets.done")
        XCTAssertEqual(done.label, chinese ? "完成" : "Done")
        for size in ["small", "medium"] {
            let preview = element("widgets." + size)
            XCTAssertFalse(preview.frame.isEmpty)
            XCTAssertTrue(app.frame.contains(preview.frame))
        }
        shot("06-widgets")
        done.tap()
        XCTAssertTrue(app.buttons["nest.leave"].waitForExistence(timeout: 10))

        let stroke = element("nest.stroke")
        for _ in 0..<3 { stroke.tap() }
        element("nest.ball").tap()
        element("nest.sit").tap()
        element("nest.journal").tap()
        XCTAssertEqual(element("journal.stage").label, chinese ? "幼年" : "Baby")
        XCTAssertEqual(element("journal.temperament").label, chinese ? "黏人" : "Cuddly")
        _ = element("journal.island")
        let sit = element("journal.sit")
        shot("07-journal")
        if !sit.isHittable { app.swipeUp() }
        sit.tap()
        _ = element("memory.share")
    }
}
