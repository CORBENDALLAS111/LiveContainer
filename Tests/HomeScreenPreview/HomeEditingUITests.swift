import XCTest

final class HomeEditingUITests: XCTestCase {
    func testNativeDragReorders() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-LCOSHomeGestureTests", "YES", "-LCOSPreviewEnabled", "NO", "-AppleLanguages", "(en)"]
        app.launch()
        let source = app.buttons["lifecontainer.appIcon.org.example.gesture.0"]
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.75)).press(forDuration: 0.7)
        XCTAssertTrue(app.buttons["lifecontainer.editDone"].waitForExistence(timeout: 5))
        let target = app.buttons["lifecontainer.appIcon.org.example.gesture.1"]
        let before = source.frame
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(forDuration: 0.5, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.4)))
        print("DRAG TRACE", app.staticTexts["fixture.blankTrace"].label)
        let moved = NSPredicate { _, _ in abs(source.frame.midX - before.midX) > 30 || abs(source.frame.midY - before.midY) > 30 }
        expectation(for: moved, evaluatedWith: source)
        waitForExpectations(timeout: 8)
    }
    func testBlankSpaceAndGridGapEnterEditing() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-LCOSHomeGestureTests", "YES", "-LCOSPreviewEnabled", "NO", "-AppleLanguages", "(en)"]
        app.launch()
        let icons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "lifecontainer.appIcon."))
        XCTAssertTrue(icons.firstMatch.waitForExistence(timeout: 20))
        let done = app.buttons["lifecontainer.editDone"]
        let removes = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "lifecontainer.remove."))
        XCTAssertFalse(done.exists)
        XCTAssertEqual(removes.count, 0)

        // Real stationary touch on empty scroll content, without an edit-mode launch flag.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 0.7)
        print("BLANK TRACE", app.staticTexts["fixture.blankTrace"].label)
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(removes.count, 0)
        let moving = NSPredicate(format: "label != '0'")
        expectation(for: moving, evaluatedWith: app.staticTexts["fixture.jiggleCount"])
        waitForExpectations(timeout: 5)
        let portrait = XCTAttachment(screenshot: app.screenshot())
        portrait.name = "mini-editing-portrait"; portrait.lifetime = .keepAlways; add(portrait)
        done.tap()
        XCTAssertFalse(done.waitForExistence(timeout: 1))
        XCTAssertEqual(removes.count, 0)

        // A stationary icon hold opens its menu and must not enable deletion.
        icons.firstMatch.press(forDuration: 0.8)
        XCTAssertFalse(done.exists)
        XCTAssertEqual(removes.count, 0)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.8)).tap()

        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        let firstRow = icons.allElementsBoundByIndex.map(\.frame).filter { $0.minY < icons.firstMatch.frame.minY + 10 }.sorted { $0.minX < $1.minX }
        XCTAssertGreaterThan(firstRow.count, 1)
        let left = firstRow[0], right = firstRow[1]
        XCTAssertGreaterThan(right.minX, left.maxX)
        let gap = CGPoint(x: (left.maxX + right.minX) / 2, y: left.midY)
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: gap.x, dy: gap.y)).press(forDuration: 0.7)
        print("BLANK TRACE", app.staticTexts["fixture.blankTrace"].label)
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(removes.count, 0)

        expectation(for: moving, evaluatedWith: app.staticTexts["fixture.jiggleCount"])
        waitForExpectations(timeout: 5)
        let landscape = XCTAttachment(screenshot: app.screenshot())
        landscape.name = "mini-editing-landscape"; landscape.lifetime = .keepAlways; add(landscape)
        done.tap()
        XCTAssertFalse(done.waitForExistence(timeout: 1))
        XCTAssertEqual(removes.count, 0)
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        app.buttons["lifecontainer.openSideStore"].tap()
        XCTAssertEqual(app.staticTexts["fixture.sideStoreTaps"].label, "1")
        app.buttons["fixture.addApp"].tap()
        let added = app.buttons["lifecontainer.appIcon.org.example.added"]
        XCTAssertTrue(added.waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.75)).press(forDuration: 0.7)
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        app.buttons["lifecontainer.remove.org.example.added"].tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: added)
        waitForExpectations(timeout: 10)
        let source = app.buttons["lifecontainer.appIcon.org.example.gesture.0"]
        let target = app.buttons["lifecontainer.appIcon.org.example.gesture.1"]
        let before = source.frame
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(forDuration: 0.8, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.4)))
        print("DRAG TRACE", app.staticTexts["fixture.blankTrace"].label)
        let moved = NSPredicate { _, _ in abs(source.frame.midX - before.midX) > 30 || abs(source.frame.midY - before.midY) > 30 }
        expectation(for: moved, evaluatedWith: source)
        waitForExpectations(timeout: 8)
        done.tap()
    }
}
