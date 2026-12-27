//
//  IMMessageListUITests.swift
//  JobsIMUITests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import XCTest

@MainActor
final class IMMessageListUITests: XCTestCase {

    func testNativeColdOfflineHistoryUsesPreviouslyAuthenticatedProfile() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let run = environment["JOBS_IM_SELF_STATE_RUN"],
              UUID(uuidString: run) != nil else {
            throw XCTSkip("An isolated HTTPS fixture must authenticate and synchronize before this test.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile",
                               "s2-" + run,
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "0"
        app.launch()
        defer {
            app.terminate()
        }

        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 8))
        messages.tap()
        let conversation = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                                 "Native S2 controls")).firstMatch
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        let retry = app.buttons["messages.retryConnection"]
        XCTAssertTrue(retry.waitForExistence(timeout: 18))
        XCTAssertEqual(retry.label,
                       "连接失败，点我重试")
        XCTAssertTrue(retry.isHittable)
        let title = app.navigationBars.staticTexts["消息"].firstMatch
        XCTAssertGreaterThan(retry.frame.midY,
                             title.frame.midY)
        XCTAssertLessThan(retry.frame.maxY,
                          app.buttons["messages.searchEntry"].frame.minY)
        retry.tap()
        XCTAssertTrue(app.staticTexts["messages.connectionStatus"].waitForExistence(timeout: 5))
        XCTAssertTrue(retry.waitForExistence(timeout: 18))
        conversation.tap()

        let persistentMessage = app.staticTexts["Visible iOS S2 source"]
        XCTAssertTrue(persistentMessage.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["chat.connectionStatus"].label,
                       "连接失败")
        app.buttons["chat.retryConnection"].tap()
        let connecting = NSPredicate(format: "label == %@",
                                     "连接中…")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: connecting,
                                                                      object: app.staticTexts["chat.connectionStatus"])],
                                      timeout: 5),
                       .completed)
        XCTAssertTrue(persistentMessage.isHittable)
        if environment["JOBS_IM_EXPECT_RECONNECT"] == "1" {
            print("COLD_HISTORY_RETRY_CONFIRMED")
            XCTAssertTrue(app.staticTexts["chat.connectionStatus"].waitForNonExistence(timeout: 45))
            XCTAssertTrue(persistentMessage.isHittable)
        }
    }

    func testShortMessageKeepsOneLineWithKeyboard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let friend = app.tables["contacts.list"].cells["conversation.lin"]
        XCTAssertTrue(friend.waitForExistence(timeout: 12))
        let home = XCTAttachment(screenshot: app.screenshot())
        home.name = "contacts-navigation"
        home.lifetime = .keepAlways
        add(home)
        friend.tap()
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        let text = app.staticTexts["是的。让消息回到人与人之间。"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        let timeline = app.tables.firstMatch
        if timeline.frame.width >= 360 {
            // 固定样本和默认字号下，正文一行，时间与双勾另占一行。
            XCTAssertLessThan(text.frame.height,
                              30)
            XCTAssertGreaterThan(text.frame.width,
                                 200)
        }
        XCTAssertLessThanOrEqual(input.frame.maxY,
                                 app.keyboards.firstMatch.frame.minY + 1)
        let chat = XCTAttachment(screenshot: app.screenshot())
        chat.name = "chat-keyboard-short-message"
        chat.lifetime = .keepAlways
        add(chat)
    }

    func testContactsCanParkAndMoveBetweenBothEdges() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
        let contacts = app.tables["contacts.list"]
        let friend = contacts.cells["conversation.lin"]
        let second = contacts.cells["conversation.chen"]
        let title = app.descendants(matching: .any)["chat.title"].firstMatch
        let bubble = app.buttons["chat.parked"]
        let menu = app.tables["chat.parked.list"]

        func swipe(_ fraction: CGFloat) {
            let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.04,
                                                                     dy: 0.43))
            let target = app.coordinate(withNormalizedOffset: CGVector(dx: fraction,
                                                                       dy: 0.43))
            left.press(forDuration: 0.08,
                       thenDragTo: target,
                       withVelocity: .default,
                       thenHoldForDuration: 0.15)
        }

        func move(
            x: CGFloat,
            y: CGFloat
        ) {
            let origin = bubble.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                          dy: 0.5))
            let target = app.coordinate(withNormalizedOffset: CGVector(dx: x,
                                                                       dy: y))
            origin.press(forDuration: 0.08,
                         thenDragTo: target,
                         withVelocity: .default,
                         thenHoldForDuration: 0.12)
        }

        XCTAssertTrue(friend.waitForExistence(timeout: 12))
        let index = app.descendants(matching: .any)["contacts.index"].firstMatch
        XCTAssertTrue(index.waitForExistence(timeout: 3))
        let messages = app.descendants(matching: .any)["消息"].firstMatch
        XCTAssertTrue(messages.waitForExistence(timeout: 3))
        if messages.frame.midX > contacts.frame.maxX || messages.frame.midX < contacts.frame.minX {
            // 外屏顶部没有状态栏，主内容应紧接一行导航控件。
            XCTAssertLessThan(contacts.frame.minY - app.frame.minY,
                              80)
        }
        friend.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let initialTitle = title.frame
        swipe(0.17)
        XCTAssertEqual(title.frame.midX,
                       initialTitle.midX,
                       accuracy: 1)
        XCTAssertFalse(bubble.exists)
        swipe(0.96)
        XCTAssertTrue(bubble.waitForExistence(timeout: 5))
        XCTAssertTrue(contacts.waitForExistence(timeout: 5))
        move(x: 0.29,
             y: 0.74)
        XCTAssertTrue(contacts.exists)
        XCTAssertFalse(title.exists)
        XCTAssertLessThan(bubble.frame.minX,
                          22)
        XCTAssertGreaterThan(bubble.frame.midY,
                             app.frame.midY)
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        second.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        swipe(0.97)
        XCTAssertTrue(contacts.waitForExistence(timeout: 5))
        XCTAssertEqual(bubble.value as? String,
                       "2")
        XCTAssertLessThan(bubble.frame.minX,
                          22)
        move(x: 0.68,
             y: 0.36)
        // 字母索引与悬浮按钮都在侧栏内侧，以内容边界定位。
        XCTAssertGreaterThan(bubble.frame.maxX,
                             contacts.frame.maxX - 42)
        XCTAssertLessThanOrEqual(bubble.frame.maxX,
                                 index.frame.minX)
        XCTAssertFalse(menu.exists)
        let count = XCTAttachment(screenshot: app.screenshot())
        count.name = "contacts-parked-right-badge"
        count.lifetime = .keepAlways
        add(count)
        bubble.tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertTrue(menu.cells["chat.parked.room.chen"].exists)
        XCTAssertTrue(menu.cells["chat.parked.room.lin"].exists)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "parked-contact-portraits"
        preview.lifetime = .keepAlways
        add(preview)
        menu.cells["chat.parked.room.lin"].tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(bubble.value as? String,
                       "1")
    }

    func testDemoParkAndResumeChatsFromMessageTab() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }

        let messages = app.tabBars.buttons["消息"]
        let direct = app.tables.cells["conversation.lin"]
        let group = app.tables.cells["conversation.studio"]
        let title = app.descendants(matching: .any)["chat.title"].firstMatch
        let button = app.buttons["chat.parked"]
        let menu = app.tables["chat.parked.list"]
        func drag(to fraction: CGFloat) {
            XCTAssertTrue(title.waitForExistence(timeout: 8))
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.035,
                                                                      dy: 0.54))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: fraction,
                                                                    dy: 0.54))
            start.press(forDuration: 0.08,
                        thenDragTo: end,
                        withVelocity: .default,
                        thenHoldForDuration: 0.25)
        }

        XCTAssertTrue(messages.waitForExistence(timeout: 15))
        messages.tap()
        XCTAssertTrue(direct.waitForExistence(timeout: 8))
        direct.tap()
        drag(to: 0.95)
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        XCTAssertTrue(group.waitForExistence(timeout: 5))
        button.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertFalse(button.exists)
        XCTAssertFalse(menu.exists)
        drag(to: 0.95)
        XCTAssertTrue(group.waitForExistence(timeout: 5))
        group.tap()
        drag(to: 0.95)
        XCTAssertTrue(direct.waitForExistence(timeout: 5))
        XCTAssertEqual(button.value as? String,
                       "2")
        button.tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertEqual(menu.cells.count,
                       2)
        menu.cells.firstMatch.swipeLeft()
        let remove = menu.buttons["移除挂起"].firstMatch
        if remove.exists {
            remove.tap()
        }
        XCTAssertTrue(menu.waitForNonExistence(timeout: 5))
        XCTAssertEqual(button.value as? String,
                       "1")
        XCTAssertTrue(group.exists)
        button.tap()
        drag(to: 0.52)
        XCTAssertTrue(direct.waitForExistence(timeout: 5))
        XCTAssertFalse(button.exists)
    }

    func testDemoChatRetainsHistoryAcrossBackgroundAndReturn() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launch()
        defer {
            app.terminate()
        }

        let conversation = app.tables.cells["conversation.lin"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 10))
        conversation.tap()
        let message = app.staticTexts["那就沿着河边慢慢走吧。"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertTrue(message.isHittable)
        let messagePosition = message.frame.midY

        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertTrue(message.isHittable)

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground,
                               timeout: 5) || app.state == .runningBackgroundSuspended)
        app.activate()
        XCTAssertTrue(app.textFields["写一条消息…"].waitForExistence(timeout: 5))
        XCTAssertTrue(message.isHittable)
        XCTAssertEqual(message.frame.midY,
                       messagePosition,
                       accuracy: 3)
    }

    func testEmptyChatKeepsComposerWithoutTimelinePlaceholder() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }

        let contacts = app.tabBars.buttons["联系人"]
        XCTAssertTrue(contacts.waitForExistence(timeout: 12))
        contacts.tap()
        let contact = app.tables.cells.containing(.staticText,
                                                  identifier: "陈羽").firstMatch
        XCTAssertTrue(contact.waitForExistence(timeout: 5))
        contact.tap()

        let input = app.textFields["写一条消息…"]
        let empty = app.buttons["empty.state"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        XCTAssertTrue(input.isHittable)
        XCTAssertFalse(empty.exists)

        let text = "Empty chat " + UUID().uuidString.prefix(8)
        input.tap()
        input.typeText(text)
        app.buttons["chat.send"].tap()
        let message = app.staticTexts[text]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertFalse(empty.exists)

        message.press(forDuration: 1)
        let delete = app.buttons["删除"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        app.alerts.buttons["删除"].tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 5))
        XCTAssertTrue(input.isHittable)
        XCTAssertFalse(empty.exists)
    }

    func testSavedPaginationAndExactSearchSource() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "en",
                               "--theme",
                               "light",
                               "--ui-test-profile",
                               "saved-search",]
        app.launch()
        defer {
            if app.tabBars.buttons["Settings"].exists {
                app.tabBars.buttons["Settings"].tap()
                let logout = app.tables.cells.containing(.staticText,
                                                         identifier: "Sign out").firstMatch
                if logout.waitForExistence(timeout: 5) {
                    logout.tap()
                }
            }
        }
        XCTAssertTrue(app.tabBars.buttons["Saved"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Saved"].tap()
        let more = app.buttons["Load more"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        XCTAssertTrue(more.isHittable)
        let source = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@",
                        "Native selected source ")
        ).firstMatch
        XCTAssertFalse(source.exists)
        more.tap()
        XCTAssertTrue(more.waitForNonExistence(timeout: 10))
        for _ in 0..<12 {
            if source.exists && source.isHittable {
                break
            }
            app.tables.firstMatch.swipeUp()
        }
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        XCTAssertTrue(source.isHittable)
        let selectedText = source.label
        source.tap()
        XCTAssertTrue(app.textFields["Write a message…"].waitForExistence(timeout: 10))
        let exact = app.staticTexts[selectedText]
        XCTAssertTrue(exact.waitForExistence(timeout: 10))
        XCTAssertTrue(exact.isHittable)
        let savedCapture = XCTAttachment(screenshot: app.screenshot())
        savedCapture.name = "native-paged-favorite-exact-source"
        savedCapture.lifetime = .keepAlways
        add(savedCapture)
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Messages"].tap()
        let entry = app.buttons["messages.searchEntry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()
        let search = app.textFields["messages.search.field"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("Native selected source")
        if app.keyboards.buttons["Search"].exists {
            app.keyboards.buttons["Search"].tap()
        }
        let result = app.tables.cells.containing(.staticText,
                                                 identifier: selectedText).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        XCTAssertTrue(result.isHittable)
        result.tap()
        XCTAssertTrue(app.textFields["Write a message…"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[selectedText].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[selectedText].isHittable)
        let searchCapture = XCTAttachment(screenshot: app.screenshot())
        searchCapture.name = "native-search-result-revalidated-source"
        searchCapture.lifetime = .keepAlways
        add(searchCapture)
    }

    func testStructuredMentionAndAnnouncementNativeControls() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "en",
                               "--theme",
                               "light",
                               "--ui-test-profile",
                               "interactions"]
        app.launch()
        defer {
            if app.tabBars.buttons["Settings"].exists {
                app.tabBars.buttons["Settings"].tap()
                let logout = app.tables.cells.containing(.staticText,
                                                         identifier: "Sign out").firstMatch
                if logout.waitForExistence(timeout: 5) {
                    logout.tap()
                }
            }
        }
        let group = app.tables.cells.containing(.staticText,
                                                identifier: "Native interactions").firstMatch
        XCTAssertTrue(group.waitForExistence(timeout: 10))
        group.tap()
        XCTAssertTrue(app.buttons["Members"].waitForExistence(timeout: 10))
        app.buttons["Members"].tap()
        let announcement = app.tables.cells.containing(.staticText,
                                                       identifier: "Group announcement")
            .firstMatch
        XCTAssertTrue(announcement.waitForExistence(timeout: 10))
        announcement.tap()
        XCTAssertTrue(app.alerts.staticTexts["Native announcement source"].waitForExistence(timeout: 10))
        let recovered = XCTAttachment(screenshot: app.screenshot())
        recovered.name = "native-announcement-original-operation-after-restart"
        recovered.lifetime = .keepAlways
        add(recovered)
        app.alerts.buttons["Done"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        let input = app.textFields["Write a message…"]
        XCTAssertTrue(app.buttons["Mention"].waitForExistence(timeout: 10))
        app.buttons["Mention"].tap()
        app.buttons["Mention Native mention peer"].tap()
        input.tap()
        input.typeText("Native structured UI mention")
        app.buttons["Send"].tap()
        XCTAssertTrue(app.staticTexts["Native structured UI mention"].waitForExistence(timeout: 10))
        input.tap()
        input.typeText("@")
        let suggestions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@",
                                                           "chat.mention."))
        let suggestion = suggestions.firstMatch
        XCTAssertTrue(suggestion.waitForExistence(timeout: 10))
        XCTAssertEqual(suggestions.count,
                       1)
        XCTAssertTrue(suggestion.label.hasPrefix("Native mention peer"))
        XCTAssertLessThan(suggestion.frame.maxY,
                          input.frame.minY)
        suggestion.tap()
        XCTAssertTrue((input.value as? String)?.hasPrefix("@") == true)
        XCTAssertTrue(suggestion.waitForNonExistence(timeout: 5))
        input.typeText("Native inline UI mention")
        app.buttons["Send"].tap()
        let inline = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                          "Native inline UI mention"))
        XCTAssertTrue(inline.firstMatch.waitForExistence(timeout: 10))
        app.buttons["Mention"].tap()
        app.buttons["Mention all members"].tap()
        input.tap()
        input.typeText("Native all UI mention")
        app.buttons["Send"].tap()
        XCTAssertTrue(app.staticTexts["Native all UI mention"].waitForExistence(timeout: 10))
        let mentioned = XCTAttachment(screenshot: app.screenshot())
        mentioned.name = "native-structured-member-and-all-mentions"
        mentioned.lifetime = .keepAlways
        add(mentioned)
        viewSource(app).tap()
        app.buttons["Publish group announcement"].tap()
        XCTAssertTrue(app.alerts.buttons["Continue"].waitForExistence(timeout: 10))
        app.alerts.buttons["Continue"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 10))
        app.buttons["Members"].tap()
        let clear = app.tables.cells.containing(.staticText,
                                                identifier: "Clear group announcement")
            .firstMatch
        XCTAssertTrue(clear.waitForExistence(timeout: 10))
        clear.tap()
        app.alerts.buttons["Continue"].tap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 10))
        announcement.tap()
        XCTAssertTrue(app.alerts.staticTexts["No group announcement"].waitForExistence(timeout: 10))
        let cleared = XCTAttachment(screenshot: app.screenshot())
        cleared.name = "native-announcement-clear-confirmed"
        cleared.lifetime = .keepAlways
        add(cleared)
        app.alerts.buttons["Done"].tap()
    }

    private func viewSource(_ app: XCUIApplication) -> XCUIElement {
        if app.keyboards.firstMatch.exists {
            app.tables.firstMatch.swipeDown()
        }
        let source = app.staticTexts["Native announcement source"]
        for _ in 0..<6 {
            if source.exists && source.isHittable {
                break
            }
            app.tables.firstMatch.swipeDown()
        }
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        XCTAssertTrue(source.isHittable)
        return source
    }

    func testNativeReferenceForwardAndOwnRecall() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "en",
                               "--theme",
                               "light",
                               "--ui-test-profile",
                               "forwarding"]
        app.launch()
        defer {
            if app.tabBars.buttons["Settings"].exists {
                app.tabBars.buttons["Settings"].tap()
                let logout = app.tables.cells.containing(.staticText,
                                                         identifier: "Sign out").firstMatch
                if logout.waitForExistence(timeout: 5) {
                    logout.tap()
                }
            }
        }
        let source = app.tables.cells.containing(.staticText,
                                                 identifier: "Native forward source").firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 10))
        source.tap()
        let text = app.staticTexts["Native forwarding selected source"]
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        text.press(forDuration: 1.1)
        XCTAssertTrue(app.buttons["Forward"].waitForExistence(timeout: 10))
        app.buttons["Forward"].tap()
        let recipients = app.tables["chat.forwardRecipients"]
        let destination = recipients.cells.matching(NSPredicate(format: "label BEGINSWITH %@",
                                                                "Native forward target"))
            .firstMatch
        XCTAssertTrue(destination.waitForExistence(timeout: 10))
        destination.tap()
        let send = app.alerts.buttons["Send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        send.tap()
        XCTAssertTrue(recipients.waitForNonExistence(timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()
        let target = app.tables.cells.containing(.staticText,
                                                 identifier: "Native forward target").firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 10))
        target.tap()
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertTrue(text.isHittable)
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                 "Forwarded")).firstMatch
                .waitForExistence(timeout: 10))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "native-reference-forward-current-projection"
        attachment.lifetime = .keepAlways
        add(attachment)
        text.press(forDuration: 1.1)
        let recall = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@",
                                                      "Recall ")).firstMatch
        XCTAssertTrue(recall.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Edit"].exists)
        recall.tap()
        let confirmation = app.buttons["chat.confirmRecall"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        XCTAssertTrue(confirmation.label.range(of: #"^Recall · [0-5]:[0-5][0-9]$"#,
                                               options: .regularExpression) != nil)
        XCTAssertFalse(app.staticTexts["chat.recallCountdown"].exists)
        confirmation.tap()
        XCTAssertTrue(text.waitForNonExistence(timeout: 10))
    }
}
