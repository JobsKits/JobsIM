//
//  ExampleUITests.swift
//  JobsMobileDBExampleUITests
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import XCTest

@MainActor
final class ExampleUITests: XCTestCase {

    func testOfflineRecovery() {
        let app = XCUIApplication()
        app.launch()
        let send = app.buttons["send"]
        let ack = app.buttons["ack"]
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        if ack.isEnabled {
            ack.tap()
        }
        send.tap()
        let pending = app.staticTexts["pending"]
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        let token = app.staticTexts["token"].label
        XCTAssertFalse(token.isEmpty)
        app.terminate()
        app.launch()
        XCTAssertTrue(pending.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["token"].label,
                       token)
        app.buttons["read"].tap()
        XCTAssertTrue(app.staticTexts["reopened"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["token"].label,
                       token)
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        ack.tap()
        XCTAssertTrue(app.staticTexts["sent"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["token"].label,
                       token)
        XCTAssertFalse(ack.isEnabled)
    }
}
