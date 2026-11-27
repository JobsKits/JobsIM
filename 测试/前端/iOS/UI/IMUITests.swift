//
//  IMUITests.swift
//  JobsIMUITests
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import XCTest

@MainActor
final class IMUITests: XCTestCase {

    func testDisconnectedLoginSettingsStartsEmptyAndClearsServerAddress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language", "zh-Hans"]
        app.launch()

        openServerSettings(in: app)

        let address = app.textFields["auth.address"]
        let clearAddress = app.buttons["auth.clearAddress"]
        let importAddress = app.buttons["auth.importAddress"]
        let connect = app.buttons["auth.connect"]
        let moreSettings = app.buttons["auth.moreSettings"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String, address.placeholderValue)
        XCTAssertEqual(importAddress.label, "导入部署地址")
        XCTAssertLessThanOrEqual(importAddress.frame.maxY, address.frame.minY)
        XCTAssertTrue(connect.isEnabled)
        XCTAssertGreaterThanOrEqual(connect.frame.minY, moreSettings.frame.maxY)
        XCTAssertFalse(app.alerts.firstMatch.exists)

        XCTAssertTrue(clearAddress.isHittable)
        XCTAssertEqual(clearAddress.label, "清除")
        XCTAssertGreaterThan(clearAddress.frame.minX, address.frame.maxX)
        XCTAssertGreaterThan(address.frame.width, clearAddress.frame.width)
        address.tap()
        XCTAssertEqual(address.value as? String, "http://")
        address.typeText("192.0.2.10:9443")
        XCTAssertEqual(address.value as? String, "http://192.0.2.10:9443")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        app.staticTexts["auth.connectionStatus"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        XCTAssertEqual(address.value as? String, "http://192.0.2.10:9443")
        address.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        clearAddress.tap()
        XCTAssertEqual(address.value as? String, address.placeholderValue)
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        XCTAssertFalse(app.buttons["auth.addressHistory.entry.0"].exists)
    }

