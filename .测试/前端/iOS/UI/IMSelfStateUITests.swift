//
//  IMSelfStateUITests.swift
//  JobsIMUITests
//
//  Created by Jobs on 2026年11月16日，星期一.
//

import XCTest

@MainActor
final class IMSelfStateUITests: XCTestCase {

    private func tap(
        _ element: XCUIElement,
        app: XCUIApplication,
        scroll: Bool = false
    ) {
        for _ in 0..<16 {
            if element.exists {
                let frame = element.frame
                if !frame.isInfinite && !frame.isNull && frame.width > 0 && frame.height > 0
                    && element.isHittable && element.isEnabled {
                    element.tap()
                    return
                }
            }
            if scroll,
               app.tables.firstMatch.exists {
                app.tables.firstMatch.swipeUp()
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTFail("Enabled native control unavailable: " + element.identifier)
    }

    private func openChatMenu(_ app: XCUIApplication) {
        let title = app.descendants(matching: .any)["chat.title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.press(forDuration: 0.6)
        XCTAssertFalse(app.sheets.buttons["My synced state"].exists)
    }

    private func chooseChatAction(
        _ label: String,
        app: XCUIApplication
    ) {
        openChatMenu(app)
        tap(app.sheets.buttons[label],
            app: app)
    }

    private func state(
        _ key: String,
        app: XCUIApplication
    ) -> XCUIElement {
        return app.tables.cells["self." + key]
    }

    private func capture(
        _ name: String,
        app: XCUIApplication
    ) {
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = name
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func replace(
        _ text: String,
        app: XCUIApplication
    ) {
        let field = app.textFields["Write a message…"]
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        tap(field,
            app: app)
        if let current = field.value as? String,
           current != "Write a message…" {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                  count: current.count))
        }
        field.typeText(text)
        if app.keyboards.buttons["Done"].exists {
            app.keyboards.buttons["Done"].tap()
        }
    }

    func testNativeSelfStateViewsCloudDraftAndExplicitAdoption() {
        continueAfterFailure = false
        let run = ProcessInfo.processInfo.environment["JOBS_IM_SELF_STATE_RUN"] ?? ""
        XCTAssertNotNil(UUID(uuidString: run))
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile",
                               "s2-" + run,
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "0"
        app.launch()
        defer {
            capture("99-native-self-final",
                    app: app)
            // The following native control phase validates real server values, logs out and checks original AT401.
            app.terminate()
        }
        let conversation = app.tables.cells.containing(.staticText,
                                                       identifier: "Native S2 controls").firstMatch
        XCTAssertTrue(conversation.waitForExistence(timeout: 30))
        tap(conversation,
            app: app)
        chooseChatAction("Mark unread",
                         app: app)
        chooseChatAction("Pin conversation",
                         app: app)
        chooseChatAction("Mute for one day",
                         app: app)
        openChatMenu(app)
        XCTAssertTrue(app.sheets.buttons["Clear manual unread"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.sheets.buttons["Unpin conversation"].exists)
        XCTAssertTrue(app.sheets.buttons["Unmute"].exists)
        capture("01-native-conversation-options",
                app: app)
        tap(app.sheets.buttons["Archive conversation"],
            app: app)
        chooseChatAction("Hide conversation",
                         app: app)
        chooseChatAction("Show conversation",
                         app: app)
        tap(app.navigationBars.buttons.firstMatch,
            app: app)
        let archive = app.tables.cells["conversation.archive.folder"]
        XCTAssertTrue(archive.waitForExistence(timeout: 15))
        XCTAssertEqual(app.tables.cells.element(boundBy: 0).identifier,
                       archive.identifier)
        tap(app.descendants(matching: .any)["messages.filter.1"],
            app: app)
        XCTAssertFalse(archive.exists)
        tap(app.descendants(matching: .any)["messages.filter.2"],
            app: app)
        XCTAssertFalse(archive.exists)
        tap(app.descendants(matching: .any)["messages.filter.0"],
            app: app)
        tap(archive,
            app: app)
        let restoredConversation = app.tables.cells.containing(.staticText,
                                                               identifier: "Native S2 controls").firstMatch
        XCTAssertTrue(restoredConversation.waitForExistence(timeout: 15))
        tap(restoredConversation,
            app: app)
        chooseChatAction("Unarchive conversation",
                         app: app)
        replace("Independent iOS cloud draft",
                app: app)
        chooseChatAction("Cloud draft",
                         app: app)
        tap(state("saveCloudDraft",
                  app: app),
            app: app,
            scroll: true)
        XCTAssertTrue(app.staticTexts["Independent iOS cloud draft"].waitForExistence(timeout: 15))
        capture("02-native-cloud-draft",
                app: app)
        tap(app.navigationBars.buttons.firstMatch,
            app: app)
        replace("New local input until explicit adoption",
                app: app)
        chooseChatAction("Cloud draft",
                         app: app)
        tap(state("loadCloudDraft",
                  app: app),
            app: app,
            scroll: true)
        tap(app.alerts.buttons["Continue"],
            app: app)
        let editor = app.textFields["Write a message…"]
        let loaded = NSPredicate(format: "value == %@",
                                 "Independent iOS cloud draft")
        expectation(for: loaded,
                    evaluatedWith: editor)
        waitForExpectations(timeout: 15)
        capture("03-native-explicit-adoption",
                app: app)
        tap(app.navigationBars.buttons.firstMatch,
            app: app)
        tap(app.tabBars.firstMatch.buttons.element(boundBy: 2),
            app: app)
        tap(app.cells["personal.settings"],
            app: app)
        XCTAssertFalse(app.cells["settings.selfState"].exists)
        let font = app.tables.cells.containing(.staticText,
                                               identifier: "Text size").firstMatch
        tap(font,
            app: app,
            scroll: true)
        tap(app.tables["settings.font.list"].cells["settings.font.large"],
            app: app)
        tap(app.buttons["settings.font.done"],
            app: app)
        let applied = NSPredicate { _, _ in
            return font.staticTexts["Large"].exists
        }
        expectation(for: applied,
                    evaluatedWith: app)
        waitForExpectations(timeout: 15)
        capture("04-native-font",
                app: app)
    }
}