    func testMoreSettingsRevealsTwoEqualCertificateActionsAndKeepsConnectLast() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for language in ["zh-Hans", "en"] {
            app.launchArguments = ["--language", language, "--theme", language == "zh-Hans" ? "dark" : "light"]
            app.launch()
            openServerSettings(in: app)

            let address = app.textFields["auth.address"]
            let moreSettings = app.buttons["auth.moreSettings"]
            let importCA = app.buttons["auth.ca"]
            let remoteCA = app.buttons["auth.remoteCA"]
            let removeCA = app.buttons["auth.clearTrust"]
            let connect = app.buttons["auth.connect"]
            XCTAssertTrue(moreSettings.isHittable)
            for button in [importCA, remoteCA, removeCA] {
                XCTAssertFalse(button.exists)
            }
            let collapsed = XCTAttachment(screenshot: app.screenshot())
            collapsed.name = "server-connection-collapsed-\(language)"
            collapsed.lifetime = .keepAlways
            add(collapsed)

            address.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
            moreSettings.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
            XCTAssertTrue(importCA.waitForExistence(timeout: 3))
            XCTAssertTrue(remoteCA.isHittable)
            XCTAssertTrue(removeCA.isHittable)
            XCTAssertEqual(importCA.frame.width, remoteCA.frame.width, accuracy: 1)
            XCTAssertEqual(importCA.frame.height, remoteCA.frame.height, accuracy: 1)
            XCTAssertEqual(importCA.frame.minY, remoteCA.frame.minY, accuracy: 1)
            XCTAssertLessThanOrEqual(importCA.frame.maxX, remoteCA.frame.minX)
            XCTAssertGreaterThanOrEqual(removeCA.frame.minY, remoteCA.frame.maxY)
            XCTAssertEqual(removeCA.frame.minX, importCA.frame.minX, accuracy: 1)
            XCTAssertEqual(removeCA.frame.maxX, remoteCA.frame.maxX, accuracy: 1)
            XCTAssertGreaterThanOrEqual(connect.frame.minY, removeCA.frame.maxY)
            let expanded = XCTAttachment(screenshot: app.screenshot())
            expanded.name = "server-connection-expanded-\(language)"
            expanded.lifetime = .keepAlways
            add(expanded)

            moreSettings.tap()
            for button in [importCA, remoteCA, removeCA] {
                XCTAssertTrue(button.waitForNonExistence(timeout: 3))
            }
            XCTAssertTrue(connect.isHittable)
            app.terminate()
        }
    }

    func testLoginSettingsKeepsConfiguredServerAddress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let configuredAddress = "https://192.0.2.10:9443"
        app.launchArguments = ["--language", "zh-Hans", "-instanceURL", configuredAddress]
        app.launch()

        openServerSettings(in: app)

        let address = app.textFields["auth.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String, configuredAddress)
        app.buttons["auth.clearAddress"].tap()
        XCTAssertEqual(address.value as? String, address.placeholderValue)
        app.navigationBars.buttons.firstMatch.tap()
        openServerSettings(in: app)
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String, configuredAddress)
    }

    func testDeploymentAddressImportReadsEachReceiptAndPreservesBinding() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let configuredAddress = "https://192.0.2.10:9443"
        app.launchArguments = ["--language", "zh-Hans", "-instanceURL", configuredAddress]
        app.launch()

        openServerSettings(in: app)
        let address = app.textFields["auth.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String, configuredAddress)

        let importAddress = app.buttons["auth.importAddress"]
        importAddress.tap()
        chooseDeploymentAddressFixture("JobsIM-Address-First", app: app)
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String, "https://192.0.2.11:9443")

        importAddress.tap()
        chooseDeploymentAddressFixture("JobsIM-Address-Invalid", app: app)
        let error = app.staticTexts["auth.connectionStatus"]
        let errorShown = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "connection.json"), object: error)
        XCTAssertEqual(XCTWaiter.wait(for: [errorShown], timeout: 5), .completed)
        XCTAssertEqual(address.value as? String, "https://192.0.2.11:9443")

        importAddress.tap()
        chooseDeploymentAddressFixture("JobsIM-Address-Second", app: app)
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String, "https://192.0.2.12:10443")
        XCTAssertEqual(error.label, "请先连接你的服务器")

        app.navigationBars.buttons.firstMatch.tap()
        openServerSettings(in: app)
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String, configuredAddress)
    }

    func testGlobalSettingsCyclesThemeAndReturnsAfterLanguageSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language", "zh-Hans", "--theme", "system"]
        app.launch()
        openGlobalSettings(in: app)

        let theme = app.cells["settings.theme"]
        XCTAssertEqual(theme.label, "主题切换")
        XCTAssertEqual(theme.value as? String, "跟随系统")
        for value in ["白天", "黑夜", "跟随系统", "白天"] {
            theme.tap()
            XCTAssertEqual(theme.value as? String, value)
            XCTAssertFalse(app.alerts.firstMatch.exists)
        }
        XCTAssertTrue(app.cells["settings.connection"].exists)
        XCTAssertTrue(app.switches["auth.settings.demo"].exists)
        XCTAssertFalse(app.buttons["auth.settings.reauthenticate"].exists)

        app.cells["settings.language"].tap()
        let list = app.tables["settings.language.list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let english = list.cells["settings.language.en"]
        XCTAssertEqual(english.label, "English")
        english.tap()
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        XCTAssertFalse(list.exists)
        XCTAssertEqual(theme.label, "Switch theme")
        app.cells["settings.language"].tap()
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        XCTAssertTrue(english.isSelected)
        XCTAssertEqual(list.cells["settings.language.system"].label, "System")
        XCTAssertTrue(app.navigationBars.buttons["Back"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "global-settings-language-flags-English"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertEqual(theme.label, "Switch theme")
        XCTAssertEqual(theme.value as? String, "Light")
        app.terminate()
        app.launchArguments = []
        app.launch()
        openGlobalSettings(in: app)
        XCTAssertEqual(theme.label, "Switch theme")
        XCTAssertEqual(theme.value as? String, "Light")
    }

    func testServerAddressHistorySelectsAnExactDraftWithoutChangingSavedAddress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let configured = "https://192.0.2.20:8443"
        let previous = "https://192.0.2.11:9443"
        let earlier = "https://192.0.2.12:10443"
        app.launchArguments = ["--language", "zh-Hans", "-instanceURL", configured,
                               "-verifiedServerAddressHistory", "(\"\(previous)\", \"\(earlier)\")"]
        app.launch()
        openServerSettings(in: app)

        let address = app.textFields["auth.address"]
        let previousChoice = app.buttons["auth.addressHistory.entry.0"]
        let earlierChoice = app.buttons["auth.addressHistory.entry.1"]
        XCTAssertEqual(address.value as? String, configured)
        XCTAssertFalse(app.buttons["auth.addressHistory"].exists)
        XCTAssertFalse(previousChoice.exists)
        address.tap()
        XCTAssertTrue(previousChoice.waitForExistence(timeout: 5))
        XCTAssertEqual(previousChoice.label, previous)
        XCTAssertGreaterThanOrEqual(previousChoice.frame.minY, address.frame.maxY)
        XCTAssertGreaterThanOrEqual(previousChoice.frame.height + 0.001, 44)
        XCTAssertEqual(earlierChoice.label, earlier)
        XCTAssertTrue(earlierChoice.isHittable)
        previousChoice.tap()
        XCTAssertEqual(address.value as? String, previous)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertTrue(previousChoice.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))

        app.navigationBars.buttons.firstMatch.tap()
        openServerSettings(in: app)
        XCTAssertEqual(address.value as? String, configured)
    }

    private func openGlobalSettings(in app: XCUIApplication) {
        let list = app.tables["settings.list"]
        if !list.waitForExistence(timeout: 6) {
            let gear = app.buttons["auth.settings"]
            XCTAssertTrue(gear.waitForExistence(timeout: 5))
            gear.tap()
        }
        XCTAssertTrue(list.waitForExistence(timeout: 5))
    }

    private func openServerSettings(in app: XCUIApplication) {
        openGlobalSettings(in: app)
        let required = app.cells["settings.connection"]
        let optional = app.cells["settings.settingsServerAddress"]
        let row = required.exists ? required : optional
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.textFields["auth.address"].waitForExistence(timeout: 5))
    }

    private func chooseDeploymentAddressFixture(_ name: String, app: XCUIApplication) {
        let cell = app.cells.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        if cell.waitForExistence(timeout: 3) {
            cell.tap()
            return
        }
        let browse = app.tabBars["DOC.browsingModeTabBar"].buttons.matching(NSPredicate(
            format: "label IN %@", ["Browse", "浏览"])).firstMatch
        XCTAssertTrue(browse.waitForExistence(timeout: 8), app.debugDescription)
        browse.tap()
        if !cell.waitForExistence(timeout: 3) {
            let locations = app.cells.matching(NSPredicate(
                format: "label IN %@", ["On My iPhone", "我的 iPhone", "我的iPhone", "在我的 iPhone 上"]))
            XCTAssertTrue(locations.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
            locations.firstMatch.tap()
        }
        XCTAssertTrue(cell.waitForExistence(timeout: 10), app.debugDescription)
        cell.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
    }

    private func openChineseChatSettings(_ app: XCUIApplication) {
        let menu = app.descendants(matching: .any)["chat.title"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.press(forDuration: 0.6)
        let settings = app.sheets.buttons["聊天设置"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
    }

    func testDemoPersonalAndSharedPinsUseOneSwipeableBar() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let conversation = app.tables.cells["conversation.lin"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        XCTAssertFalse(app.staticTexts["真实会话"].exists)
        XCTAssertFalse(app.buttons["我的同步状态"].exists)

        let firstMessage = app.tables.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "有时候，把事情说清楚，")).firstMatch
        let secondMessage = app.tables.staticTexts["那就沿着河边慢慢走吧。"]
        XCTAssertTrue(firstMessage.waitForExistence(timeout: 8))
        firstMessage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 1)
        app.buttons["置顶消息"].tap()
        app.sheets.buttons["仅为我置顶"].tap()

        let firstPin = app.buttons["chat.pin.m1"]
        XCTAssertTrue(firstPin.waitForExistence(timeout: 8))
        XCTAssertTrue(firstPin.isHittable)
        XCTAssertFalse(firstPin.label.contains("/"))
        firstPin.tap()
        XCTAssertTrue(firstMessage.isHittable)

        secondMessage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 1)
        app.buttons["置顶消息"].tap()
        app.sheets.buttons["为所有参与者置顶"].tap()
        let firstPage = NSPredicate(format: "label CONTAINS %@", "2/2")
        expectation(for: firstPage, evaluatedWith: firstPin)
        waitForExpectations(timeout: 8)
        firstPin.swipeRight()

        let secondPin = app.buttons["chat.pin.m3"]
        let visible = NSPredicate(format: "hittable == true")
        expectation(for: visible, evaluatedWith: secondPin)
        waitForExpectations(timeout: 8)
        XCTAssertTrue(secondPin.label.contains("1/2"))
        secondPin.tap()
        XCTAssertTrue(secondMessage.isHittable)
        app.descendants(matching: .any)["chat.title"].firstMatch.press(forDuration: 0.6)
        app.sheets.buttons["清除本机聊天记录"].tap()
        let confirmation = app.alerts["清除本机聊天记录"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        let continueButton = confirmation.buttons["继续"]
        expectation(for: visible, evaluatedWith: continueButton)
        waitForExpectations(timeout: 5)
        continueButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(confirmation.waitForNonExistence(timeout: 5))
        XCTAssertTrue(secondMessage.waitForNonExistence(timeout: 8))
        XCTAssertTrue(secondPin.isHittable)
        let cleared = XCTAttachment(screenshot: app.screenshot())
        cleared.name = "chat-pins-after-local-history-clear"
        cleared.lifetime = .keepAlways
        add(cleared)
        secondPin.tap()
        let detail = app.alerts["置顶消息"]
        XCTAssertTrue(detail.staticTexts["那就沿着河边慢慢走吧。"].waitForExistence(timeout: 5))
        detail.buttons["关闭"].tap()
        let visibleUnpin = try XCTUnwrap(
            app.buttons.matching(identifier: "chat.unpin").allElementsBoundByIndex.first { $0.isHittable })
        visibleUnpin.tap()
        app.sheets.buttons["取消所有参与者的置顶"].tap()
        XCTAssertTrue(secondPin.waitForNonExistence(timeout: 8))

        app.buttons["chat.unpin"].tap()
        app.sheets.buttons["取消我的置顶"].tap()
        XCTAssertTrue(firstPin.waitForNonExistence(timeout: 8))
    }

    func testDemoMessageListRefreshAndChatLayout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        for theme in ["light", "dark"] {
            app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", theme]
            app.launch()
            let messages = app.tabBars.buttons["消息"]
            XCTAssertTrue(messages.waitForExistence(timeout: 10))
            messages.tap()
            XCTAssertTrue(app.searchFields["搜索"].isHittable)

            let table = app.tables.firstMatch
            let conversation = table.cells["conversation.lin"]
            XCTAssertTrue(conversation.waitForExistence(timeout: 5))
            XCTAssertTrue(conversation.staticTexts["林间"].isHittable)
            table.swipeDown()
            XCTAssertTrue(conversation.staticTexts["林间"].waitForExistence(timeout: 5))
            let listCapture = XCTAttachment(screenshot: app.screenshot())
            listCapture.name = "message-list-\(theme)"
            listCapture.lifetime = .keepAlways
            add(listCapture)

            conversation.tap()
            let input = app.textFields["写一条消息…"]
            let send = app.buttons["发送"]
            XCTAssertTrue(input.waitForExistence(timeout: 5))
            XCTAssertTrue(app.navigationBars.staticTexts["lin"].isHittable)
            XCTAssertTrue(send.isHittable)
            XCTAssertLessThan(send.frame.width, input.frame.width / 2)
            XCTAssertTrue(app.staticTexts["那就沿着河边慢慢走吧。"].isHittable)
            let dates = app.staticTexts.matching(identifier: "chat.timeline.date")
            XCTAssertEqual(dates.count, 1)
            XCTAssertEqual(dates.firstMatch.label, "2026年11月14日")
            let metadata = app.staticTexts.matching(identifier: "message.metadata").allElementsBoundByIndex
            XCTAssertEqual(metadata.filter { $0.label.hasSuffix("✓✓") }.count, 1)
            XCTAssertTrue(metadata.allSatisfy { $0.label.range(of: #"^\d{2}:\d{2}:\d{2}(  ✓✓)?$"#, options: .regularExpression) != nil })
            XCTAssertFalse(app.tabBars.firstMatch.isHittable)
            let chatCapture = XCTAttachment(screenshot: app.screenshot())
            chatCapture.name = "chat-\(theme)"
            chatCapture.lifetime = .keepAlways
            add(chatCapture)
            app.terminate()
        }
    }

    func testDemoMessageAndAppearanceLanguageControls() {
        let messageText = "Native durable " + UUID().uuidString.prefix(8)
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        XCTAssertTrue(app.staticTexts["演示空间"].waitForExistence(timeout: 10))
        let conversation = app.tables.cells["conversation.lin"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        let input = app.textFields["写一条消息…"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(messageText)
        app.buttons["发送"].tap()
        XCTAssertTrue(app.staticTexts[messageText].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[messageText].isHittable)
        let messageCapture = XCTAttachment(screenshot: app.screenshot())
        messageCapture.name = "native-message-light"
        messageCapture.lifetime = .keepAlways
        add(messageCapture)
        app.terminate()
        app.launch()
        XCTAssertTrue(conversation.waitForExistence(timeout: 10))
        conversation.tap()
        XCTAssertTrue(app.staticTexts[messageText].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[messageText].isHittable)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["设置"].waitForExistence(timeout: 10))
        app.tabBars.buttons["设置"].tap()
        app.tables.cells.containing(.staticText, identifier: "外观").firstMatch.tap()
        app.buttons["黑夜"].tap()
        XCTAssertTrue(app.staticTexts["演示空间"].waitForExistence(timeout: 5))
        app.tabBars.buttons["设置"].tap()
        app.tables.cells.containing(.staticText, identifier: "语言").firstMatch.tap()
        app.buttons["English"].tap()
        XCTAssertTrue(app.tabBars.buttons["Messages"].waitForExistence(timeout: 5))
        let darkCapture = XCTAttachment(screenshot: app.screenshot())
        darkCapture.name = "native-message-dark-English"
        darkCapture.lifetime = .keepAlways
        add(darkCapture)
    }
    func testNativeHTTPSRegistrationAndFormalSend() {
        continueAfterFailure = false
        let interruption = addUIInterruptionMonitor(withDescription: "Dismiss saving ephemeral test password")
        { alert in
            for label in ["以后", "稍后", "Not Now", "Later"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        defer {
            removeUIInterruptionMonitor(interruption)
        }
        let app = XCUIApplication()
        app.launchArguments = ["--language", "en", "--ui-test-generated-password"]
        app.launch()
        if app.tabBars.buttons["Settings"].exists {
            app.tabBars.buttons["Settings"].tap()
            app.tables.cells.containing(.staticText, identifier: "Sign out").firstMatch.tap()
        }
        let address = app.textFields["auth.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 10))
        address.tap()
        if let value = address.value as? String, value.hasPrefix("http") {
            address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: value.count))
        }
        address.typeText("https://127.0.0.1:8443")
        app.buttons["auth.connect"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        app.alerts.buttons["Verify and connect"].tap()
        app.buttons["Create account"].firstMatch.tap()
        app.textFields["auth.username"].tap()
        app.textFields["auth.username"].typeText(
            "ios_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(16))
        app.buttons["auth.primary"].tap()
        XCTAssertTrue(app.tabBars.buttons["Messages"].waitForExistence(timeout: 12))
        let create = app.buttons["New conversation"]
        if !create.isHittable {
            let owners = [
                app, XCUIApplication(bundleIdentifier: "com.apple.springboard"),
                XCUIApplication(
                    bundleIdentifier: "com.apple.AuthenticationServicesUI.AuthenticationServicesAgent"),
            ]
            var dismissed = false
            for owner in owners {
                for label in ["以后", "稍后", "Not Now", "Later"] where owner.buttons[label].exists {
                    owner.buttons[label].tap()
                    dismissed = true
                    break
                }
                if dismissed {
                    break
                }
            }
            if !dismissed {
                // iOS 27.2 的远程密码浮窗缺少AX节点；只在专用固定模拟器点已截图核实的“以后”。
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.316, dy: 0.615)).tap()
            }
        }
        // 重启同时验证Keychain恢复，避免系统凭据远程窗口的退场快照拦截下一次命中测试。
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Messages"].waitForExistence(timeout: 10))
        app.buttons["New conversation"].tap()
        XCTAssertTrue(app.alerts.textFields.firstMatch.waitForExistence(timeout: 5))
        app.alerts.textFields.firstMatch.typeText("Native integration")
        app.alerts.buttons["Continue"].tap()
        let input = app.textFields["Write a message…"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("A real native conversation")
        app.buttons["Send"].tap()
        XCTAssertTrue(app.staticTexts["A real native conversation"].waitForExistence(timeout: 10))
        let sent = app.tables.cells.containing(.staticText, identifier: "A real native conversation").firstMatch
        let metadata = sent.staticTexts["message.metadata"]
        let completed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@",
            ".*[0-9]{4}.*[0-9]{1,2}:[0-9]{2}:[0-9]{2}( [AP]M)?"), object: metadata)
        XCTAssertEqual(XCTWaiter.wait(for: [completed], timeout: 10), .completed)
        XCTAssertFalse(metadata.label.contains("Accepted by server"))
        XCTAssertTrue(app.staticTexts["Your conversations"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["Offline · history kept"].exists)
        let evidence = XCTAttachment(screenshot: app.screenshot())
        evidence.name = "native-HTTPS-formal-send"
        evidence.lifetime = .keepAlways
        add(evidence)
    }

    func testGovernanceNativeUI() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language", "en", "--theme", "light", "--ui-test-profile", "governance"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Contacts"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Contacts"].tap()
        app.buttons["Contact requests"].tap()
        let pending = app.tables.cells.containing(.staticText, identifier: "Pending").firstMatch
        XCTAssertTrue(pending.waitForExistence(timeout: 10))
        pending.tap()
        app.buttons["Accept"].tap()
        XCTAssertTrue(
            app.tables.cells.containing(.staticText, identifier: "Accepted").firstMatch.waitForExistence(
                timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()
        let incoming = app.tables.cells.containing(.staticText, identifier: "Native incoming peer").firstMatch
        XCTAssertTrue(incoming.waitForExistence(timeout: 10))
        incoming.tap()
        app.buttons["Remove contact"].tap()
        XCTAssertTrue(incoming.waitForNonExistence(timeout: 10))
        app.tabBars.buttons["Messages"].tap()
        let group = app.tables.cells.containing(.staticText, identifier: "Native governance group").firstMatch
        XCTAssertTrue(group.waitForExistence(timeout: 10))
        group.tap()
        app.buttons["Members"].tap()
        app.tables.cells.containing(.staticText, identifier: "Rename group").firstMatch.tap()
        let name = app.alerts.textFields.firstMatch
        let old = name.value as? String ?? ""
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        name.typeText("Native renamed group")
        app.alerts.buttons["Continue"].tap()
        let peer = app.tables.cells.containing(.staticText, identifier: "Native governance peer").firstMatch
        XCTAssertTrue(peer.waitForExistence(timeout: 10))
        peer.tap()
        app.buttons["Transfer ownership"].tap()
        XCTAssertTrue(
            app.tables.cells.containing(.staticText, identifier: "Rename group").firstMatch
                .waitForNonExistence(timeout: 10))
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "native-group-owner-transferred"
        capture.lifetime = .keepAlways
        add(capture)
        app.tables.cells.containing(.staticText, identifier: "Leave group").firstMatch.tap()
        app.buttons["Leave group"].tap()
        XCTAssertTrue(app.buttons["Members"].waitForExistence(timeout: 10))
    }

    func testNotificationPrivacySettings() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language", "en", "--theme", "light"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Settings"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Settings"].tap()
        app.tables.cells.containing(.staticText, identifier: "Notifications").firstMatch.tap()
        let enable = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Enable local alerts"))
            .firstMatch
        XCTAssertTrue(enable.waitForExistence(timeout: 5))
        if enable.label.hasSuffix("Off") {
            enable.tap()
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let allow = springboard.buttons.matching(
                NSPredicate(format: "label IN %@", ["Allow", "允许", "允許"])
            ).firstMatch
            if allow.waitForExistence(timeout: 4) { allow.tap() }
            app.tables.cells.containing(.staticText, identifier: "Notifications").firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Enable local alerts · On"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Message previews · Off"].exists)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "native-notification-default-privacy"
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func choosePublicFile(_ name: String, app: XCUIApplication) {
        let direct = app.cells.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        if direct.waitForExistence(timeout: 5) { direct.tap(); return }
        let tabs = app.tabBars["DOC.browsingModeTabBar"]
        XCTAssertTrue(tabs.waitForExistence(timeout: 8))
        let browse = tabs.buttons.matching(NSPredicate(format: "label IN %@", ["Browse", "浏览", "瀏覽"]))
            .firstMatch
        XCTAssertTrue(browse.waitForExistence(timeout: 5))
        browse.tap()
        let local = app.staticTexts.matching(
            NSPredicate(format: "label IN %@", ["On My iPhone", "我的 iPhone", "我的iPhone", "在我的 iPhone 上"])
        ).firstMatch
        if local.waitForExistence(timeout: 3) { local.tap() }
        let folder = app.cells.containing(.staticText, identifier: "JobsIM").firstMatch
        if folder.waitForExistence(timeout: 3) { folder.tap() }
        let file = app.cells.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        if file.waitForExistence(timeout: 5) { file.tap(); return }
        let text = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5), app.debugDescription)
        text.tap()
    }
    private func chooseAvatarPhoto(app: XCUIApplication, expectsPermission: Bool = false,
                                   fixtureTime: String = "12:34") {
        let album = app.buttons["avatar.source.album"]
        XCTAssertTrue(album.waitForExistence(timeout: 5), app.debugDescription)
        album.tap()

        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = system.buttons.matching(NSPredicate(
            format: "label BEGINSWITH %@ OR label IN %@",
            "Allow Full Access",
            ["Allow Access to All Photos", "Allow", "允许完全访问", "允许访问所有照片", "允许"])).firstMatch
        let asked = allow.waitForExistence(timeout: expectsPermission ? 8 : 2)
        if expectsPermission {
            XCTAssertTrue(asked, system.debugDescription)
        }
        if asked {
            allow.tap()
        }

        // The imported fixtures have timestamps distinct from the stock photos.
        let times = fixtureTime == "13:45" ? ["13:45", "1:45"] : [fixtureTime]
        let stamp = NSCompoundPredicate(orPredicateWithSubpredicates: times.map {
            NSPredicate(format: "label CONTAINS %@", $0)
        })
        let assets = app.images.matching(identifier: "PXGGridLayout-Info")
            .matching(stamp)
        let photo = assets.firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 12), app.debugDescription)
        XCTAssertEqual(assets.count, 1, "Never select an unknown or ambiguous photo")
        XCTAssertTrue(photo.isHittable)
        photo.tap()
        if photo.exists {
            let select = app.navigationBars.buttons.matching(NSPredicate(
                format: "label IN %@", ["Add", "Done", "添加", "完成"])).firstMatch
            if select.exists {
                select.tap()
            }
        }
        XCTAssertTrue(photo.waitForNonExistence(timeout: 8), app.debugDescription)
    }

    func testDemoAvatarPhotoLibraryPermissionAndSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "en", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        avatar.tap()
        chooseAvatarPhoto(app: app, expectsPermission: true)
        XCTAssertTrue(app.tables.cells["personal.profile"].isHittable)
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    func testNativeAvatarGalleryDisplaysUploadedPhotoWithoutPlaceholder() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let run = environment["JOBS_IM_SELF_STATE_RUN"], UUID(uuidString: run) != nil else {
            throw XCTSkip("An isolated HTTPS fixture must authenticate before this test.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile", "s2-" + run, "--language", "en", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "0"
        app.launch()
        defer { app.terminate() }

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        let personal = app.tables["personal.list"]
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        avatar.tap()
        chooseAvatarPhoto(app: app, expectsPermission: true)
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.waitForExistence(timeout: 20))

        let start = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.16))
        let lower = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.83))
        start.press(forDuration: 0.05, thenDragTo: lower)
        let gallery = app.collectionViews["jobs.avatarHistory.gallery"]
        XCTAssertTrue(gallery.waitForExistence(timeout: 5))
        let actualPhoto = gallery.descendants(matching: .any)["avatar.remote"].firstMatch
        XCTAssertTrue(actualPhoto.waitForExistence(timeout: 10))
        XCTAssertTrue(actualPhoto.isHittable)
        XCTAssertFalse(gallery.descendants(matching: .any)["avatar.fallback"].firstMatch.exists)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "native-uploaded-photo-in-expanded-gallery"
        capture.lifetime = .keepAlways
        add(capture)

        lower.press(forDuration: 0.05, thenDragTo: start)
        let restored = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"),
                                                  object: avatar)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 5), .completed)
    }

    func testNativeHistoryAvatarSelectionRefreshesAllOwnSurfaces() throws {
        let env = ProcessInfo.processInfo.environment
        guard let run = env["JOBS_IM_SELF_STATE_RUN"], UUID(uuidString: run) != nil,
              env["JOBS_IM_PROFILE_AVATAR_HISTORY_TEST"] == "1" else {
            throw XCTSkip("Two distinct test photos and an isolated authenticated profile are required.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile", "s2-" + run, "--language", "en", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "0"
        app.launch()
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        let ownTab = tabs.buttons.element(boundBy: 2)
        let contacts = tabs.buttons["Contacts"]
        let messages = tabs.buttons["Messages"]
        ownTab.tap()
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        let priorColor = [255, 238, 107]
        let newColor = [95, 245, 250]
        avatar.tap()
        chooseAvatarPhoto(app: app)
        XCTAssertTrue(waitForAvatarColor(priorColor, on: avatar, in: app))
        avatar.tap()
        chooseAvatarPhoto(app: app, fixtureTime: "13:45")
        XCTAssertTrue(waitForAvatarColor(newColor, on: avatar, in: app))

        let selfContact = app.cells["contacts.self"]
        contacts.tap()
        XCTAssertTrue(selfContact.waitForExistence(timeout: 5))
        selfContact.tap()
        let message = "Own avatar sync " + run.prefix(8)
        let input = app.textFields["Write a message…"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(message)
        app.buttons["Send"].tap()
        XCTAssertTrue(app.staticTexts[message].waitForExistence(timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()

        ownTab.tap()
        let personal = app.tables["personal.list"]
        let start = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.16))
        let lower = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.83))
        start.press(forDuration: 0.05, thenDragTo: lower)
        let gallery = app.collectionViews["jobs.avatarHistory.gallery"]
        XCTAssertTrue(gallery.waitForExistence(timeout: 5))
        if !avatarColor(priorColor, on: gallery, in: app) {
            gallery.swipeLeft()
        }
        XCTAssertTrue(waitForAvatarColor(priorColor, on: gallery, in: app))
        lower.press(forDuration: 0.05, thenDragTo: start)
        XCTAssertTrue(waitForAvatarColor(priorColor, on: avatar, in: app))
        XCTAssertTrue(avatarColor(priorColor, on: ownTab, in: app, tabIcon: true))
        attachAvatarSurface("personal-and-tab", app: app)

        contacts.tap()
        let contactAvatar = selfContact.otherElements["avatar.remote"].firstMatch
        XCTAssertTrue(waitForAvatarColor(priorColor, on: contactAvatar, in: app))
        attachAvatarSurface("own-contact", app: app)
        messages.tap()
        let selfRow = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@", message)).firstMatch
        XCTAssertTrue(selfRow.waitForExistence(timeout: 8))
        let listAvatar = selfRow.otherElements["avatar.remote"].firstMatch
        XCTAssertTrue(waitForAvatarColor(priorColor, on: listAvatar, in: app))
        attachAvatarSurface("own-conversation-list", app: app)
        selfRow.tap()
        let bubble = app.tables.cells.containing(.staticText, identifier: message).firstMatch
        let chatAvatar = bubble.descendants(matching: .any)["avatar.remote"].firstMatch
        XCTAssertTrue(chatAvatar.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(waitForAvatarColor(priorColor, on: chatAvatar, in: app), "Chat avatar shows a different image")
        attachAvatarSurface("own-chat-avatar", app: app)
    }

    private func attachAvatarSurface(_ name: String, app: XCUIApplication) {
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "verified-history-avatar-" + name
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func waitForAvatarColor(_ color: [Int], on element: XCUIElement, in app: XCUIApplication) -> Bool {
        let predicate = NSPredicate { _, _ in self.avatarColor(color, on: element, in: app) }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        return XCTWaiter.wait(for: [expectation], timeout: 12) == .completed
    }

    private func avatarColor(_ color: [Int], on element: XCUIElement, in app: XCUIApplication,
                             tabIcon: Bool = false) -> Bool {
        guard element.exists, element.isHittable,
              let screenshot = app.screenshot().image.cgImage else {
            return false
        }
        let frame = element.frame
        let scale = CGFloat(screenshot.width) / app.frame.width
        let expectedY = tabIcon ? frame.minY + frame.height * 0.36 : frame.midY
        let offsets: [CGFloat] = tabIcon ? [-6, 0, 6] : [0]
        for offset in offsets {
            let area = CGRect(x: floor(frame.midX * scale), y: floor((expectedY + offset) * scale),
                              width: 1, height: 1)
            guard let sample = screenshot.cropping(to: area) else {
                continue
            }
            var pixel = [UInt8](repeating: 0, count: 4)
            let drewPixel = pixel.withUnsafeMutableBytes { bytes in
                guard let context = CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                    bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                    return false
                }
                context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                return true
            }
            if drewPixel, zip(pixel, color).allSatisfy({ abs(Int($0.0) - $0.1) < 32 }) {
                return true
            }
        }
        return false
    }

    func testAvatarPickerAuthenticatedListsAndCurrentDeviceRevocation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language", "en", "--theme", "light", "--ui-test-profile", "picker"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Contacts"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Contacts"].tap()
        XCTAssertTrue(app.staticTexts["Native portrait peer"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.waitForExistence(timeout: 10))
        app.tabBars.buttons["Messages"].tap()
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.waitForExistence(timeout: 10))
        let group = app.tables.cells.containing(.staticText, identifier: "Native picker group").firstMatch
        XCTAssertTrue(group.waitForExistence(timeout: 10))
        group.tap()
        app.buttons["Members"].tap()
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.waitForExistence(timeout: 10))
        let members = XCTAttachment(screenshot: app.screenshot())
        members.name = "native-group-authenticated-member-avatars"
        members.lifetime = .keepAlways
        add(members)
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        let direct = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@", "Native image.png"))
            .firstMatch
        XCTAssertTrue(direct.waitForExistence(timeout: 10))
        direct.tap()
        XCTAssertTrue(app.images["message.image"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.exists)
        let draft = app.textFields["Write a message…"]
        draft.tap()
        draft.typeText("A draft survives native restart")
        app.terminate()
        app.launch()
        let restored = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@", "Native image.png"))
            .firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 10))
        restored.tap()
        XCTAssertEqual(app.textFields["Write a message…"].value as? String, "A draft survives native restart")
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "authenticated-image-avatar-and-restored-draft"
        capture.lifetime = .keepAlways
        add(capture)
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        let profilePhoto = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(profilePhoto.waitForExistence(timeout: 5))
        profilePhoto.tap()
        chooseAvatarPhoto(app: app)
        XCTAssertTrue(app.otherElements["avatar.remote"].waitForExistence(timeout: 15))
        let avatar = XCTAttachment(screenshot: app.screenshot())
        avatar.name = "native-avatar-photo-library-applied"
        avatar.lifetime = .keepAlways
        add(avatar)
        app.tables.cells["personal.settings"].tap()
        app.tables.cells.containing(.staticText, identifier: "Recovery materials").firstMatch.tap()
        XCTAssertTrue(app.alerts.secureTextFields.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Cancel"].tap()
        app.tables.cells.containing(.staticText, identifier: "Export local history").firstMatch.tap()
        let copy = app.cells.matching(NSPredicate(format: "label IN %@", ["Copy", "拷贝", "复制"])).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 8), app.debugDescription)
        let export = XCTAttachment(screenshot: app.screenshot())
        export.name = "native-local-history-export-share-sheet"
        export.lifetime = .keepAlways
        add(export)
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Close", "关闭", "取消", "Cancel"]))
            .firstMatch
        if close.exists {
            close.tap()
        } else {
            let dismiss = app.otherElements["PopoverDismissRegion"]
            XCTAssertTrue(dismiss.exists)
            dismiss.tap()
        }
        app.tables.cells.containing(.staticText, identifier: "Your devices").firstMatch.tap()
        let current = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "device.section.", "This device")).firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 10))
        let currentID = String(current.identifier.dropFirst("device.section.".count))
        let currentDetail = app.tables.cells["device.detail." + currentID + ".deviceIdentifier"]
        XCTAssertFalse(currentDetail.exists)
        current.tap()
        XCTAssertTrue(currentDetail.waitForExistence(timeout: 5))
        XCTAssertFalse(app.tables.cells["device.revoke." + currentID].exists)
        current.tap()
        XCTAssertTrue(currentDetail.waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.tables.cells.containing(.staticText, identifier: "Sign out").firstMatch.tap()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 10))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 10))
    }
    func testCertificateDocumentPickerWithIndependentFingerprint() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language", "en", "--theme", "light"]
        app.launch()
        if app.tabBars.buttons["Settings"].exists {
            app.tabBars.buttons["Settings"].tap()
            app.tables.cells.containing(.staticText, identifier: "Sign out").firstMatch.tap()
        }
        openServerSettings(in: app)
        app.buttons["auth.moreSettings"].tap()
        XCTAssertTrue(app.buttons["auth.ca"].waitForExistence(timeout: 10))
        app.buttons["auth.clearTrust"].tap()
        app.alerts.buttons["Continue"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["auth.connect"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.alerts.buttons["Verify and connect"].exists)
        app.alerts.buttons["Done"].tap()
        app.buttons["auth.ca"].tap()
        choosePublicFile("JobsIM-CA", app: app)
        XCTAssertTrue(app.alerts.textFields.firstMatch.waitForExistence(timeout: 8))
        app.alerts.textFields.firstMatch.tap()
        app.alerts.textFields.firstMatch.typeText(
            "a5303379ba7fafcb197ed761a6ac132c6f9c2e762a06c205bba6d6372cb4a9d8")
        app.alerts.buttons["Continue"].tap()
        XCTAssertTrue(
            app.alerts.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "SHA256")).firstMatch
                .waitForExistence(timeout: 5))
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "native-CA-picker-explicit-instance-confirmation"
        capture.lifetime = .keepAlways
        add(capture)
        app.alerts.buttons["Continue"].tap()
        app.buttons["auth.connect"].tap()
        XCTAssertTrue(app.alerts.buttons["Verify and connect"].waitForExistence(timeout: 10))
        app.alerts.buttons["Verify and connect"].tap()
        XCTAssertTrue(app.staticTexts["Connected"].waitForExistence(timeout: 5))
    }

    func testDemoContactsFirstNavigationAndKeyboardDismissal() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        XCTAssertEqual(tabs.buttons.count, 3)
        XCTAssertEqual(tabs.buttons.element(boundBy: 0).label, "联系人")
        XCTAssertEqual(tabs.buttons.element(boundBy: 1).label, "消息")
        XCTAssertTrue(tabs.buttons.element(boundBy: 0).isSelected)
        let contactsTitles = app.staticTexts.matching(identifier: "联系人").allElementsBoundByIndex.filter {
            $0.isHittable && $0.frame.maxY < tabs.frame.minY
        }
        XCTAssertEqual(contactsTitles.count, 1)
        let search = app.searchFields.firstMatch
        let addFriend = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(addFriend.isHittable)
        XCTAssertLessThan(addFriend.frame.midY, search.frame.minY)
        let destinations = ["newFriends": "新的朋友", "groupChats": "群聊", "starredFriends": "星标朋友"]
        let destinationButtons = destinations.map { key, title in
            let button = app.buttons["contacts." + key]
            XCTAssertTrue(button.isHittable)
            XCTAssertTrue(button.label.hasPrefix(title + "（"))
            XCTAssertEqual(button.isEnabled, !button.label.hasSuffix("（0）"))
            return button
        }
        let ownContact = app.tables.cells["contacts.self"]
        XCTAssertTrue(ownContact.isHittable)
        XCTAssertFalse(ownContact.label.contains("· 自己"))
        search.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        if let disabled = destinationButtons.first(where: { !$0.isEnabled }) {
            disabled.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(ownContact.isHittable)
        } else {
            contactsTitles[0].tap()
        }
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["新建会话"].exists)
        let rootCapture = XCTAttachment(screenshot: app.screenshot())
        rootCapture.name = "demo-contacts-title-counts-and-self-contact"
        rootCapture.lifetime = .keepAlways
        add(rootCapture)

        tabs.buttons.element(boundBy: 1).tap()
        let messageTitle = app.navigationBars.staticTexts["消息"].firstMatch
        XCTAssertTrue(messageTitle.waitForExistence(timeout: 5))
        XCTAssertLessThan(messageTitle.frame.maxY, app.searchFields.firstMatch.frame.minY)
        tabs.buttons.element(boundBy: 0).tap()
        ownContact.tap()
        let ownInput = app.textFields["写一条消息…"]
        XCTAssertTrue(ownInput.waitForExistence(timeout: 5))
        let ownMessage = "Note " + String(UUID().uuidString.prefix(8))
        ownInput.tap()
        ownInput.typeText(ownMessage)
        app.buttons["发送"].tap()
        XCTAssertTrue(app.staticTexts[ownMessage].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()

        let visibleContact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(visibleContact.descendants(matching: .any).matching(identifier: "avatar.fallback").firstMatch.isHittable)
        visibleContact.tap()
        let input = app.textFields["写一条消息…"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        XCTAssertFalse(tabs.isHittable)
        input.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        guard let visibleMessage = app.tables.cells.allElementsBoundByIndex.first(where: { $0.isHittable }) else {
            XCTFail("No visible message cell available for a direct tap")
            return
        }
        visibleMessage.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(input.isHittable)
        XCTAssertTrue(app.buttons["发送"].isHittable)
        let chatCapture = XCTAttachment(screenshot: app.screenshot())
        chatCapture.name = "demo-direct-chat-hidden-tab-cell-tap-dismisses-keyboard"
        chatCapture.lifetime = .keepAlways
        add(chatCapture)
    }

    func testDemoRecallKeepsExistingDraftAndCanRestoreIt() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        let relationshipReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "enabled == YES"), object: app.buttons["删除联系人"])
        XCTAssertEqual(XCTWaiter.wait(for: [relationshipReady], timeout: 5), .completed)
        if app.buttons["解除拉黑"].exists {
            app.buttons["解除拉黑"].tap()
            XCTAssertTrue(app.buttons["拉黑"].waitForExistence(timeout: 5))
        }
        app.navigationBars.buttons.firstMatch.tap()

        let suffix = String(UUID().uuidString.prefix(8))
        let original = "UI recall original " + suffix
        let currentDraft = "UI preserved draft " + suffix
        let input = app.textFields["写一条消息…"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        replaceComposerText(input, with: original, app: app)
        app.buttons["发送"].tap()
        let message = app.staticTexts[original]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(currentDraft)
        message.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        message.press(forDuration: 1.2)
        let edit = app.buttons["撤回后编辑"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        edit.tap()
        let conflict = app.alerts["已有输入草稿"]
        XCTAssertTrue(conflict.waitForExistence(timeout: 5))
        let overwrite = conflict.buttons["覆盖"]
        let keep = conflict.buttons["保存"]
        XCTAssertLessThan(overwrite.frame.midX, keep.frame.midX)
        XCTAssertTrue(message.exists)
        let conflictCapture = XCTAttachment(screenshot: app.screenshot())
        conflictCapture.name = "demo-recall-edit-before-choice-preserves-original-and-draft"
        conflictCapture.lifetime = .keepAlways
        add(conflictCapture)
        keep.tap()
        let originalInEditor = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", original), object: input)
        XCTAssertEqual(XCTWaiter.wait(for: [originalInEditor], timeout: 5), .completed)
        XCTAssertTrue(message.waitForNonExistence(timeout: 5))

        openChineseChatSettings(app)
        let savedDrafts = app.buttons["已保存草稿"]
        XCTAssertTrue(savedDrafts.waitForExistence(timeout: 5))
        if !savedDrafts.isHittable {
            app.scrollViews.firstMatch.swipeUp()
        }
        savedDrafts.tap()
        let draft = app.tables.cells.containing(.staticText, identifier: currentDraft).firstMatch
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        draft.tap()
        XCTAssertTrue(app.alerts["已有输入草稿"].waitForExistence(timeout: 5))
        app.alerts.buttons["取消"].tap()
        XCTAssertTrue(draft.isHittable)
        draft.tap()
        XCTAssertTrue(app.alerts["已有输入草稿"].waitForExistence(timeout: 5))
        app.alerts.buttons["继续"].tap()
        let restored = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", currentDraft), object: input)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 5), .completed)
        let restoreCapture = XCTAttachment(screenshot: app.screenshot())
        restoreCapture.name = "demo-saved-existing-draft-restored-after-explicit-confirmation"
        restoreCapture.lifetime = .keepAlways
        add(restoreCapture)
        replaceComposerText(input, with: "", app: app)
    }

    func testDemoContactIndexKeepsExistingGroupSelected() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.staticTexts["陈羽"].waitForExistence(timeout: 10))
        let index = app.descendants(matching: .any)["contacts.index"].firstMatch
        XCTAssertTrue(index.waitForExistence(timeout: 5))
        let environmentBadge = app.buttons["demo.environment"]
        XCTAssertTrue(environmentBadge.exists)
        XCTAssertFalse(index.frame.intersects(environmentBadge.frame))
        let letterC = index.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 3.5 / 28))
        let letterL = index.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 12.5 / 28))
        let emptyX = index.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 24.5 / 28))
        letterC.tap()
        XCTAssertEqual(index.value as? String, "C")
        letterC.press(forDuration: 0.1, thenDragTo: letterL)
        XCTAssertEqual(index.value as? String, "L")
        emptyX.tap()
        XCTAssertEqual(index.value as? String, "L")
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "contacts-index-selected-group"
        capture.lifetime = .keepAlways
        add(capture)
    }

    func testDemoContactBlockPreservesFriendAndDeletionCancel() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "dark"]
        app.launch()
        defer {
            app.terminate()
        }
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        let relationshipReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "enabled == YES"), object: app.buttons["删除联系人"])
        XCTAssertEqual(XCTWaiter.wait(for: [relationshipReady], timeout: 5), .completed)
        if app.buttons["解除拉黑"].exists {
            app.buttons["解除拉黑"].tap()
            XCTAssertTrue(app.buttons["拉黑"].waitForExistence(timeout: 5))
        }
        app.buttons["拉黑"].tap()
        XCTAssertTrue(app.buttons["解除拉黑"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["删除联系人"].exists)
        let blockedCapture = XCTAttachment(screenshot: app.screenshot())
        blockedCapture.name = "demo-block-preserves-contact-and-remove-action"
        blockedCapture.lifetime = .keepAlways
        add(blockedCapture)
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(contact.waitForExistence(timeout: 5))
        contact.tap()
        openChineseChatSettings(app)
        XCTAssertTrue(app.buttons["解除拉黑"].waitForExistence(timeout: 5))
        app.buttons["解除拉黑"].tap()
        XCTAssertTrue(app.buttons["拉黑"].waitForExistence(timeout: 5))
        app.buttons["删除联系人"].tap()
        let alert = app.alerts["删除联系人"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.staticTexts["删除联系人后无法撤销，合法聊天记录仍保留。"].exists)
        XCTAssertLessThan(alert.buttons["删除"].frame.midX, alert.buttons["手滑"].frame.midX)
        let confirmationCapture = XCTAttachment(screenshot: app.screenshot())
        confirmationCapture.name = "demo-contact-delete-left-right-cancel-protection"
        confirmationCapture.lifetime = .keepAlways
        add(confirmationCapture)
        alert.buttons["手滑"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["删除联系人"].isHittable)
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(contact.waitForExistence(timeout: 5))
        contact.swipeLeft()
        let trailingDelete = app.buttons["删除"].firstMatch
        XCTAssertTrue(trailingDelete.waitForExistence(timeout: 5))
        trailingDelete.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["手滑"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        XCTAssertTrue(contact.isHittable)
    }

    func testDemoUnreadFilterCountFollowsManualUnreadAndRead() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer { app.terminate() }
        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let row = app.tables.cells["conversation.lin"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let navigation = app.navigationBars["消息"]
        let search = app.searchFields.firstMatch
        XCTAssertTrue(navigation.exists)
        XCTAssertTrue(navigation.buttons.allElementsBoundByIndex.isEmpty)
        XCTAssertFalse(app.buttons["messages.groupInvitations"].exists)
        XCTAssertGreaterThanOrEqual(search.frame.minY, navigation.frame.maxY)
        let badge = app.staticTexts["messages.unreadCount"]
        XCTAssertFalse(badge.exists)
        row.press(forDuration: 0.8)
        let unread = app.buttons["标为未读"]
        XCTAssertTrue(unread.waitForExistence(timeout: 5))
        unread.tap()
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        XCTAssertEqual(badge.label, "未读 1")
        let unreadFilter = app.segmentedControls.buttons["未读"]
        XCTAssertTrue(unreadFilter.exists)
        XCTAssertGreaterThanOrEqual(badge.frame.minX, unreadFilter.frame.minX)
        XCTAssertLessThan(badge.frame.midX, unreadFilter.frame.midX)
        XCTAssertLessThan(badge.frame.midY, unreadFilter.frame.midY)
        XCTAssertEqual(badge.frame.width, badge.frame.height, accuracy: 1)
        XCTAssertTrue(row.label.contains("未读 1"))
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "messages-unread-filter-badge"
        capture.lifetime = .keepAlways
        add(capture)
        row.press(forDuration: 0.8)
        let read = app.buttons["标为已读"]
        XCTAssertTrue(read.waitForExistence(timeout: 5))
        read.tap()
        XCTAssertTrue(badge.waitForNonExistence(timeout: 5))
    }

    func testDemoHideConversationRequiresConfirmationAndCanRestore() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "en", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer { app.terminate() }
        let messages = app.tabBars.buttons["Messages"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let inbox = app.tables["messages.list"]
        let conversation = inbox.cells["conversation.lin"]
        let hiddenFolder = inbox.cells["conversation.hidden.folder"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.swipeLeft()
        XCTAssertTrue(app.buttons["Hide"].waitForExistence(timeout: 4))
        app.buttons["Hide"].tap()
        let prompt = app.alerts["Hide"]
        XCTAssertTrue(prompt.waitForExistence(timeout: 5))
        XCTAssertTrue(prompt.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Messages → All → Hidden chats")).firstMatch.exists)
        prompt.buttons["Cancel"].tap()
        XCTAssertTrue(conversation.exists)
        XCTAssertFalse(hiddenFolder.exists)

        conversation.swipeLeft()
        app.buttons["Hide"].tap()
        XCTAssertTrue(prompt.waitForExistence(timeout: 5))
        prompt.buttons["Hide"].tap()
        XCTAssertTrue(hiddenFolder.waitForExistence(timeout: 5))
        XCTAssertTrue(conversation.waitForNonExistence(timeout: 5))
        hiddenFolder.tap()
        let hidden = app.tables["messages.hiddenList"].cells["conversation.lin"]
        XCTAssertTrue(hidden.waitForExistence(timeout: 5))
        hidden.tap()
        let restore = app.alerts["Show again"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        restore.buttons["Show again"].tap()
        XCTAssertTrue(conversation.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.tables["messages.hiddenList"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(hiddenFolder.exists)
    }

    func testDemoMessageFiltersAlignAndSwipeWithoutStealingRowActions() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer { app.terminate() }
        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()

        let header = app.navigationBars["消息"]
        let search = app.searchFields["messages.search"]
        let filters = app.segmentedControls["messages.filters"]
        let list = app.tables["messages.list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        XCTAssertEqual(search.frame.minX, filters.frame.minX, accuracy: 1)
        XCTAssertEqual(search.frame.maxX, filters.frame.maxX, accuracy: 1)
        XCTAssertGreaterThanOrEqual(search.frame.minY, header.frame.maxY)
        XCTAssertLessThanOrEqual(search.frame.minY - header.frame.maxY, 8)
        XCTAssertTrue(filters.buttons["全部"].isSelected)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "messages-search-filters-aligned"
        capture.lifetime = .keepAlways
        add(capture)

        let leading = list.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.70))
        let trailing = list.coordinate(withNormalizedOffset: CGVector(dx: 0.61, dy: 0.70))
        trailing.press(forDuration: 0.1, thenDragTo: leading)
        XCTAssertTrue(filters.buttons["未读"].isSelected)
        trailing.press(forDuration: 0.1, thenDragTo: leading)
        XCTAssertTrue(filters.buttons["群组"].isSelected)
        let group = list.cells["conversation.studio"]
        XCTAssertTrue(group.waitForExistence(timeout: 5))
        XCTAssertFalse(list.cells["conversation.lin"].exists)

        leading.press(forDuration: 0.1, thenDragTo: trailing)
        XCTAssertTrue(filters.buttons["未读"].isSelected)
        filters.buttons["全部"].tap()
        let row = list.cells["conversation.lin"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        let readAction = app.buttons["标为未读"]
        XCTAssertTrue(readAction.waitForExistence(timeout: 5))
        XCTAssertTrue(filters.buttons["全部"].isSelected)
        row.swipeRight()
        XCTAssertTrue(readAction.waitForNonExistence(timeout: 5))

        let laneStart = row.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.5))
        let laneEnd = row.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
        laneStart.press(forDuration: 0.1, thenDragTo: laneEnd)
        XCTAssertTrue(filters.buttons["未读"].isSelected)

        let verticalStart = list.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.68))
        let verticalEnd = list.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.28))
        verticalStart.press(forDuration: 0.1, thenDragTo: verticalEnd)
        XCTAssertTrue(filters.buttons["未读"].isSelected)
        search.tap()
        search.typeText("jobs-filter-query")
        let queryStart = list.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.25))
        let queryEnd = list.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.25))
        queryStart.press(forDuration: 0.1, thenDragTo: queryEnd)
        XCTAssertTrue(filters.buttons["未读"].isSelected)
        XCTAssertEqual(search.value as? String, "jobs-filter-query")
    }

    func testDemoTabBackTitlesAndDraftDoesNotSetUnread() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        let add = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let back = app.navigationBars.buttons["tab.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertEqual(back.label, "联系人")
        back.tap()

        let messages = tabs.buttons["消息"]
        messages.tap()
        app.tables.cells["conversation.notes"].tap()
        XCTAssertEqual(back.label, "消息")
        let input = app.textFields["写一条消息…"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("draft without unread")
        back.tap()
        let draftRow = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@", "draft without unread")).firstMatch
        XCTAssertTrue(draftRow.waitForExistence(timeout: 5))
        XCTAssertFalse((messages.value as? String ?? "").contains("条新消息"))

        let personal = tabs.buttons.element(boundBy: 2)
        XCTAssertNotEqual(personal.label, "个人中心")
        personal.tap()
        app.cells["personal.settings"].tap()
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertEqual(back.label, "个人中心")
        let settings = app.tables["settings.list"]
        let account = settings.cells["settings.settingsAccountSecurity"]
        for _ in 0..<4 where !account.isHittable {
            settings.swipeUp()
        }
        account.tap()
        XCTAssertTrue(app.navigationBars["账号安全"].waitForExistence(timeout: 5))
        XCTAssertEqual(back.label, "个人中心")
        back.tap()
        XCTAssertTrue(account.waitForExistence(timeout: 5))
    }

    func testDemoComposerPanelsPageToolsAndReuseEmoji() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Relaunch the demo's on-disk store to verify that recent emoji persist.
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer { app.terminate() }

        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        app.tables.cells["conversation.notes"].tap()
        let tools = app.buttons["chat.composerTools"]
        let emoji = app.buttons["chat.composerEmoji"]
        XCTAssertTrue(tools.waitForExistence(timeout: 5))
        tools.tap()
        let toolPages = app.scrollViews["chat.composer.toolPages"]
        XCTAssertTrue(toolPages.waitForExistence(timeout: 5))
        let firstRow = ["photos", "camera", "call", "location"]
            .map { app.buttons["chat.composer.tool." + $0] }
        let secondRow = ["transfer", "saved", "card", "file"]
            .map { app.buttons["chat.composer.tool." + $0] }
        XCTAssertTrue((firstRow + secondRow).allSatisfy(\.isHittable))
        XCTAssertLessThan(firstRow[0].frame.midY, secondRow[0].frame.midY)
        for row in [firstRow, secondRow] {
            XCTAssertEqual(row.map(\.frame.midX), row.map(\.frame.midX).sorted())
            XCTAssertEqual(row.first?.frame.midY, row.last?.frame.midY)
        }
        XCTAssertGreaterThan(toolPages.frame.minY, tools.frame.midY)
        let demoBadge = app.buttons["demo.environment"]
        XCTAssertTrue(demoBadge.exists)
        XCTAssertLessThan(demoBadge.frame.maxY, toolPages.frame.minY)
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(toolPages.waitForExistence(timeout: 5))
        XCTAssertTrue(firstRow[0].isHittable)
        let toolCapture = XCTAttachment(screenshot: app.screenshot())
        toolCapture.name = "chat-composer-first-tool-page"
        toolCapture.lifetime = .keepAlways
        add(toolCapture)

        let transferNotice = app.staticTexts["功能开发中，敬请期待…"]
        XCTAssertFalse(transferNotice.exists)
        secondRow[0].tap()
        XCTAssertTrue(transferNotice.waitForExistence(timeout: 3))
        XCTAssertTrue(transferNotice.waitForNonExistence(timeout: 4))
        toolPages.swipeLeft()
        let nextTool = app.buttons["chat.composer.tool.video"]
        let nextPage = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == YES"), object: nextTool)
        XCTAssertEqual(XCTWaiter.wait(for: [nextPage], timeout: 5), .completed)
        XCTAssertFalse(firstRow[0].isHittable)

        emoji.tap()
        XCTAssertTrue(toolPages.waitForNonExistence(timeout: 5))
        let categories = app.segmentedControls["chat.composer.emojiCategories"]
        XCTAssertTrue(categories.waitForExistence(timeout: 5))
        XCTAssertEqual(categories.buttons.count, 2)
        XCTAssertLessThan(demoBadge.frame.maxY, categories.frame.minY)
        categories.buttons["所有表情"].tap()
        let smile = app.descendants(matching: .any)["chat.composer.emoji.😀"].firstMatch
        XCTAssertTrue(smile.waitForExistence(timeout: 5))
        smile.tap()
        let input = app.textFields["写一条消息…"]
        XCTAssertTrue((input.value as? String ?? "").contains("😀"))
        categories.buttons["最近使用"].tap()
        XCTAssertTrue(smile.waitForExistence(timeout: 5))
        let emojiCapture = XCTAttachment(screenshot: app.screenshot())
        emojiCapture.name = "chat-composer-recent-emoji"
        emojiCapture.lifetime = .keepAlways
        add(emojiCapture)

        app.tables.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.65)).tap()
        XCTAssertTrue(categories.waitForNonExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        app.tables.cells["conversation.notes"].tap()
        XCTAssertTrue(emoji.waitForExistence(timeout: 5))
        emoji.tap()
        XCTAssertTrue(categories.buttons["最近使用"].isSelected)
        XCTAssertTrue(smile.waitForExistence(timeout: 5))
    }

    func testDemoAddFriendSearchDismissesWithoutEatingTouches() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let button = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let keyboard = app.keyboards.firstMatch
        search.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        app.tables.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.18)).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        search.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
    }

    func testDemoVoiceRecordingBecomesAPlayableChatMessage() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launchArguments = ["--demo", "--language", "en", "--theme", "light"]
        app.launch()
        defer { app.terminate() }
        let conversation = app.tables.cells["conversation.lin"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 10))
        conversation.tap()
        let mode = app.buttons["chat.composerMode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 5))
        mode.tap()
        let hold = app.buttons["chat.composerHold"]
        XCTAssertTrue(hold.waitForExistence(timeout: 5))
        hold.tap()
        let voice = app.buttons["message.voice"].firstMatch
        XCTAssertFalse(voice.exists)
        hold.press(forDuration: 20)
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let permission = board.alerts.buttons.matching(NSPredicate(format: "label IN %@", ["Allow", "OK", "允许", "好"])).firstMatch
        if permission.waitForExistence(timeout: 2) {
            permission.tap()
            XCTAssertFalse(voice.exists)
            hold.press(forDuration: 20)
        }
        XCTAssertTrue(voice.waitForExistence(timeout: 8))
        XCTAssertFalse(voice.label.contains(".m4a"))
        let track = app.descendants(matching: .any).matching(identifier: "message.voice.waveform").firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 4))
        voice.tap()
        let player = app.buttons["voice.playback.toggle"]
        XCTAssertTrue(player.waitForExistence(timeout: 4), app.debugDescription)
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Pause"), object: player)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 4), .completed)
        player.tap()
        XCTAssertEqual(player.label, "Play")
        let rate = app.buttons["voice.playback.rate"]
        for expected in ["2×", "3×", "5×", "1×"] {
            rate.tap()
            XCTAssertEqual(rate.value as? String, expected)
        }
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.17, dy: 0.5)).press(
            forDuration: 0.05, thenDragTo: track.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.5)))
        XCTAssertEqual(player.label, "Play")
        let progress = (track.value as? String ?? "").filter(\.isNumber)
        XCTAssertTrue((60...85).contains(Int(progress) ?? 0))
        app.buttons["voice.playback.close"].tap()
        XCTAssertTrue(player.waitForNonExistence(timeout: 4))
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.9)
        let remove = app.buttons["Delete"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["Reply"].exists)
        XCTAssertTrue(app.buttons["Pin message"].exists)
        XCTAssertTrue(app.buttons["Recall"].exists)
        remove.tap()
        let confirmation = app.alerts["Delete"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 4))
        confirmation.buttons["Cancel"].tap()
        XCTAssertTrue(voice.exists)
        voice.press(forDuration: 0.9)
        app.buttons["Delete"].tap()
        XCTAssertTrue(confirmation.waitForExistence(timeout: 4))
        confirmation.buttons["Delete"].tap()
        XCTAssertTrue(voice.waitForNonExistence(timeout: 4))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        XCTAssertTrue(mode.waitForExistence(timeout: 5))
        XCTAssertFalse(voice.exists)
    }

    func testDemoAvatarLongPressOpensReadOnlyPeerProfile() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        let inbound = app.tables.cells.containing(.staticText, identifier: "那就沿着河边慢慢走吧。").firstMatch
        XCTAssertTrue(inbound.waitForExistence(timeout: 5))
        for _ in 0..<5 where !inbound.isHittable {
            app.tables.firstMatch.swipeDown()
        }
        let avatar = inbound.descendants(matching: .any).matching(identifier: "avatar.fallback").firstMatch
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        XCTAssertTrue(avatar.isHittable)
        avatar.tap()
        let username = app.textFields["profile.username"]
        XCTAssertTrue(username.waitForExistence(timeout: 5))
        XCTAssertFalse(username.isEnabled)
        let nickname = app.cells["profile.nickname"]
        XCTAssertTrue(nickname.exists)
        nickname.tap()
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertTrue(app.staticTexts["仅显示当前有权查看的资料"].exists)
        XCTAssertFalse(app.buttons["profile.save"].isHittable)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "avatar.fallback").firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "avatar.remote").firstMatch.exists)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "demo-peer-avatar-tap-read-only-profile"
        capture.lifetime = .keepAlways
        add(capture)
    }

    func testDemoPersonalSavedSettingsDarkAppearanceAndFirstTab() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        XCTAssertEqual(tabs.buttons.count, 3)
        XCTAssertEqual(tabs.buttons.element(boundBy: 0).label, "联系人")
        tabs.buttons.element(boundBy: 2).tap()
        let saved = app.tables.cells["personal.saved"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertTrue(app.tables.cells["personal.profile"].staticTexts["我的档案"].exists)
        XCTAssertTrue(app.tables.cells["personal.settings"].exists)
        saved.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["我的收藏"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.tables.cells["personal.settings"].tap()
        let theme = app.tables.cells["settings.theme"]
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        theme.tap()
        let dark = app.buttons["黑夜"]
        XCTAssertTrue(dark.waitForExistence(timeout: 5))
        dark.tap()
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        XCTAssertTrue(theme.isHittable)
        XCTAssertTrue(theme.staticTexts["黑夜"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tables.cells["settings.language"].isHittable)
        let settingsCapture = XCTAttachment(screenshot: app.screenshot())
        settingsCapture.name = "demo-dark-settings-retained-after-appearance-change"
        settingsCapture.lifetime = .keepAlways
        add(settingsCapture)

        for (option, pictureName) in [
            ("白天", "settings-switched-back-to-light-detail-and-cells"),
            ("跟随系统", "settings-system-choice-detail-and-current-effective-appearance"),
            ("黑夜", "settings-repeated-dark-choice-detail-and-cells"),
        ] {
            theme.tap()
            let choice = app.buttons[option]
            XCTAssertTrue(choice.waitForExistence(timeout: 5))
            choice.tap()
            XCTAssertTrue(theme.staticTexts[option].waitForExistence(timeout: 5))
            let picture = XCTAttachment(screenshot: app.screenshot())
            picture.name = pictureName
            picture.lifetime = .keepAlways
            add(picture)
        }

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.tables.cells["personal.settings"].waitForExistence(timeout: 5))
        let personalCapture = XCTAttachment(screenshot: app.screenshot())
        personalCapture.name = "personal-center-dark-cells-after-repeated-theme-switches"
        personalCapture.lifetime = .keepAlways
        add(personalCapture)
        tabs.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(tabs.buttons.element(boundBy: 0).isSelected)
        XCTAssertTrue(app.tables.cells["conversation.lin"].waitForExistence(timeout: 5))
        for title in ["新的朋友", "群聊", "星标朋友"] {
            XCTAssertTrue(app.buttons[title].isHittable)
        }
        let contactsCapture = XCTAttachment(screenshot: app.screenshot())
        contactsCapture.name = "demo-dark-contacts-first-tab-after-settings"
        contactsCapture.lifetime = .keepAlways
        add(contactsCapture)
    }

    func testDemoExitToUnauthenticatedAppDoorLoginRegistrationRail() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        let environment = app.buttons["demo.environment"]
        XCTAssertTrue(environment.waitForExistence(timeout: 5))
        let origin = environment.frame
        let from = environment.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: -70, dy: 80)))
        XCTAssertNotEqual(environment.frame, origin)
        XCTAssertFalse(app.staticTexts["演示空间"].exists)
        environment.tap()
        let connectionWarning = app.alerts.firstMatch
        if connectionWarning.waitForExistence(timeout: 2) {
            XCTAssertTrue(connectionWarning.buttons["取消"].exists)
            XCTAssertTrue(connectionWarning.buttons["跳转设置"].exists)
            connectionWarning.buttons["取消"].tap()
        }
        let primary = app.buttons["auth.primary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 10),
            "Requires the dedicated simulator with no saved formal session; do not sign out a real account")
        XCTAssertEqual(primary.label, "登录")
        XCTAssertTrue(app.textFields["auth.username"].isHittable)
        XCTAssertTrue(app.secureTextFields["auth.password"].isHittable)
        let confirmation = app.secureTextFields["auth.confirmPassword"]
        XCTAssertFalse(confirmation.isHittable)
        let rail = app.buttons["auth.modeSwitch"]
        XCTAssertTrue(rail.isHittable)
        let loginCapture = XCTAttachment(screenshot: app.screenshot())
        loginCapture.name = "demo-exit-unauthenticated-AppDoor-login-right-rail"
        loginCapture.lifetime = .keepAlways
        add(loginCapture)

        rail.tap()
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        XCTAssertTrue(confirmation.isHittable)
        XCTAssertEqual(primary.label, "注册")
        XCTAssertLessThan(rail.frame.midX, app.textFields["auth.username"].frame.midX)
        let registrationCapture = XCTAttachment(screenshot: app.screenshot())
        registrationCapture.name = "AppDoor-registration-left-rail-confirm-password-visible"
        registrationCapture.lifetime = .keepAlways
        add(registrationCapture)

        rail.tap()
        XCTAssertEqual(primary.label, "登录")
        XCTAssertFalse(confirmation.isHittable)
        XCTAssertGreaterThan(rail.frame.midX, app.textFields["auth.username"].frame.midX)
        let restoredCapture = XCTAttachment(screenshot: app.screenshot())
        restoredCapture.name = "AppDoor-login-restored-confirm-password-hidden"
        restoredCapture.lifetime = .keepAlways
        add(restoredCapture)
    }
    private func replaceComposerText(_ input: XCUIElement, with value: String, app: XCUIApplication) {
        input.tap()
        let existing = input.value as? String ?? ""
        if !existing.isEmpty && existing != "写一条消息…" {
            input.press(forDuration: 1.2)
            let predicate = NSPredicate(format: "label IN %@", ["Select All", "全选", "選取全部", "全選"])
            let item = app.menuItems.matching(predicate).firstMatch
            let button = app.buttons.matching(predicate).firstMatch
            if item.waitForExistence(timeout: 1) {
                item.tap()
            } else {
                XCTAssertTrue(button.waitForExistence(timeout: 4), app.debugDescription)
                button.tap()
            }
        }
        input.typeText(value.isEmpty ? XCUIKeyboardKey.delete.rawValue : value)
        if !value.isEmpty {
            XCTAssertEqual(input.value as? String, value)
        }
    }


    func testDemoReportSystemPickerPrivateCopyPreviewRemovalAndSubmit() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        let report = app.buttons["举报"]
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        report.tap()
        let reason = app.textViews.firstMatch
        XCTAssertTrue(reason.waitForExistence(timeout: 5))
        reason.tap()
        reason.typeText("UI demo report fixture " + String(UUID().uuidString.prefix(8)))
        let material = app.tables.cells.containing(.staticText, identifier: "JobsIM-UI-Report-Fixture-20261118.png").firstMatch

        func pickOnlyLocalFixture() throws {
            let addMedia = app.buttons["添加图片或视频"]
            XCTAssertTrue(addMedia.waitForExistence(timeout: 5))
            if !addMedia.isHittable {
                app.scrollViews.firstMatch.swipeUp()
            }
            addMedia.tap()
            // 只选择本任务导入且SHA已核对的AppIcon；创建时间来自该副本的Photos元数据。
            let fixtures = app.images.matching(identifier: "PXGGridLayout-Info").matching(
                NSPredicate(format: "label CONTAINS %@", "11月18日, 15:09"))
            XCTAssertTrue(fixtures.firstMatch.waitForExistence(timeout: 8), app.debugDescription)
            XCTAssertEqual(fixtures.count, 1, "Never select an unknown or ambiguous photo")
            let asset = fixtures.firstMatch
            XCTAssertTrue(asset.isHittable)
            let pickerSnapshot = XCTAttachment(screenshot: app.screenshot())
            pickerSnapshot.name = "native-PHPicker-only-AppIcon-fixture-before-selection"
            pickerSnapshot.lifetime = .keepAlways
            add(pickerSnapshot)
            asset.tap()
            let accept = app.navigationBars.buttons.matching(
                NSPredicate(format: "label BEGINSWITH %@ OR label == %@", "添加", "完成")
            ).firstMatch
            XCTAssertTrue(accept.waitForExistence(timeout: 5), app.debugDescription)
            accept.tap()
            // The provider callback must have copied its expiring URL before this material row appears.
            XCTAssertTrue(material.waitForExistence(timeout: 15), app.debugDescription)
            let metadata = material.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "image/")).firstMatch
            XCTAssertTrue(metadata.exists)
            XCTAssertGreaterThan(metadata.frame.height, 10)
            XCTAssertTrue(metadata.label.range(of: "[1-9][0-9]* B", options: .regularExpression) != nil,
                "The material must show a visible nonzero staged-file size")
        }

        try pickOnlyLocalFixture()
        let stagedMetadata = XCTAttachment(string: material.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " | "))
        stagedMetadata.name = "report-staged-system-filename-MIME-and-size"
        stagedMetadata.lifetime = .keepAlways
        add(stagedMetadata)
        material.tap()
        let closePreview = app.buttons["report.preview.close"]
        XCTAssertTrue(closePreview.waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertGreaterThanOrEqual(closePreview.frame.width, 64)
        XCTAssertLessThanOrEqual(closePreview.frame.height, 48)
        // 验证系统已加载图片画布，不把预览容器出现当成材料已显示。
        let previewCanvas = app.otherElements["com.apple.paper.imageCanvasElementView"]
        XCTAssertTrue(previewCanvas.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(previewCanvas.images.firstMatch.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(previewCanvas.frame.width, 100)
        XCTAssertGreaterThan(previewCanvas.frame.height, 100)
        let previewTree = XCTAttachment(string: app.debugDescription)
        previewTree.name = "report-QuickLook-rendered-accessibility-tree"
        previewTree.lifetime = .keepAlways
        add(previewTree)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "report-private-copy-QuickLook-after-PHPicker-dismissed"
        preview.lifetime = .keepAlways
        add(preview)
        closePreview.tap()
        XCTAssertTrue(material.waitForExistence(timeout: 5))
        material.swipeLeft()
        let remove = app.buttons["删除"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        XCTAssertTrue(material.waitForNonExistence(timeout: 5))
        let removed = XCTAttachment(screenshot: app.screenshot())
        removed.name = "report-selected-material-removed-before-submit"
        removed.lifetime = .keepAlways
        add(removed)

        // Re-select the same sole fixture so demo submission still validates one actual material.
        try pickOnlyLocalFixture()
        let submit = app.buttons["提交举报"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        if !submit.isHittable {
            app.scrollViews.firstMatch.swipeUp()
        }
        submit.tap()
        let confirmation = app.alerts["提交举报"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        XCTAssertTrue(confirmation.staticTexts["举报材料 · 1 / 0"].exists)
        confirmation.buttons["继续"].tap()
        let completed = app.alerts["完成"]
        XCTAssertTrue(completed.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(completed.staticTexts["演示空间"].exists)
        let success = XCTAttachment(screenshot: app.screenshot())
        success.name = "demo-report-one-real-material-submitted-without-formal-API"
        success.lifetime = .keepAlways
        add(success)
        completed.buttons["完成"].tap()
        XCTAssertTrue(material.waitForNonExistence(timeout: 5))
        let submitted = app.buttons["举报已受理"]
        XCTAssertTrue(submitted.waitForExistence(timeout: 5))
        XCTAssertFalse(submitted.isEnabled)
    }
    func testDemoInspectReportPhotoFixtureOnly() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        app.buttons["举报"].tap()
        let addMedia = app.buttons["添加图片或视频"]
        XCTAssertTrue(addMedia.waitForExistence(timeout: 5))
        addMedia.tap()
        XCTAssertTrue(app.images.matching(identifier: "PXGGridLayout-Info").firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = "picker-inspection-existing-stock-and-new-AppIcon-no-selection"
        picture.lifetime = .keepAlways
        add(picture)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "picker-inspection-accessibility-tree-no-selection"
        tree.lifetime = .keepAlways
        add(tree)
    }


    func testAuthSettingsPasswordEyesAndRememberLayout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "dark"]
        app.launch()
        defer {
            app.terminate()
        }
        let environment = app.buttons["demo.environment"]
        XCTAssertTrue(environment.waitForExistence(timeout: 10))
        environment.tap()
        if app.alerts.firstMatch.waitForExistence(timeout: 2) {
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.buttons["取消"].exists)
            XCTAssertTrue(alert.buttons["跳转设置"].exists)
            // 提示须保持到用户作选择，不能数秒后自行消失。
            let retained = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true"), object: alert)
            XCTAssertEqual(XCTWaiter.wait(for: [retained], timeout: 2), .completed)
            alert.buttons["取消"].tap()
        }
        let gear = app.buttons["auth.settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["auth.address"].exists)
        XCTAssertTrue(app.staticTexts["Jobs荣誉出品"].exists)
        for title in ["重新验证身份", "核对原改密结果", "只核对原申请", "登录帮助与原操作核对", "已启用双重验证?"] {
            XCTAssertFalse(app.buttons[title].exists, title)
        }
        XCTAssertFalse(app.buttons["auth.help"].exists)
        XCTAssertFalse(app.textFields["auth.otp"].exists)
        let remember = app.buttons["auth.rememberPassword"]
        XCTAssertTrue(remember.isHittable)
        XCTAssertGreaterThanOrEqual(remember.frame.height + 0.001, 44)
        let recover = app.buttons["auth.recover"]
        XCTAssertTrue(recover.isHittable)
        XCTAssertLessThan(remember.frame.midX, recover.frame.midX)
        let heading = app.staticTexts["auth.cardTitle"]
        let cardScroll = app.scrollViews["auth.cardScroll"]
        XCTAssertTrue(cardScroll.exists)
        let headingY = heading.frame.minY
        cardScroll.swipeUp()
        XCTAssertEqual(heading.frame.minY, headingY, accuracy: 1)
        cardScroll.swipeDown()
        XCTAssertEqual(heading.frame.minY, headingY, accuracy: 1)
        let password = app.secureTextFields["auth.password"]
        XCTAssertTrue(password.isHittable)
        let passwordEye = app.buttons["auth.password.visibility"]
        XCTAssertGreaterThanOrEqual(passwordEye.frame.width + 0.001, 44)
        XCTAssertGreaterThanOrEqual(passwordEye.frame.height + 0.001, 44)
        XCTAssertEqual(heading.frame.midX, password.frame.midX, accuracy: 3)
        XCTAssertLessThan(heading.frame.height, 34)
        password.tap()
        password.typeText("Fixture123!")
        app.buttons["auth.password.visibility"].tap()
        XCTAssertTrue(app.textFields["auth.password"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.textFields["auth.password"].value as? String, "Fixture123!")
        app.buttons["auth.password.visibility"].tap()
        XCTAssertTrue(app.secureTextFields["auth.password"].exists)
        password.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        heading.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        remember.tap()
        XCTAssertTrue(remember.isSelected)
        remember.tap()
        XCTAssertFalse(remember.isSelected)
        gear.tap()
        XCTAssertTrue(app.tables["settings.list"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.cells["settings.connection"].exists)
        XCTAssertTrue(app.switches["auth.settings.demo"].exists)
        XCTAssertFalse(app.buttons["auth.settings.reauthenticate"].exists)
        let settingsCapture = XCTAttachment(screenshot: app.screenshot())
        settingsCapture.name = "auth-settings-separate-connection-and-demo-switch"
        settingsCapture.lifetime = .keepAlways
        add(settingsCapture)
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["auth.modeSwitch"].tap()
        let confirmation = app.secureTextFields["auth.confirmPassword"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Jobs荣誉出品"].exists)
        let registrationUsername = app.textFields["auth.username"]
        registrationUsername.tap()
        registrationUsername.typeText("ui-fixture\n")
        let registrationPassword = app.secureTextFields["auth.password"]
        XCTAssertTrue(registrationPassword.isHittable)
        XCTAssertLessThanOrEqual(registrationPassword.frame.maxY, app.keyboards.firstMatch.frame.minY + 1)
        registrationPassword.typeText("X\n")
        XCTAssertTrue(confirmation.isHittable)
        XCTAssertLessThanOrEqual(confirmation.frame.maxY, app.keyboards.firstMatch.frame.minY + 1)
        confirmation.typeText("Fixture123!X\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["auth.confirmPassword.visibility"].tap()
        XCTAssertTrue(app.textFields["auth.confirmPassword"].exists)
        let formCapture = XCTAttachment(screenshot: app.screenshot())
        formCapture.name = "auth-frosted-card-photo-background-centered-register-eyes"
        formCapture.lifetime = .keepAlways
        add(formCapture)
    }

    func testSettingsFontSheetStaysOpenAndNotificationShowsCurrentValue() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "en", "--theme", "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.settings"].tap()
        let settings = app.tables["settings.list"]
        let font = settings.cells["settings.font"]
        XCTAssertTrue(font.waitForExistence(timeout: 5))
        for (preset, title) in [("large", "Large"), ("small", "Small"), ("standard", "Standard")] {
            if !app.tables["settings.font.list"].exists {
                font.tap()
            }
            let sizes = app.tables["settings.font.list"]
            XCTAssertTrue(sizes.waitForExistence(timeout: 5))
            XCTAssertEqual(sizes.cells.count, 3)
            sizes.cells["settings.font." + preset].tap()
            XCTAssertTrue(sizes.exists)
            app.buttons["settings.font.done"].tap()
            XCTAssertTrue(font.staticTexts[title].waitForExistence(timeout: 5))
        }
        let notifications = settings.cells["settings.notifications"]
        for _ in 0..<3 where !notifications.isHittable {
            settings.swipeUp()
        }
        XCTAssertTrue(notifications.isHittable)
        let actual = notifications.value as? String
        let next = actual == "On" ? "Off" : "On"
        notifications.tap()
        XCTAssertTrue(app.staticTexts["Notifications · " + next].waitForExistence(timeout: 2))
        XCTAssertEqual(notifications.value as? String, next)
        XCTAssertFalse(app.sheets.firstMatch.exists)
        let preview = settings.cells["settings.notificationPreview"]
        let expected = preview.value as? String == "On" ? "Off" : "On"
        preview.tap()
        XCTAssertTrue(app.staticTexts["Message previews · " + expected].waitForExistence(timeout: 2))
        XCTAssertEqual(preview.value as? String, expected)
        XCTAssertTrue(settings.exists)
    }

    func testSettingsSectionsDataAndRecoveryRoutes() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "en", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer { app.terminate() }
        let personal = app.tabBars.firstMatch.buttons.element(boundBy: 2)
        XCTAssertTrue(personal.waitForExistence(timeout: 10))
        personal.tap()
        app.cells["personal.settings"].tap()
        let table = app.tables["settings.list"]
        let basic = table.buttons["settings.group.settingsBasic"]
        let notifications = table.cells["settings.notifications"]
        XCTAssertTrue(basic.waitForExistence(timeout: 5))
        basic.tap()
        XCTAssertTrue(notifications.waitForNonExistence(timeout: 3))
        basic.tap()
        XCTAssertTrue(notifications.waitForExistence(timeout: 3))
        XCTAssertFalse(table.cells["settings.selfState"].exists)

        let account = table.cells["settings.settingsAccountSecurity"]
        let data = table.cells["settings.settingsDataTools"]
        for _ in 0..<4 where !data.isHittable {
            table.swipeUp()
        }
        data.tap()
        XCTAssertTrue(table.cells["settings.dataExport"].waitForExistence(timeout: 5))
        XCTAssertTrue(table.cells["settings.personalMigration"].exists)
        XCTAssertTrue(table.cells["settings.backup"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        for _ in 0..<4 where !account.isHittable {
            table.swipeDown()
        }
        account.tap()
        XCTAssertTrue(table.cells["settings.accountDeletion"].waitForExistence(timeout: 5))
        XCTAssertTrue(table.cells["settings.passwordChange"].exists)
        table.cells["settings.recoveryCodes"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings.recovery.instructions"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["settings.recovery.continue"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings.recovery.materials"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.secureTextFields.firstMatch.exists)
    }

    func testDemoPersonalAvatarExpandsAndReopensSettings() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        let table = app.tables["personal.list"]
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        let start = table.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.16))
        let lower = table.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.83))
        start.press(forDuration: 0.05, thenDragTo: lower)
        let gallery = app.collectionViews["jobs.avatarHistory.gallery"]
        XCTAssertTrue(gallery.waitForExistence(timeout: 5))
        XCTAssertTrue(gallery.isHittable)
        XCTAssertFalse(avatar.isHittable)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "personal-avatar-expanded-default-logo"
        capture.lifetime = .keepAlways
        add(capture)
        lower.press(forDuration: 0.05, thenDragTo: start)
        let collapsed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: avatar)
        XCTAssertEqual(XCTWaiter.wait(for: [collapsed], timeout: 5), .completed)
        avatar.tap()
        XCTAssertTrue(app.buttons["avatar.source.album"].waitForExistence(timeout: 5))
    }

    func testDemoFoundationDebugSettingsAndCrashSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "dark"]
        app.launch()
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.settings"].tap()
        let settings = app.tables["settings.list"]
        let shareLocation = settings.switches["settings.locationSwitch"]
        XCTAssertTrue(shareLocation.waitForExistence(timeout: 5))
        XCTAssertEqual(shareLocation.value as? String, "0")
        XCTAssertFalse(settings.cells["settings.logout"].exists)
        let crashEntry = settings.cells["settings.crashReports"]
        for _ in 0..<5 where !crashEntry.isHittable { settings.swipeUp() }
        XCTAssertTrue(crashEntry.isHittable)
        XCTAssertTrue(settings.buttons["settings.group.settingsDebug"].exists)
        crashEntry.tap()

        let logs = app.tables["crashReports.list"]
        let first = logs.cells["crashReports.row." + String(repeating: "a", count: 64)]
        let second = logs.cells["crashReports.row." + String(repeating: "b", count: 64)]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(second.exists)
        XCTAssertTrue(first.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "秒")).firstMatch.exists)
        first.tap()
        XCTAssertTrue(app.buttons["crashReports.export"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["crashReports.edit"].tap()
        let select = app.buttons["crashReports.selectAll"]
        XCTAssertTrue(select.isHittable)
        XCTAssertEqual(select.label, "全选")
        select.tap()
        XCTAssertEqual(select.label, "取消全选")
        select.tap()
        XCTAssertEqual(select.label, "全选")
        let remove = app.buttons["crashReports.delete"]
        XCTAssertFalse(remove.isEnabled)
        second.tap()
        XCTAssertTrue(remove.isEnabled)
        remove.tap()
        app.alerts.buttons["删除"].tap()
        XCTAssertTrue(second.waitForNonExistence(timeout: 5))
        XCTAssertTrue(first.exists)
        app.buttons["crashReports.edit"].tap()
        first.swipeLeft()
        let swipeDelete = logs.buttons["删除"]
        XCTAssertTrue(swipeDelete.waitForExistence(timeout: 5))
        swipeDelete.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 5))
    }

    func testDemoPersonalAccountSheetAndConfirmedLogout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launch()
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        let switchAccount = app.tables.cells["personal.switchAccount"]
        XCTAssertTrue(switchAccount.waitForExistence(timeout: 5))
        switchAccount.tap()
        let sheet = app.tables["accountSwitch.accounts"]
        let otherAccount = sheet.cells["accountSwitch.add"]
        XCTAssertTrue(otherAccount.waitForExistence(timeout: 5))
        XCTAssertTrue(otherAccount.staticTexts["登录其他账号"].exists)
        XCTAssertEqual(sheet.cells.allElementsBoundByIndex.last?.identifier, otherAccount.identifier)
        XCTAssertFalse(app.buttons["accountSwitch.cancel"].exists)
        XCTAssertFalse(sheet.staticTexts["切换账号"].exists)
        XCTAssertLessThan(sheet.frame.height, app.windows.firstMatch.frame.height / 2)
        sheet.swipeDown()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        switchAccount.tap()
        XCTAssertTrue(otherAccount.waitForExistence(timeout: 5))
        otherAccount.tap()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 8))

        app.terminate()
        app.launch()
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        let logout = app.buttons["personal.logout"]
        XCTAssertTrue(logout.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(logout.frame.minY, app.tables.cells["personal.switchAccount"].frame.maxY)
        logout.tap()
        let alert = app.alerts["退出账号"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["取消"].tap()
        XCTAssertTrue(logout.exists)
        logout.tap()
        let confirm = alert.buttons["退出账号"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 8))
    }

    func testDemoMyProfileShowsDistinctQRCodeSections() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 8))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.profile"].tap()
        XCTAssertTrue(app.navigationBars.staticTexts["我的档案"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["profile.copyUsername"].isHittable)
        let table = app.tables["profile.table"]
        let code = table.cells["profile.qrCodes"]
        XCTAssertTrue(table.cells["profile.nickname"].isHittable)
        XCTAssertGreaterThanOrEqual(code.frame.minY, table.cells["profile.nickname"].frame.maxY - 2)
        XCTAssertTrue(code.isHittable)
        code.tap()
        let contact = app.buttons["profile.qr.contact"]
        let file = app.buttons["profile.qr.file"]
        XCTAssertTrue(contact.waitForExistence(timeout: 5))
        XCTAssertTrue(file.isHittable)
        XCTAssertTrue(contact.label.contains("添加我为联系人"))
        XCTAssertTrue(file.label.contains("面对面接受文件"))
        contact.tap()
        XCTAssertTrue(contact.label.hasSuffix("▴"))
        contact.tap()
        XCTAssertTrue(contact.label.hasSuffix("▾"))
        file.tap()
        XCTAssertTrue(file.label.hasSuffix("▴"))
    }

    func testDemoProfileBirthdayAndSeparateEmailFields() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "dark"]
        app.launch()
        defer { app.terminate() }

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 8))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.profile"].tap()
        let table = app.tables["profile.table"]
        XCTAssertTrue(table.waitForExistence(timeout: 5))
        let birthday = table.cells["profile.birthday"]
        for _ in 0..<3 where !birthday.isHittable {
            table.swipeUp()
        }
        XCTAssertTrue(birthday.isHittable)
        XCTAssertTrue(birthday.staticTexts["未设置"].exists || birthday.label.contains("未设置"))
        birthday.tap()
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 5))
        app.buttons["取消"].tap()
        birthday.tap()
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 5))
        app.buttons["完成"].tap()
        let birthdayTitle = birthday.staticTexts["我的生日"]
        let date = birthday.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "年")).firstMatch
        XCTAssertTrue(date.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(date.frame.minY, birthdayTitle.frame.minY)

        let addEmail = table.buttons["profile.add.email"]
        for _ in 0..<3 where !addEmail.isHittable {
            table.swipeUp()
        }
        XCTAssertTrue(addEmail.isHittable)
        XCTAssertFalse(app.staticTexts["未绑定"].exists)
        addEmail.tap()
        let prefix = app.textFields["profile.contact.emailPrefix"]
        let separator = app.staticTexts["profile.contact.emailAt"]
        let suffix = app.textFields["profile.contact.emailSuffix"]
        XCTAssertTrue(prefix.waitForExistence(timeout: 5))
        XCTAssertEqual(prefix.frame.maxX, separator.frame.minX, accuracy: 2)
        XCTAssertEqual(separator.frame.maxX, suffix.frame.minX, accuracy: 2)
        XCTAssertGreaterThan(suffix.frame.width, prefix.frame.width)
        let cancelContact = app.buttons["profile.contact.cancel"]
        let saveContact = app.buttons["profile.contact.submit"]
        XCTAssertTrue(cancelContact.isHittable)
        XCTAssertLessThan(cancelContact.frame.midX, saveContact.frame.midX)
        XCTAssertFalse(app.buttons["发送验证码"].exists)
        cancelContact.tap()
        XCTAssertTrue(prefix.waitForNonExistence(timeout: 5))
        addEmail.tap()
        XCTAssertTrue(prefix.waitForExistence(timeout: 5))
        let local = "profile-" + UUID().uuidString.prefix(8)
        prefix.tap()
        prefix.typeText(local)
        suffix.tap()
        suffix.typeText("demo.invalid\n")
        XCTAssertTrue(prefix.waitForNonExistence(timeout: 8))

        addEmail.tap()
        let removeEmail = app.buttons.matching(identifier: "profile.contact.remove")
            .matching(NSPredicate(format: "label ENDSWITH %@", "\(local)@demo.invalid")).firstMatch
        XCTAssertTrue(removeEmail.waitForExistence(timeout: 5))
        let form = app.scrollViews["profile.contact.form"]
        for _ in 0..<6 where !removeEmail.isHittable {
            form.swipeUp()
        }
        removeEmail.tap()
        let confirmation = app.alerts.buttons["删除"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        app.alerts.buttons["取消"].tap()
        XCTAssertTrue(removeEmail.exists)
        removeEmail.tap()
        confirmation.tap()
        XCTAssertTrue(removeEmail.waitForNonExistence(timeout: 5))
        cancelContact.tap()
        XCTAssertFalse(table.staticTexts["\(local)@demo.invalid"].exists)

        let addPhone = table.buttons["profile.add.phone"]
        for _ in 0..<3 where !addPhone.isHittable {
            table.swipeUp()
        }
        XCTAssertTrue(addPhone.isHittable)
        addPhone.tap()
        XCTAssertTrue(app.textFields["profile.contact.phone"].waitForExistence(timeout: 5))
        let country = app.buttons["profile.contact.country"]
        XCTAssertTrue(country.isHittable)
        country.tap()
        let countryRow = app.tables["jobs.country.list"].cells.firstMatch
        XCTAssertTrue(countryRow.waitForExistence(timeout: 5))
        let countryAppearance = XCTAttachment(screenshot: app.screenshot())
        countryAppearance.name = "profile-country-picker-dark-theme"
        countryAppearance.lifetime = .keepAlways
        add(countryAppearance)
        countryRow.tap()
        XCTAssertTrue(country.waitForExistence(timeout: 4))
        let countryCode = (country.value as? String ?? "").split(separator: " ").last.map(String.init) ?? ""
        XCTAssertTrue(countryCode.hasPrefix("+"))
        let phone = app.textFields["profile.contact.phone"]
        phone.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboard.keys["1"].exists)
        XCTAssertFalse(keyboard.keys["A"].exists)
        phone.typeText("5550128")
        XCTAssertTrue(saveContact.isHittable)
        XCTAssertLessThan(cancelContact.frame.midX, saveContact.frame.midX)
        saveContact.tap()
        XCTAssertTrue(phone.waitForNonExistence(timeout: 8))

        addPhone.tap()
        let removePhone = app.buttons.matching(identifier: "profile.contact.remove")
            .matching(NSPredicate(format: "label ENDSWITH %@", countryCode + " 5550128")).firstMatch
        XCTAssertTrue(removePhone.waitForExistence(timeout: 5))
        for _ in 0..<6 where !removePhone.isHittable {
            form.swipeUp()
        }
        removePhone.tap()
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.tap()
        XCTAssertTrue(removePhone.waitForNonExistence(timeout: 5))
        cancelContact.tap()
    }

    func testNativeProfileSavesPrivateMultipleContactDetails() throws {
        let env = ProcessInfo.processInfo.environment
        guard let run = env["JOBS_IM_SELF_STATE_RUN"], UUID(uuidString: run) != nil,
              env["JOBS_IM_PROFILE_CONTACT_DETAILS_TEST"] == "1" else {
            throw XCTSkip("An isolated TLS fixture with the private profile endpoint is required.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile", "s2-" + run, "--language", "en", "--theme", "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "0"
        app.launch()
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.profile"].tap()
        let table = app.tables["profile.table"]
        XCTAssertTrue(table.waitForExistence(timeout: 5))

        let local = "jobsim-" + run.lowercased()
        let domain = "profile-fixture.invalid"
        let emails = ["\(local)-1@\(domain)", "\(local)-2@\(domain)"]
        let numbers = ["6505550192", "6505550193"]
        for (index, input) in (emails + numbers).enumerated() {
            let isEmail = index < 2
            let kind = isEmail ? "email" : "phone"
            let add = table.buttons["profile.add." + kind]
            for _ in 0..<4 where !add.isHittable {
                table.swipeUp()
            }
            XCTAssertTrue(add.isHittable)
            add.tap()
            let destination: String
            if isEmail {
                let prefix = app.textFields["profile.contact.emailPrefix"]
                let suffix = app.textFields["profile.contact.emailSuffix"]
                XCTAssertTrue(prefix.waitForExistence(timeout: 5))
                prefix.tap()
                prefix.typeText(local + "-" + String(index + 1))
                suffix.tap()
                suffix.typeText(domain)
                destination = input
            } else {
                let number = app.textFields["profile.contact.phone"]
                XCTAssertTrue(number.waitForExistence(timeout: 5))
                let country = app.buttons["profile.contact.country"]
                country.tap()
                let option = app.tables["jobs.country.list"].cells.firstMatch
                XCTAssertTrue(option.waitForExistence(timeout: 5))
                option.tap()
                XCTAssertTrue(country.isHittable)
                let code = (country.value as? String ?? "").split(separator: " ").last.map(String.init) ?? ""
                XCTAssertTrue(code.hasPrefix("+"))
                number.tap()
                number.typeText(input)
                destination = code + " " + input
            }
            let submit = app.buttons["profile.contact.submit"]
            XCTAssertTrue(submit.isEnabled)
            XCTAssertTrue(app.buttons["profile.contact.cancel"].exists)
            submit.tap()
            XCTAssertTrue(submit.waitForNonExistence(timeout: 10))
            XCTAssertFalse(app.textFields["profile.contact.code"].exists)
            let value = table.staticTexts[destination]
            for _ in 0..<3 where !value.isHittable {
                table.swipeUp()
            }
            XCTAssertTrue(value.waitForExistence(timeout: 5))
        }
        for _ in 0..<4 where !table.buttons["profile.add.email"].isHittable {
            table.swipeDown()
        }
        for destination in emails {
            let value = table.staticTexts[destination]
            for _ in 0..<3 where !value.isHittable {
                table.swipeUp()
            }
            XCTAssertTrue(value.isHittable)
        }
        let addEmail = table.buttons["profile.add.email"]
        for _ in 0..<4 where !addEmail.isHittable {
            table.swipeDown()
        }
        addEmail.tap()
        let removeEmail = app.buttons.matching(identifier: "profile.contact.remove")
            .matching(NSPredicate(format: "label ENDSWITH %@", emails[0])).firstMatch
        XCTAssertTrue(removeEmail.waitForExistence(timeout: 5))
        removeEmail.tap()
        let confirmDelete = app.alerts.buttons["Delete"]
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: 5))
        confirmDelete.tap()
        XCTAssertTrue(removeEmail.waitForNonExistence(timeout: 8))
        app.buttons["profile.contact.cancel"].tap()
        XCTAssertFalse(table.staticTexts[emails[0]].exists)
        XCTAssertTrue(table.staticTexts[emails[1]].exists)
    }

    func testDemoProfileSectionsAddressSaveAndQRNavigationScanner() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "en", "--theme", "light"]
        app.launch()
        defer { app.terminate() }

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.tables.cells["personal.profile"].tap()

        let table = app.tables["profile.table"]
        let nickname = table.cells["profile.nickname"]
        XCTAssertTrue(nickname.waitForExistence(timeout: 5))
        let introduction = table.buttons["profile.section.profileIntroductionSection"]
        let signature = table.textViews["profile.signature"]
        XCTAssertTrue(introduction.waitForExistence(timeout: 5))
        XCTAssertTrue(signature.exists)
        introduction.tap()
        XCTAssertTrue(signature.waitForNonExistence(timeout: 5))
        XCTAssertTrue(nickname.exists)
        introduction.tap()
        XCTAssertTrue(signature.waitForExistence(timeout: 5))

        let details = table.buttons["profile.section.profileDetailsSection"]
        for _ in 0..<4 where !details.isHittable {
            table.swipeUp()
        }
        XCTAssertTrue(details.isHittable)
        details.tap()
        let address = table.textFields["profile.address"]
        XCTAssertTrue(address.waitForNonExistence(timeout: 5))
        details.tap()
        for _ in 0..<4 where !address.isHittable {
            table.swipeUp()
        }
        XCTAssertTrue(address.isHittable)
        let locate = table.buttons["profile.address.locate"]
        XCTAssertTrue(locate.isHittable)
        XCTAssertGreaterThan(locate.frame.minX, address.frame.minX)
        address.tap()
        address.typeText("42 Sample Road")
        let save = app.buttons["profile.address.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue((address.value as? String)?.contains("42 Sample Road") == true)

        for _ in 0..<4 where !table.cells["profile.qrCodes"].isHittable {
            table.swipeDown()
        }
        table.cells["profile.qrCodes"].tap()
        let scan = app.buttons["profile.qrScan"]
        let contactCode = app.buttons["profile.qr.contact"]
        XCTAssertTrue(scan.waitForExistence(timeout: 5))
        XCTAssertTrue(contactCode.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(scan.frame.midX, app.frame.midX)
        XCTAssertLessThan(scan.frame.midY, contactCode.frame.midY)
        scan.tap()
        XCTAssertTrue(app.buttons["Paste QR link"].waitForExistence(timeout: 5))
    }

    func testDemoOwnProfileAvatarAndUnifiedEmptyButton() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "dark"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.tables.cells["personal.saved"].tap()
        let empty = app.buttons["empty.state"]
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertTrue(empty.isHittable)
        XCTAssertTrue(empty.label.contains("这里还没有内容"))
        XCTAssertTrue(empty.label.contains("重新加载"))
        XCTAssertFalse(app.staticTexts["真实会话"].exists)
        empty.tap()
        XCTAssertTrue(empty.waitForExistence(timeout: 3))
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "dark-saved-single-image-title-subtitle-empty-button"
        capture.lifetime = .keepAlways
        add(capture)
        app.navigationBars.buttons.firstMatch.tap()
        app.tables.cells["personal.profile"].tap()
        let table = app.tables["profile.table"]
        XCTAssertTrue(table.cells["profile.nickname"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textViews["profile.signature"].exists)
        XCTAssertFalse(app.buttons["静态头像"].exists)
        XCTAssertFalse(app.buttons["refresh"].exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "avatar.fallback").firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "avatar.remote").firstMatch.exists)
        let signature = app.textViews["profile.signature"]
        let saveSignature = app.buttons["profile.signature.save"]
        XCTAssertFalse(saveSignature.exists)
        XCTAssertGreaterThanOrEqual(signature.frame.height, 130)
        let scroll = table
        let restingFrame = scroll.frame
        signature.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        XCTAssertTrue(saveSignature.isHittable)
        XCTAssertLessThan(scroll.frame.height, restingFrame.height)
        XCTAssertLessThanOrEqual(signature.frame.maxY, keyboard.frame.minY + 2)
        scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.45)).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        XCTAssertFalse(saveSignature.exists)
        XCTAssertEqual(scroll.frame.height, restingFrame.height, accuracy: 2)
        XCTAssertFalse(app.buttons["profile.save"].exists)
        XCTAssertFalse(app.staticTexts["编辑本人的公开资料"].exists)
        for key in ["profileRegisteredAt", "profileEmail", "profilePhone"] {
            let row = table.cells["profile." + key]
            for _ in 0..<3 where !row.isHittable {
                table.swipeUp()
            }
            XCTAssertTrue(row.isHittable)
        }
        let uid = app.descendants(matching: .any)["profile.profileUID"].firstMatch
        for _ in 0..<3 where !uid.isHittable {
            scroll.swipeDown()
        }
        XCTAssertTrue(uid.isHittable, app.debugDescription)
        uid.press(forDuration: 0.7)
        XCTAssertTrue(app.buttons["UID 已复制"].waitForExistence(timeout: 3))
        let profileCapture = XCTAttachment(screenshot: app.screenshot())
        profileCapture.name = "own-profile-readonly-facts-signature"
        profileCapture.lifetime = .keepAlways
        add(profileCapture)

        let nickname = table.cells["profile.nickname"]
        for _ in 0..<3 where !nickname.isHittable {
            table.swipeDown()
        }
        XCTAssertTrue(nickname.staticTexts["我的昵称"].exists)
        nickname.tap()
        let nicknameInput = app.alerts.textFields["profile.nickname.input"]
        XCTAssertTrue(nicknameInput.waitForExistence(timeout: 5))
        let oldName = nicknameInput.value as? String ?? ""
        nicknameInput.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: oldName.count))
        let newName = "Autosave " + String(UUID().uuidString.prefix(8))
        nicknameInput.typeText(newName)
        app.alerts.buttons["完成"].tap()
        signature.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.19)).tap()
        let prior = signature.value as? String ?? ""
        signature.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: prior.count))
        let editedSignature = "Autosave " + String(UUID().uuidString.prefix(8))
        signature.typeText(editedSignature)
        XCTAssertEqual(signature.value as? String, editedSignature)
        saveSignature.tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        XCTAssertTrue(signature.exists)
        app.navigationBars.buttons.firstMatch.tap()
        let profile = app.tables.cells["personal.profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[newName].waitForExistence(timeout: 5))
        profile.tap()
        XCTAssertTrue(signature.waitForExistence(timeout: 5))
        XCTAssertEqual(signature.value as? String, editedSignature)
    }


    func testNativeMacDemoSwitchPrefillsAndAuthenticatesThroughServer() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "zh-Hans", "--theme", "dark"]
        app.launch()
        defer {
            app.terminate()
        }
        let environment = app.buttons["demo.environment"]
        XCTAssertTrue(environment.waitForExistence(timeout: 10))
        environment.tap()
        if app.alerts.firstMatch.waitForExistence(timeout: 2) {
            let warning = app.alerts.firstMatch
            XCTAssertTrue(warning.buttons["取消"].exists)
            XCTAssertTrue(warning.buttons["跳转设置"].exists)
            warning.buttons["跳转设置"].tap()
        } else {
            app.buttons["auth.settings"].tap()
        }
        let demo = app.switches["auth.settings.demo"]
        XCTAssertTrue(demo.waitForExistence(timeout: 5))
        XCTAssertEqual(demo.value as? String, "0")
        demo.tap()
        XCTAssertTrue(app.cells["settings.settingsServerAddress"].waitForExistence(timeout: 150))
        XCTAssertFalse(demo.exists)
        XCTAssertTrue(environment.exists)
        app.navigationBars.buttons.firstMatch.tap()
        let username = app.textFields["auth.username"]
        let password = app.textFields["auth.password"]
        XCTAssertTrue(username.waitForExistence(timeout: 5))
        XCTAssertFalse((username.value as? String ?? "").isEmpty)
        XCTAssertTrue(password.exists, "The dedicated demo candidate must be visible plaintext")
        XCTAssertFalse((password.value as? String ?? "").isEmpty)
        XCTAssertFalse(app.buttons["auth.rememberPassword"].isEnabled)
        app.buttons["auth.primary"].tap()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 30))
        XCTAssertEqual(tabs.buttons.count, 3)
        XCTAssertTrue(app.buttons["demo.environment"].exists)
        XCTAssertFalse(app.staticTexts["演示空间"].exists)
        let contact = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@", "小林")).firstMatch
        XCTAssertTrue(contact.waitForExistence(timeout: 15))
        contact.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["小林"].waitForExistence(timeout: 5))
        XCTAssertFalse(tabs.isHittable)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "native-Mac-demo-normal-API-login-contacts-chat-and-single-floating-exit"
        capture.lifetime = .keepAlways
        add(capture)
        app.buttons["demo.environment"].tap()
        XCTAssertTrue(app.buttons["auth.primary"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertFalse(app.buttons["demo.environment"].exists)
    }

    func testDemoProfileAddressRequestsLocationAndPreservesTextOnLookupFailure() throws {
        guard ProcessInfo.processInfo.environment["JOBS_IM_PROFILE_LOCATION_UI_TEST"] == "1" else {
            throw XCTSkip("Requires an isolated simulator with an injected location and reset JobsIM location permission.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--language", "en", "--theme", "light"]
        app.launch()
        defer { app.terminate() }

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.tables.cells["personal.profile"].tap()
        let table = app.tables["profile.table"]
        let address = table.textFields["profile.address"]
        for _ in 0..<4 where !address.isHittable {
            table.swipeUp()
        }
        XCTAssertTrue(address.isHittable)
        address.tap()
        let manual = "42 Manual Test Road"
        if let previous = address.value as? String, previous != address.placeholderValue, !previous.isEmpty {
            address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count))
        }
        address.typeText(manual)
        XCTAssertEqual(address.value as? String, manual)

        let locate = table.buttons["profile.address.locate"]
        XCTAssertTrue(locate.isHittable)
        locate.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label IN %@", [
            "Allow While Using App", "使用App时允许", "使用 App 时允许", "使用应用时允许", "使用App時允許",
        ])).firstMatch
        XCTAssertTrue(allow.waitForExistence(timeout: 12), springboard.debugDescription)
        let permission = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        permission.name = "profile-address-system-location-permission"
        permission.lifetime = .keepAlways
        add(permission)
        allow.tap()

        let lookupUnavailable = app.alerts.staticTexts["Your city or county is unavailable."]
        let save = app.buttons["profile.address.save"]
        let outcome = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            return lookupUnavailable.exists || save.isHittable
                && address.exists && (address.value as? String) != manual
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [outcome], timeout: 85), .completed)
        if lookupUnavailable.exists {
            app.alerts.firstMatch.buttons.firstMatch.tap()
            XCTAssertEqual(address.value as? String, manual)
            print("JOBS_IM_PROFILE_LOCATION_OUTCOME: geocoder-unavailable-manual-address-retained")
        } else {
            let filled = address.value as? String ?? ""
            XCTAssertFalse(filled.isEmpty)
            XCTAssertNotEqual(filled, manual)
            XCTAssertTrue(save.isHittable)
            print("JOBS_IM_PROFILE_LOCATION_OUTCOME: geocoder-filled-address-draft")
        }
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "profile-address-location-outcome"
        capture.lifetime = .keepAlways
        add(capture)
    }
}
