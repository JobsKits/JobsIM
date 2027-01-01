//
//  IMUITests.swift
//  JobsIMUITests
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import XCTest
import UIKit
@preconcurrency import Network

@MainActor
final class IMUITests: XCTestCase {

    func testColdLaunchBackFromAutomaticLoginSettingsShowsAuthentication() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launch()
        defer {
            app.terminate()
        }

        let settings = app.tables["settings.list"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        XCTAssertTrue(settings.cells["settings.connection"].exists)
        app.navigationBars.buttons.firstMatch.tap()

        let primary = app.buttons["auth.primary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        XCTAssertTrue(primary.isHittable)
        XCTAssertEqual(primary.label,
                       "登录")
        XCTAssertTrue(app.textFields["auth.username"].isHittable)
        XCTAssertTrue(app.buttons["auth.modeSwitch"].isHittable)
        XCTAssertTrue(app.buttons["auth.recover"].isHittable)
        XCTAssertFalse(settings.exists)
    }

    func testColdLaunchWithEmbeddedDeploymentShowsAuthentication() throws {
        guard ProcessInfo.processInfo.environment["JOBS_IM_EXPECT_BUNDLED_DEPLOYMENT_UI"] == "1" else {
            throw XCTSkip("Requires a fresh simulator and the current HTTPS deployment embedded in the app")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launch()
        defer {
            app.terminate()
        }

        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allowLocalNetwork = system.alerts.buttons.matching(NSPredicate(format: "label == %@ OR label == %@",
                                                                           "Allow",
                                                                           "允许")).firstMatch
        if allowLocalNetwork.waitForExistence(timeout: 2) {
            allowLocalNetwork.tap()
        }
        XCTAssertTrue(app.buttons["auth.primary"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.staticTexts["auth.connectionNotice"].waitForNonExistence(timeout: 12))
        XCTAssertFalse(app.staticTexts["Jobs荣誉出品"].exists)
        XCTAssertFalse(app.buttons["auth.returnToApp"].exists)
        XCTAssertTrue(app.buttons["auth.primary"].isHittable)
        XCTAssertTrue(app.buttons["auth.modeSwitch"].isHittable)
        XCTAssertFalse(app.tables["settings.list"].exists)
    }

    func testDisconnectedLoginSettingsStartsEmptyAndClearsServerAddress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans"]
        app.launch()

        openServerSettings(in: app)

        let address = app.textFields["auth.address"]
        let clearAddress = app.buttons["auth.clearAddress"]
        let bar = app.navigationBars.firstMatch
        let importAddress = bar.buttons["auth.importAddress"]
        let warning = app.staticTexts["auth.connectionWarning"]
        let connect = app.buttons["auth.connect"]
        let moreSettings = app.buttons["auth.moreSettings"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        if address.value as? String != address.placeholderValue {
            clearAddress.tap()
        }
        XCTAssertEqual(address.value as? String,
                       address.placeholderValue)
        XCTAssertTrue(importAddress.isHittable)
        XCTAssertEqual(importAddress.label,
                       "导入")
        XCTAssertGreaterThan(importAddress.frame.midX,
                             bar.frame.midX)
        XCTAssertEqual(warning.label,
                       "请先连接您的服务器")
        XCTAssertLessThanOrEqual(warning.frame.maxY,
                                 address.frame.minY)
        XCTAssertTrue(connect.isEnabled)
        XCTAssertGreaterThanOrEqual(connect.frame.minY,
                                    moreSettings.frame.maxY)
        XCTAssertFalse(app.alerts.firstMatch.exists)

        XCTAssertTrue(clearAddress.isHittable)
        XCTAssertEqual(clearAddress.label,
                       "清除")
        XCTAssertGreaterThan(clearAddress.frame.minX,
                             address.frame.maxX)
        XCTAssertGreaterThan(address.frame.width,
                             clearAddress.frame.width)
        address.tap()
        XCTAssertEqual(address.value as? String,
                       "http://")
        address.typeText("192.0.2.10:9443")
        XCTAssertEqual(address.value as? String,
                       "http://192.0.2.10:9443")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        warning.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        XCTAssertEqual(address.value as? String,
                       "http://192.0.2.10:9443")
        address.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        clearAddress.tap()
        XCTAssertEqual(address.value as? String,
                       address.placeholderValue)
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        XCTAssertFalse(app.buttons["auth.addressHistory.entry.0"].exists)
    }

    func testMoreSettingsRevealsTwoEqualCertificateActionsAndKeepsConnectLast() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for language in ["zh-Hans",
                         "en"] {
            app.launchArguments = ["--language",
                                   language,
                                   "--theme",
                                   language == "zh-Hans" ? "dark" : "light"]
            app.launch()
            openGlobalSettings(in: app)
            let group = app.buttons["settings.group.settingsBasic"]
            let theme = app.cells["settings.theme"]
            XCTAssertTrue(group.isHittable)
            group.coordinate(withNormalizedOffset: CGVector(dx: 0.94,
                                                            dy: 0.5)).tap()
            XCTAssertTrue(theme.waitForNonExistence(timeout: 4))
            group.tap()
            XCTAssertTrue(theme.waitForExistence(timeout: 4))
            openServerSettings(in: app)

            let address = app.textFields["auth.address"]
            let moreSettings = app.buttons["auth.moreSettings"]
            let importCA = app.buttons["auth.ca"]
            let remoteCA = app.buttons["auth.remoteCA"]
            let removeCA = app.buttons["auth.clearTrust"]
            let connect = app.buttons["auth.connect"]
            XCTAssertTrue(moreSettings.isHittable)
            for button in [importCA,
                           remoteCA,
                           removeCA] {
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
            XCTAssertEqual(importCA.frame.width,
                           remoteCA.frame.width,
                           accuracy: 1)
            XCTAssertEqual(importCA.frame.height,
                           remoteCA.frame.height,
                           accuracy: 1)
            XCTAssertEqual(importCA.frame.minY,
                           remoteCA.frame.minY,
                           accuracy: 1)
            XCTAssertLessThanOrEqual(importCA.frame.maxX,
                                     remoteCA.frame.minX)
            XCTAssertGreaterThanOrEqual(removeCA.frame.minY,
                                        remoteCA.frame.maxY)
            XCTAssertEqual(removeCA.frame.minX,
                           importCA.frame.minX,
                           accuracy: 1)
            XCTAssertEqual(removeCA.frame.maxX,
                           remoteCA.frame.maxX,
                           accuracy: 1)
            XCTAssertGreaterThanOrEqual(connect.frame.minY,
                                        removeCA.frame.maxY)
            let expanded = XCTAttachment(screenshot: app.screenshot())
            expanded.name = "server-connection-expanded-\(language)"
            expanded.lifetime = .keepAlways
            add(expanded)

            moreSettings.tap()
            for button in [importCA,
                           remoteCA,
                           removeCA] {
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
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "-instanceURL",
                               configuredAddress]
        app.launch()

        openServerSettings(in: app)

        let address = app.textFields["auth.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String,
                       configuredAddress)
        app.buttons["auth.clearAddress"].tap()
        XCTAssertEqual(address.value as? String,
                       address.placeholderValue)
        app.navigationBars.buttons.firstMatch.tap()
        openServerSettings(in: app)
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String,
                       configuredAddress)
    }

    func testDeploymentAddressImportReadsEachReceiptAndPreservesBinding() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let configuredAddress = "https://192.0.2.10:9443"
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "-instanceURL",
                               configuredAddress]
        app.launch()

        openServerSettings(in: app)
        let address = app.textFields["auth.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String,
                       configuredAddress)

        let importAddress = app.buttons["auth.importAddress"]
        let addressFile = app.buttons["auth.deploymentImport.address"]
        let certificateFile = app.buttons["auth.deploymentImport.certificate"]
        let importBack = app.navigationBars["导入"].buttons["返回"]
        let deploymentFolder = "JobsIM-LAN-TEST1234"
        importAddress.tap()
        XCTAssertTrue(addressFile.waitForExistence(timeout: 5))
        if (addressFile.value as? String)?.hasSuffix("/Nested/JobsIM-Address-Second.json") == true {
            addressFile.tap()
            app.navigationBars["Nested"].buttons["返回"].tap()
            deploymentAddressFixture("部署地址.json",
                                     app: app).tap()
        } else {
            XCTAssertTrue((addressFile.value as? String)?.hasSuffix("/部署地址.json") == true)
            XCTAssertTrue((certificateFile.value as? String)?.hasSuffix("/信任证书.crt") == true)
        }
        XCTAssertFalse(app.textFields["auth.deploymentImport.address"].exists)

        certificateFile.tap()
        XCTAssertTrue(app.tables["auth.localFiles"].waitForExistence(timeout: 5))
        deploymentAddressFixture("信任证书.crt",
                                 app: app).tap()
        XCTAssertTrue(certificateFile.waitForExistence(timeout: 5))
        importBack.tap()
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String,
                       "https://192.0.2.11:9443")
        XCTAssertTrue(app.alerts.textFields.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["取消"].tap()

        importAddress.tap()
        XCTAssertTrue((certificateFile.value as? String)?.hasSuffix("/信任证书.crt") == true)
        addressFile.tap()
        deploymentAddressFixture("Nested",
                                 app: app).tap()
        deploymentAddressFixture("JobsIM-Address-Invalid",
                                 app: app).tap()
        XCTAssertTrue(addressFile.waitForExistence(timeout: 5))
        XCTAssertTrue((addressFile.value as? String)?.hasSuffix("/Nested/JobsIM-Address-Invalid.json") == true)
        importBack.tap()
        let error = app.staticTexts["auth.connectionStatus"]
        let errorShown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@",
                                                                          "connection.json"),
                                                   object: error)
        XCTAssertEqual(XCTWaiter.wait(for: [errorShown],
                                      timeout: 5),
                       .completed)
        XCTAssertEqual(address.value as? String,
                       "https://192.0.2.11:9443")

        importAddress.tap()
        XCTAssertTrue((addressFile.value as? String)?.hasSuffix("/部署地址.json") == true)
        addressFile.tap()
        deploymentAddressFixture("Nested",
                                 app: app).tap()
        deploymentAddressFixture("JobsIM-Address-Second",
                                 app: app).tap()
        XCTAssertTrue(certificateFile.waitForExistence(timeout: 5))
        certificateFile.tap()
        app.cells["auth.localFiles.omitCA"].tap()
        XCTAssertTrue(addressFile.waitForExistence(timeout: 5))
        importBack.tap()
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String,
                       "https://192.0.2.12:10443")
        XCTAssertFalse(error.exists)
        XCTAssertEqual(app.staticTexts["auth.connectionWarning"].label,
                       "请先连接您的服务器")

        app.buttons["auth.moreSettings"].tap()
        app.buttons["auth.ca"].tap()
        XCTAssertTrue(app.tables["auth.localFiles"].waitForExistence(timeout: 5))
        deploymentAddressFixture(deploymentFolder,
                                 app: app).tap()
        XCTAssertTrue(deploymentAddressFixture("信任证书.crt",
                                               app: app).isHittable)
        app.navigationBars[deploymentFolder].buttons["返回"].tap()
        let cancel = app.buttons["auth.localFiles.cancel"]
        XCTAssertTrue(cancel.isHittable)
        cancel.tap()
        XCTAssertEqual(address.value as? String,
                       "https://192.0.2.12:10443")

        app.navigationBars["服务器连接"].buttons["返回"].tap()
        openServerSettings(in: app)
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertEqual(address.value as? String,
                       configuredAddress)
    }

    func testDeploymentImportOpensEmptyFoldersAndSystemFiles() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--ui-test-empty-deployment-import"]
        app.launch()
        openServerSettings(in: app)
        app.buttons["auth.importAddress"].tap()

        let address = app.buttons["auth.deploymentImport.address"]
        let certificate = app.buttons["auth.deploymentImport.certificate"]
        let table = app.tables["auth.localFiles"]
        let browse = table.cells["auth.localFiles.browse"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        address.tap()
        XCTAssertTrue(browse.waitForExistence(timeout: 5))
        XCTAssertEqual(table.cells.count,
                       1)
        browse.tap()
        let pickerCancel = app.buttons.matching(NSPredicate(format: "label IN %@",
                                                            ["取消",
                                                             "Cancel"])).firstMatch
        XCTAssertTrue(pickerCancel.waitForExistence(timeout: 8))
        pickerCancel.tap()
        XCTAssertTrue(browse.waitForExistence(timeout: 5))
        app.navigationBars["JobsIM"].buttons["返回"].tap()

        XCTAssertTrue(certificate.waitForExistence(timeout: 5))
        certificate.tap()
        XCTAssertTrue(browse.waitForExistence(timeout: 5))
        XCTAssertEqual(table.cells.count,
                       2)
        table.cells["auth.localFiles.omitCA"].tap()
        XCTAssertTrue(certificate.waitForExistence(timeout: 5))
    }

    func testGlobalSettingsCyclesThemeAndReturnsAfterLanguageSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "system"]
        app.launch()
        openGlobalSettings(in: app)

        let theme = app.cells["settings.theme"]
        XCTAssertEqual(theme.label,
                       "主题切换")
        XCTAssertEqual(theme.value as? String,
                       "跟随系统")
        for value in ["白天",
                      "黑夜",
                      "跟随系统",
                      "白天"] {
            theme.tap()
            XCTAssertEqual(theme.value as? String,
                           value)
            XCTAssertFalse(app.alerts.firstMatch.exists)
        }
        XCTAssertTrue(app.cells["settings.connection"].exists)
        XCTAssertFalse(app.switches["auth.settings.demo"].exists)
        XCTAssertFalse(app.buttons["auth.settings.reauthenticate"].exists)

        app.cells["settings.language"].tap()
        let list = app.tables["settings.language.list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        let english = list.cells["settings.language.en"]
        XCTAssertEqual(english.label,
                       "English")
        english.tap()
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        XCTAssertFalse(list.exists)
        XCTAssertEqual(theme.label,
                       "Switch theme")
        app.cells["settings.language"].tap()
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        XCTAssertTrue(english.isSelected)
        XCTAssertEqual(list.cells["settings.language.system"].label,
                       "System")
        XCTAssertTrue(app.navigationBars.buttons["Back"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "global-settings-language-flags-English"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertEqual(theme.label,
                       "Switch theme")
        XCTAssertEqual(theme.value as? String,
                       "Light")
        app.terminate()
        app.launchArguments = []
        app.launch()
        openGlobalSettings(in: app)
        XCTAssertEqual(theme.label,
                       "Switch theme")
        XCTAssertEqual(theme.value as? String,
                       "Light")
    }

    func testSettingsRoundTripThroughEveryLanguageAndSystem() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "dark",
                               "-AppleLanguages",
                               "(en)"]
        app.launch()
        defer {
            app.terminate()
        }
        openGlobalSettings(in: app)
        let theme = app.cells["settings.theme"]
        let list = app.tables["settings.language.list"]
        var selected = "zh-Hans"
        for (code, title, dark) in [("zh-Hant", "切換主題", "夜間"),
                                    ("bo", "བརྗོད་གཞི་བརྗེ་བ།", "མཚན་མོ།"),
                                    ("ja", "テーマを切り替える", "ダーク"),
                                    ("fr", "Changer de thème", "Sombre"),
                                    ("es", "Cambiar tema", "Oscuro"),
                                    ("de", "Darstellung wechseln", "Dunkel"),
                                    ("ru", "Сменить тему", "Тёмная"),
                                    ("ko", "테마 전환", "다크"),
                                    ("en", "Switch theme", "Dark"),
                                    ("system", "Switch theme", "Dark"),
                                    ("zh-Hans", "主题切换", "黑夜")] {
            app.cells["settings.language"].tap()
            XCTAssertTrue(list.waitForExistence(timeout: 5))
            XCTAssertTrue(list.cells["settings.language." + selected].isSelected)
            list.cells["settings.language." + code].tap()
            XCTAssertTrue(theme.waitForExistence(timeout: 5))
            XCTAssertFalse(list.exists)
            XCTAssertEqual(theme.label,
                           title,
                           code)
            XCTAssertEqual(theme.value as? String,
                           dark,
                           code)
            selected = code
        }
    }

    func testServerAddressHistorySelectsAnExactDraftWithoutChangingSavedAddress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let configured = "https://192.0.2.20:8443"
        let previous = "https://192.0.2.11:9443"
        let earlier = "https://192.0.2.12:10443"
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "-instanceURL",
                               configured,
                               "-verifiedServerAddressHistory",
                               "(\"\(previous)\", \"\(earlier)\")"]
        app.launch()
        openServerSettings(in: app)

        let address = app.textFields["auth.address"]
        let previousChoice = app.buttons["auth.addressHistory.entry.0"]
        let earlierChoice = app.buttons["auth.addressHistory.entry.1"]
        XCTAssertEqual(address.value as? String,
                       configured)
        XCTAssertFalse(app.buttons["auth.addressHistory"].exists)
        XCTAssertFalse(previousChoice.exists)
        address.tap()
        XCTAssertTrue(previousChoice.waitForExistence(timeout: 5))
        XCTAssertEqual(previousChoice.label,
                       previous)
        XCTAssertGreaterThanOrEqual(previousChoice.frame.minY,
                                    address.frame.maxY)
        XCTAssertGreaterThanOrEqual(previousChoice.frame.height + 0.001,
                                    44)
        XCTAssertEqual(earlierChoice.label,
                       earlier)
        XCTAssertTrue(earlierChoice.isHittable)
        previousChoice.tap()
        XCTAssertEqual(address.value as? String,
                       previous)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertTrue(previousChoice.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))

        app.navigationBars.buttons.firstMatch.tap()
        openServerSettings(in: app)
        XCTAssertEqual(address.value as? String,
                       configured)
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

    private func deploymentAddressFixture(
        _ name: String,
        app: XCUIApplication
    ) -> XCUIElement {
        let cell = app.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                  name)).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10),
                      app.debugDescription)
        return cell
    }

    private func openChineseChatSettings(_ app: XCUIApplication) {
        let menu = app.descendants(matching: .any)["chat.title"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.press(forDuration: 0.6)
        let settings = app.sheets.buttons["聊天设置"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
    }

    func testDemoLongPressOnChatTitleOpensSettings() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans"]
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
        openChineseChatSettings(app)
        XCTAssertTrue(app.buttons["已保存草稿"].waitForExistence(timeout: 5))
    }

    func testDemoPersonalAndSharedPinsUseOneSwipeableBar() throws {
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
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let conversation = app.tables.cells["conversation.lin"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        XCTAssertFalse(app.staticTexts["真实会话"].exists)
        XCTAssertFalse(app.buttons["我的同步状态"].exists)

        let firstMessage = app.tables.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@",
                        "有时候，把事情说清楚，")).firstMatch
        let secondMessage = app.tables.staticTexts["那就沿着河边慢慢走吧。"]
        XCTAssertTrue(firstMessage.waitForExistence(timeout: 8))
        firstMessage.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                               dy: 0.5)).press(forDuration: 1)
        app.buttons["置顶消息"].tap()
        app.sheets.buttons["仅为我置顶"].tap()

        let firstPin = app.buttons["chat.pin.m1"]
        XCTAssertTrue(firstPin.waitForExistence(timeout: 8))
        XCTAssertTrue(firstPin.isHittable)
        XCTAssertFalse(firstPin.label.contains("/"))
        firstPin.tap()
        XCTAssertTrue(firstMessage.isHittable)

        secondMessage.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                dy: 0.5)).press(forDuration: 1)
        app.buttons["置顶消息"].tap()
        app.sheets.buttons["为所有参与者置顶"].tap()
        let firstPage = NSPredicate(format: "label CONTAINS %@",
                                    "2/2")
        expectation(for: firstPage,
                    evaluatedWith: firstPin)
        waitForExpectations(timeout: 8)
        firstPin.swipeDown()

        let secondPin = app.buttons["chat.pin.m3"]
        let visible = NSPredicate(format: "hittable == true")
        expectation(for: visible,
                    evaluatedWith: secondPin)
        waitForExpectations(timeout: 8)
        XCTAssertTrue(secondPin.label.contains("1/2"))
        secondPin.swipeUp()
        XCTAssertTrue(firstPin.isHittable)
        firstPin.swipeDown()
        XCTAssertTrue(secondPin.isHittable)
        secondPin.tap()
        XCTAssertTrue(secondMessage.isHittable)
        app.descendants(matching: .any)["chat.title"].firstMatch.press(forDuration: 0.6)
        app.sheets.buttons["清除本机聊天记录"].tap()
        let confirmation = app.alerts["清除本机聊天记录"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        let continueButton = confirmation.buttons["继续"]
        expectation(for: visible,
                    evaluatedWith: continueButton)
        waitForExpectations(timeout: 5)
        continueButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                 dy: 0.5)).tap()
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
            app.buttons.matching(identifier: "chat.unpin").allElementsBoundByIndex.first {
                $0.isHittable
            })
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
        for theme in ["light",
                      "dark"] {
            app.launchArguments = ["--demo",
                                   "--language",
                                   "zh-Hans",
                                   "--theme",
                                   theme]
            app.launch()
            let messages = app.tabBars.buttons["消息"]
            XCTAssertTrue(messages.waitForExistence(timeout: 10))
            messages.tap()
            XCTAssertTrue(app.buttons["messages.searchEntry"].isHittable)
            XCTAssertFalse(app.searchFields.firstMatch.exists)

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
            let input = app.textViews["chat.input"]
            let send = app.buttons["发送"]
            XCTAssertTrue(input.waitForExistence(timeout: 5))
            let navigation = app.navigationBars.containing(.staticText,
                                                           identifier: "lin").firstMatch
            XCTAssertTrue(navigation.staticTexts["lin"].isHittable)
            let timeline = app.tables.firstMatch
            XCTAssertEqual(timeline.frame.minY,
                           navigation.frame.maxY,
                           accuracy: 1)
            XCTAssertFalse(send.exists)
            XCTAssertTrue(app.buttons["chat.composerEmoji"].isHittable)
            XCTAssertTrue(app.buttons["chat.composerTools"].isHittable)
            XCTAssertTrue(app.staticTexts["那就沿着河边慢慢走吧。"].isHittable)
            let dates = app.staticTexts.matching(identifier: "chat.timeline.date")
            XCTAssertEqual(dates.count,
                           1)
            XCTAssertEqual(dates.firstMatch.label,
                           "2026年11月14日")
            XCTAssertTrue(dates.firstMatch.isHittable)
            XCTAssertTrue(timeline.frame.contains(dates.firstMatch.frame))
            let metadata = app.staticTexts.matching(identifier: "message.metadata").allElementsBoundByIndex
            XCTAssertEqual(metadata.filter {
                $0.label.hasSuffix("✓✓")
            }.count,
                           1)
            XCTAssertTrue(metadata.allSatisfy {
                $0.label.range(of: #"^\d{2}:\d{2}(  ✓{1,2})?$"#,
                               options: .regularExpression) != nil
            })
            XCTAssertFalse(app.tabBars.firstMatch.isHittable)
            let chatCapture = XCTAttachment(screenshot: app.screenshot())
            chatCapture.name = "chat-\(theme)"
            chatCapture.lifetime = .keepAlways
            add(chatCapture)
            app.terminate()
        }
    }

    func testDemoMessageAndAppearanceLanguageControls() {
        continueAfterFailure = false
        let messageText = "Native durable " + UUID().uuidString.prefix(8)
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
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.buttons["联系人"].waitForExistence(timeout: 10))
        let conversation = app.tables.cells["conversation.lin"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(messageText)
        app.buttons["chat.send"].tap()
        // 正文标签与其无障碍子元素同名，取聊天列表内的正文标签。
        func assertMessageVisible() {
            let timeline = app.tables.firstMatch
            let message = timeline.staticTexts.matching(identifier: messageText).firstMatch
            XCTAssertTrue(message.waitForExistence(timeout: 5))
            XCTAssertTrue(message.isHittable)
            XCTAssertTrue(timeline.frame.contains(message.frame))
        }
        assertMessageVisible()
        let messageCapture = XCTAttachment(screenshot: app.screenshot())
        messageCapture.name = "native-message-light"
        messageCapture.lifetime = .keepAlways
        add(messageCapture)
        app.terminate()
        app.launch()
        XCTAssertTrue(conversation.waitForExistence(timeout: 10))
        conversation.tap()
        assertMessageVisible()
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.04,
                                                                  dy: 0.43))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.96,
                                                                dy: 0.43))
        start.press(forDuration: 0.08,
                    thenDragTo: end,
                    withVelocity: .default,
                    thenHoldForDuration: 0.15)
        let parked = app.buttons["chat.parked"]
        XCTAssertTrue(parked.waitForExistence(timeout: 5))
        let personal = tabs.buttons["tab.personal"]
        XCTAssertTrue(personal.waitForExistence(timeout: 10))
        personal.tap()
        app.cells["personal.settings"].tap()
        let theme = app.cells["settings.theme"]
        XCTAssertEqual(theme.value as? String,
                       "白天")
        theme.tap()
        XCTAssertEqual(theme.value as? String,
                       "黑夜")
        XCTAssertFalse(app.alerts.firstMatch.exists)
        app.cells["settings.language"].tap()
        app.cells["settings.language.en"].tap()
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        XCTAssertEqual(theme.label,
                       "Switch theme")
        XCTAssertEqual(theme.value as? String,
                       "Dark")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(personal.isSelected)
        XCTAssertTrue(parked.waitForExistence(timeout: 5))
        XCTAssertEqual(parked.label,
                       "Parked chats")
        let messages = tabs.buttons["Messages"]
        XCTAssertTrue(messages.waitForExistence(timeout: 5))
        messages.tap()
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        let darkCapture = XCTAttachment(screenshot: app.screenshot())
        darkCapture.name = "native-message-dark-English"
        darkCapture.lifetime = .keepAlways
        add(darkCapture)
        conversation.tap()
        assertMessageVisible()
    }
    func testNativeHTTPSRegistrationAndFormalSend() {
        continueAfterFailure = false
        let interruption = addUIInterruptionMonitor(withDescription: "Dismiss saving ephemeral test password") { alert in
            for label in ["以后",
                          "稍后",
                          "Not Now",
                          "Later"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        defer {
            removeUIInterruptionMonitor(interruption)
        }
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "en",
                               "--ui-test-generated-password"]
        app.launch()
        if app.tabBars.buttons["Settings"].exists {
            app.tabBars.buttons["Settings"].tap()
            app.tables.cells.containing(.staticText,
                                        identifier: "Sign out").firstMatch.tap()
        }
        let address = app.textFields["auth.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 10))
        address.tap()
        if let value = address.value as? String,
           value.hasPrefix("http") {
            address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                    count: value.count))
        }
        address.typeText("https://127.0.0.1:8443")
        app.buttons["auth.connect"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        app.alerts.buttons["Verify and connect"].tap()
        app.buttons["Create account"].firstMatch.tap()
        app.textFields["auth.username"].tap()
        app.textFields["auth.username"].typeText(
            "ios_" + UUID().uuidString.replacingOccurrences(of: "-",
                                                            with: "").prefix(16))
        app.buttons["auth.primary"].tap()
        XCTAssertTrue(app.tabBars.buttons["Messages"].waitForExistence(timeout: 12))
        let create = app.buttons["New conversation"]
        if !create.isHittable {
            let owners = [app,
                          XCUIApplication(bundleIdentifier: "com.apple.springboard"),
                          XCUIApplication(
                    bundleIdentifier: "com.apple.AuthenticationServicesUI.AuthenticationServicesAgent"),]
            var dismissed = false
            for owner in owners {
                for label in ["以后",
                              "稍后",
                              "Not Now",
                              "Later"] where owner.buttons[label].exists {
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
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.316,
                                                              dy: 0.615)).tap()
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
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        input.tap()
        input.typeText("A real native conversation")
        app.buttons["Send"].tap()
        XCTAssertTrue(app.staticTexts["A real native conversation"].waitForExistence(timeout: 10))
        let sent = app.tables.cells.containing(.staticText,
                                               identifier: "A real native conversation").firstMatch
        let metadata = sent.staticTexts["message.metadata"]
        let completed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@",
                                                                         "[0-9]{2}:[0-9]{2}(  ✓{1,2})?"),
                                                  object: metadata)
        XCTAssertEqual(XCTWaiter.wait(for: [completed],
                                      timeout: 10),
                       .completed)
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
        app.launchArguments = ["--language",
                               "en",
                               "--theme",
                               "light",
                               "--ui-test-profile",
                               "governance"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Contacts"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Contacts"].tap()
        app.buttons["Contact requests"].tap()
        let pending = app.tables.cells.containing(.staticText,
                                                  identifier: "Pending").firstMatch
        XCTAssertTrue(pending.waitForExistence(timeout: 10))
        pending.tap()
        app.buttons["Accept"].tap()
        XCTAssertTrue(
            app.tables.cells.containing(.staticText,
                                        identifier: "Accepted").firstMatch.waitForExistence(
                timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()
        let incoming = app.tables.cells.containing(.staticText,
                                                   identifier: "Native incoming peer").firstMatch
        XCTAssertTrue(incoming.waitForExistence(timeout: 10))
        incoming.tap()
        app.buttons["Remove contact"].tap()
        XCTAssertTrue(incoming.waitForNonExistence(timeout: 10))
        app.tabBars.buttons["Messages"].tap()
        let group = app.tables.cells.containing(.staticText,
                                                identifier: "Native governance group").firstMatch
        XCTAssertTrue(group.waitForExistence(timeout: 10))
        group.tap()
        app.buttons["Members"].tap()
        app.tables.cells.containing(.staticText,
                                    identifier: "Rename group").firstMatch.tap()
        let name = app.alerts.textFields.firstMatch
        let old = name.value as? String ?? ""
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                             count: old.count))
        name.typeText("Native renamed group")
        app.alerts.buttons["Continue"].tap()
        let peer = app.tables.cells.containing(.staticText,
                                               identifier: "Native governance peer").firstMatch
        XCTAssertTrue(peer.waitForExistence(timeout: 10))
        peer.tap()
        app.buttons["Transfer ownership"].tap()
        XCTAssertTrue(
            app.tables.cells.containing(.staticText,
                                        identifier: "Rename group").firstMatch
                .waitForNonExistence(timeout: 10))
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "native-group-owner-transferred"
        capture.lifetime = .keepAlways
        add(capture)
        app.tables.cells.containing(.staticText,
                                    identifier: "Leave group").firstMatch.tap()
        app.buttons["Leave group"].tap()
        XCTAssertTrue(app.buttons["Members"].waitForExistence(timeout: 10))
    }

    func testNotificationPrivacySettings() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "en",
                               "--theme",
                               "light"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Settings"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Settings"].tap()
        app.tables.cells.containing(.staticText,
                                    identifier: "Notifications").firstMatch.tap()
        let enable = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@",
                                                      "Enable local alerts"))
            .firstMatch
        XCTAssertTrue(enable.waitForExistence(timeout: 5))
        if enable.label.hasSuffix("Off") {
            enable.tap()
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let allow = springboard.buttons.matching(
                NSPredicate(format: "label IN %@",
                            ["Allow",
                             "允许",
                             "允許"])
            ).firstMatch
            if allow.waitForExistence(timeout: 4) {
                allow.tap()
            }
            app.tables.cells.containing(.staticText,
                                        identifier: "Notifications").firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Enable local alerts · On"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Message previews · Off"].exists)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "native-notification-default-privacy"
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func choosePublicFile(
        _ name: String,
        app: XCUIApplication
    ) {
        let direct = app.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                    name)).firstMatch
        if direct.waitForExistence(timeout: 5) {
            direct.tap()
            return
        }
        let tabs = app.tabBars["DOC.browsingModeTabBar"]
        XCTAssertTrue(tabs.waitForExistence(timeout: 8))
        let browse = tabs.buttons.matching(NSPredicate(format: "label IN %@",
                                                       ["Browse",
                                                        "浏览",
                                                        "瀏覽"]))
            .firstMatch
        XCTAssertTrue(browse.waitForExistence(timeout: 5))
        browse.tap()
        let local = app.staticTexts.matching(
            NSPredicate(format: "label IN %@",
                        ["On My iPhone",
                         "我的 iPhone",
                         "我的iPhone",
                         "在我的 iPhone 上"])
        ).firstMatch
        if local.waitForExistence(timeout: 3) {
            local.tap()
        }
        let folder = app.cells.containing(.staticText,
                                          identifier: "JobsIM").firstMatch
        if folder.waitForExistence(timeout: 3) {
            folder.tap()
        }
        let file = app.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                  name)).firstMatch
        if file.waitForExistence(timeout: 5) {
            file.tap()
            return
        }
        let text = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                        name)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5),
                      app.debugDescription)
        text.tap()
    }
    private func chooseAvatarPhoto(
        app: XCUIApplication,
        expectsPermission: Bool = false,
        fixtureTime: String = "12:34"
    ) {
        let album = app.buttons["avatar.source.album"]
        XCTAssertTrue(album.waitForExistence(timeout: 5),
                      app.debugDescription)
        album.tap()

        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = system.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label IN %@",
                                                        "Allow Full Access",
                                                        ["Allow Access to All Photos",
                                                         "Allow",
                                                         "允许完全访问",
                                                         "允许访问所有照片",
                                                         "允许"])).firstMatch
        let asked = allow.waitForExistence(timeout: expectsPermission ? 8 : 2)
        if expectsPermission {
            XCTAssertTrue(asked,
                          system.debugDescription)
        }
        if asked {
            allow.tap()
        }

        // The imported fixtures have timestamps distinct from the stock photos.
        let times = fixtureTime == "13:45" ? ["13:45",
                                              "1:45"] : [fixtureTime]
        let stamp = NSCompoundPredicate(orPredicateWithSubpredicates: times.map {
            NSPredicate(format: "label CONTAINS %@",
                        $0)
        })
        let assets = app.images.matching(identifier: "PXGGridLayout-Info")
            .matching(stamp)
        let photo = assets.firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 12),
                      app.debugDescription)
        XCTAssertEqual(assets.count,
                       1,
                       "Never select an unknown or ambiguous photo")
        XCTAssertTrue(photo.isHittable)
        photo.tap()
        if photo.exists {
            let select = app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@",
                                                                         ["Add",
                                                                          "Done",
                                                                          "添加",
                                                                          "完成"])).firstMatch
            if select.exists {
                select.tap()
            }
        }
        XCTAssertTrue(photo.waitForNonExistence(timeout: 8),
                      app.debugDescription)
    }

    func testVideoAvatarContinueAndCancelFromPersonalIndicator() throws {
        guard ProcessInfo.processInfo.environment["JOBS_IM_AVATAR_VIDEO_SIM_TEST"] == "1" else {
            throw XCTSkip("Requires an isolated simulator with a single 56-second video fixture.")
        }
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
        let personal = app.tabBars.buttons.element(boundBy: 2)
        XCTAssertTrue(personal.waitForExistence(timeout: 15))
        personal.tap()
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        let indicator = app.buttons.matching(identifier: "personal.avatar.upload").firstMatch
        let alert = app.alerts["是否取消上传？"]

        func selectVideo() {
            XCTAssertTrue(avatar.waitForExistence(timeout: 5))
            avatar.tap()
            app.buttons["avatar.source.album"].tap()
            let assets = app.images.matching(identifier: "PXGGridLayout-Info")
                .matching(NSPredicate(format: "label CONTAINS[c] 'video' OR label CONTAINS '视频' OR label CONTAINS '影片'"))
            let video = assets.firstMatch
            XCTAssertTrue(video.waitForExistence(timeout: 10),
                          app.debugDescription)
            XCTAssertEqual(assets.count,
                           1,
                           "Use a simulator containing only the synthetic test video")
            video.tap()
            XCTAssertTrue(indicator.waitForExistence(timeout: 7),
                          app.debugDescription)
        }

        selectVideo()
        for shouldCancel in [false,
                             true] {
            indicator.tap()
            XCTAssertTrue(alert.waitForExistence(timeout: 5),
                          app.debugDescription)
            let keep = alert.buttons["继续上传"]
            let cancel = alert.buttons["取消上传"]
            XCTAssertTrue(keep.exists && cancel.exists)
            XCTAssertLessThan(keep.frame.midX,
                              cancel.frame.midX)
            let capture = XCTAttachment(screenshot: app.screenshot())
            capture.name = shouldCancel ? "video-avatar-cancel" : "video-avatar-continue"
            capture.lifetime = .keepAlways
            add(capture)
            if shouldCancel {
                cancel.tap()
                XCTAssertTrue(indicator.waitForNonExistence(timeout: 4))
            } else {
                keep.tap()
                XCTAssertTrue(indicator.exists)
            }
            XCTAssertTrue(alert.waitForNonExistence(timeout: 4))
        }
    }

    func testDemoAvatarPhotoLibraryPermissionAndSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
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
        chooseAvatarPhoto(app: app,
                          expectsPermission: true)
        XCTAssertTrue(app.tables.cells["personal.profile"].isHittable)
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    func testNativeAvatarGalleryDisplaysUploadedPhotoWithoutPlaceholder() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let run = environment["JOBS_IM_SELF_STATE_RUN"],
              UUID(uuidString: run) != nil else {
            throw XCTSkip("An isolated HTTPS fixture must authenticate before this test.")
        }
        continueAfterFailure = false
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
            app.terminate()
        }

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        let personal = app.tables["personal.list"]
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        avatar.tap()
        chooseAvatarPhoto(app: app,
                          expectsPermission: true)
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.waitForExistence(timeout: 20))

        let start = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23,
                                                                       dy: 0.16))
        let lower = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23,
                                                                       dy: 0.83))
        start.press(forDuration: 0.05,
                    thenDragTo: lower)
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

        lower.press(forDuration: 0.05,
                    thenDragTo: start)
        let restored = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"),
                                                 object: avatar)
        XCTAssertEqual(XCTWaiter.wait(for: [restored],
                                      timeout: 5),
                       .completed)
    }

    func testNativeHistoryAvatarSelectionRefreshesAllOwnSurfaces() throws {
        let env = ProcessInfo.processInfo.environment
        guard let run = env["JOBS_IM_SELF_STATE_RUN"],
              UUID(uuidString: run) != nil,
              env["JOBS_IM_PROFILE_AVATAR_HISTORY_TEST"] == "1" else {
            throw XCTSkip("Two distinct test photos and an isolated authenticated profile are required.")
        }
        continueAfterFailure = false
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
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        let ownTab = tabs.buttons.element(boundBy: 2)
        let contacts = tabs.buttons["Contacts"]
        let messages = tabs.buttons["Messages"]
        ownTab.tap()
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        let priorColor = [255,
                          238,
                          107]
        let newColor = [95,
                        245,
                        250]
        avatar.tap()
        chooseAvatarPhoto(app: app)
        XCTAssertTrue(waitForAvatarColor(priorColor,
                                         on: avatar,
                                         in: app))
        avatar.tap()
        chooseAvatarPhoto(app: app,
                          fixtureTime: "13:45")
        XCTAssertTrue(waitForAvatarColor(newColor,
                                         on: avatar,
                                         in: app))

        let selfContact = app.cells["contacts.self"]
        contacts.tap()
        XCTAssertTrue(selfContact.waitForExistence(timeout: 5))
        selfContact.tap()
        let message = "Own avatar sync " + run.prefix(8)
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(message)
        app.buttons["Send"].tap()
        XCTAssertTrue(app.staticTexts[message].waitForExistence(timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()

        ownTab.tap()
        let personal = app.tables["personal.list"]
        let start = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23,
                                                                       dy: 0.16))
        let lower = personal.coordinate(withNormalizedOffset: CGVector(dx: 0.23,
                                                                       dy: 0.83))
        start.press(forDuration: 0.05,
                    thenDragTo: lower)
        let gallery = app.collectionViews["jobs.avatarHistory.gallery"]
        XCTAssertTrue(gallery.waitForExistence(timeout: 5))
        if !avatarColor(priorColor,
                        on: gallery,
                        in: app) {
            gallery.swipeLeft()
        }
        XCTAssertTrue(waitForAvatarColor(priorColor,
                                         on: gallery,
                                         in: app))
        lower.press(forDuration: 0.05,
                    thenDragTo: start)
        XCTAssertTrue(waitForAvatarColor(priorColor,
                                         on: avatar,
                                         in: app))
        XCTAssertTrue(avatarColor(priorColor,
                                  on: ownTab,
                                  in: app,
                                  tabIcon: true))
        attachAvatarSurface("personal-and-tab",
                            app: app)

        contacts.tap()
        let contactAvatar = selfContact.otherElements["avatar.remote"].firstMatch
        XCTAssertTrue(waitForAvatarColor(priorColor,
                                         on: contactAvatar,
                                         in: app))
        attachAvatarSurface("own-contact",
                            app: app)
        messages.tap()
        let selfRow = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                            message)).firstMatch
        XCTAssertTrue(selfRow.waitForExistence(timeout: 8))
        let listAvatar = selfRow.otherElements["avatar.remote"].firstMatch
        XCTAssertTrue(waitForAvatarColor(priorColor,
                                         on: listAvatar,
                                         in: app))
        attachAvatarSurface("own-conversation-list",
                            app: app)
        selfRow.tap()
        let bubble = app.tables.cells.containing(.staticText,
                                                 identifier: message).firstMatch
        let chatAvatar = bubble.descendants(matching: .any)["avatar.remote"].firstMatch
        XCTAssertTrue(chatAvatar.waitForExistence(timeout: 8),
                      app.debugDescription)
        XCTAssertTrue(waitForAvatarColor(priorColor,
                                         on: chatAvatar,
                                         in: app),
                      "Chat avatar shows a different image")
        attachAvatarSurface("own-chat-avatar",
                            app: app)
    }

    private func attachAvatarSurface(
        _ name: String,
        app: XCUIApplication
    ) {
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "verified-history-avatar-" + name
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func waitForAvatarColor(
        _ color: [Int],
        on element: XCUIElement,
        in app: XCUIApplication
    ) -> Bool {
        let predicate = NSPredicate { _, _ in
            self.avatarColor(color,
                             on: element,
                             in: app)
        }
        let expectation = XCTNSPredicateExpectation(predicate: predicate,
                                                    object: nil)
        return XCTWaiter.wait(for: [expectation],
                              timeout: 12) == .completed
    }

    private func avatarColor(
        _ color: [Int],
        on element: XCUIElement,
        in app: XCUIApplication,
        tabIcon: Bool = false
    ) -> Bool {
        guard element.exists,
              element.isHittable,
              let screenshot = app.screenshot().image.cgImage else {
            return false
        }
        let frame = element.frame
        let scale = CGFloat(screenshot.width) / app.frame.width
        let expectedY = tabIcon ? frame.minY + frame.height * 0.36 : frame.midY
        let offsets: [CGFloat] = tabIcon ? [-6,
                                            0,
                                            6] : [0]
        for offset in offsets {
            let area = CGRect(x: floor(frame.midX * scale),
                              y: floor((expectedY + offset) * scale),
                              width: 1,
                              height: 1)
            guard let sample = screenshot.cropping(to: area) else {
                continue
            }
            var pixel = [UInt8](repeating: 0,
                                count: 4)
            let drewPixel = pixel.withUnsafeMutableBytes { bytes in
                guard let context = CGContext(data: bytes.baseAddress,
                                              width: 1,
                                              height: 1,
                                              bitsPerComponent: 8,
                                              bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                    return false
                }
                context.draw(sample,
                             in: CGRect(x: 0,
                                        y: 0,
                                        width: 1,
                                        height: 1))
                return true
            }
            if drewPixel,
               zip(pixel,
                   color).allSatisfy({
                       abs(Int($0.0) - $0.1) < 32
                   }) {
                return true
            }
        }
        return false
    }

    func testAvatarPickerAuthenticatedListsAndCurrentDeviceRevocation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "en",
                               "--theme",
                               "light",
                               "--ui-test-profile",
                               "picker"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Contacts"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Contacts"].tap()
        XCTAssertTrue(app.staticTexts["Native portrait peer"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.waitForExistence(timeout: 10))
        app.tabBars.buttons["Messages"].tap()
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.waitForExistence(timeout: 10))
        let group = app.tables.cells.containing(.staticText,
                                                identifier: "Native picker group").firstMatch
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
        let direct = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                           "Native image.png"))
            .firstMatch
        XCTAssertTrue(direct.waitForExistence(timeout: 10))
        direct.tap()
        XCTAssertTrue(app.images["message.image"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.otherElements["avatar.remote"].firstMatch.exists)
        let draft = app.textViews["chat.input"]
        draft.tap()
        draft.typeText("A draft survives native restart")
        app.terminate()
        app.launch()
        let restored = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                             "Native image.png"))
            .firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 10))
        restored.tap()
        XCTAssertEqual(app.textViews["chat.input"].value as? String,
                       "A draft survives native restart")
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
        app.tables.cells.containing(.staticText,
                                    identifier: "Recovery materials").firstMatch.tap()
        XCTAssertTrue(app.alerts.secureTextFields.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Cancel"].tap()
        app.tables.cells.containing(.staticText,
                                    identifier: "Export local history").firstMatch.tap()
        let copy = app.cells.matching(NSPredicate(format: "label IN %@",
                                                  ["Copy",
                                                   "拷贝",
                                                   "复制"])).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 8),
                      app.debugDescription)
        let export = XCTAttachment(screenshot: app.screenshot())
        export.name = "native-local-history-export-share-sheet"
        export.lifetime = .keepAlways
        add(export)
        let close = app.buttons.matching(NSPredicate(format: "label IN %@",
                                                     ["Close",
                                                      "关闭",
                                                      "取消",
                                                      "Cancel"]))
            .firstMatch
        if close.exists {
            close.tap()
        } else {
            let dismiss = app.otherElements["PopoverDismissRegion"]
            XCTAssertTrue(dismiss.exists)
            dismiss.tap()
        }
        app.tables.cells.containing(.staticText,
                                    identifier: "Your devices").firstMatch.tap()
        let current = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@",
                                                       "device.section.",
                                                       "This device")).firstMatch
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
        app.tables.cells.containing(.staticText,
                                    identifier: "Sign out").firstMatch.tap()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 10))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 10))
    }
    func testCertificateDocumentPickerWithIndependentFingerprint() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "en",
                               "--theme",
                               "light"]
        app.launch()
        if app.tabBars.buttons["Settings"].exists {
            app.tabBars.buttons["Settings"].tap()
            app.tables.cells.containing(.staticText,
                                        identifier: "Sign out").firstMatch.tap()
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
        choosePublicFile("JobsIM-CA",
                         app: app)
        XCTAssertTrue(app.alerts.textFields.firstMatch.waitForExistence(timeout: 8))
        app.alerts.textFields.firstMatch.tap()
        app.alerts.textFields.firstMatch.typeText(
            "a5303379ba7fafcb197ed761a6ac132c6f9c2e762a06c205bba6d6372cb4a9d8")
        app.alerts.buttons["Continue"].tap()
        XCTAssertTrue(
            app.alerts.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                        "SHA256")).firstMatch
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
        XCTAssertFalse(app.staticTexts["auth.connectionWarning"].exists)
    }

    func testDemoContactsFirstNavigationAndKeyboardDismissal() {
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
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        XCTAssertEqual(tabs.buttons.count,
                       3)
        XCTAssertEqual(tabs.buttons.element(boundBy: 0).label,
                       "联系人")
        XCTAssertEqual(tabs.buttons.element(boundBy: 1).label,
                       "消息")
        XCTAssertTrue(tabs.buttons.element(boundBy: 0).isSelected)
        let contactsTitles = app.staticTexts.matching(identifier: "联系人").allElementsBoundByIndex.filter {
            $0.isHittable && $0.frame.maxY < tabs.frame.minY
        }
        XCTAssertEqual(contactsTitles.count,
                       1)
        let headingFrame = contactsTitles[0].frame
        let glyphAndSpacing = headingFrame.height * 0.84 * 1.22 + 7
        let pairedTitleCenter = headingFrame.midX - glyphAndSpacing / 2
        XCTAssertEqual(pairedTitleCenter,
                       app.windows.firstMatch.frame.midX,
                       accuracy: 4)
        let search = app.buttons["contacts.searchEntry"]
        XCTAssertFalse(app.searchFields.firstMatch.exists)
        let addFriend = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(addFriend.isHittable)
        XCTAssertFalse(app.navigationBars.buttons["contacts.navigationSearch"].exists)
        XCTAssertEqual(addFriend.frame.width,
                       44,
                       accuracy: 1)
        XCTAssertEqual(headingFrame.midY,
                       addFriend.frame.midY,
                       accuracy: 2)
        XCTAssertLessThan(addFriend.frame.midY,
                          search.frame.minY)
        let destinations = ["newFriends": "新的朋友", "groupChats": "群聊", "starredFriends": "星标朋友"]
        for (key, title) in destinations {
            let button = app.buttons["contacts." + key]
            XCTAssertTrue(button.isHittable)
            XCTAssertTrue(button.label.hasPrefix(title + "（"))
            XCTAssertEqual(button.isEnabled,
                           !button.label.hasSuffix("（0）"))
        }
        let ownContact = app.tables.cells["contacts.self"]
        XCTAssertTrue(ownContact.isHittable)
        XCTAssertEqual(ownContact.value as? String,
                       "当前用户")
        XCTAssertFalse(ownContact.label.contains("· 自己"))
        search.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["contacts.search.field"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(ownContact.isHittable)
        XCTAssertEqual(contactsTitles[0].frame.midX,
                       headingFrame.midX,
                       accuracy: 2)
        XCTAssertFalse(app.navigationBars.buttons["contacts.navigationSearch"].exists)
        XCTAssertFalse(app.buttons["新建会话"].exists)
        let rootCapture = XCTAttachment(screenshot: app.screenshot())
        rootCapture.name = "demo-contacts-title-counts-and-self-contact"
        rootCapture.lifetime = .keepAlways
        add(rootCapture)

        tabs.buttons.element(boundBy: 1).tap()
        let messageTitle = app.navigationBars.staticTexts["消息"].firstMatch
        XCTAssertTrue(messageTitle.waitForExistence(timeout: 5))
        XCTAssertLessThan(messageTitle.frame.maxY,
                          app.buttons["messages.searchEntry"].frame.minY)
        tabs.buttons.element(boundBy: 0).tap()
        ownContact.tap()
        let ownInput = app.textViews["chat.input"]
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
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        XCTAssertFalse(tabs.isHittable)
        input.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        guard let visibleMessage = app.tables.cells.allElementsBoundByIndex.first(where: {
            $0.isHittable
        }) else {
            XCTFail("No visible message cell available for a direct tap")
            return
        }
        visibleMessage.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(input.isHittable)
        XCTAssertFalse(app.buttons["发送"].exists)
        XCTAssertTrue(app.buttons["chat.composerEmoji"].isHittable)
        XCTAssertTrue(app.buttons["chat.composerTools"].isHittable)
        let chatCapture = XCTAttachment(screenshot: app.screenshot())
        chatCapture.name = "demo-direct-chat-hidden-tab-cell-tap-dismisses-keyboard"
        chatCapture.lifetime = .keepAlways
        add(chatCapture)
    }

    func testDemoRecallKeepsExistingDraftAndCanRestoreIt() {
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
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        let relationshipReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"),
                                                          object: app.buttons["删除联系人"])
        XCTAssertEqual(XCTWaiter.wait(for: [relationshipReady],
                                      timeout: 5),
                       .completed)
        if app.buttons["解除拉黑"].exists {
            app.buttons["解除拉黑"].tap()
            XCTAssertTrue(app.buttons["拉黑"].waitForExistence(timeout: 5))
        }
        app.navigationBars.buttons.firstMatch.tap()

        let expired = app.staticTexts["是的。让消息回到人与人之间。"]
        XCTAssertTrue(expired.waitForExistence(timeout: 5))
        expired.press(forDuration: 1.2)
        let disabledRecall = app.buttons["撤回"]
        XCTAssertTrue(disabledRecall.waitForExistence(timeout: 5))
        XCTAssertFalse(disabledRecall.isEnabled)
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.13,
                                                                         dy: 0.12)).tap()
        XCTAssertTrue(disabledRecall.waitForNonExistence(timeout: 5))

        let suffix = String(UUID().uuidString.prefix(8))
        let original = "UI recall original " + suffix
        let currentDraft = "UI preserved draft " + suffix
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        replaceComposerText(input,
                            with: original,
                            app: app)
        app.buttons["发送"].tap()
        let message = app.staticTexts[original]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(currentDraft)
        message.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        message.press(forDuration: 1.2)
        let recall = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@",
                                                      "撤回 ")).firstMatch
        XCTAssertTrue(recall.waitForExistence(timeout: 5))
        XCTAssertTrue(recall.isEnabled)
        let before = recall.label
        XCTAssertTrue(before.range(of: #"[0-5]:[0-5][0-9]$"#,
                                   options: .regularExpression) != nil)
        let ticked = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@",
                                                                      before),
                                               object: recall)
        XCTAssertEqual(XCTWaiter.wait(for: [ticked],
                                      timeout: 3),
                       .completed)
        XCTAssertFalse(app.buttons["撤回后编辑"].exists)
        recall.tap()
        let confirm = app.buttons["chat.confirmRecall"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertTrue(message.exists)
        app.buttons["chat.cancelRecall"].tap()
        XCTAssertTrue(message.exists)
        message.press(forDuration: 1.2)
        XCTAssertTrue(recall.waitForExistence(timeout: 5))
        recall.tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        let edit = app.buttons["chat.reeditRecalledMessage"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["你撤回了一条消息"].exists)
        edit.tap()
        let conflict = app.alerts["已有输入草稿"]
        XCTAssertTrue(conflict.waitForExistence(timeout: 5))
        let overwrite = conflict.buttons["覆盖"]
        let keep = conflict.buttons["保存"]
        XCTAssertLessThan(overwrite.frame.midX,
                          keep.frame.midX)
        XCTAssertFalse(message.exists)
        let conflictCapture = XCTAttachment(screenshot: app.screenshot())
        conflictCapture.name = "demo-recalled-message-keeps-existing-draft-before-choice"
        conflictCapture.lifetime = .keepAlways
        add(conflictCapture)
        keep.tap()
        let originalInEditor = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@",
                                                                                original),
                                                         object: input)
        XCTAssertEqual(XCTWaiter.wait(for: [originalInEditor],
                                      timeout: 5),
                       .completed)
        XCTAssertTrue(message.waitForNonExistence(timeout: 5))

        openChineseChatSettings(app)
        let savedDrafts = app.buttons["已保存草稿"]
        XCTAssertTrue(savedDrafts.waitForExistence(timeout: 5))
        if !savedDrafts.isHittable {
            app.scrollViews.firstMatch.swipeUp()
        }
        savedDrafts.tap()
        let draft = app.tables.cells.containing(.staticText,
                                                identifier: currentDraft).firstMatch
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        draft.tap()
        XCTAssertTrue(app.alerts["已有输入草稿"].waitForExistence(timeout: 5))
        app.alerts.buttons["取消"].tap()
        XCTAssertTrue(draft.isHittable)
        draft.tap()
        XCTAssertTrue(app.alerts["已有输入草稿"].waitForExistence(timeout: 5))
        app.alerts.buttons["继续"].tap()
        let restored = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@",
                                                                        currentDraft),
                                                 object: input)
        XCTAssertEqual(XCTWaiter.wait(for: [restored],
                                      timeout: 5),
                       .completed)
        let restoreCapture = XCTAttachment(screenshot: app.screenshot())
        restoreCapture.name = "demo-saved-existing-draft-restored-after-explicit-confirmation"
        restoreCapture.lifetime = .keepAlways
        add(restoreCapture)
        replaceComposerText(input,
                            with: "",
                            app: app)
    }

    func testDemoContactIndexKeepsExistingGroupSelected() {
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
        XCTAssertTrue(app.staticTexts["陈羽"].waitForExistence(timeout: 10))
        let index = app.descendants(matching: .any)["contacts.index"].firstMatch
        XCTAssertTrue(index.waitForExistence(timeout: 5))
        let list = app.tables["contacts.list"]
        XCTAssertGreaterThan(index.frame.minY - list.frame.minY,
                             24)
        XCTAssertEqual(index.frame.midY,
                       list.frame.midY,
                       accuracy: 2)
        XCTAssertFalse(app.buttons["demo.environment"].exists)
        let contact = list.cells.containing(.staticText,
                                            identifier: "陈羽").firstMatch
        XCTAssertTrue(contact.isHittable)
        contact.coordinate(withNormalizedOffset: CGVector(dx: 0.09,
                                                          dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["陈羽"].waitForExistence(timeout: 2))
        XCTAssertTrue(list.isHittable)
        let letterC = index.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                      dy: 3.5 / 28))
        let letterL = index.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                      dy: 12.5 / 28))
        let emptyX = index.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                     dy: 24.5 / 28))
        letterC.tap()
        XCTAssertEqual(index.value as? String,
                       "C")
        letterC.press(forDuration: 0.1,
                      thenDragTo: letterL)
        XCTAssertEqual(index.value as? String,
                       "L")
        emptyX.tap()
        XCTAssertEqual(index.value as? String,
                       "L")
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "contacts-index-selected-group"
        capture.lifetime = .keepAlways
        add(capture)
    }

    func testDemoContactMenuOpensGroupPickerWithFriendSelected() {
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

        let friend = app.tables["contacts.list"].cells["conversation.chen"]
        XCTAssertTrue(friend.waitForExistence(timeout: 10))
        let groups = app.buttons["contacts.groupChats"]
        let groupCountBefore = groups.label
        friend.press(forDuration: 1)
        let createGroup = app.buttons["建群"].firstMatch
        XCTAssertTrue(createGroup.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["设为星标朋友"].firstMatch.exists)
        XCTAssertTrue(app.buttons["聊天"].firstMatch.exists)
        XCTAssertTrue(app.buttons["删除"].firstMatch.exists)
        createGroup.tap()

        let picker = app.tables["groupCreate.list"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["groupCreate.index"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["这里还没有内容"].exists)
        let owner = picker.cells["groupCreate.contact.demo-jobs"]
        XCTAssertTrue(owner.exists)
        XCTAssertTrue(owner.isSelected)
        owner.tap()
        XCTAssertTrue(owner.isSelected)
        let selectedFriend = picker.cells["groupCreate.contact.chen"]
        XCTAssertTrue(selectedFriend.exists)
        XCTAssertTrue(selectedFriend.isSelected)
        let done = app.buttons["groupCreate.done"]
        XCTAssertTrue(done.exists)
        XCTAssertFalse(done.isEnabled)
        picker.cells["groupCreate.contact.lin"].tap()
        XCTAssertTrue(done.isEnabled)
        selectedFriend.tap()
        XCTAssertFalse(done.isEnabled)
        selectedFriend.tap()
        XCTAssertTrue(done.isEnabled)
        done.tap()
        XCTAssertTrue(picker.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["chat.composerTools"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars.staticTexts["群聊（3）"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        let updated = NSPredicate(format: "label != %@",
                                  groupCountBefore)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: updated,
                                                                      object: groups)],
                                      timeout: 5),
                       .completed)
    }

    func testDemoStarsStayInCollapsibleContactsSectionAboveOwner() {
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

        let list = app.tables["contacts.list"]
        let friend = list.cells["conversation.chen"]
        let owner = list.cells["contacts.self"]
        let stars = app.buttons["contacts.starredFriends"]
        XCTAssertTrue(friend.waitForExistence(timeout: 10))
        friend.press(forDuration: 1)
        app.buttons["设为星标朋友"].firstMatch.tap()
        XCTAssertLessThan(friend.frame.minY,
                          owner.frame.minY)
        XCTAssertEqual(list.cells.matching(identifier: "conversation.chen").count,
                       1)
        stars.tap()
        XCTAssertTrue(friend.waitForNonExistence(timeout: 5))
        XCTAssertTrue(owner.isHittable)
        XCTAssertTrue(app.tabBars.firstMatch.isHittable)
        stars.tap()
        XCTAssertTrue(friend.waitForExistence(timeout: 5))
        friend.press(forDuration: 1)
        app.buttons["取消星标朋友"].firstMatch.tap()
        XCTAssertGreaterThan(friend.frame.minY,
                             owner.frame.minY)
    }

    func testDemoContactBlockPreservesFriendAndDeletionCancel() {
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
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        let relationshipReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"),
                                                          object: app.buttons["删除联系人"])
        XCTAssertEqual(XCTWaiter.wait(for: [relationshipReady],
                                      timeout: 5),
                       .completed)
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
        XCTAssertLessThan(alert.buttons["删除"].frame.midX,
                          alert.buttons["手滑"].frame.midX)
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
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let row = app.tables.cells["conversation.lin"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let navigation = app.navigationBars["消息"]
        let search = app.buttons["messages.searchEntry"]
        XCTAssertTrue(navigation.exists)
        XCTAssertTrue(navigation.buttons.allElementsBoundByIndex.isEmpty)
        XCTAssertFalse(app.buttons["messages.groupInvitations"].exists)
        XCTAssertGreaterThanOrEqual(search.frame.minY,
                                    navigation.frame.maxY)
        let badge = app.staticTexts["messages.unreadCount"]
        XCTAssertFalse(badge.exists)
        row.press(forDuration: 0.8)
        let unread = app.buttons["标为未读"]
        XCTAssertTrue(unread.waitForExistence(timeout: 5))
        unread.tap()
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        XCTAssertEqual(badge.label,
                       "未读 1")
        let unreadFilter = app.descendants(matching: .any)["messages.filter.1"]
        XCTAssertTrue(unreadFilter.exists)
        XCTAssertGreaterThanOrEqual(badge.frame.minX,
                                    unreadFilter.frame.minX)
        XCTAssertLessThan(badge.frame.midX,
                          unreadFilter.frame.midX)
        XCTAssertLessThan(badge.frame.midY,
                          unreadFilter.frame.midY)
        XCTAssertEqual(badge.frame.width,
                       badge.frame.height,
                       accuracy: 1)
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

    func testDismissAllClearsUnreadFilterAndAllowsAnotherManualMark() {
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
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let badge = app.staticTexts["messages.unreadCount"]
        let lin = app.tables.cells["conversation.lin"]
        let studio = app.tables.cells["conversation.studio"]
        func markUnread(_ row: XCUIElement) {
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            row.press(forDuration: 0.8)
            let unread = app.buttons["标为未读"]
            XCTAssertTrue(unread.waitForExistence(timeout: 5))
            unread.tap()
            XCTAssertTrue(badge.waitForExistence(timeout: 5))
        }
        markUnread(lin)
        markUnread(studio)
        XCTAssertEqual(badge.label,
                       "未读 2")
        app.descendants(matching: .any)["messages.filter.1"].tap()
        XCTAssertTrue(lin.label.contains("未读 1"))
        XCTAssertTrue(studio.label.contains("未读 1"))
        messages.press(forDuration: 0.9)
        let dismiss = app.buttons["messages.dismissTabBadge"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 5))
        dismiss.tap()
        XCTAssertTrue(dismiss.waitForNonExistence(timeout: 5))
        XCTAssertTrue(badge.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["empty.state"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["messages.filter.1"].isSelected)
        app.descendants(matching: .any)["messages.filter.0"].tap()
        XCTAssertTrue(lin.waitForExistence(timeout: 5))
        XCTAssertFalse(lin.label.contains("未读"))
        XCTAssertFalse(studio.label.contains("未读"))
        markUnread(lin)
        XCTAssertEqual(badge.label,
                       "未读 1")
        XCTAssertTrue(lin.label.contains("未读 1"))
        XCTAssertFalse(studio.label.contains("未读"))
        lin.press(forDuration: 0.8)
        let clear = app.buttons["标为已读"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        clear.tap()
        XCTAssertTrue(badge.waitForNonExistence(timeout: 5))
    }

    func testDemoHideConversationRequiresConfirmationAndCanRestore() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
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
        XCTAssertTrue(prompt.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                              "Messages → All → Hidden chats")).firstMatch.exists)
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
        XCTAssertTrue(conversation.waitForExistence(timeout: 5),
                      app.debugDescription)
        XCTAssertTrue(app.tables["messages.hiddenList"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(hiddenFolder.exists)
    }

    func testDemoMessageBatchEditingSelectsConfirmsAndRestoresRows() {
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

        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let header = app.navigationBars["消息"]
        let edit = header.buttons["messages.batchEdit"]
        let done = header.buttons["messages.batchDone"]
        let remove = header.buttons["messages.batchDelete"]
        let table = app.tables["messages.list"]
        let first = table.cells["conversation.lin"]
        let second = table.cells["conversation.studio"]
        let remaining = table.cells["conversation.notes"]
        XCTAssertTrue(edit.isHittable)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(second.exists)
        XCTAssertTrue(remaining.exists)

        edit.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertEqual(done.label,
                       "完成")
        XCTAssertFalse(remove.exists)
        first.tap()
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        XCTAssertTrue(first.isSelected)
        second.tap()
        XCTAssertTrue(second.isSelected)
        XCTAssertTrue(first.isSelected)
        XCTAssertLessThan(done.frame.midX,
                          header.frame.midX)
        XCTAssertGreaterThan(remove.frame.midX,
                             header.frame.midX)
        let edited = XCTAttachment(screenshot: app.screenshot())
        edited.name = "messages-batch-edit-multiple-selected"
        edited.lifetime = .keepAlways
        add(edited)

        remove.tap()
        let confirmation = app.alerts["删除"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["取消"].tap()
        XCTAssertTrue(first.isSelected)
        XCTAssertTrue(second.isSelected)
        done.tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertFalse(remove.exists)
        XCTAssertFalse(first.isSelected)
        XCTAssertFalse(second.isSelected)

        edit.tap()
        first.tap()
        second.tap()
        remove.tap()
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["删除"].tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 5))
        XCTAssertTrue(second.waitForNonExistence(timeout: 5))
        XCTAssertTrue(remaining.exists)
        XCTAssertTrue(edit.isHittable)
    }

    func testDemoMessageFiltersAlignAndSwipeWithoutStealingRowActions() {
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
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()

        let header = app.navigationBars["消息"]
        let search = app.buttons["messages.searchEntry"]
        XCTAssertEqual(search.frame.height,
                       44,
                       accuracy: 1)
        let all = app.descendants(matching: .any)["messages.filter.0"]
        let unread = app.descendants(matching: .any)["messages.filter.1"]
        let groups = app.descendants(matching: .any)["messages.filter.2"]
        let list = app.tables["messages.list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        XCTAssertTrue(all.waitForExistence(timeout: 5) && unread.exists && groups.exists,
                      app.debugDescription)
        XCTAssertEqual(search.frame.minX,
                       all.frame.minX,
                       accuracy: 1)
        XCTAssertEqual(search.frame.maxX,
                       groups.frame.maxX,
                       accuracy: 1)
        XCTAssertLessThanOrEqual(all.frame.minY - search.frame.maxY,
                                 6)
        XCTAssertGreaterThanOrEqual(search.frame.minY,
                                    header.frame.maxY)
        XCTAssertLessThanOrEqual(search.frame.minY - header.frame.maxY,
                                 8)
        XCTAssertTrue(all.isSelected)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "messages-search-filters-aligned"
        capture.lifetime = .keepAlways
        add(capture)

        let leading = list.coordinate(withNormalizedOffset: CGVector(dx: 0.18,
                                                                     dy: 0.70))
        let trailing = list.coordinate(withNormalizedOffset: CGVector(dx: 0.61,
                                                                      dy: 0.70))
        trailing.press(forDuration: 0.1,
                       thenDragTo: leading)
        XCTAssertTrue(unread.isSelected)
        trailing.press(forDuration: 0.1,
                       thenDragTo: leading)
        XCTAssertTrue(groups.isSelected)
        let group = list.cells["conversation.studio"]
        XCTAssertTrue(group.waitForExistence(timeout: 5))
        XCTAssertFalse(list.cells["conversation.lin"].exists)

        leading.press(forDuration: 0.1,
                      thenDragTo: trailing)
        XCTAssertTrue(unread.isSelected)
        all.tap()
        let row = list.cells["conversation.lin"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        let readAction = app.buttons["标为未读"]
        XCTAssertTrue(readAction.waitForExistence(timeout: 5))
        XCTAssertTrue(all.isSelected)
        row.swipeRight()
        XCTAssertTrue(readAction.waitForNonExistence(timeout: 5))

        let laneStart = row.coordinate(withNormalizedOffset: CGVector(dx: 0.22,
                                                                      dy: 0.5))
        let laneEnd = row.coordinate(withNormalizedOffset: CGVector(dx: 0.02,
                                                                    dy: 0.5))
        laneStart.press(forDuration: 0.1,
                        thenDragTo: laneEnd)
        XCTAssertTrue(unread.isSelected)

        let verticalStart = list.coordinate(withNormalizedOffset: CGVector(dx: 0.35,
                                                                           dy: 0.68))
        let verticalEnd = list.coordinate(withNormalizedOffset: CGVector(dx: 0.35,
                                                                         dy: 0.28))
        verticalStart.press(forDuration: 0.1,
                            thenDragTo: verticalEnd)
        XCTAssertTrue(unread.isSelected)
        search.tap()
        let field = app.textFields["messages.search.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("jobs-filter-query")
        XCTAssertFalse(all.exists)
        XCTAssertEqual(field.value as? String,
                       "jobs-filter-query")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(unread.isSelected)
    }

    func testDemoTabBackTitlesAndDraftDoesNotSetUnread() {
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
        let tabs = app.tabBars.firstMatch
        let add = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let back = app.navigationBars.buttons["tab.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertEqual(back.label,
                       "返回")
        back.tap()

        let messages = tabs.buttons["消息"]
        messages.tap()
        app.tables.cells["conversation.notes"].tap()
        XCTAssertEqual(back.label,
                       "消息")
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("draft without unread")
        back.tap()
        let draftRow = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                             "draft without unread")).firstMatch
        XCTAssertTrue(draftRow.waitForExistence(timeout: 5))
        XCTAssertFalse((messages.value as? String ?? "").contains("条新消息"))

        let personal = tabs.buttons.element(boundBy: 2)
        XCTAssertNotEqual(personal.label,
                          "个人中心")
        personal.tap()
        app.cells["personal.settings"].tap()
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertEqual(back.label,
                       "个人中心")
        let settings = app.tables["settings.list"]
        let account = settings.cells["settings.settingsAccountSecurity"]
        for _ in 0..<4 where !account.isHittable {
            settings.swipeUp()
        }
        account.tap()
        XCTAssertTrue(app.navigationBars["账号安全"].waitForExistence(timeout: 5))
        XCTAssertEqual(back.label,
                       "个人中心")
        back.tap()
        XCTAssertTrue(account.waitForExistence(timeout: 5))
    }

    func testDemoOwnContactSendsMultilineTextWithExplicitSendButton() {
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

        let ownContact = app.cells["contacts.self"]
        XCTAssertTrue(ownContact.waitForExistence(timeout: 10))
        ownContact.tap()
        let editor = app.textViews["chat.input"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let firstLine = "First " + String(UUID().uuidString.prefix(8))
        let secondLine = "Second line"
        let draft = firstLine + "\n" + secondLine
        replaceComposerText(editor,
                            with: draft,
                            app: app)
        XCTAssertEqual(editor.value as? String,
                       draft)
        XCTAssertFalse(app.staticTexts[draft].exists)
        app.buttons["chat.send"].tap()
        XCTAssertTrue(app.staticTexts[draft].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["chat.send"].exists)
    }

    func testMessagesTabLongPressAndEmojiSending() {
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

        // Duo 侧栏的标签不一定处于水平 TabBar 的按钮层级。
        let messages = app.descendants(matching: .any)["消息"].firstMatch
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.press(forDuration: 0.9)
        let dismiss = app.buttons["messages.dismissTabBadge"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 5))
        XCTAssertEqual(dismiss.label,
                       "全部已读")
        dismiss.tap()
        XCTAssertTrue(dismiss.waitForNonExistence(timeout: 5))
        messages.tap()
        app.tables.cells["conversation.notes"].tap()

        let input = app.textViews["chat.input"]
        let panel = app.buttons["chat.composerEmoji"]
        let send = app.buttons["chat.send"]
        for prefix in ["",
                       "Hello"] {
            if !prefix.isEmpty {
                input.tap()
                input.typeText(prefix)
            }
            panel.tap()
            let categories = app.segmentedControls["chat.composer.emojiCategories"]
            categories.buttons["所有表情"].tap()
            app.descendants(matching: .any)["chat.composer.emoji.😀"].firstMatch.tap()
            XCTAssertEqual(input.value as? String,
                           prefix + "😀")
            XCTAssertTrue(send.isEnabled)
            send.tap()
            XCTAssertTrue(send.waitForNonExistence(timeout: 5))
            XCTAssertTrue(app.tables.cells.containing(NSPredicate(format: "label CONTAINS %@",
                                                                  prefix + "😀")).firstMatch.waitForExistence(timeout: 5))
            app.tables.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.4,
                                                                            dy: 0.65)).tap()
        }
    }

    func testDemoComposerPanelsPageToolsAndReuseEmoji() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Relaunch the demo's on-disk store to verify that recent emoji persist.
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }

        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        app.tables.cells["conversation.notes"].tap()
        let tools = app.buttons["chat.composerTools"]
        let emoji = app.buttons["chat.composerEmoji"]
        XCTAssertTrue(tools.waitForExistence(timeout: 5))
        let timeline = app.tables.firstMatch
        let restingTimeline = timeline.frame
        let restingTools = tools.frame
        let toolPages = app.scrollViews["chat.composer.toolPages"]
        XCTAssertFalse(toolPages.isHittable)
        tools.tap()
        XCTAssertTrue(toolPages.waitForExistence(timeout: 5))
        let raisedTimeline = timeline.frame
        XCTAssertLessThan(raisedTimeline.height,
                          restingTimeline.height)
        XCTAssertEqual(raisedTimeline.minY,
                       restingTimeline.minY,
                       accuracy: 2)
        XCTAssertEqual(restingTimeline.maxY - raisedTimeline.maxY,
                       restingTools.minY - tools.frame.minY,
                       accuracy: 2)
        tools.tap()
        XCTAssertTrue(toolPages.waitForNonExistence(timeout: 5))
        XCTAssertEqual(timeline.frame.maxY,
                       restingTimeline.maxY,
                       accuracy: 2)
        XCTAssertEqual(tools.frame.minY,
                       restingTools.minY,
                       accuracy: 2)
        tools.tap()
        XCTAssertTrue(toolPages.waitForExistence(timeout: 5))
        XCTAssertEqual(timeline.frame.maxY,
                       raisedTimeline.maxY,
                       accuracy: 2)
        let firstRow = ["photos",
                        "camera",
                        "location",
                        "transfer"]
            .map {
                app.buttons["chat.composer.tool." + $0]
            }
        let secondRow = ["saved",
                         "card",
                         "file",
                         "video"]
            .map {
                app.buttons["chat.composer.tool." + $0]
            }
        XCTAssertTrue((firstRow + secondRow).allSatisfy(\.isHittable))
        XCTAssertFalse(app.buttons["chat.composer.tool.call"].exists)
        XCTAssertLessThan(firstRow[0].frame.midY,
                          secondRow[0].frame.midY)
        for row in [firstRow,
                    secondRow] {
            XCTAssertEqual(row.map(\.frame.midX),
                           row.map(\.frame.midX).sorted())
            XCTAssertEqual(row.first?.frame.midY,
                           row.last?.frame.midY)
        }
        XCTAssertGreaterThan(toolPages.frame.minY,
                             tools.frame.midY)
        XCTAssertFalse(app.buttons["demo.environment"].exists)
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
        firstRow[3].tap()
        XCTAssertTrue(transferNotice.waitForExistence(timeout: 3))
        XCTAssertTrue(transferNotice.waitForNonExistence(timeout: 4))

        emoji.tap()
        XCTAssertTrue(toolPages.waitForNonExistence(timeout: 5))
        let categories = app.segmentedControls["chat.composer.emojiCategories"]
        XCTAssertTrue(categories.waitForExistence(timeout: 5))
        XCTAssertEqual(categories.buttons.count,
                       2)
        categories.buttons["所有表情"].tap()
        let smile = app.descendants(matching: .any)["chat.composer.emoji.😀"].firstMatch
        XCTAssertTrue(smile.waitForExistence(timeout: 5))
        smile.tap()
        let input = app.textViews["chat.input"]
        XCTAssertTrue((input.value as? String ?? "").contains("😀"))
        categories.buttons["最近使用"].tap()
        XCTAssertTrue(smile.waitForExistence(timeout: 5))
        let emojiCapture = XCTAttachment(screenshot: app.screenshot())
        emojiCapture.name = "chat-composer-recent-emoji"
        emojiCapture.lifetime = .keepAlways
        add(emojiCapture)

        app.tables.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.4,
                                                                        dy: 0.65)).tap()
        XCTAssertTrue(categories.waitForNonExistence(timeout: 5))
        let send = app.buttons["chat.send"]
        XCTAssertTrue(send.isHittable)
        XCTAssertTrue(send.isEnabled)
        XCTAssertTrue(emoji.isHittable)
        XCTAssertTrue(emoji.isEnabled)
        XCTAssertLessThan(input.frame.maxX,
                          emoji.frame.minX)
        XCTAssertLessThanOrEqual(emoji.frame.maxX,
                                 send.frame.minX + 1)
        XCTAssertEqual(send.frame.width,
                       88,
                       accuracy: 1)
        XCTAssertFalse(tools.exists)
        emoji.tap()
        XCTAssertTrue(categories.waitForExistence(timeout: 5))
        XCTAssertTrue(smile.waitForExistence(timeout: 5))
        smile.tap()
        XCTAssertEqual(input.value as? String,
                       "😀😀")
        XCTAssertTrue(send.isHittable)
        XCTAssertTrue(emoji.isHittable)
        let sendCapture = XCTAttachment(screenshot: app.screenshot())
        sendCapture.name = "chat-external-send-button"
        sendCapture.lifetime = .keepAlways
        add(sendCapture)
        send.tap()
        XCTAssertTrue(emoji.waitForExistence(timeout: 5))
        XCTAssertTrue(tools.isHittable)
        XCTAssertFalse(send.exists)
        XCTAssertTrue(categories.buttons["最近使用"].isSelected)
        categories.buttons["所有表情"].tap()
        app.tables.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.4,
                                                                        dy: 0.65)).tap()
        XCTAssertTrue(categories.waitForNonExistence(timeout: 5))
        emoji.tap()
        XCTAssertTrue(categories.buttons["最近使用"].isSelected)
        XCTAssertTrue(smile.waitForExistence(timeout: 5))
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

    func testDemoContactCardSendsDirectlyAndShowsAvatar() {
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

        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let conversation = app.tables.cells["conversation.notes"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        let tools = app.buttons["chat.composerTools"]
        XCTAssertTrue(tools.waitForExistence(timeout: 5))
        tools.tap()
        app.buttons["chat.composer.tool.card"].tap()
        let cards = app.buttons.matching(identifier: "chat.contactCard")
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts["个人名片"].exists)
        let card = cards.allElementsBoundByIndex.last ?? cards.firstMatch
        XCTAssertTrue(card.label.contains("@"))
        card.tap()
        let close = app.buttons["chat.contactCard.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let avatar = app.descendants(matching: .any).matching(identifier: "chat.contactCard.avatar").firstMatch
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["chat.contactCard.username"].label.hasPrefix("@"))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        let preview = conversation.staticTexts["[名片]jobs"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        conversation.tap()
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        let reopen = cards.allElementsBoundByIndex.last ?? cards.firstMatch
        reopen.press(forDuration: 1.1)
        XCTAssertTrue(app.buttons["多选"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["举报"].exists)
    }

    func testDemoSelectsMessagesAndOpensMergedForwardHistory() throws {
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

        let messages = app.tabBars.buttons["消息"]
        XCTAssertTrue(messages.waitForExistence(timeout: 10))
        messages.tap()
        let conversation = app.tables.cells["conversation.notes"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        let prefix = String(UUID().uuidString.prefix(8))
        let first = "First " + prefix
        let second = "Second " + prefix
        for message in [first,
                        second] {
            input.tap()
            input.typeText(message)
            app.buttons["chat.send"].tap()
        }
        let firstMessage = app.staticTexts[first]
        let secondMessage = app.staticTexts[second]
        XCTAssertTrue(firstMessage.waitForExistence(timeout: 8))
        let keyboard = app.keyboards.firstMatch
        if keyboard.exists {
            app.tables.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.35,
                                                                            dy: 0.1)).tap()
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        }
        for _ in 0..<4 where !firstMessage.isHittable || !secondMessage.isHittable {
            app.tables.firstMatch.swipeUp()
        }
        XCTAssertTrue(firstMessage.isHittable)
        firstMessage.press(forDuration: 1.1)
        let selection = app.buttons["多选"]
        XCTAssertTrue(selection.waitForExistence(timeout: 5))
        selection.tap()
        let all = app.descendants(matching: .any)
        let selectedOne = all.matching(NSPredicate(format: "label == %@",
                                                   "已选择 1 条消息")).firstMatch
        XCTAssertTrue(selectedOne.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(identifier: "chat.messageSelection").firstMatch.exists)
        XCTAssertTrue(input.isHittable)
        XCTAssertTrue(app.buttons["chat.composerMode"].isHittable)
        XCTAssertTrue(app.buttons["chat.composerEmoji"].isHittable)
        secondMessage.tap()
        let selectedTwo = all.matching(NSPredicate(format: "label == %@",
                                                   "已选择 2 条消息")).firstMatch
        XCTAssertTrue(selectedTwo.waitForExistence(timeout: 5))
        let forward = app.buttons["转发"].firstMatch
        forward.tap()
        let individual = app.buttons["chat.forward.mode.individual"]
        let merge = app.buttons["chat.forward.mode.merge"]
        let cancel = app.buttons["chat.forward.mode.cancel"]
        XCTAssertTrue(merge.waitForExistence(timeout: 5))
        XCTAssertTrue(individual.isHittable)
        XCTAssertTrue(cancel.isHittable)
        XCTAssertGreaterThan(individual.frame.minY,
                             app.frame.midY)
        XCTAssertEqual(individual.frame.minX,
                       merge.frame.minX,
                       accuracy: 1)
        XCTAssertEqual(individual.frame.width,
                       merge.frame.width,
                       accuracy: 1)
        XCTAssertEqual(merge.frame.minY - individual.frame.maxY,
                       0,
                       accuracy: 2)
        XCTAssertGreaterThan(cancel.frame.minY - merge.frame.maxY,
                             6)
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        XCTAssertTrue(selectedTwo.exists)
        forward.tap()
        XCTAssertTrue(merge.waitForExistence(timeout: 5))
        merge.tap()
        let recipient = app.tables["chat.forwardRecipients"].cells.firstMatch
        XCTAssertTrue(recipient.waitForExistence(timeout: 8))
        recipient.tap()
        let confirm = app.alerts.buttons["发送"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        let bundles = app.staticTexts.matching(identifier: "chat.forwardBundle")
            .matching(NSPredicate(format: "label CONTAINS %@",
                                  "2 条消息"))
        XCTAssertTrue(bundles.firstMatch.waitForExistence(timeout: 8))
        let forwarded = try XCTUnwrap(bundles.allElementsBoundByIndex.last(where: {
            $0.isHittable
        }))
        forwarded.tap()
        let details = app.tables["chat.forwardHistory"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        let title = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@",
                                                         "和",
                                                         "的聊天记录")).firstMatch
        XCTAssertTrue(title.exists)
        let receivedFirst = details.staticTexts[first]
        let receivedSecond = details.staticTexts[second]
        XCTAssertTrue(receivedFirst.waitForExistence(timeout: 5),
                      details.debugDescription)
        XCTAssertTrue(receivedSecond.exists)
        XCTAssertLessThan(receivedFirst.frame.minY,
                          receivedSecond.frame.minY)
        XCTAssertGreaterThan(receivedFirst.frame.midX,
                             details.frame.midX)

        let dragStart = details.coordinate(withNormalizedOffset: CGVector(dx: 0.15,
                                                                          dy: 0.64))
        let shortDrag = dragStart.withOffset(CGVector(dx: 25,
                                                      dy: 0))
        let longDrag = details.coordinate(withNormalizedOffset: CGVector(dx: 0.90,
                                                                         dy: 0.64))
        dragStart.press(forDuration: 0.05,
                        thenDragTo: shortDrag)
        XCTAssertTrue(details.exists)
        XCTAssertTrue(receivedFirst.isHittable)
        dragStart.press(forDuration: 0.05,
                        thenDragTo: longDrag)
        XCTAssertTrue(details.waitForNonExistence(timeout: 5))
    }

    func testDemoContactSearchShowsLocalizedPlaceholderInBothThemes() {
        let app = XCUIApplication()
        defer {
            app.terminate()
        }

        for theme in ["light",
                      "dark"] {
            app.launchArguments = ["--demo",
                                   "--language",
                                   "zh-Hans",
                                   "--theme",
                                   theme]
            app.launch()
            let entry = app.buttons["contacts.searchEntry"]
            XCTAssertTrue(entry.waitForExistence(timeout: 10))
            XCTAssertTrue(entry.isHittable)
            let list = XCTAttachment(screenshot: app.screenshot())
            list.name = "contact-search-entry-" + theme
            list.lifetime = .keepAlways
            add(list)

            entry.tap()
            let field = app.textFields["contacts.search.field"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            XCTAssertEqual(field.placeholderValue,
                           "搜索联系人")
            let input = XCTAttachment(screenshot: app.screenshot())
            input.name = "contact-search-placeholder-" + theme
            input.lifetime = .keepAlways
            add(input)
            app.terminate()
        }
    }

    func testDemoSearchFindsContactHandleAndMessageExcerpt() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "dark"]
        app.launch()
        defer {
            app.terminate()
        }

        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        let contactsEntry = app.buttons["contacts.searchEntry"]
        XCTAssertTrue(contactsEntry.isHittable)
        contactsEntry.tap()
        let contactsSearch = app.textFields["contacts.search.field"]
        XCTAssertTrue(contactsSearch.waitForExistence(timeout: 5))
        contactsSearch.typeText("iN")
        let lin = app.tables.cells["conversation.lin"]
        XCTAssertTrue(lin.waitForExistence(timeout: 4))
        XCTAssertTrue(lin.label.contains("@lin"))
        XCTAssertFalse(app.tables.cells["conversation.chen"].exists)
        capture("dark-contact-username-middle-highlight")

        lin.tap()
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        XCTAssertFalse(tabs.isHittable)
        let token = "Tide" + String(UUID().uuidString.prefix(6))
        let beginning = Array(repeating: "Before the matched text",
                              count: 10).joined(separator: " ")
        let message = beginning + " " + token + " after"
        input.tap()
        input.typeText(message)
        app.buttons["Send"].tap()
        let sentMessage = app.staticTexts.matching(NSPredicate(format: "label == %@",
                                                               message)).firstMatch
        XCTAssertTrue(sentMessage.waitForExistence(timeout: 5))
        capture("dark-chat-typography-and-metadata")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(contactsSearch.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(tabs.buttons.element(boundBy: 1).isHittable)

        tabs.buttons.element(boundBy: 1).tap()
        let messageSearchEntry = app.buttons["messages.searchEntry"]
        XCTAssertTrue(messageSearchEntry.isHittable)
        messageSearchEntry.tap()
        let search = app.textFields["messages.search.field"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.typeText("iN")
        XCTAssertTrue(lin.waitForExistence(timeout: 4))
        XCTAssertTrue(lin.label.contains("@lin"))
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                               count: 2) + token.lowercased())
        let result = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                           token)).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertTrue(result.label.contains("…"))
        capture("dark-message-excerpt-highlight")
        result.tap()
        XCTAssertTrue(sentMessage.waitForExistence(timeout: 5))
        XCTAssertFalse(tabs.isHittable)
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(sentMessage.waitForExistence(timeout: 5))
        XCTAssertFalse(tabs.isHittable)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(tabs.buttons.element(boundBy: 1).isHittable)
    }

    func testDemoAddFriendSearchDismissesWithoutEatingTouches() {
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
        let button = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        let search = app.descendants(matching: .any)["addFriend.search"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertLessThan(search.frame.height,
                          44)
        XCTAssertTrue(app.navigationBars.staticTexts["添加朋友"].exists)
        XCTAssertEqual(app.navigationBars.buttons.firstMatch.label,
                       "返回")
        let keyboard = app.keyboards.firstMatch
        search.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        app.tables.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.08,
                                                                        dy: 0.18)).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        app.navigationBars.buttons["addFriend.qr"].tap()
        XCTAssertTrue(app.staticTexts["profile.qrScanner.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["profile.qrScanner.album"].exists)
        app.buttons["profile.qrScanner.close"].tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["profile.qr.contact"].exists)
        search.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
    }

    func testDemoAddFriendSearchExcludesCurrentUser() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans"]
        app.launch()
        defer {
            app.terminate()
        }

        let addFriend = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(addFriend.waitForExistence(timeout: 10))
        addFriend.tap()
        let search = app.descendants(matching: .any)["addFriend.search"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("lin")
        let peer = app.tables.cells.containing(.staticText,
                                               identifier: "@lin").firstMatch
        XCTAssertTrue(peer.waitForExistence(timeout: 5))
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                               count: 3) + "@Jobs\n")
        XCTAssertTrue(app.buttons["empty.state.default"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.tables.cells["conversation.jobs"].exists)
    }

    func testDemoContactRequestSendShowsSuccessTip() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark",
                               "--ui-test-contact-request"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }

        let entry = app.navigationBars.buttons["contacts.addFriend"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()
        let search = app.descendants(matching: .any)["addFriend.search"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("lin")
        let result = app.tables.cells.containing(.staticText,
                                                 identifier: "@lin").firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()

        let message = app.textViews["contact.request.message"]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: message.frame.midX,
                                 dy: message.frame.minY - 7))
            .tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        let send = app.buttons["contact.request.send"]
        XCTAssertTrue(send.isEnabled)
        send.tap()
        XCTAssertTrue(app.staticTexts["发送成功"].waitForExistence(timeout: 5))
        XCTAssertFalse(message.exists)
    }

    func testDemoContactRequestMediaGridPreviewAndDragDeletion() throws {
        #if targetEnvironment(simulator)
            continueAfterFailure = false
            let app = XCUIApplication()
            app.launchArguments = ["--demo",
                                   "--language",
                                   "zh-Hans",
                                   "--theme",
                                   "dark",
                                   "--ui-test-contact-request"]
            app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
            app.launch()
            defer {
                app.terminate()
            }
            let entry = app.navigationBars.buttons["contacts.addFriend"]
            XCTAssertTrue(entry.waitForExistence(timeout: 10))
            entry.tap()
            let search = app.descendants(matching: .any)["addFriend.search"].firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 5))
            search.tap()
            search.typeText("lin")
            let result = app.tables.cells.containing(.staticText,
                                                     identifier: "@lin").firstMatch
            XCTAssertTrue(result.waitForExistence(timeout: 5))
            result.tap()

            let message = app.textViews["contact.request.message"]
            XCTAssertTrue(message.waitForExistence(timeout: 5))
            XCTAssertTrue(message.label.contains("500"))
            let plus = app.buttons["contact.request.media.add"]
            XCTAssertTrue(plus.isHittable)
            XCTAssertEqual(plus.frame.width,
                           plus.frame.height,
                           accuracy: 2)
            plus.tap()
            let camera = app.buttons["拍摄"]
            let library = app.buttons["从手机相册选择"]
            let cancel = app.buttons["contact.request.media.cancel"]
            XCTAssertTrue(camera.waitForExistence(timeout: 5))
            XCTAssertTrue(library.isHittable)
            XCTAssertEqual(camera.frame.width,
                           app.windows.firstMatch.frame.width,
                           accuracy: 1)
            XCTAssertGreaterThan(library.frame.minY,
                                 camera.frame.minY)
            XCTAssertGreaterThan(cancel.frame.minY,
                                 library.frame.maxY)
            let sourceSheet = XCTAttachment(screenshot: app.screenshot())
            sourceSheet.name = "好友申请媒体来源"
            sourceSheet.lifetime = .keepAlways
            add(sourceSheet)
            cancel.tap()
            XCTAssertTrue(plus.waitForExistence(timeout: 5))
            plus.tap()
            XCTAssertTrue(library.waitForExistence(timeout: 5))
            library.tap()
            let assets = app.images.matching(identifier: "PXGGridLayout-Info")
            guard assets.element(boundBy: 2).waitForExistence(timeout: 8) else {
                throw XCTSkip("This simulator needs three dedicated media fixtures.")
            }
            let selectedCount = assets.element(boundBy: 3).exists ? 4 : 3
            for index in 0..<selectedCount {
                assets.element(boundBy: index).tap()
            }
            let confirm = app.navigationBars.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@ OR label == %@",
                                                                          "添加",
                                                                          "Add",
                                                                          "完成")).firstMatch
            XCTAssertTrue(confirm.waitForExistence(timeout: 5),
                          app.debugDescription)
            confirm.tap()

            let first = app.buttons["contact.request.media.entry.0"]
            let second = app.buttons["contact.request.media.entry.1"]
            let third = app.buttons["contact.request.media.entry.2"]
            let last = app.buttons["contact.request.media.entry.\(selectedCount - 1)"]
            XCTAssertTrue(last.waitForExistence(timeout: 15),
                          app.debugDescription)
            XCTAssertEqual(first.frame.minY,
                           third.frame.minY,
                           accuracy: 2)
            XCTAssertLessThan(first.frame.midX,
                              second.frame.midX)
            XCTAssertLessThan(second.frame.midX,
                              third.frame.midX)
            XCTAssertEqual((selectedCount == 4 ? second : first).frame.minX,
                           plus.frame.minX,
                           accuracy: 2)
            XCTAssertGreaterThan(plus.frame.minY,
                                 first.frame.minY)
            let gridCapture = XCTAttachment(screenshot: app.screenshot())
            gridCapture.name = "contact-request-three-column-media-grid"
            gridCapture.lifetime = .keepAlways
            add(gridCapture)

            let firstLabel = first.label
            let lastLabel = last.label
            XCTAssertNotEqual(firstLabel,
                              lastLabel)
            let middle = CGVector(dx: 0.5,
                                  dy: 0.5)
            first.coordinate(withNormalizedOffset: middle)
            .press(forDuration: 0.55,
                   thenDragTo: last.coordinate(withNormalizedOffset: middle))
            XCTAssertEqual(first.label,
                           lastLabel)
            XCTAssertEqual(last.label,
                           firstLabel)
            first.coordinate(withNormalizedOffset: middle)
            .press(forDuration: 0.55,
                   thenDragTo: plus.coordinate(withNormalizedOffset: middle))
            XCTAssertEqual(first.label,
                           lastLabel)
            XCTAssertEqual(last.label,
                           firstLabel)

            first.press(forDuration: 0.55)
            let pages = app.scrollViews["jobs.mediaGrid.preview.pager"]
            XCTAssertTrue(pages.waitForExistence(timeout: 5))
            let indicator = app.descendants(matching: .any)["jobs.mediaGrid.preview.indicator"].firstMatch
            XCTAssertEqual(indicator.value as? String,
                           "1 / \(selectedCount)")
            pages.swipeLeft()
            let secondPage = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@",
                                                                              "2 / \(selectedCount)"),
                                                       object: indicator)
            XCTAssertEqual(XCTWaiter.wait(for: [secondPage],
                                          timeout: 5),
                           .completed)
            let previewTop = pages.coordinate(withNormalizedOffset: CGVector(dx: 0.45,
                                                                             dy: 0.36))
            let previewBottom = pages.coordinate(withNormalizedOffset: CGVector(dx: 0.45,
                                                                                dy: 0.72))
            previewTop.press(forDuration: 0.01,
                             thenDragTo: previewBottom)
            XCTAssertTrue(pages.waitForNonExistence(timeout: 5))
            XCTAssertTrue(second.waitForExistence(timeout: 5))

            let compactedLabel = second.label
            let tailPosition = last.frame
            let drop = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                     dy: 0.93))
            first.coordinate(withNormalizedOffset: middle).press(forDuration: 0.55,
                                                                 thenDragTo: drop)
            XCTAssertTrue(last.waitForNonExistence(timeout: 5),
                          app.debugDescription)
            XCTAssertTrue(first.isHittable)
            XCTAssertEqual(first.label,
                           compactedLabel)
            XCTAssertTrue(plus.isHittable)
            XCTAssertEqual(plus.frame.minX,
                           tailPosition.minX,
                           accuracy: 2)
            XCTAssertEqual(plus.frame.minY,
                           tailPosition.minY,
                           accuracy: 2)
        #else
            throw XCTSkip("The media grid fixture runs on an isolated iPhone simulator.")
        #endif
    }

    func testDemoVoiceRecordingCancelsWhenSwipedAboveButton() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let conversation = app.tables.cells["conversation.lin"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 10))
        conversation.tap()
        let mode = app.buttons["chat.composerMode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 5))
        mode.tap()
        let hold = app.buttons["chat.composerHold"]
        XCTAssertTrue(hold.waitForExistence(timeout: 5))
        let idleTitle = hold.label
        let voices = app.buttons.matching(identifier: "message.voice")
        let voiceCount = voices.count
        let start = hold.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                   dy: 0.5))
        let above = hold.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                   dy: -1.5))
        start.press(forDuration: 4,
                    thenDragTo: above)
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let permission = board.alerts.buttons.matching(NSPredicate(format: "label IN %@",
                                                                   ["Allow",
                                                                    "OK",
                                                                    "允许",
                                                                    "好"])).firstMatch
        if permission.waitForExistence(timeout: 2) {
            permission.tap()
            start.press(forDuration: 4,
                        thenDragTo: above)
        }
        XCTAssertEqual(hold.label,
                       idleTitle)
        XCTAssertFalse(app.staticTexts["chat.recordingTime"].exists)
        let posted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count > %d",
                                                                      voiceCount),
                                               object: voices)
        posted.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [posted],
                                      timeout: 3),
                       .completed)
    }

    func testDemoVoiceRecordingBecomesAPlayableChatMessage() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }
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
        let permission = board.alerts.buttons.matching(NSPredicate(format: "label IN %@",
                                                                   ["Allow",
                                                                    "OK",
                                                                    "允许",
                                                                    "好"])).firstMatch
        if permission.waitForExistence(timeout: 2) {
            permission.tap()
            XCTAssertFalse(voice.exists)
            hold.press(forDuration: 20)
        }
        XCTAssertTrue(voice.waitForExistence(timeout: 8))
        XCTAssertFalse(voice.label.contains(".m4a"))
        XCTAssertFalse(app.staticTexts["chat.recordingTime"].exists)
        let track = app.descendants(matching: .any).matching(identifier: "message.voice.waveform").firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 4))
        let duration = app.staticTexts["message.voice.duration"].firstMatch
        XCTAssertTrue(duration.waitForExistence(timeout: 5))
        let seconds = duration.label.split(separator: ":").compactMap {
            Int($0)
        }
        XCTAssertEqual(seconds.count,
                       2)
        XCTAssertGreaterThan(seconds.reduce(0,
                                            +),
                             0)
        XCTAssertFalse(app.buttons["voice.playback.toggle"].exists)
        voice.tap()
        let player = app.buttons["voice.playback.toggle"]
        XCTAssertTrue(player.waitForExistence(timeout: 4),
                      app.debugDescription)
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@",
                                                                       "Pause"),
                                                object: player)
        XCTAssertEqual(XCTWaiter.wait(for: [playing],
                                      timeout: 4),
                       .completed)
        player.tap()
        XCTAssertEqual(player.label,
                       "Play")
        let rate = app.buttons["voice.playback.rate"]
        for expected in ["2×",
                         "3×",
                         "5×",
                         "1×"] {
            rate.tap()
            XCTAssertEqual(rate.value as? String,
                           expected)
        }
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.17,
                                                        dy: 0.5)).press(forDuration: 0.05,
                                                                        thenDragTo: track.coordinate(withNormalizedOffset: CGVector(dx: 0.72,
                                                                                                                                    dy: 0.5)))
        XCTAssertEqual(player.label,
                       "Play")
        let progress = (track.value as? String ?? "").filter(\.isNumber)
        XCTAssertTrue((60...85).contains(Int(progress) ?? 0))
        app.buttons["voice.playback.close"].tap()
        XCTAssertTrue(player.waitForNonExistence(timeout: 4))
        app.navigationBars.buttons.firstMatch.tap()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 5))
        tabs.buttons.element(boundBy: 1).tap()
        let preview = app.tables.cells["conversation.lin"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertTrue(preview.label.contains("[Voice message]"),
                      preview.label)
        preview.tap()
        XCTAssertTrue(track.waitForExistence(timeout: 5))
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                        dy: 0.5)).press(forDuration: 0.9)
        let remove = app.buttons["Delete"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5),
                      app.debugDescription)
        XCTAssertTrue(app.buttons["Reply"].exists)
        XCTAssertTrue(app.buttons["Pin message"].exists)
        let recall = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@",
                                                      "Recall ")).firstMatch
        XCTAssertTrue(recall.exists)
        recall.tap()
        XCTAssertTrue(app.staticTexts["Recall this voice message?"].waitForExistence(timeout: 4))
        let countdown = app.buttons["chat.confirmRecall"]
        XCTAssertTrue(countdown.waitForExistence(timeout: 4))
        XCTAssertTrue(countdown.isEnabled)
        XCTAssertTrue(countdown.label.range(of: #"^Recall · [0-5]:[0-5][0-9]$"#,
                                            options: .regularExpression) != nil)
        XCTAssertFalse(app.staticTexts["chat.recallCountdown"].exists)
        let nextSecond = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@",
                                                                          countdown.label),
                                                   object: countdown)
        XCTAssertEqual(XCTWaiter.wait(for: [nextSecond],
                                      timeout: 3),
                       .completed)
        app.buttons["Cancel"].tap()
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                        dy: 0.5)).press(forDuration: 0.9)
        XCTAssertTrue(remove.waitForExistence(timeout: 5),
                      app.debugDescription)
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
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        let inbound = app.tables.cells.containing(.staticText,
                                                  identifier: "那就沿着河边慢慢走吧。").firstMatch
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
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        XCTAssertEqual(tabs.buttons.count,
                       3)
        XCTAssertEqual(tabs.buttons.element(boundBy: 0).label,
                       "联系人")
        let accountTab = tabs.buttons["tab.personal"]
        let unselectedName = accountTab.label
        XCTAssertFalse(unselectedName.isEmpty)
        XCTAssertNotEqual(unselectedName,
                          "我")
        accountTab.tap()
        let saved = app.tables.cells["personal.saved"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        let selectedCapture = XCTAttachment(screenshot: app.screenshot())
        selectedCapture.name = "personal-center-selected-me-tab"
        selectedCapture.lifetime = .keepAlways
        add(selectedCapture)
        XCTAssertTrue(accountTab.isSelected)
        let selectedTitle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@",
                                                                             "我"),
                                                      object: accountTab)
        XCTAssertEqual(XCTWaiter.wait(for: [selectedTitle],
                                      timeout: 3),
                       .completed)
        XCTAssertTrue(app.tables.cells["personal.profile"].staticTexts["我的档案"].exists)
        XCTAssertTrue(app.tables.cells["personal.settings"].exists)
        saved.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["我的收藏"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.tables.cells["personal.settings"].tap()
        let theme = app.tables.cells["settings.theme"]
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        theme.tap()
        XCTAssertTrue(theme.isHittable)
        XCTAssertEqual(theme.value as? String,
                       "黑夜")
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertTrue(app.tables.cells["settings.language"].isHittable)
        let settingsCapture = XCTAttachment(screenshot: app.screenshot())
        settingsCapture.name = "demo-dark-settings-retained-after-appearance-change"
        settingsCapture.lifetime = .keepAlways
        add(settingsCapture)

        for (option, pictureName) in [("跟随系统", "settings-system-choice-detail-and-current-effective-appearance"),
                                      ("白天", "settings-switched-back-to-light-detail-and-cells"),
                                      ("黑夜", "settings-repeated-dark-choice-detail-and-cells"),] {
            theme.tap()
            XCTAssertEqual(theme.value as? String,
                           option)
            XCTAssertFalse(app.alerts.firstMatch.exists)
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
        XCTAssertEqual(accountTab.label,
                       unselectedName)
        XCTAssertTrue(app.tables.cells["conversation.lin"].waitForExistence(timeout: 5))
        for key in ["newFriends",
                    "groupChats",
                    "starredFriends"] {
            XCTAssertTrue(app.buttons["contacts." + key].isHittable)
        }
        let contactsCapture = XCTAttachment(screenshot: app.screenshot())
        contactsCapture.name = "demo-dark-contacts-first-tab-after-settings"
        contactsCapture.lifetime = .keepAlways
        add(contactsCapture)
    }

    func testUnauthenticatedAppDoorLoginRegistrationRail() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
        XCTAssertFalse(app.buttons["demo.environment"].exists)
        let primary = app.buttons["auth.primary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 10),
                      "Requires the dedicated simulator with no saved formal session; do not sign out a real account")
        XCTAssertEqual(primary.label,
                       "登录")
        XCTAssertTrue(app.textFields["auth.username"].isHittable)
        XCTAssertTrue(app.secureTextFields["auth.password"].isHittable)
        let confirmation = app.secureTextFields["auth.confirmPassword"]
        XCTAssertFalse(confirmation.isHittable)
        let rail = app.buttons["auth.modeSwitch"]
        XCTAssertTrue(rail.isHittable)
        let loginCapture = XCTAttachment(screenshot: app.screenshot())
        loginCapture.name = "unauthenticated-AppDoor-login-right-rail"
        loginCapture.lifetime = .keepAlways
        add(loginCapture)

        rail.tap()
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        XCTAssertTrue(confirmation.isHittable)
        XCTAssertEqual(primary.label,
                       "注册")
        XCTAssertLessThan(rail.frame.midX,
                          app.textFields["auth.username"].frame.midX)
        let registrationCapture = XCTAttachment(screenshot: app.screenshot())
        registrationCapture.name = "AppDoor-registration-left-rail-confirm-password-visible"
        registrationCapture.lifetime = .keepAlways
        add(registrationCapture)

        rail.tap()
        XCTAssertEqual(primary.label,
                       "登录")
        XCTAssertFalse(confirmation.isHittable)
        XCTAssertGreaterThan(rail.frame.midX,
                             app.textFields["auth.username"].frame.midX)
        let restoredCapture = XCTAttachment(screenshot: app.screenshot())
        restoredCapture.name = "AppDoor-login-restored-confirm-password-hidden"
        restoredCapture.lifetime = .keepAlways
        add(restoredCapture)
    }
    private func replaceComposerText(
        _ input: XCUIElement,
        with value: String,
        app: XCUIApplication
    ) {
        input.tap()
        let existing = input.value as? String ?? ""
        if !existing.isEmpty && existing != "写一条消息…" {
            input.press(forDuration: 1.2)
            let predicate = NSPredicate(format: "label IN %@",
                                        ["Select All",
                                         "全选",
                                         "選取全部",
                                         "全選"])
            let item = app.menuItems.matching(predicate).firstMatch
            let button = app.buttons.matching(predicate).firstMatch
            if item.waitForExistence(timeout: 1) {
                item.tap()
            } else {
                XCTAssertTrue(button.waitForExistence(timeout: 4),
                              app.debugDescription)
                button.tap()
            }
        }
        input.typeText(value.isEmpty ? XCUIKeyboardKey.delete.rawValue : value)
        if !value.isEmpty {
            XCTAssertEqual(input.value as? String,
                           value)
        }
    }

    func testDemoReportSystemPickerPrivateCopyPreviewRemovalAndSubmit() throws {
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
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        let report = app.buttons["举报"]
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        report.tap()
        let reason = app.textViews["report.reason"]
        XCTAssertTrue(reason.waitForExistence(timeout: 5))
        XCTAssertEqual(reason.label,
                       "填写举报原因")
        XCTAssertFalse(app.buttons["未完成举报"].exists)
        XCTAssertFalse(app.buttons["report.submit"].isEnabled)
        reason.tap()
        reason.typeText("UI demo report fixture " + String(UUID().uuidString.prefix(8)))
        let material = app.buttons["report.media.entry.0"]
        let secondMaterial = app.buttons["report.media.entry.1"]

        func pickOnlyLocalFixture(expectedTile: XCUIElement) throws {
            let addMedia = app.buttons["report.media.add"]
            XCTAssertTrue(addMedia.waitForExistence(timeout: 5))
            if !addMedia.isHittable {
                app.scrollViews.firstMatch.swipeUp()
            }
            addMedia.tap()
            // 只选择本任务导入且SHA已核对的AppIcon；创建时间来自该副本的Photos元数据。
            let fixtures = app.images.matching(identifier: "PXGGridLayout-Info").matching(
                NSPredicate(format: "label CONTAINS %@",
                            "11月18日, 15:09"))
            XCTAssertTrue(fixtures.firstMatch.waitForExistence(timeout: 8),
                          app.debugDescription)
            XCTAssertEqual(fixtures.count,
                           1,
                           "Never select an unknown or ambiguous photo")
            let asset = fixtures.firstMatch
            XCTAssertTrue(asset.isHittable)
            let pickerSnapshot = XCTAttachment(screenshot: app.screenshot())
            pickerSnapshot.name = "native-PHPicker-only-AppIcon-fixture-before-selection"
            pickerSnapshot.lifetime = .keepAlways
            add(pickerSnapshot)
            asset.tap()
            let accept = app.navigationBars.buttons.matching(
                NSPredicate(format: "label BEGINSWITH %@ OR label == %@",
                            "添加",
                            "完成")
            ).firstMatch
            XCTAssertTrue(accept.waitForExistence(timeout: 5),
                          app.debugDescription)
            accept.tap()
            // 选取器销毁其临时 URL 后，界面仍应展示自己保留的缩略图格。
            XCTAssertTrue(expectedTile.waitForExistence(timeout: 15),
                          app.debugDescription)
            XCTAssertFalse(expectedTile.label.isEmpty)
            XCTAssertEqual(expectedTile.frame.width,
                           expectedTile.frame.height,
                           accuracy: 1)
            XCTAssertEqual(addMedia.frame.width,
                           expectedTile.frame.width,
                           accuracy: 1)
            XCTAssertLessThan(addMedia.frame.minX,
                              expectedTile.frame.minX)
        }

        try pickOnlyLocalFixture(expectedTile: material)
        try pickOnlyLocalFixture(expectedTile: secondMaterial)
        material.tap()
        let previewPager = app.scrollViews["report.preview.pages"]
        XCTAssertTrue(previewPager.waitForExistence(timeout: 8),
                      app.debugDescription)
        let indicator = app.descendants(matching: .any)["report.preview.dots"]
        XCTAssertTrue(indicator.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1/2"].waitForExistence(timeout: 5))
        previewPager.swipeLeft()
        XCTAssertTrue(app.staticTexts["2/2"].waitForExistence(timeout: 5))
        let closePreview = app.buttons["report.preview.close"]
        XCTAssertTrue(closePreview.waitForExistence(timeout: 8),
                      app.debugDescription)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "report-private-copy-horizontal-preview-after-PHPicker-dismissed"
        preview.lifetime = .keepAlways
        add(preview)
        closePreview.tap()
        XCTAssertTrue(material.waitForExistence(timeout: 5))
        let start = material.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                       dy: 0.5))
        let destination = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                        dy: 0.94))
        start.press(forDuration: 0.6,
                    thenDragTo: destination)
        XCTAssertTrue(secondMaterial.waitForNonExistence(timeout: 5))
        XCTAssertTrue(material.exists)
        let removed = XCTAttachment(screenshot: app.screenshot())
        removed.name = "report-selected-material-removed-before-submit"
        removed.lifetime = .keepAlways
        add(removed)

        // 保留未删除的同一夹具副本，验证精确提交一个实际材料。
        let submit = app.buttons["report.submit"]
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
        XCTAssertTrue(completed.waitForExistence(timeout: 10),
                      app.debugDescription)
        XCTAssertFalse(completed.staticTexts["演示空间"].exists)
        let success = XCTAttachment(screenshot: app.screenshot())
        success.name = "demo-report-one-real-material-submitted-without-formal-API"
        success.lifetime = .keepAlways
        add(success)
        completed.buttons["完成"].tap()
        XCTAssertTrue(material.waitForNonExistence(timeout: 5))
        let submitted = app.buttons["report.submit"]
        XCTAssertTrue(submitted.waitForExistence(timeout: 5))
        XCTAssertEqual(submitted.label,
                       "举报已受理")
        XCTAssertFalse(submitted.isEnabled)
    }
    func testDemoInspectReportPhotoFixtureOnly() {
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
        let contact = app.tables.cells["conversation.lin"]
        XCTAssertTrue(contact.waitForExistence(timeout: 10))
        contact.tap()
        openChineseChatSettings(app)
        app.buttons["举报"].tap()
        let addMedia = app.buttons["添加图片或视频"]
        XCTAssertTrue(addMedia.waitForExistence(timeout: 5))
        addMedia.tap()
        XCTAssertTrue(app.images.matching(identifier: "PXGGridLayout-Info").firstMatch.waitForExistence(timeout: 10),
                      app.debugDescription)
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
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
        if app.tables["settings.list"].waitForExistence(timeout: 3) {
            app.navigationBars.buttons.firstMatch.tap()
        }
        let gear = app.buttons["auth.settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["auth.address"].exists)
        func assertAuthFooter() {
            XCTAssertFalse(app.staticTexts["Jobs荣誉出品"].exists)
            XCTAssertFalse(app.buttons["auth.returnToApp"].exists)
            let connectionNotices = app.staticTexts.matching(NSPredicate(format: "label == %@",
                                                                         "请先连接你的服务器"))
            XCTAssertLessThanOrEqual(connectionNotices.count,
                                     1)
        }
        assertAuthFooter()
        for title in ["重新验证身份",
                      "核对原改密结果",
                      "只核对原申请",
                      "登录帮助与原操作核对",
                      "已启用双重验证?"] {
            XCTAssertFalse(app.buttons[title].exists,
                           title)
        }
        XCTAssertFalse(app.buttons["auth.help"].exists)
        XCTAssertFalse(app.textFields["auth.otp"].exists)
        let remember = app.buttons["auth.rememberPassword"]
        XCTAssertTrue(remember.isHittable)
        XCTAssertGreaterThanOrEqual(remember.frame.height + 0.001,
                                    44)
        let recover = app.buttons["auth.recover"]
        XCTAssertTrue(recover.isHittable)
        XCTAssertLessThan(remember.frame.midX,
                          recover.frame.midX)
        recover.tap()
        if app.tables["settings.list"].waitForExistence(timeout: 3) {
            app.navigationBars.buttons.firstMatch.tap()
        }
        XCTAssertFalse(app.textFields["auth.recoveryCode"].exists)
        assertAuthFooter()
        XCTAssertTrue(recover.waitForExistence(timeout: 5))
        let heading = app.staticTexts["auth.cardTitle"]
        let cardScroll = app.scrollViews["auth.cardScroll"]
        XCTAssertTrue(cardScroll.exists)
        let headingY = heading.frame.minY
        cardScroll.swipeUp()
        XCTAssertEqual(heading.frame.minY,
                       headingY,
                       accuracy: 1)
        cardScroll.swipeDown()
        XCTAssertEqual(heading.frame.minY,
                       headingY,
                       accuracy: 1)
        let password = app.secureTextFields["auth.password"]
        XCTAssertTrue(password.isHittable)
        let passwordEye = app.buttons["auth.password.visibility"]
        let passwordClear = app.buttons["auth.password.clear"]
        XCTAssertFalse(passwordClear.isHittable)
        XCTAssertGreaterThanOrEqual(passwordEye.frame.width + 0.001,
                                    44)
        XCTAssertGreaterThanOrEqual(passwordEye.frame.height + 0.001,
                                    44)
        XCTAssertEqual(heading.frame.midX,
                       password.frame.midX,
                       accuracy: 3)
        XCTAssertLessThan(heading.frame.height,
                          34)
        password.tap()
        password.typeText("Fixture123!")
        XCTAssertTrue(passwordClear.waitForExistence(timeout: 3))
        XCTAssertEqual(passwordClear.label,
                       "清除输入")
        XCTAssertLessThanOrEqual(passwordClear.frame.maxX,
                                 passwordEye.frame.minX + 1)
        app.buttons["auth.password.visibility"].tap()
        XCTAssertTrue(app.textFields["auth.password"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.textFields["auth.password"].value as? String,
                       "Fixture123!")
        app.buttons["auth.password.visibility"].tap()
        XCTAssertTrue(app.secureTextFields["auth.password"].exists)
        passwordClear.tap()
        XCTAssertTrue(passwordClear.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.secureTextFields["auth.password"].exists)
        password.tap()
        password.typeText("Fixture123!")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3))
        heading.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        XCTAssertTrue(passwordClear.waitForNonExistence(timeout: 3))
        remember.tap()
        XCTAssertTrue(remember.isSelected)
        remember.tap()
        XCTAssertFalse(remember.isSelected)
        gear.tap()
        XCTAssertTrue(app.tables["settings.list"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.cells["settings.connection"].exists || app.cells["settings.settingsServerAddress"].exists)
        XCTAssertFalse(app.switches["auth.settings.demo"].exists)
        XCTAssertFalse(app.buttons["auth.settings.reauthenticate"].exists)
        let settingsCapture = XCTAttachment(screenshot: app.screenshot())
        settingsCapture.name = "auth-settings-server-connection-without-demo"
        settingsCapture.lifetime = .keepAlways
        add(settingsCapture)
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["auth.modeSwitch"].tap()
        let confirmation = app.secureTextFields["auth.confirmPassword"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        assertAuthFooter()
        let registrationUsername = app.textFields["auth.username"]
        registrationUsername.tap()
        registrationUsername.typeText("ui-fixture\n")
        XCTAssertFalse(app.buttons["auth.username.clear"].isHittable)
        let registrationPassword = app.secureTextFields["auth.password"]
        XCTAssertTrue(registrationPassword.isHittable)
        XCTAssertLessThanOrEqual(registrationPassword.frame.maxY,
                                 app.keyboards.firstMatch.frame.minY + 1)
        registrationPassword.typeText("X\n")
        XCTAssertTrue(confirmation.isHittable)
        XCTAssertLessThanOrEqual(confirmation.frame.maxY,
                                 app.keyboards.firstMatch.frame.minY + 1)
        confirmation.typeText("Fixture123!X\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["auth.confirmPassword.visibility"].tap()
        let revealedConfirmation = app.textFields["auth.confirmPassword"]
        let confirmationClear = app.buttons["auth.confirmPassword.clear"]
        XCTAssertTrue(revealedConfirmation.exists)
        XCTAssertFalse(confirmationClear.isHittable)
        revealedConfirmation.tap()
        XCTAssertTrue(confirmationClear.waitForExistence(timeout: 3))
        heading.tap()
        let formCapture = XCTAttachment(screenshot: app.screenshot())
        formCapture.name = "auth-frosted-card-photo-background-centered-register-eyes"
        formCapture.lifetime = .keepAlways
        add(formCapture)
    }

    func testRegistrationRechecksShortDebugPasswordBeforeSending() throws {
        continueAfterFailure = false
        let service = try IMRegistrationCaptchaServer(failedFirstRequest: false)
        service.setRegistrationMinimum(4)
        let address = try service.start()
        let app = XCUIApplication()
        defer {
            app.terminate()
            service.stop()
        }
        app.launchArguments = ["--language", "zh-Hans",
                               "--theme", "dark",
                               "-instanceURL", address,
                               "-instanceProfile", "policy-fixture-" + UUID().uuidString,
                               "-instanceDeployment", service.deploymentID,
                               "-instanceTrustFingerprint", "system"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "0"
        app.launch()
        let rail = app.buttons["auth.modeSwitch"]
        XCTAssertTrue(rail.waitForExistence(timeout: 12))
        rail.tap()
        let confirmation = app.secureTextFields["auth.confirmPassword"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        let username = app.textFields["auth.username"]
        username.tap()
        username.typeText("policy_fixture")
        let password = app.secureTextFields["auth.password"]
        password.tap()
        password.typeText("123")
        let rules = app.staticTexts["auth.passwordFeedback"]
        XCTAssertTrue(rules.waitForExistence(timeout: 3))
        XCTAssertTrue(rules.label.contains("4～128"))
        password.typeText("4")
        confirmation.tap()
        confirmation.typeText("1234")
        app.staticTexts["auth.cardTitle"].tap()
        let submit = app.buttons["auth.primary"]
        XCTAssertFalse(rules.exists)
        XCTAssertTrue(submit.isEnabled)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "registration-debug-four"
        shot.lifetime = .keepAlways
        add(shot)

        service.setRegistrationMinimum(15)
        submit.tap()
        XCTAssertTrue(rules.waitForExistence(timeout: 5))
        XCTAssertTrue(rules.label.contains("15～128"))
        XCTAssertEqual(app.staticTexts["auth.confirmPassword.error"].label,
                       rules.label)
        XCTAssertFalse(submit.isEnabled)
        XCTAssertTrue(service.failures.isEmpty,
                      service.failures.joined(separator: ", "))
    }

    func testRegistrationCaptchaRendersRefreshesAndClearsExpiredInput() throws {
        try checkRegistrationCaptcha(failedFirstRequest: false)
    }

    func testRegistrationCaptchaRetriesAndRefreshesOnForeground() throws {
        try checkRegistrationCaptcha(failedFirstRequest: true)
    }

    private func checkRegistrationCaptcha(failedFirstRequest: Bool) throws {
        continueAfterFailure = false
        let service = try IMRegistrationCaptchaServer(failedFirstRequest: failedFirstRequest)
        let address = try service.start()
        let app = XCUIApplication()
        defer {
            app.terminate()
            service.stop()
        }
        app.launchArguments = ["--language", "zh-Hans",
                               "--theme", "dark",
                               "-instanceURL", address,
                               "-instanceProfile", "captcha-fixture-" + UUID().uuidString,
                               "-instanceDeployment", service.deploymentID,
                               "-instanceTrustFingerprint", "system"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "0"
        app.launch()
        let rail = app.buttons["auth.modeSwitch"]
        XCTAssertTrue(rail.waitForExistence(timeout: 12))
        rail.tap()
        let confirmation = app.secureTextFields["auth.confirmPassword"]
        let input = app.textFields["auth.captchaCode"]
        let image = app.descendants(matching: .any).matching(identifier: "auth.captchaImage").firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 8),
                      service.failures.joined(separator: ", "))
        XCTAssertTrue(image.waitForExistence(timeout: 5))
        XCTAssertTrue(confirmation.placeholderValue?.hasSuffix("密码二次确认") == true)
        XCTAssertTrue(input.placeholderValue?.hasSuffix("验证码") == true)
        XCTAssertFalse(input.placeholderValue?.contains("图形") == true)
        XCTAssertLessThanOrEqual(input.frame.maxX,
                                 image.frame.minX)
        XCTAssertGreaterThanOrEqual(image.frame.height,
                                    40)

        func capture(
            _ name: String,
            sample index: Int
        ) throws {
            XCTAssertTrue(service.failures.isEmpty,
                          service.failures.joined(separator: ", "))
            XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '过期'")).firstMatch.exists)
            XCTAssertEqual(image.label,
                           "点击更换图形验证码")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "registration-captcha-" + name
            shot.lifetime = .keepAlways
            add(shot)

            // 按同一尺寸比对字形像素，纯白、转圈、重试图标和上一张图均不能通过。
            func ink(_ pixels: CGImage) throws -> Set<Int> {
                let width = 128
                let height = 44
                let area = CGRect(x: 0,
                                  y: 0,
                                  width: width,
                                  height: height)
                let buffer = try XCTUnwrap(CGContext(data: nil,
                                                      width: width,
                                                      height: height,
                                                      bitsPerComponent: 8,
                                                      bytesPerRow: width,
                                                      space: CGColorSpaceCreateDeviceGray(),
                                                      bitmapInfo: CGImageAlphaInfo.none.rawValue))
                buffer.draw(pixels,
                            in: area)
                let bytes = try XCTUnwrap(buffer.data?.assumingMemoryBound(to: UInt8.self))
                var dark = Set<Int>()
                for y in 5..<(height - 5) {
                    for x in 9..<(width - 9) {
                        let offset = y * width + x
                        if bytes[offset] < 145 {
                            dark.insert(offset)
                        }
                    }
                }
                return dark
            }
            let data = try XCTUnwrap(Data(base64Encoded: IMRegistrationCaptchaServer.samples[index]))
            let expected = try ink(XCTUnwrap(UIImage(data: data)?.cgImage))
            let actual = try ink(XCTUnwrap(image.screenshot().image.cgImage))
            XCTAssertGreaterThan(Double(actual.intersection(expected).count) / Double(actual.union(expected).count),
                                 0.60,
                                 name)
        }

        func typeAndWaitForReset(
            _ answer: String,
            manual: Bool
        ) {
            input.tap()
            input.typeText(answer)
            XCTAssertEqual(input.value as? String,
                           answer)
            if manual {
                image.tap()
            }
            let empty = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@",
                                                                         answer),
                                                   object: input)
            XCTAssertEqual(XCTWaiter.wait(for: [empty],
                                          timeout: manual ? 5 : 18),
                           .completed,
                           service.failures.joined(separator: ", "))
            XCTAssertTrue([nil, "", input.placeholderValue, "验证码"].contains(input.value as? String))
            if app.keyboards.firstMatch.exists {
                app.staticTexts["auth.cardTitle"].tap()
            }
        }

        func waitForIssue(_ count: Int) {
            let issued = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                return service.count == count
            },
                                                    object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [issued],
                                          timeout: 5),
                           .completed,
                           service.failures.joined(separator: ", "))
        }

        if failedFirstRequest {
            XCTAssertTrue(app.buttons["重新加载"].waitForExistence(timeout: 4))
            XCTAssertEqual(image.label,
                           "重新加载")
            XCTAssertEqual(service.count,
                           0)
            image.tap()
            waitForIssue(1)
            try capture("retry",
                        sample: 0)
            input.tap()
            input.typeText("00123")
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(app.wait(for: .runningBackground,
                                   timeout: 4))
            let deadline = try XCTUnwrap(service.expiresAt)
            XCTAssertGreaterThan(deadline.timeIntervalSinceNow,
                                 0)
            Thread.sleep(until: deadline.addingTimeInterval(0.5))
            XCTAssertEqual(service.count,
                           1)
            app.activate()
            waitForIssue(2)
            XCTAssertNotEqual(input.value as? String,
                              "00123")
            try capture("foreground",
                        sample: 1)
            return
        }
        waitForIssue(1)
        try capture("first",
                    sample: 0)
        typeAndWaitForReset("00123",
                            manual: true)
        waitForIssue(2)
        try capture("manual",
                    sample: 1)
        typeAndWaitForReset("48976",
                            manual: false)
        waitForIssue(3)
        try capture("expired",
                    sample: 2)
        let username = app.textFields["auth.username"]
        username.tap()
        username.typeText("ui_fixture")
        let password = app.secureTextFields["auth.password"]
        let example = "FixturePassword2026"
        password.tap()
        password.typeText(example)
        XCTAssertEqual((password.value as? String)?.count,
                       example.count)
        confirmation.tap()
        confirmation.typeText(example)
        XCTAssertEqual((confirmation.value as? String)?.count,
                       example.count)
        let clear = app.buttons["auth.confirmPassword.clear"]
        let eye = app.buttons["auth.confirmPassword.visibility"]
        let typed = XCTAttachment(screenshot: app.screenshot())
        typed.name = "registration-captcha-password-accessories"
        typed.lifetime = .keepAlways
        add(typed)
        XCTAssertTrue(clear.waitForExistence(timeout: 3),
                      app.debugDescription)
        XCTAssertTrue(eye.waitForExistence(timeout: 3))
        XCTAssertLessThanOrEqual(clear.frame.maxX,
                                 eye.frame.minX + 1)
        clear.tap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 3))
        XCTAssertTrue(service.failures.isEmpty,
                      service.failures.joined(separator: ", "))
    }

    func testRegistrationGatesSubmissionAndShowsInlineMismatch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        if app.tables["settings.list"].waitForExistence(timeout: 3) {
            app.navigationBars.buttons.firstMatch.tap()
        }
        let rail = app.buttons["auth.modeSwitch"]
        XCTAssertTrue(rail.waitForExistence(timeout: 6))
        let login = app.buttons["auth.primary"]
        XCTAssertFalse(login.isEnabled)
        let name = app.textFields["auth.username"]
        name.tap()
        name.typeText("ui_fixture")
        XCTAssertFalse(login.isEnabled)
        let password = app.secureTextFields["auth.password"]
        password.tap()
        password.typeText("abc")
        XCTAssertTrue(login.isEnabled)
        app.buttons["auth.password.clear"].tap()
        XCTAssertFalse(login.isEnabled)
        name.tap()
        app.buttons["auth.username.clear"].tap()
        rail.tap()

        let register = app.buttons["auth.primary"]
        let username = app.textFields["auth.username"]
        let secret = app.secureTextFields["auth.password"]
        let confirmation = app.secureTextFields["auth.confirmPassword"]
        let error = app.staticTexts["auth.confirmPassword.error"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        XCTAssertFalse(register.isEnabled)
        XCTAssertFalse(app.buttons["auth.sendCode"].exists)
        XCTAssertFalse(app.staticTexts["邮箱验证（选填）"].exists)

        username.tap()
        username.typeText("ui_fixture")
        secret.tap()
        let rules = app.staticTexts["auth.passwordFeedback"]
        XCTAssertFalse(rules.exists)
        confirmation.tap()
        XCTAssertTrue(rules.waitForExistence(timeout: 3))
        XCTAssertLessThanOrEqual(rules.frame.maxY,
                                 secret.frame.minY)
        secret.tap()
        secret.typeText("abc")
        confirmation.tap()
        confirmation.typeText("abc")
        app.staticTexts["auth.cardTitle"].tap()
        XCTAssertTrue(rules.exists)
        XCTAssertTrue(error.waitForExistence(timeout: 3))
        XCTAssertEqual(error.label,
                       rules.label)
        let minimumShot = XCTAttachment(screenshot: app.screenshot())
        minimumShot.name = "registration-minimum"
        minimumShot.lifetime = .keepAlways
        add(minimumShot)
        XCTAssertLessThanOrEqual(error.frame.maxY,
                                 confirmation.frame.minY)
        confirmation.tap()
        app.buttons["auth.confirmPassword.clear"].tap()
        XCTAssertTrue(error.waitForNonExistence(timeout: 3))
        secret.tap()
        app.buttons["auth.password.clear"].tap()
        XCTAssertTrue(rules.waitForNonExistence(timeout: 3))
        secret.typeText("PasswordPassword")
        confirmation.tap()
        XCTAssertTrue(rules.waitForExistence(timeout: 3))
        XCTAssertTrue(rules.label.contains("太常见"))
        confirmation.typeText("passwordpassword")
        app.staticTexts["auth.cardTitle"].tap()
        XCTAssertTrue(error.waitForExistence(timeout: 3))
        XCTAssertEqual(error.label,
                       "两次输入内容不一致")
        confirmation.tap()
        app.buttons["auth.confirmPassword.clear"].tap()
        confirmation.typeText("PasswordPassword")
        app.staticTexts["auth.cardTitle"].tap()
        XCTAssertTrue(error.waitForExistence(timeout: 3))
        XCTAssertTrue(error.label.contains("太常见"))
        XCTAssertFalse(register.isEnabled)
        confirmation.tap()
        app.buttons["auth.confirmPassword.clear"].tap()
        XCTAssertTrue(error.waitForNonExistence(timeout: 3))
        secret.tap()
        app.buttons["auth.password.clear"].tap()
        XCTAssertTrue(rules.waitForNonExistence(timeout: 3))
        secret.typeText("FixturePassword2026")
        XCTAssertEqual((secret.value as? String)?.count,
                       "FixturePassword2026".count)
        app.buttons["auth.password.visibility"].tap()
        let plainPassword = app.textFields["auth.password"]
        XCTAssertEqual(plainPassword.value as? String,
                       "FixturePassword2026")
        let readable = XCTAttachment(screenshot: app.screenshot())
        readable.name = "registration-readable-password"
        readable.lifetime = .keepAlways
        add(readable)
        app.buttons["auth.password.visibility"].tap()
        XCTAssertFalse(register.isEnabled)
        let concealed = secret.value as? String
        XCTAssertNotNil(concealed)
        XCTAssertNotEqual(concealed,
                          "")
        XCTAssertNotEqual(concealed,
                          secret.placeholderValue)
        XCTAssertNotEqual(concealed,
                          "FixturePassword2026")
        confirmation.tap()
        confirmation.typeText("FixturePassword2027")
        app.staticTexts["auth.cardTitle"].tap()
        XCTAssertTrue(error.waitForExistence(timeout: 3))
        XCTAssertEqual(error.label,
                       "两次输入内容不一致")
        XCTAssertEqual(error.frame.minX,
                       confirmation.frame.minX,
                       accuracy: 1)
        XCTAssertLessThan(error.frame.maxY,
                          confirmation.frame.minY)
        XCTAssertFalse(register.isEnabled)
        let masked = XCTAttachment(screenshot: app.screenshot())
        masked.name = "registration-mask-and-inline-password-error"
        masked.lifetime = .keepAlways
        add(masked)

        let clear = app.buttons["auth.confirmPassword.clear"]
        XCTAssertFalse(clear.isHittable)
        confirmation.tap()
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        clear.tap()
        confirmation.typeText("FixturePassword2026")
        app.staticTexts["auth.cardTitle"].tap()
        XCTAssertTrue(error.waitForNonExistence(timeout: 3))
        XCTAssertTrue(register.isEnabled)
    }

    func testLoginSettingsDeploymentServerEntryAndFontDone() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
        openGlobalSettings(in: app)

        let settings = app.tables["settings.list"]
        let font = settings.cells["settings.font"]
        XCTAssertTrue(font.waitForExistence(timeout: 5))
        font.tap()
        let sizes = app.tables["settings.font.list"]
        XCTAssertTrue(sizes.waitForExistence(timeout: 5))
        let done = app.buttons["settings.font.done"]
        XCTAssertTrue(done.isHittable)
        XCTAssertEqual(done.frame.maxX,
                       sizes.frame.maxX,
                       accuracy: 2)
        XCTAssertLessThan(done.frame.width,
                          sizes.frame.width / 2)
        XCTAssertGreaterThanOrEqual(done.frame.height,
                                    44)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "login-settings-filled-trailing-font-done"
        capture.lifetime = .keepAlways
        add(capture)
        done.tap()
        XCTAssertTrue(sizes.waitForNonExistence(timeout: 5))
        XCTAssertTrue(font.isHittable)

        let server = settings.cells["settings.settingsServerAddress"]
        for _ in 0..<3 where !server.isHittable {
            settings.swipeUp()
        }
        XCTAssertTrue(server.isHittable)
        XCTAssertEqual(server.label,
                       "后端地址由部署脚本自动注入")
        XCTAssertFalse(app.switches["auth.settings.demo"].exists)
        server.tap()
        XCTAssertTrue(app.textFields["auth.address"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["auth.connect"].isEnabled)
    }

    func testSettingsFontSheetStaysOpenAndNotificationShowsCurrentValue() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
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
        for (preset, title) in [("large", "Large"),
                                ("small", "Small"),
                                ("standard", "Standard")] {
            if !app.tables["settings.font.list"].exists {
                font.tap()
            }
            let sizes = app.tables["settings.font.list"]
            XCTAssertTrue(sizes.waitForExistence(timeout: 5))
            XCTAssertEqual(sizes.cells.count,
                           3)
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
        XCTAssertEqual(notifications.value as? String,
                       next)
        XCTAssertFalse(app.sheets.firstMatch.exists)
        let preview = settings.cells["settings.notificationPreview"]
        let expected = preview.value as? String == "On" ? "Off" : "On"
        preview.tap()
        XCTAssertTrue(app.staticTexts["Message previews · " + expected].waitForExistence(timeout: 2))
        XCTAssertEqual(preview.value as? String,
                       expected)
        XCTAssertTrue(settings.exists)
    }

    func testSettingsSectionsDataAndRecoveryRoutes() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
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
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        let table = app.tables["personal.list"]
        let avatar = app.buttons["jobs.avatarHistory.edit"]
        XCTAssertTrue(avatar.waitForExistence(timeout: 5))
        let start = table.coordinate(withNormalizedOffset: CGVector(dx: 0.23,
                                                                    dy: 0.16))
        let lower = table.coordinate(withNormalizedOffset: CGVector(dx: 0.23,
                                                                    dy: 0.83))
        start.press(forDuration: 0.05,
                    thenDragTo: lower)
        let gallery = app.collectionViews["jobs.avatarHistory.gallery"]
        XCTAssertTrue(gallery.waitForExistence(timeout: 5))
        XCTAssertTrue(gallery.isHittable)
        XCTAssertFalse(avatar.isHittable)
        let galleryTop = gallery.frame.minY
        start.press(forDuration: 0.05,
                    thenDragTo: lower)
        XCTAssertTrue(gallery.isHittable)
        XCTAssertEqual(gallery.frame.minY,
                       galleryTop,
                       accuracy: 1)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "personal-avatar-expanded-default-logo"
        capture.lifetime = .keepAlways
        add(capture)
        lower.press(forDuration: 0.05,
                    thenDragTo: start)
        let collapsed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"),
                                                  object: avatar)
        XCTAssertEqual(XCTWaiter.wait(for: [collapsed],
                                      timeout: 5),
                       .completed)
        avatar.tap()
        XCTAssertTrue(app.buttons["avatar.source.album"].waitForExistence(timeout: 5))
    }

    func testDemoFoundationDebugSettingsAndCrashSelection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let arguments = ["--language",
                         "zh-Hans",
                         "--theme",
                         "dark",
                         "--ui-test-crash-store",
                         UUID().uuidString]
        app.launchArguments = arguments + ["--demo"]
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.settings"].tap()
        let settings = app.tables["settings.list"]
        let shareLocation = settings.switches["settings.locationSwitch"]
        XCTAssertTrue(shareLocation.waitForExistence(timeout: 5))
        XCTAssertEqual(shareLocation.value as? String,
                       "0")
        XCTAssertFalse(settings.cells["settings.logout"].exists)
        let crashEntry = settings.cells["settings.crashReports"]
        for _ in 0..<5 where !crashEntry.isHittable {
            settings.swipeUp()
        }
        XCTAssertTrue(crashEntry.isHittable)
        XCTAssertTrue(settings.buttons["settings.group.settingsDebug"].exists)
        crashEntry.tap()

        let logs = app.tables["crashReports.list"]
        let first = logs.cells["crashReports.row.debug-sample-1"]
        let second = logs.cells["crashReports.row.debug-sample-2"]
        let third = logs.cells["crashReports.row.debug-sample-3"]
        let edit = app.buttons["crashReports.edit"]
        let close = app.buttons["crashReports.close"]
        let deleteAll = app.buttons["crashReports.delete"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(second.exists)
        XCTAssertTrue(third.exists)
        XCTAssertTrue(first.staticTexts["调试样例 1（非崩溃）"].exists)
        XCTAssertTrue(first.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                             "秒")).firstMatch.exists)
        XCTAssertTrue(close.isHittable)
        XCTAssertFalse(app.navigationBars.buttons["返回"].isHittable)
        XCTAssertEqual(edit.label,
                       "编辑")
        XCTAssertFalse(deleteAll.exists)
        first.tap()
        let export = app.buttons["crashReports.export"]
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        XCTAssertEqual(export.label,
                       "导出日志")
        XCTAssertTrue(app.navigationBars.staticTexts["日志详情"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        edit.tap()
        XCTAssertEqual(edit.label,
                       "完成")
        XCTAssertEqual(deleteAll.label,
                       "全部删除")
        XCTAssertTrue(deleteAll.isHittable)
        XCTAssertFalse(close.exists)
        let select = app.buttons["crashReports.selectAll"]
        XCTAssertTrue(select.isHittable)
        XCTAssertEqual(select.label,
                       "全选")
        select.tap()
        XCTAssertEqual(select.label,
                       "取消全选")
        select.tap()
        XCTAssertEqual(select.label,
                       "全选")
        let remove = app.buttons["crashReports.deleteSelection"]
        XCTAssertFalse(remove.isEnabled)
        second.tap()
        XCTAssertTrue(remove.isEnabled)
        remove.tap()
        app.alerts.buttons["删除"].tap()
        XCTAssertTrue(second.waitForNonExistence(timeout: 5))
        XCTAssertTrue(first.exists)
        edit.tap()
        XCTAssertFalse(deleteAll.exists)
        first.swipeLeft()
        let swipeDelete = logs.buttons["删除"]
        XCTAssertTrue(swipeDelete.waitForExistence(timeout: 5))
        swipeDelete.tap()
        let confirmation = app.alerts["删除"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["取消"].tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.swipeLeft()
        XCTAssertTrue(swipeDelete.waitForExistence(timeout: 5))
        swipeDelete.tap()
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["删除"].tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 5))
        XCTAssertTrue(third.exists)
        edit.tap()
        deleteAll.tap()
        app.alerts.buttons["取消"].tap()
        XCTAssertTrue(third.exists)
        deleteAll.tap()
        app.alerts.buttons["删除"].tap()
        XCTAssertTrue(third.waitForNonExistence(timeout: 5))
        XCTAssertTrue(logs.isHittable)
        XCTAssertFalse(close.exists)
        XCTAssertFalse(edit.exists)
        XCTAssertFalse(deleteAll.exists)
        let header = app.navigationBars.containing(.staticText,
                                                   identifier: "崩溃日志").firstMatch
        XCTAssertTrue(header.exists)
        let start = header.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                     dy: 0.3))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                                   dy: 0.86))
        start.press(forDuration: 0.05,
                    thenDragTo: end)
        XCTAssertTrue(logs.waitForNonExistence(timeout: 5))
        let emptyNotice = app.descendants(matching: .any)["尚未出现崩溃日志"].firstMatch
        crashEntry.tap()
        XCTAssertTrue(emptyNotice.waitForExistence(timeout: 3))
        XCTAssertFalse(logs.exists)

        app.terminate()
        app.launchArguments = arguments
        app.launch()
        openGlobalSettings(in: app)
        XCTAssertTrue(crashEntry.waitForExistence(timeout: 5))
        crashEntry.tap()
        XCTAssertTrue(emptyNotice.waitForExistence(timeout: 3))
        XCTAssertFalse(logs.exists)
    }

    func testIsolatedSavedAccountSwitchStaysInPersonalCenterAndConfirmsLeftSwipe() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let profile = environment["JOBS_IM_ACCOUNT_SWITCH_UI_PROFILE"],
              profile.hasPrefix("s2-"),
              let raw = environment["JOBS_IM_ACCOUNT_SWITCH_UI_ACTORS"],
              let data = raw.data(using: .utf8)
        else {
            throw XCTSkip("Requires two isolated HTTPS account fixtures")
        }
        struct Actor: Decodable {

            let username: String
            let password: String
        }
        let actors = try JSONDecoder().decode([Actor].self,
                                              from: data)
        XCTAssertEqual(actors.count,
                       2)
        let first = try XCTUnwrap(actors.first)
        let second = try XCTUnwrap(actors.last)

        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile",
                               profile,
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launch()
        defer {
            app.terminate()
        }
        let personal = app.cells["personal.switchAccount"]
        let sheet = app.tables["accountSwitch.accounts"]
        let username = app.textFields["auth.username"]
        let returnToApp = app.buttons["auth.returnToApp"]
        let primary = app.buttons["auth.primary"]
        let notice = app.staticTexts["auth.connectionNotice"]

        func signIn(_ actor: Actor) {
            XCTAssertTrue(username.waitForExistence(timeout: 5))
            XCTAssertTrue(notice.waitForNonExistence(timeout: 10))
            XCTAssertFalse(app.staticTexts["Jobs荣誉出品"].exists)
            username.tap()
            username.typeText(actor.username)
            let password = app.secureTextFields["auth.password"]
            password.tap()
            password.typeText(actor.password)
            primary.tap()
            let tabs = app.tabBars.firstMatch
            XCTAssertTrue(tabs.waitForExistence(timeout: 10))
            XCTAssertTrue(username.waitForNonExistence(timeout: 5))
            // Relaunch to close the system password sheet and verify the saved binding is reusable.
            app.terminate()
            app.launch()
            XCTAssertTrue(tabs.waitForExistence(timeout: 10))
            tabs.buttons["tab.personal"].tap()
            XCTAssertTrue(personal.waitForExistence(timeout: 5))
        }

        func openAddAccount() {
            personal.tap()
            sheet.cells["accountSwitch.add"].tap()
            XCTAssertTrue(returnToApp.waitForExistence(timeout: 5))
            XCTAssertEqual(returnToApp.label,
                           "返回应用")
            XCTAssertGreaterThanOrEqual(returnToApp.frame.minY,
                                        primary.frame.maxY)
            XCTAssertFalse(app.staticTexts["Jobs荣誉出品"].exists)
            XCTAssertFalse(app.staticTexts["auth.status"].exists)
        }

        XCTAssertFalse(returnToApp.exists)
        signIn(first)
        openAddAccount()
        returnToApp.tap()
        XCTAssertTrue(personal.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["@" + first.username].exists)

        openAddAccount()
        app.buttons["auth.modeSwitch"].tap()
        XCTAssertEqual(primary.label,
                       "注册")
        XCTAssertTrue(returnToApp.waitForNonExistence(timeout: 5))
        app.buttons["auth.modeSwitch"].tap()
        XCTAssertTrue(returnToApp.waitForExistence(timeout: 5))
        returnToApp.tap()
        XCTAssertTrue(personal.waitForExistence(timeout: 5))

        openAddAccount()
        app.buttons["auth.recover"].tap()
        if app.state != .runningForeground {
            app.activate()
        }
        XCTAssertFalse(app.textFields["auth.recoveryCode"].exists)
        XCTAssertTrue(returnToApp.waitForExistence(timeout: 5))
        returnToApp.tap()
        XCTAssertTrue(personal.waitForExistence(timeout: 5))

        openAddAccount()
        signIn(second)

        personal.tap()
        let firstRow = sheet.cells.containing(.staticText,
                                              identifier: first.username).firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5))
        firstRow.tap()
        XCTAssertTrue(app.staticTexts["切换账户成功"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["@" + first.username].waitForExistence(timeout: 10))
        XCTAssertTrue(personal.exists)
        XCTAssertFalse(username.exists)

        personal.tap()
        let secondRow = sheet.cells.containing(.staticText,
                                               identifier: second.username).firstMatch
        XCTAssertTrue(secondRow.waitForExistence(timeout: 5))
        let logout = app.alerts["退出登录"]
        firstRow.swipeLeft()
        XCTAssertTrue(logout.waitForExistence(timeout: 5))
        logout.buttons["取消"].tap()
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5))
        XCTAssertTrue(secondRow.exists)

        let question = app.staticTexts["accountSwitch.removalQuestion"]
        secondRow.swipeRight()
        XCTAssertFalse(question.exists)
        XCTAssertTrue(secondRow.exists)
        secondRow.swipeLeft()
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        XCTAssertEqual(question.label,
                       "是否删除 " + second.username + "？")
        let confirmation = XCTAttachment(screenshot: app.screenshot())
        confirmation.name = "saved-account-removal-avatar-and-actions"
        confirmation.lifetime = .keepAlways
        add(confirmation)
        app.buttons["accountSwitch.cancelRemoval"].tap()
        XCTAssertTrue(secondRow.waitForExistence(timeout: 5))
        secondRow.swipeLeft()
        app.buttons["accountSwitch.confirmRemoval"].tap()
        XCTAssertTrue(secondRow.waitForNonExistence(timeout: 5))
        XCTAssertTrue(firstRow.exists)

        firstRow.swipeLeft()
        XCTAssertTrue(logout.waitForExistence(timeout: 5))
        logout.buttons["取消"].tap()
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5))
        firstRow.swipeLeft()
        logout.buttons["退出登录"].tap()
        XCTAssertTrue(username.waitForExistence(timeout: 10))
        XCTAssertFalse(returnToApp.exists)
    }

    func testIsolatedGroupSettingsShowsRosterAndAuthorizedMemberSelectors() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let profile = environment["JOBS_IM_ACCOUNT_SWITCH_UI_PROFILE"],
              profile.hasPrefix("s2-"),
              let serialized = environment["JOBS_IM_GROUP_UI_FIXTURE"] else {
            throw XCTSkip("Requires an isolated HTTPS owner, group, and accepted contacts")
        }
        struct Fixture: Decodable {

            struct Person: Decodable {

                let id: String
                let username: String
                let password: String
            }
            let owner: Person
            let first: Person
            let second: Person
            let outside: Person
            let groupId: String
            let mentionedMessageId: String?
            let mentionedMessageText: String?
        }
        let fixture = try JSONDecoder().decode(Fixture.self,
                                               from: Data(serialized.utf8))
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile",
                               profile,
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launch()
        defer {
            app.terminate()
        }
        let username = app.textFields["auth.username"]
        XCTAssertTrue(username.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["auth.connectionNotice"].waitForNonExistence(timeout: 10))
        username.tap()
        username.typeText(fixture.owner.username)
        let password = app.secureTextFields["auth.password"]
        password.tap()
        password.typeText(fixture.owner.password)
        app.buttons["auth.primary"].tap()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        app.terminate()
        app.launch()
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        let groups = app.buttons["contacts.groupChats"]
        let readyGroups = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"),
                                                    object: groups)
        XCTAssertEqual(XCTWaiter.wait(for: [readyGroups],
                                      timeout: 12),
                       .completed)
        groups.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                         dy: 0.5)).tap()
        let group = app.tables.cells["conversation." + fixture.groupId].firstMatch
        XCTAssertTrue(group.waitForExistence(timeout: 15))
        group.tap()
        let settings = app.buttons["group.settings.open"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()

        let first = app.buttons["group.member." + fixture.first.id]
        let second = app.buttons["group.member." + fixture.second.id]
        let add = app.buttons["group.roster.add"]
        let remove = app.buttons["group.roster.remove"]
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertTrue(second.exists)
        XCTAssertTrue(app.buttons["group.member." + fixture.owner.id].exists)
        XCTAssertFalse(app.buttons["group.member." + fixture.outside.id].exists)
        XCTAssertTrue(add.exists)
        XCTAssertTrue(remove.exists)
        XCTAssertLessThanOrEqual(remove.frame.minY,
                                 add.frame.minY)
        first.tap()
        XCTAssertTrue(app.tables["profile.table"].waitForExistence(timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()

        let picker = app.tables["group.memberPicker.list"]
        let firstCandidate = picker.cells["group.memberPicker.item." + fixture.first.id]
        let secondCandidate = picker.cells["group.memberPicker.item." + fixture.second.id]
        let outsideCandidate = picker.cells["group.memberPicker.item." + fixture.outside.id]
        let ownerCandidate = picker.cells["group.memberPicker.item." + fixture.owner.id]
        add.tap()
        XCTAssertTrue(outsideCandidate.waitForExistence(timeout: 10))
        XCTAssertFalse(firstCandidate.exists)
        XCTAssertFalse(ownerCandidate.exists)
        app.buttons["取消"].tap()
        XCTAssertTrue(picker.waitForNonExistence(timeout: 5))
        remove.tap()
        XCTAssertTrue(firstCandidate.waitForExistence(timeout: 10))
        XCTAssertTrue(secondCandidate.exists)
        XCTAssertFalse(outsideCandidate.exists)
        XCTAssertFalse(ownerCandidate.exists)
        app.buttons["取消"].tap()
        XCTAssertTrue(picker.waitForNonExistence(timeout: 5))

        let changePermission = app.cells["group.settings.groupRenamePermission"]
        XCTAssertTrue(changePermission.waitForExistence(timeout: 8))
        let targetPermission = changePermission.staticTexts["全体群成员"].exists ? "群主和管理员" : "全体群成员"
        changePermission.tap()
        XCTAssertTrue(app.buttons[targetPermission].waitForExistence(timeout: 5))
        app.buttons[targetPermission].tap()
        XCTAssertTrue(changePermission.staticTexts[targetPermission].waitForExistence(timeout: 8))

        let searchEntry = app.cells["group.settings.searchChat"]
        if let messageID = fixture.mentionedMessageId,
           let messageText = fixture.mentionedMessageText {
            XCTAssertTrue(searchEntry.waitForExistence(timeout: 5))
            searchEntry.tap()
            let search = app.searchFields.firstMatch
            let results = app.tables["group.search.results"]
            let result = results.cells["group.search.result." + messageID]
            XCTAssertTrue(search.waitForExistence(timeout: 5))
            search.tap()
            search.typeText(fixture.first.username)
            XCTAssertTrue(result.waitForExistence(timeout: 8))
            XCTAssertTrue(result.staticTexts[messageText].exists)
            let mentionFilter = app.buttons["group.search.mentions"]
            mentionFilter.tap()
            let mentionedUser = app.alerts.buttons["@" + fixture.first.username]
            XCTAssertTrue(mentionedUser.waitForExistence(timeout: 5))
            mentionedUser.tap()
            XCTAssertTrue(result.exists)

            app.buttons["group.search.calendar"].tap()
            let day = app.buttons["group.search.dayWithMessages"].firstMatch
            XCTAssertTrue(day.waitForExistence(timeout: 8))
            day.tap()
            XCTAssertTrue(settings.waitForExistence(timeout: 8))
            XCTAssertFalse(results.exists)
            XCTAssertTrue(app.staticTexts[messageText].waitForExistence(timeout: 5))
        } else {
            app.navigationBars.buttons.firstMatch.tap()
        }

        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 8))
        XCTAssertFalse(tabs.isHittable)
        input.coordinate(withNormalizedOffset: CGVector(dx: 0.35,
                                                        dy: 0.5)).tap()
        input.typeText("@")
        let suggestions = app.scrollViews["chat.mentionSuggestions"]
        let firstSuggestion = suggestions.buttons["chat.mention." + fixture.first.id]
        XCTAssertTrue(firstSuggestion.waitForExistence(timeout: 8))
        XCTAssertTrue(suggestions.buttons["chat.mention." + fixture.second.id].exists)
        XCTAssertFalse(suggestions.buttons["chat.mention." + fixture.owner.id].exists)
        XCTAssertFalse(suggestions.buttons["chat.mention." + fixture.outside.id].exists)
        firstSuggestion.tap()
        let tag = "@" + fixture.first.username
        XCTAssertEqual(input.value as? String,
                       tag + " ")
        XCTAssertTrue(suggestions.waitForNonExistence(timeout: 5))

        let marker = "inline-mention-" + UUID().uuidString.prefix(8)
        input.typeText(marker)
        let send = app.buttons["chat.send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        send.tap()
        settings.tap()
        XCTAssertTrue(searchEntry.waitForExistence(timeout: 5))
        searchEntry.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText(marker)
        let sentMessage = app.tables["group.search.results"].staticTexts[tag + " " + marker]
        XCTAssertTrue(sentMessage.waitForExistence(timeout: 10))
        app.buttons["group.search.mentions"].tap()
        let mentionedUser = app.alerts.buttons[tag]
        XCTAssertTrue(mentionedUser.waitForExistence(timeout: 5))
        mentionedUser.tap()
        XCTAssertTrue(sentMessage.exists)
    }

    func testIsolatedIncomingRequestDisplaysSquareMediaAndPagesFromTappedTile() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let profile = environment["JOBS_IM_ACCOUNT_SWITCH_UI_PROFILE"],
              profile.hasPrefix("s2-"),
              let fixture = environment["JOBS_IM_INCOMING_REQUEST_UI_FIXTURE"] else {
            throw XCTSkip("Requires an isolated HTTPS account with mixed incoming request media")
        }
        struct Fixture: Decodable {

            struct Recipient: Decodable {

                let username: String
                let password: String
            }
            struct Attachment: Decodable {

                let id: String
            }
            let recipient: Recipient
            let requestID: String
            let secondRequestID: String?
            let senderDisplayName: String?
            let attachments: [Attachment]?
        }
        let request = try JSONDecoder().decode(Fixture.self,
                                               from: Data(fixture.utf8))
        let attachmentCount = request.attachments?.count ?? 3
        XCTAssertTrue((3...4).contains(attachmentCount))
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-profile",
                               profile,
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launch()
        defer {
            app.terminate()
        }

        let username = app.textFields["auth.username"]
        XCTAssertTrue(username.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["auth.connectionNotice"].waitForNonExistence(timeout: 10))
        username.tap()
        username.typeText(request.recipient.username)
        let password = app.secureTextFields["auth.password"]
        password.tap()
        password.typeText(request.recipient.password)
        app.buttons["auth.primary"].tap()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        app.terminate()
        app.launch()
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 0).tap()
        let requests = app.buttons["contacts.newFriends"]
        let expectedCount = request.secondRequestID == nil ? "1" : "2"
        let readyToOpen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@",
                                                                           expectedCount),
                                                    object: requests)
        XCTAssertEqual(XCTWaiter.wait(for: [readyToOpen],
                                      timeout: 12),
                       .completed)
        requests.tap()

        let prefix = "contact-request.media.\(request.requestID)."
        let tiles = (0..<attachmentCount).map {
            app.buttons[prefix + String($0)]
        }
        let heading = app.buttons["contact-request.toggle." + request.requestID]
        let reject = app.buttons["contact-request.reject." + request.requestID]
        let accept = app.buttons["contact-request.accept." + request.requestID]
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
        let acceptedName = request.senderDisplayName ?? heading.label
        for (index, tile) in tiles.enumerated() {
            XCTAssertTrue(tile.waitForExistence(timeout: 10))
            let frame = tile.frame
            XCTAssertEqual(frame.width,
                           frame.height,
                           accuracy: 1)
            if index < 3 {
                XCTAssertEqual(frame.minY,
                               tiles[0].frame.minY,
                               accuracy: 1)
                if index > 0 {
                    XCTAssertGreaterThan(frame.minX,
                                         tiles[index - 1].frame.minX)
                }
            } else {
                XCTAssertEqual(frame.minX,
                               tiles[0].frame.minX,
                               accuracy: 1)
                XCTAssertGreaterThan(frame.minY,
                                     tiles[0].frame.maxY)
            }
        }
        XCTAssertFalse(app.buttons[prefix + String(attachmentCount)].exists)
        XCTAssertTrue(reject.exists)
        XCTAssertTrue(accept.exists)
        XCTAssertLessThan(reject.frame.midX,
                          accept.frame.midX)
        XCTAssertGreaterThan(reject.frame.minY,
                             tiles[attachmentCount - 1].frame.maxY)
        heading.tap()
        XCTAssertTrue(tiles[0].waitForNonExistence(timeout: 5))
        XCTAssertFalse(accept.exists)
        heading.tap()
        XCTAssertTrue(tiles[0].waitForExistence(timeout: 5))
        let grid = XCTAttachment(screenshot: app.screenshot())
        grid.name = "incoming-request-mixed-media-grid"
        grid.lifetime = .keepAlways
        add(grid)
        tiles[1].tap()

        let pages = app.scrollViews["jobs.mediaGrid.preview.pager"]
        XCTAssertTrue(pages.waitForExistence(timeout: 5))
        let indicator = app.descendants(matching: .any)["jobs.mediaGrid.preview.indicator"].firstMatch
        XCTAssertEqual(indicator.value as? String,
                       "2 / \(attachmentCount)")
        XCTAssertTrue(app.images["jobs.mediaGrid.preview.image.1"].waitForExistence(timeout: 10))
        let gif = XCTAttachment(screenshot: app.screenshot())
        gif.name = "incoming-request-animated-preview"
        gif.lifetime = .keepAlways
        add(gif)
        pages.swipeLeft()
        let thirdPage = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@",
                                                                         "3 / \(attachmentCount)"),
                                                  object: indicator)
        XCTAssertEqual(XCTWaiter.wait(for: [thirdPage],
                                      timeout: 5),
                       .completed)
        let mute = app.buttons["jobs.mediaGrid.preview.mute"]
        XCTAssertTrue(mute.waitForExistence(timeout: 10))
        XCTAssertEqual(mute.value as? String,
                       "已静音")
        let video = XCTAttachment(screenshot: app.screenshot())
        video.name = "incoming-request-video-preview"
        video.lifetime = .keepAlways
        add(video)
        if attachmentCount == 4 {
            let from = pages.coordinate(withNormalizedOffset: CGVector(dx: 0.8,
                                                                       dy: 0.16))
            let to = pages.coordinate(withNormalizedOffset: CGVector(dx: 0.2,
                                                                     dy: 0.16))
            from.press(forDuration: 0.01,
                       thenDragTo: to)
            let fourthPage = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@",
                                                                              "4 / 4"),
                                                       object: indicator)
            XCTAssertEqual(XCTWaiter.wait(for: [fourthPage],
                                          timeout: 5),
                           .completed)
            XCTAssertTrue(app.images["jobs.mediaGrid.preview.image.3"].waitForExistence(timeout: 10))
        }
        app.buttons["jobs.mediaGrid.preview.close"].tap()
        XCTAssertTrue(tiles[0].waitForExistence(timeout: 5))

        accept.tap()
        let acceptConfirmation = app.alerts.buttons["接受"]
        XCTAssertTrue(acceptConfirmation.waitForExistence(timeout: 5))
        acceptConfirmation.tap()
        XCTAssertTrue(heading.waitForNonExistence(timeout: 10))

        if let id = request.secondRequestID {
            let secondHeading = app.buttons["contact-request.toggle." + id]
            let secondReject = app.buttons["contact-request.reject." + id]
            XCTAssertTrue(secondHeading.waitForExistence(timeout: 5))
            XCTAssertFalse(secondReject.exists)
            secondHeading.tap()
            XCTAssertTrue(secondReject.waitForExistence(timeout: 5))
            secondReject.tap()
            let rejectConfirmation = app.alerts.buttons["拒绝"]
            XCTAssertTrue(rejectConfirmation.waitForExistence(timeout: 5))
            rejectConfirmation.tap()
            XCTAssertTrue(secondHeading.waitForNonExistence(timeout: 10))
        }

        XCTAssertTrue(requests.waitForExistence(timeout: 8))
        requests.tap()
        let history = app.buttons["contact-requests.recentlyAdded"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        XCTAssertEqual(history.label,
                       "最近添加")
        history.tap()
        XCTAssertTrue(app.staticTexts["最近添加"].waitForExistence(timeout: 5))
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
        XCTAssertTrue(tiles[0].waitForExistence(timeout: 5))
        XCTAssertFalse(accept.exists)
        XCTAssertFalse(reject.exists)
        if let id = request.secondRequestID {
            XCTAssertFalse(app.buttons["contact-request.toggle." + id].exists)
        }
        let recent = XCTAttachment(screenshot: app.screenshot())
        recent.name = "recently-added-request-retains-media"
        recent.lifetime = .keepAlways
        add(recent)

        let back = app.buttons["tab.back"]
        back.tap()
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        back.tap()
        let zeroPending = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label ENDSWITH %@",
                                                                           "（0）"),
                                                    object: requests)
        XCTAssertEqual(XCTWaiter.wait(for: [zeroPending],
                                      timeout: 8),
                       .completed)
        XCTAssertTrue(requests.isEnabled)
        let phonebook = app.tables["contacts.list"]
        let accepted = phonebook.cells.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@",
                                                            acceptedName,
                                                            acceptedName + ", ")).firstMatch
        XCTAssertTrue(accepted.waitForExistence(timeout: 8))
    }

    func testDemoPersonalAccountSheetAndConfirmedLogout() {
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
        XCTAssertEqual(sheet.cells.allElementsBoundByIndex.last?.identifier,
                       otherAccount.identifier)
        XCTAssertFalse(app.buttons["accountSwitch.cancel"].exists)
        XCTAssertFalse(sheet.staticTexts["切换账号"].exists)
        XCTAssertLessThan(sheet.frame.height,
                          app.windows.firstMatch.frame.height / 2)
        let start = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                    dy: 0.12))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                                                   dy: 0.985))
        start.press(forDuration: 0.05,
                    thenDragTo: end)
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
        XCTAssertGreaterThan(logout.frame.minY,
                             app.tables.cells["personal.switchAccount"].frame.maxY)
        XCTAssertLessThan(abs(tabs.frame.minY - logout.frame.maxY),
                          30)
        logout.tap()
        let alert = app.alerts["退出登录"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["取消"].tap()
        XCTAssertTrue(logout.exists)
        logout.tap()
        let confirm = alert.buttons["退出登录"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 8))
    }

    func testDemoMyProfileShowsDistinctQRCodeSections() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launchEnvironment["JOBS_IM_PROFILE_QR_PREVIEW"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 8))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.profile"].tap()
        XCTAssertTrue(app.navigationBars.staticTexts["我的档案"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["profile.copyUsername"].isHittable)
        let table = app.tables["profile.table"]
        let code = table.cells["profile.qrCodes"]
        XCTAssertTrue(table.cells["profile.nickname"].isHittable)
        XCTAssertGreaterThanOrEqual(code.frame.minY,
                                    table.cells["profile.nickname"].frame.maxY - 2)
        XCTAssertTrue(code.isHittable)
        code.tap()
        let contact = app.buttons["profile.qr.contact"]
        let file = app.buttons["profile.qr.file"]
        XCTAssertTrue(contact.waitForExistence(timeout: 5))
        XCTAssertTrue(file.isHittable)
        XCTAssertEqual(contact.label,
                       "添加我为联系人")
        XCTAssertEqual(file.label,
                       "面对面接受文件")
        XCTAssertEqual(contact.value as? String,
                       "已展开")
        XCTAssertEqual(file.value as? String,
                       "已收起")
        let contactQR = app.buttons["profile.qr.image.contact"]
        let contactRemaining = app.staticTexts["profile.qr.remaining.contact"]
        XCTAssertTrue(contactQR.waitForExistence(timeout: 5))
        XCTAssertEqual(contact.frame.minX,
                       contactQR.frame.minX,
                       accuracy: 1)
        XCTAssertEqual(contact.frame.maxX,
                       contactQR.frame.maxX,
                       accuracy: 1)
        XCTAssertFalse(contactRemaining.isHittable)
        XCTAssertFalse(app.buttons["复制二维码链接"].exists)
        contactQR.tap()
        let toast = app.staticTexts["二维码链接已复制"]
        XCTAssertTrue(toast.waitForExistence(timeout: 3))
        XCTAssertTrue(toast.waitForNonExistence(timeout: 4))
        let contactCapture = XCTAttachment(screenshot: app.screenshot())
        contactCapture.name = "profile-contact-qr-logo"
        contactCapture.lifetime = .keepAlways
        add(contactCapture)
        contact.tap()
        XCTAssertEqual(contact.value as? String,
                       "已收起")
        XCTAssertTrue(contactQR.waitForNonExistence(timeout: 3))
        file.tap()
        XCTAssertEqual(file.value as? String,
                       "已展开")
        let fileQR = app.buttons["profile.qr.image.file"]
        let fileRemaining = app.staticTexts["profile.qr.remaining.file"]
        XCTAssertTrue(fileQR.waitForExistence(timeout: 5))
        XCTAssertTrue(fileRemaining.waitForExistence(timeout: 3))
        let initial = fileRemaining.label
        XCTAssertTrue(initial.hasPrefix("剩余有效时间 "))
        let countdown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label BEGINSWITH %@ AND label != %@",
                                                                         "剩余有效时间 ",
                                                                         initial),
                                                  object: fileRemaining)
        XCTAssertEqual(XCTWaiter.wait(for: [countdown],
                                      timeout: 4),
                       .completed)
        fileQR.press(forDuration: 0.7)
        let saved = app.staticTexts["二维码已保存到相册"]
        if !saved.waitForExistence(timeout: 1) {
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let allow = springboard.alerts.buttons.matching(NSPredicate(format: "label IN %@",
                                                                        ["Allow",
                                                                         "允许",
                                                                         "允許",
                                                                         "OK",
                                                                         "好",])).firstMatch
            if allow.waitForExistence(timeout: 3) {
                allow.tap()
            }
            XCTAssertTrue(saved.waitForExistence(timeout: 5))
        }
        XCTAssertFalse(toast.exists)
        XCTAssertTrue(saved.waitForNonExistence(timeout: 4))
        let fileCapture = XCTAttachment(screenshot: app.screenshot())
        fileCapture.name = "profile-file-qr-logo-countdown"
        fileCapture.lifetime = .keepAlways
        add(fileCapture)
    }

    func testDemoFileQRCodeRenewsAfterExpiration() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launchEnvironment["JOBS_IM_PROFILE_QR_PREVIEW"] = "1"
        app.launchEnvironment["JOBS_IM_PROFILE_QR_PREVIEW_TTL"] = "28"
        app.launch()
        defer {
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 8))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.profile"].tap()
        app.tables["profile.table"].cells["profile.qrCodes"].tap()
        let contact = app.buttons["profile.qr.contact"]
        XCTAssertTrue(contact.waitForExistence(timeout: 5))
        contact.tap()
        app.buttons["profile.qr.file"].tap()
        let image = app.buttons["profile.qr.image.file"]
        XCTAssertTrue(image.waitForExistence(timeout: 5))
        let remaining = app.staticTexts["profile.qr.remaining.file"]
        let first = image.screenshot()
        let expiring = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@",
                                                                        "剩余有效时间 0:0[1-3]"),
                                                 object: remaining)
        XCTAssertEqual(XCTWaiter.wait(for: [expiring],
                                      timeout: 31),
                       .completed)
        let renewed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@",
                                                                       "剩余有效时间 0:2[2-8]"),
                                                object: remaining)
        XCTAssertEqual(XCTWaiter.wait(for: [renewed],
                                      timeout: 10),
                       .completed)
        XCTAssertTrue(image.isHittable)
        let second = image.screenshot()
        XCTAssertNotEqual(first.pngRepresentation,
                          second.pngRepresentation)
        for (index, screenshot) in [first,
                                    second].enumerated() {
            let capture = XCTAttachment(screenshot: screenshot)
            capture.name = "profile-file-qr-renewal-\(index)"
            capture.lifetime = .keepAlways
            add(capture)
        }
    }

    func testDemoProfileBirthdayAndSeparateEmailFields() {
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
        let date = birthday.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                             "年")).firstMatch
        XCTAssertTrue(date.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(date.frame.minY,
                             birthdayTitle.frame.minY)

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
        XCTAssertEqual(prefix.frame.maxX,
                       separator.frame.minX,
                       accuracy: 2)
        XCTAssertEqual(separator.frame.maxX,
                       suffix.frame.minX,
                       accuracy: 2)
        XCTAssertGreaterThan(suffix.frame.width,
                             prefix.frame.width)
        let cancelContact = app.buttons["profile.contact.cancel"]
        let saveContact = app.buttons["profile.contact.submit"]
        XCTAssertTrue(cancelContact.isHittable)
        XCTAssertLessThan(cancelContact.frame.midX,
                          saveContact.frame.midX)
        XCTAssertFalse(app.buttons["发送验证码"].exists)
        saveContact.tap()
        let invalidEmail = app.staticTexts["profile.contact.feedback"]
        XCTAssertTrue(invalidEmail.waitForExistence(timeout: 5))
        XCTAssertEqual(invalidEmail.label,
                       "请输入有效的邮箱")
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
            .matching(NSPredicate(format: "label ENDSWITH %@",
                                  "\(local)@demo.invalid")).firstMatch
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
        let search = app.descendants(matching: .any).matching(identifier: "jobs.country.search").firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("+86")
        let countryRow = app.tables["jobs.country.list"].cells["jobs.country.CN"]
        XCTAssertTrue(countryRow.waitForExistence(timeout: 5))
        let countryAppearance = XCTAttachment(screenshot: app.screenshot())
        countryAppearance.name = "profile-country-picker-dark-theme"
        countryAppearance.lifetime = .keepAlways
        add(countryAppearance)
        countryRow.tap()
        XCTAssertTrue(country.waitForExistence(timeout: 4))
        let countryCode = (country.value as? String ?? "").split(separator: " ").last.map(String.init) ?? ""
        XCTAssertEqual(countryCode,
                       "+86")
        let phone = app.textFields["profile.contact.phone"]
        XCTAssertGreaterThan(phone.frame.width,
                             country.frame.width)
        phone.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboard.keys["1"].exists)
        XCTAssertFalse(keyboard.keys["A"].exists)
        phone.typeText("5550128")
        XCTAssertTrue(saveContact.isHittable)
        XCTAssertLessThan(cancelContact.frame.midX,
                          saveContact.frame.midX)
        saveContact.tap()
        XCTAssertTrue(phone.waitForNonExistence(timeout: 8))

        addPhone.tap()
        let removePhone = app.buttons.matching(identifier: "profile.contact.remove")
            .matching(NSPredicate(format: "label ENDSWITH %@",
                                  countryCode + "5550128")).firstMatch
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
        guard let run = env["JOBS_IM_SELF_STATE_RUN"],
              UUID(uuidString: run) != nil,
              env["JOBS_IM_PROFILE_CONTACT_DETAILS_TEST"] == "1" else {
            throw XCTSkip("An isolated TLS fixture with the private profile endpoint is required.")
        }
        continueAfterFailure = false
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
            app.terminate()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.cells["personal.profile"].tap()
        let table = app.tables["profile.table"]
        XCTAssertTrue(table.waitForExistence(timeout: 5))

        let local = "jobsim-" + run.lowercased()
        let domain = "profile-fixture.invalid"
        let emails = ["\(local)-1@\(domain)",
                      "\(local)-2@\(domain)"]
        let numbers = ["6505550192",
                       "6505550193"]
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
                destination = code + input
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
            .matching(NSPredicate(format: "label ENDSWITH %@",
                                  emails[0])).firstMatch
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
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }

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
        XCTAssertGreaterThan(locate.frame.minX,
                             address.frame.minX)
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
        XCTAssertGreaterThan(scan.frame.midX,
                             app.frame.midX)
        XCTAssertLessThan(scan.frame.midY,
                          contactCode.frame.midY)
        scan.tap()
        let album = app.buttons["profile.qrScanner.album"]
        let scannerTitle = app.staticTexts["profile.qrScanner.title"]
        XCTAssertTrue(album.waitForExistence(timeout: 5))
        XCTAssertTrue(album.isHittable)
        XCTAssertTrue(scannerTitle.isHittable)
        XCTAssertEqual(album.frame.midX,
                       app.frame.midX,
                       accuracy: 1)
        XCTAssertGreaterThan(album.frame.midY,
                             app.frame.height * 0.75)
        album.tap()
        let cancel = app.buttons.matching(NSPredicate(format: "label IN %@",
                                                      ["Cancel",
                                                       "取消"])).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        let close = app.buttons["profile.qrScanner.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        XCTAssertTrue(scan.waitForExistence(timeout: 5))
    }

    func testDemoOwnProfileAvatarAndUnifiedEmptyButton() {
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
        XCTAssertGreaterThanOrEqual(signature.frame.height,
                                    130)
        let scroll = table
        let restingFrame = scroll.frame
        signature.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        XCTAssertTrue(saveSignature.isHittable)
        XCTAssertLessThan(scroll.frame.height,
                          restingFrame.height)
        XCTAssertLessThanOrEqual(signature.frame.maxY,
                                 keyboard.frame.minY + 2)
        scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.03,
                                                         dy: 0.45)).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        XCTAssertFalse(saveSignature.exists)
        XCTAssertEqual(scroll.frame.height,
                       restingFrame.height,
                       accuracy: 2)
        XCTAssertFalse(app.buttons["profile.save"].exists)
        XCTAssertFalse(app.staticTexts["编辑本人的公开资料"].exists)
        for key in ["profileRegisteredAt",
                    "profileEmail",
                    "profilePhone"] {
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
        XCTAssertTrue(uid.isHittable,
                      app.debugDescription)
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
        nicknameInput.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                      count: oldName.count))
        let newName = "Autosave " + String(UUID().uuidString.prefix(8))
        nicknameInput.typeText(newName)
        app.alerts.buttons["完成"].tap()
        signature.coordinate(withNormalizedOffset: CGVector(dx: 0.95,
                                                            dy: 0.19)).tap()
        let prior = signature.value as? String ?? ""
        signature.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                  count: prior.count))
        let editedSignature = "Autosave " + String(UUID().uuidString.prefix(8))
        signature.typeText(editedSignature)
        XCTAssertEqual(signature.value as? String,
                       editedSignature)
        let signatureHeading = app.buttons["profile.section.profileIntroductionSection"]
        XCTAssertTrue(signatureHeading.label.contains("个性签名 (\(editedSignature.unicodeScalars.count)/200)"))
        saveSignature.tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        XCTAssertTrue(signature.exists)
        app.navigationBars.buttons.firstMatch.tap()
        let profile = app.tables.cells["personal.profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[newName].waitForExistence(timeout: 5))
        profile.tap()
        XCTAssertTrue(signature.waitForExistence(timeout: 5))
        XCTAssertEqual(signature.value as? String,
                       editedSignature)
    }

    func testDemoProfileSignatureSavesOnFocusLossBeforeLeaving() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 2).tap()
        app.tables.cells["personal.profile"].tap()
        let table = app.tables["profile.table"]
        let signature = table.textViews["profile.signature"]
        XCTAssertTrue(signature.waitForExistence(timeout: 5))
        signature.coordinate(withNormalizedOffset: CGVector(dx: 0.95,
                                                            dy: 0.19)).tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        let previous = signature.value as? String ?? ""
        signature.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                  count: previous.count))
        let edited = "Autosave " + String(UUID().uuidString.prefix(8))
        signature.typeText(edited)
        XCTAssertEqual(signature.value as? String,
                       edited)
        table.coordinate(withNormalizedOffset: CGVector(dx: 0.03,
                                                        dy: 0.45)).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        XCTAssertTrue(signature.exists)

        app.terminate()
        app.launch()
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons.element(boundBy: 0).tap()
        let currentContact = app.cells["contacts.self"]
        XCTAssertTrue(currentContact.waitForExistence(timeout: 5))
        XCTAssertTrue(currentContact.label.contains(edited) || currentContact.staticTexts[edited].exists)
        tabs.buttons.element(boundBy: 2).tap()
        app.tables.cells["personal.profile"].tap()
        XCTAssertTrue(signature.waitForExistence(timeout: 5))
        XCTAssertEqual(signature.value as? String,
                       edited)
    }

    func testProductionAuthenticationHasNoDemoControls() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "dark"]
        app.launchEnvironment["JOBS_IM_SYNC_INJECTED_TESTS"] = "1"
        app.launch()
        defer {
            app.terminate()
        }
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertFalse(app.buttons["demo.environment"].exists)
        openGlobalSettings(in: app)
        XCTAssertTrue(app.tables["settings.list"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["auth.settings.demo"].exists)
    }

    func testDemoProfileAddressRequestsLocationAndClearsTextOnLookupFailure() throws {
        guard ProcessInfo.processInfo.environment["JOBS_IM_PROFILE_LOCATION_UI_TEST"] == "1" else {
            throw XCTSkip("Requires an isolated simulator with an injected location and reset JobsIM location permission.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo",
                               "--language",
                               "en",
                               "--theme",
                               "light"]
        app.launch()
        defer {
            app.terminate()
        }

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
        if let previous = address.value as? String,
           previous != address.placeholderValue,
           !previous.isEmpty {
            address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                    count: previous.count))
        }
        address.typeText(manual)
        XCTAssertEqual(address.value as? String,
                       manual)

        let locate = table.buttons["profile.address.locate"]
        XCTAssertTrue(locate.isHittable)
        locate.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label IN %@",
                                                             ["Allow While Using App",
                                                              "使用App时允许",
                                                              "使用 App 时允许",
                                                              "使用应用时允许",
                                                              "使用App時允許",])).firstMatch
        XCTAssertTrue(allow.waitForExistence(timeout: 12),
                      springboard.debugDescription)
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
        },
                                                object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [outcome],
                                      timeout: 85),
                       .completed)
        if lookupUnavailable.exists {
            app.alerts.firstMatch.buttons.firstMatch.tap()
            let value = address.value as? String ?? ""
            XCTAssertTrue(value.isEmpty || value == address.placeholderValue)
            print("JOBS_IM_PROFILE_LOCATION_OUTCOME: geocoder-unavailable-address-cleared")
        } else {
            let filled = address.value as? String ?? ""
            XCTAssertFalse(filled.isEmpty)
            XCTAssertNotEqual(filled,
                              manual)
            XCTAssertTrue(save.isHittable)
            print("JOBS_IM_PROFILE_LOCATION_OUTCOME: geocoder-filled-address-draft")
        }
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "profile-address-location-outcome"
        capture.lifetime = .keepAlways
        add(capture)
    }
}

/// 仅监听测试设备的回环地址。请求处理和状态读写统一由串行队列保护。
private final class IMRegistrationCaptchaServer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "JobsIMUITests.registration")
    private let listener: NWListener
    private var issued: [String] = []
    private var violations: [String] = []
    private var refreshDeadline: Date?
    private let shortChallengeIndex: Int
    private var rejectNext: Bool
    private var registrationMinimum: Int?

    func setRegistrationMinimum(_ minimum: Int) {
        queue.sync {
            registrationMinimum = minimum
        }
    }

    var expiresAt: Date? {
        return queue.sync {
            return refreshDeadline
        }
    }

    let deploymentID = UUID().uuidString.lowercased()

    var count: Int {
        return queue.sync {
            return issued.count
        }
    }

    var failures: [String] {
        return queue.sync {
            return violations
        }
    }

    init(failedFirstRequest: Bool) throws {
        shortChallengeIndex = failedFirstRequest ? 0 : 1
        rejectNext = failedFirstRequest
        let config = NWParameters.tcp
        config.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback),
                                                 port: .any)
        listener = try NWListener(using: config)
    }

    func start() throws -> String {
        let signal = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready, .failed, .cancelled:
                signal.signal()
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else {
                connection.cancel()
                return
            }
            connection.start(queue: self.queue)
            self.read(connection,
                      received: Data())
        }
        listener.start(queue: queue)
        guard signal.wait(timeout: .now() + 4) == .success, let port = listener.port else {
            stop()
            throw URLError(.cannotConnectToHost)
        }
        return "http://127.0.0.1:\(port.rawValue)"
    }

    func stop() {
        listener.cancel()
    }

    private func read(
        _ connection: NWConnection,
        received: Data
    ) {
        connection.receive(minimumIncompleteLength: 1,
                           maximumLength: 16_384) { [weak self] data, _, closed, failure in
            guard let self, failure == nil, let data, !data.isEmpty,
                  received.count + data.count <= 32_768 else {
                connection.cancel()
                return
            }
            let next = received + data
            if let end = next.range(of: Data("\r\n\r\n".utf8)) {
                let header = String(decoding: next[..<end.lowerBound],
                                    as: UTF8.self)
                let lines = header.components(separatedBy: "\r\n")
                let length = lines.first { $0.lowercased().hasPrefix("content-length:") }
                    .flatMap { Int($0.dropFirst(15).trimmingCharacters(in: .whitespaces)) } ?? 0
                let body = next[end.upperBound...]
                if body.count >= length, let line = lines.first {
                    self.reply(to: connection,
                               line: line,
                               body: Data(body))
                    return
                }
            }
            if closed {
                connection.cancel()
            } else {
                self.read(connection,
                          received: next)
            }
        }
    }

    private func reply(
        to connection: NWConnection,
        line: String,
        body: Data
    ) {
        let status: Int
        let result: [String: Any]
        if line.hasPrefix("GET /api/bootstrap ") {
            status = 200
            var descriptor: [String: Any] = [
                "deploymentId": deploymentID,
                "restoreEpoch": "1",
                "name": "JobsIM",
                "features": ["registration": true,
                             "registration_captcha": registrationMinimum == nil],
            ]
            descriptor["registrationPasswordMinimum"] = registrationMinimum
            result = descriptor
        } else if line.hasPrefix("POST /api/auth/register ") {
            violations.append("Registration sent after password policy changed")
            status = 400
            result = ["error": ["code": "INVALID_PASSWORD"]]
        } else if line.hasPrefix("POST /api/auth/captcha ") {
            if rejectNext {
                rejectNext = false
                status = 503
                result = ["error": ["code": "SERVICE_UNAVAILABLE"]]
            } else if let next = challenge(body) {
                status = 201
                result = next
            } else {
                status = 400
                result = ["error": ["code": "CAPTCHA_INVALID"]]
            }
        } else {
            status = 404
            result = [:]
        }
        let data = (try? JSONSerialization.data(withJSONObject: result)) ?? Data()
        let headers = "HTTP/1.1 \(status) Result\r\nContent-Type: application/json\r\n"
            + "Content-Length: \(data.count)\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n"
        connection.send(content: Data(headers.utf8) + data,
                        completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func challenge(_ body: Data) -> [String: Any]? {
        guard let decoded = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let previous = decoded["previousId"] as? String,
              previous == (issued.last ?? "") else {
            violations.append("首次请求必须显式提交空 previousId，换图必须传上一题 ID")
            return nil
        }
        guard issued.count < Self.samples.count else {
            violations.append("未到期时发生额外换图")
            return nil
        }
        if issued.count == shortChallengeIndex + 1,
           let refreshDeadline,
           Date() < refreshDeadline.addingTimeInterval(-1) {
            violations.append("手动换图后未等待新题到期")
        }
        let formatter = ISO8601DateFormatter()
        let deadline = Date().addingTimeInterval(issued.count == shortChallengeIndex ? 12 : 180)
        let date = formatter.string(from: deadline)
        let stamp: String
        if issued.count == shortChallengeIndex {
            stamp = date
            refreshDeadline = formatter.date(from: date)
        } else {
            stamp = date.dropLast() + ".123456Z"
        }
        let image = Self.samples[issued.count]
        let id = UUID().uuidString.lowercased()
        issued.append(id)
        return ["captchaId": id, "imageBase64": image, "expiresAt": stamp]
    }

    // 直接取自 Go 的 renderRegistrationCode，依次为 00123、48976、05713，尺寸 176 × 60。
    static let samples = [
        """
        iVBORw0KGgoAAAANSUhEUgAAALAAAAA8CAIAAABJp6eqAAAKv0lEQVR4nORcT4tdVRK/0zyyyCoLl1m6EtGhcRrBxbhyEWnRbsls
        MgrN4JtP4GIgIDRk4SdIgjRoetONaYdpxsWskkVAzCAmSFZZupQhq2ZwNTTVt1Kv/vxOnXPue+1oVdD77q2qU6fqd+qce+69PfvP
        f0+GRdo9Ory+dXX85V+KZOh8UQxrWUraYeFhGKx8lZFmlVpedhN5+yT5OwuIZXujTkb5Oy9yff7t8HIB8StO6q8VNzPZsXPvpOsA
        n5zv7Y/nprGcV7Hq6ucvk8ntqriFFcLO6zYoGa1Okp25tXNtPKxQrNKq5baeZrTaLPdH4DynDNxn6k9zOtl4p51MEysg29b2ldvj
        4Rnd/fqjTOiw22vjwRnREi9PJB9pYWuRW/O9/fne/uVLF2SXlClsWfaZ7JDN8XrWTqaJKgvNzRXRwHGb7+3/9OXJT1+eRO0qU0qg
        UCHcW4Ddo8N//Ovu+GuBHt48YBm3YRxcCe2ihUgAKOKhU0ugoeLVTlaAeOH9i8MwKBC4xWOyKUN27w9//dN4ukwMkczCR6UqGdPa
        hcu0sKhydXJAFKEQMUHEup0FRAMUMCa49kTpUb5a14uELSwDFquk7Su3X3j/YgMUbNmQkakARBsaQJGQKVHZev2Dj8fDBXr73dek
        WD8tGxaqX80ySpLcvnzpwvWtq2r6aMME0ykgig41QwFgYr63z2mQNT+CQkTffPHpeJiNpiWK74Pjp8Mw/PDVJ+PprPpUpJpwWwSj
        SM0mtYBY2LqWplUzGA20RMgg5uHNA7nOt4Ny9+jwn3//9/irFxOqF9Gll997nv43Nl9M3rgD4xmxpLpkDl3Rtyp8MCDYpcKUATId
        TQSR1vrGJpW4KDS1tQEDwiXZnEKDZEJGbejBOmk8EXqygknNRYY/ZYzH2dRiNFjF9Y3NYRi++/aYMGRj0QwF5rfffS0KfZSYCA08
        a8hJrZjF6NKf//i38fA53bl/YzwsqNN+jHtpQjTI1h1AyMsWEBgKSpehoHTzhYGWCEXE5ItEEg12dEqfAbkIcNnCYhmFAaDB7VFd
        hcBokET9YSgA9SjZIMeuipWPUgjQoABRlZs8FDAscHNRpyIBFw3uZOFvXQM0FJmmTNo9vbVzTaEh2iutQgM14V61KOG4yLYwGlz3
        bu1ccze/pUwbGghGrMuhA+CTyS4K1KKhUCEsIHCFkNAu6qrgYnYDZBHgAkWOmCQabJFw+yiNNwOC/l388KWom5aqQmd3riQaZHDO
        3oewSydXLuNfpj9WWOVVJpXdqGpCMe9wJNGAmfqo/Mmg4c79G1aMcDAMw8nnT07/vzNe8Eg2ihMkCwPtbTMyVG2wRk7XEKp7UYWI
        hri75rIVghaYNqMAEJZVo3ndCA0/fPWJvSQrBA49+3OWUbg44DlC4wCqqC4XOZomGBnYzsKUwW1n2LXL4WNAEA6AHyqpmc3p3aPD
        H5/9PAzDo3uPewDBiVdXJSCKROOec5zhWzvXoqIiMaGmp2YoqJkCm53JLCohNcrfeWu7mCopIO85VXVJWnChJmXmw76FRZKrsl5k
        Odbdga6YZCJY1EIBo+H3f7nEEWOzURNrPMuOZ0JS70AAlfne/vrG5nffHoMbjUyLRa1H9x4/uvf41TdfefXNV8ZzqfRPi4akt5lL
        mRuNWvr+s2fj4RDdOrE/z6cMOQTdCkEblFZMEa1S8foDTBmy8kdt8XmpS5hoi6OdUPKIUaM8Ux5c9ehGIwpCvkLYtaQi+ez0+T6E
        bdXNInCO0T2eQNjKUPSOmuvDo3uP3d2C82LrNqCLH7508vkTtcYEna1lDBeqFrQsQxtT+U5mCh3rRkYiykfk9Q8+5ko4nls6yZIg
        jzNu0x0HoaEtOMkakGEaTgt3GbZM4crPcVc4oCqHdcGs8c0Xn/IbEiqyqn6C6UZiovh8qGfKaCN2T1UFCalaksFxS0IGNH6FiMLH
        OZYlwVaFSN0ld0yQhetbV9WCN2+ZXram/1Ix7CTXzwbm0Nk5ogcNKjjNBWOtof/F2aEN1Jl+Zh5qSC2+ne5fWxT9LEZSjiK1FF0N
        U9lgf/ggBQjqv6rz6xub0bKRyW1GzT4sg6OMP/qoIvx1RnK+aPOEXiSWo8hFQ1QemrsfFQmOuRv8mfodEe8ygaUAaKZWhlcPUQkB
        FlwVufPWsO1TbBRwcQjl0RBFI6K7X3+E7y9aACE3HKvo4c0DWRXyXZIyRWHLRRUFC7uirCK78mVykVc1WSizbivT8oz9xsSPJJLs
        Jt49aTkj008Mizc2X6T3rSNXI7dl3EAMJSyqJotOjtzGNLMFjftmNxxPuzcesJbbsLo7iDLd/KZ1vrdYkqBAb9XK1/ClilKX8RnP
        OblXTFpyy4HRkOmLrPzJO4iiTZdnly9dKPZTMl/lzvN+ojqIvv+UdH3rahsg7NZ1T1wkLIpJ5cf96nykxZfUc1FGRhUa6GcSEw08
        +/HZzyAEmZIrYZFMAGBwJ9nAjM4MPzh+yvcXnGPLfCmDA7t0YBxUPTFfGc/A6zd2vnjnre3x0IfFeDpLmSHeQ7UblFP1K0LDVE24
        RaIK/RGfPf5WdsdDTVF76lmqy3y/Cux38oTVRe0ctDHoKS8kM6FzJ4jtK7eV/Sg7edo9Opzls15kemTgvoDP7dFudLScrMro5NVF
        zhc9OGDKv39brBbujsLpiw5b449h6C8YC4+/M7i2k4gkap7ei1nf2LR3qtK/pK/AmU525wsuDOOJpThG5cFayFQLvN6UNr//7JnF
        kCsp2X/aiREANiuVvNzUslp2iLsVgpEuIZ/UzQOi53tO6Vhx9ZDcdXBxCRJcLCd8Cftc3qksZh18AE5QIFhwD0H4mF0ZgIaMukv8
        xbe8xag1lWyritVbHYRUkGnJGZnI50KFiDJdRVwb1Bzp5pUGOkgD0AJsDcq/CSEXELV2ADWXB9dbjlsm37g8AForTir2VjNPD28e
        SHWeI0EWKd/uRmeEBkVK8eX3Tr+8OLjzRM4R8739B8dP7Y51kfJo6CHbilxbZPLahganQrgjoK1I2EUDE5eKTIIZOkA4qhBqocBz
        hAsFVSTcUBQvgQqRLA+YZZVNloro74ulACE7LE1UYcKFgnVovtf+VUXy2x4JCACFIicnFICGqQBhYcHk4qO2nPiAyKQzgggoDC73
        wCIqDOwtAaIHCs2YaACEUgHy4G85dnIBEBYHRXJVinYaYBGhAawcJwcE6JebXSuvxBRnnoW6sChqRTLZCoGbsVMMkHdP0hKBP8Aq
        IgOjgdetFCa7kugHRNSLKNM83DECoi0s3FYEizxxE3WAcE30cGSEM2qRwS/pWzsKB5mGknBxy4PL1FBV1gGDWQN8A62CAPpuAx4C
        AluxV7G8kpHC8hg4mmGLgzbCLmVoEkBINACXokttoWuvEEsl0H8gEM1ctXaaia11AqKqMEzLSwHEtFFutr9sNyasEBMioLPXa+7u
        XnIrMNKaNg22laR9IBZ5vkq6c/8G/xvPTUCq17U9XXOt4CCyMNACfoBLDWL5z3vkGeA5YGuzasRLBEwLAkC1Pf2/nDJW6UankUl8
        mJaxS2sLv3JDrUgrCEHGq1o3XJudfelUX0assEsIEPJ72V8asVduFouXXI4esQKqlW+mnoZwBpXlNXDNnrcHSaqVn6S3OBCTqDQ0
        0cbcUGcklbqdPv43APJy36F0p78VAAAAAElFTkSuQmCC
        """.replacingOccurrences(of: "\n",
                                with: ""),
        """
        iVBORw0KGgoAAAANSUhEUgAAALAAAAA8CAIAAABJp6eqAAAKsUlEQVR4nNydPWhk1xWAn4VwbVSrCiy4cZrVNApoUzpbmGAkF4kK
        IQJCakS6TWGEmCJu1cgoGDGF7GIkBpJCcRkLokazTUxgYcGVarFVCFuF1dE7c+b83XPvfTPa+JzFefPevef+nO+ee999Ty+Ld//9
        T9Op9EfDLz//Av7bnmvYT6nJBHHtj4ZN08ytuK6q94hVoqUvtGd0gdqjwE92kinYZW1Tm0qtQYL+aOgYZ6Wzn6hffv4FLY4lsPyR
        JVi0LD0prHposKxKBRVQFUv/wIoQsorFle5EK+vDEtfknakEy5pFlcCmAgQrTJbdHw1v37xtf6XlZHuzPexAZH2sk++n7JyetYfz
        7rqImBHCb0xWRf1c9b78v6BhFl3X4SSYBoL1MtTMb4zvGBpXfDtzEL+qHWa0PFpvx7eQa18Hgt4gwH+t9lRKGV7JRiYTzE5l0ZE2
        PpbZKBBqwbJOVl1zJdI2tZRg0TSWsixBC7NrV2UdoIgfL6/bE1NyfXHcHmbLuzUE1oxGhWR7kvrx86/u/7f5/R9+4bS8q+JmJFlu
        g7aMr75vmua3n30WzyjLSpa7ur73yfNVB4syRHiE2Dk9i/sGK01nGUYD/Ht1+QKPs7CgNpPCEmettrIKokpHEaDgy8vB2dTvUlld
        32vupVssJkCUjVS10xkNKhCqA8rqkDTr6MrWQXs4JePBYXuYtg+j6OlWebULKEEgEItKJib7EKobcnsWsnz7zU/trwQQjmZFqYhi
        Wyz3qwJM+GGGdl0NEAVwMCDiocJi4gGIjeO/FPc+g0YGhqzwoN5lUVJpLssCTl7Ui3AyiwY/Tlg3X3NjQtJwfXEMJ2EG8clw4sRk
        yrC6OCgWDbnhgclGb39pt3f39U174kHOb47awxArBTSoTKjRtHMmyoBoD6vuRCZAOKJ2cZAGCQRak2Y3evvt4ZQs7faapmFYMCYc
        LaYBdTw4TKLgaxYoPhARGpJYVAGhujNIg3/PidIfDf/153+2v5ogFkEmIkCMB4dWyqdrT+IoyP4pAIUCIQ1mAWFhYWVZyH2omkUD
        pEdrjtkkDRAh7r6+WdrtLe32nIjCHourPh4PDtk/igWVp2tPXl69fnn1uj0xESwCD2T/FAQDdiZJQ0RPtjd/vLzG5YWj2REiiwZ1
        9YDI44E1U0SixfnNEdqRatHQHuoCuSAwUBSsjHIbpiZCSER8IJLhQe5lOdFuaqfSUXn3laTBAgIFyg3SALMDvftIysn2pgQiSQMW
        IaNCMm+BZgGhhocgEMGuW5RBSRWWpp4GsGnRwBYHO6dnuKaTWZZ2eyr1O6dncpQ7wpaNK1cHZtIcKYscQfnN737dHiYgkP0jm1w4
        ZURokMtJ2S8WDb/8068gI7aHNUZmPL85UhtPgz8MejnKrVIw++yCxOzmC+lpJ9jTHpgAQR0mnZcE4tXlC3Y+GSFUIOjUoLZHzSsj
        SnuYFqeUMiD83isGIkgD7Trpe192Ts8W2+OpbJYJa3M66XvsI7+zcKBbTvKzqz6WTvVvI4NFOGplZ5YlDbnCEMGt6+uLYyjLqokl
        J9ubi/yc24wyGpw+orq020s+xYjYSQqgYJFHixgPDhlPK1sHZbMGo0FVf75whD3FAFD+/t0//GmlcB/Cb0aEBtUsVdhaONne9GnI
        nX2sIA8+huJwuToLdboxNzzI+QJRgOecdNMpmFfVxXqu46qawkcVG/ebCu3pOQlGi2IWc9tr0ZAbHlhU8HV1fS8YJxb8ltAmybXk
        q8sX1qC3BgrdRoTAQLeiN3r7zliPxIMycUJF2QThSFc0+FHBiRO+yz7443cD6nVLJA1yvmBpABdpHPudosDECRUqDcnQIpeWqqex
        brhK/+vf/t1e9DImBbuiDAjcZJSPtmHo90dDXDQ4mowTD7edquccZ6urBwkERVJ9W9Mf6+jmYLIsIMC1VsOBDHVHywfC78ni8LBz
        eqbGA8fB6tIhCoTfEklDFhDYv+o87Ts7IsVA+N5d2TpQNzp9IBwpo8F6fg3blA58ZUxMFpWRfQLV2b4iCtbUdX5zVMnERm/fZ6I/
        GsobSPT6eHCoTg2IQtb+d4c00FG0enmd5VdMozJRvoZwdqIkOjJCsNW7T1slFjVxIiLwHLwsQuTSQFFQx3qEhrK8iX0IlQaYHb79
        5qePn3+F/9orD/JsfVneyzk0BD3qaISn4mj/zn9Xr5+uPcHHIjOiAfZFcrdkWPSlP9mlaISwxq70tC/P1pebe/nh4hZnFly6R9S5
        9cCHXo7vZx0ncAZhI7ieBhkVsvrNqUxWhFi8ffNWDuUCARSAA/wJTfrh4jb5Ih36GN+GurP3qSqXHdZ6Iii4HpIujIikgdlBDqjl
        pFPVXAX6cJeB5pqmWf7oQ7rA9IMECwmSjOA6NP6Wg59LZUiNfxYTbFphyeSk43jCCQ+0wzGjQxgDwhnosj7xvBMgaJfRuiaFOt5C
        oQyITp6DV6qERgIhP3YQEdoi6cIaIFCw6+J5+6PhAxDOSPIVbkN8FBwgrLfomF+hbRi6kkBkvQfgtDoORGT1kJwsfGV+xWfc7YmM
        bQwGBLUzdZchrSfXqLdv3j5bXz7Z3syiIbj0xWQn25vLH30Iy532oifwYa9gKXEaOpSyuwkqq+t7kTZCEfBQ1HIr7YGpCJGllG65
        zlDjgaV+hGDjgI0qK0LQLFScS0kgugoPZat4Gfmd4M+U/pUfRAsr44KKTId0Z1mWNMgRHHmPwXG5c8mnodvAUNlFPiXMJqaBB6Qs
        WqBCNZQI4Y8h2R71NiQSIbCg3FGOAtGCbl0wmKR3g6O8JjyoEWJl7VMa2Lp1vxMnrCyfPF9VK6O8ICPdQMdipEnWg28qyQT+VbqL
        Rbcu2iumayPvwEkakkKbQ2kADupRwKdZ6jNu6XVAxKIBrqpuTTzLiEx4M11AZP2Rj7p1YXlXxQLCZuU7EAAEoADflJH3FzViuTko
        ajhBLy84NKgTXrc0FIt6s4rLi/ZEdhgoeFNZnblX1j4dX32f/MIQ+zPUoHFngiijgb4zpt9lsJW8E94rgVD/6DuyhpA00NDC6m8F
        CRz6ToLc8CA/NgXhwW/OfOJEhCQOBOvKpPpA0F6weqRgylBpkBlpW3yX+xIEAotjK8pu54tiJpI0TL4xJbsvSygTueFBjfw+ExEa
        KHzYrmImEAg0S+3jpjV2XSdA0CLqEYnEhsmikrWnpmbBxDSZ5eCsp5oOQPVYOBECzbYnGsYEoyHYP8Vabz/90bGyMoK5nCAR1yQN
        qLjejL8Pp9KAdvyum5tEejvoEb6GmGfZVIqZsGjw62CRobofvwciP95e0NLKjLPW6AdDikU1rp4sYCIYG9TiGBkRfU/iQU17u48Q
        BWX7aejVLCZUGlhZWc/BI8rsd5690n69TgGhfiuJ/mSXkpqb3vkcXTAY+EXLk2qyXO3EyJwtW0XoEWIO9ZhP8+Ym6lh6lNrGbaop
        F9TN0aBFa2/VOW+lsdLnSlnN42LVTf3/IsyqLbUsS5FnIjYLUk4BQd/ASdZAJrCqQs9baaz0nUiyLWoyNZdVNzVx8hJV3PJSS7HK
        ne0aottgpUakn4c+etPUCpRNW3qECFLspJT1UKsVL6isGvMRtWmPXoFOarWQa8tKGbRAA2OW41mWYHGqKWnt/Zd4hQt6hur/BgDT
        0xeXo69pGQAAAABJRU5ErkJggg==
        """.replacingOccurrences(of: "\n",
                                with: ""),
        """
        iVBORw0KGgoAAAANSUhEUgAAALAAAAA8CAIAAABJp6eqAAAKcUlEQVR4nOSdvW8USxLAh5VF7IDgAv4A5ABOcgDJkoBAyMFJt7qz
        dOvIARsgByeRHRctZGTISHZgXWAjeSWvdAFCIEhwggMCpJNFfCK4AJ2Inp6Inp5qp7aor67umVn76VURzM72R1X1b6p7esbL0v9/
        /qnKl/F08s8//5UeJEvGlVWJt+CUxK/UMupJR3PLd91OUsbTSX1Y+T1eACAWZlm7kWq32CIFLC8zrFN3eowailJExtMJVqF16bFa
        2NegPVisldY6VdZ10HLfnS5kliHOA55ZLY/29uvDtOxsbtSHTfvtSAAXZkaLhtGm/NBlA5HbPT12ijmqOgNjHGwBa11evhgp31CC
        VgWLFRR2IpC8PDoBIukMm0HZAX6U/vjOxONitUO7lma0LrKLSKeRMiiAws7mRrCWCYQ1NgsW6Y9lknXeb7Y+EZKsLs5cy3zs/fCJ
        SOuexxd0UHK0tz/a27+8fBFckvYkl2lOjzubGzubG9BFfe43TwP6C36Bj2qBkgzRPEzFEaRo91e36tOmHH98Vh+aBjjGlF1JrQuz
        0DE4GLoybQpEQwfYkK88uF5V1en2SX0iKscfnwUNWL/9tD6cyeHbh+cHi2IBrE9fvqpPmHJ8dMDGix4XAnFj+Kg+/EE+HDyuDyvZ
        GVUwgtFQgAICgcdZNDBd/tsfIkxYTnUt/cGwPpzLytq9IAqowEQLGQICYdGgCiCiRhBpKE4MqHf+0cclp7qeCAIBTFRV9e3F/zB5
        nBO1aMhCIQoEvaegg8fOZKGQTBu4oGuCAk0P1PJiICgWSAadXMokaVuyJAIBKWEWunwaWssQZTSoTMwmvO2TglEPhk8qDEmcCZkw
        mmARsdMvA0CUpQQfCNpvCIgmKDAg6NqNLiCcIc+KWlyzyGBYlDExuHu/PqyOXu/Wh1EHy5aNcqJx0sMcCCfKPg0w0hFirt26wpbx
        SSAcqywtqBLnA7EoAILSkGSCaeQOCB1ns3whEI46g80mAmoWq3Xt1hXmz3g6efPkmAGB1X1lPreo2KbDR/BOxKchCEQEBUckDWkg
        /vJ81+nPogFRsEYFK0Ji+PTuswSobMpoZbybZI7Dtw+zxkmlIQlEQxQsIHwaqqpagh1c1rcfODauqgIHKPCR7RPD3WbB1mxkUFUX
        IhV9GuizMXTHGTaLBkdolOixI6oBanpIhms+ZahIygyRpIH6AIlBrSunDORDde9MVE0PjLbxdPLl23fVbJ8GmSFo6LA12hcVeh4r
        4lNAf7Kw2lTWEMwmBgQbUdooq6jCtDa4SqtYUwY2JUPsi+Nnro6nk/88/2/9aS7OcpKaHUkMfxzdppsxBf5m3YncGf4pEhwOhOph
        UJk/DkwqEHTDkRrAmqV7kZQASYM8Y4la0koPyeq5cZM+NpH+YIg7V5SM5OohDYS8xOWgsjHD0ETqSiDUdSV0gS87seh3dz8SByI+
        TVC5tH6zXRQQCPmYw6GBBacnl2yWfjh4TMuw9xXKVm1JRCBkp9snX759H+3t91e33jw57q9uwb+k5WAPklSf7ooGS45e79IVw6X1
        m5fWb349fN8WDeDaeDphS4fTl69OX75aWbvHkhaWx+CgLklGHIFiVlbIagomCLautJjAfW72GKy/unX88Vmwx7hh7QpDoaqqr4fv
        6xNcsgKICq69Ofh3fUK/J8IlJ71Omk4Z0G59ogrWZctJxFMCERH5oFyda4rj2yRDsCkDaYCriKFAWWlxppAKUwa7ktNrCDbjskGV
        e89xIOQCIpkSfJVPzC0mFkYDxg2ZgPGG+1J569EiDUEgKJrWOKYzBG4xfXr32RlXHwiZIRoCQbFAMpAJHBv1Yy4NAERWIxh3mrQb
        AuEY8OumjjFfqExQ8xgZMyDUzgAlurlkASGrMyD8usGJA8dbMoQJA8tg49Zkadlflh5YI+rEeoYZQmVC3VWbZwjmT3JjKvetKufV
        qQJV8wpgQUcitzsrPdSHabESMqNBBSLLWlkYmTg+OrD4kEyg2WDzHAjVnwIgUHPrZoUjC4tIdwVbk0EUkkAUOB6pVcAE/7sM9WV+
        Z4ylZt3r+4UjTbEJAidFfGLnKItmnAZpmPV3EA4NjiXBv652aoGF1sBbAvb3mEv1t1XZUGX5xvaLWF360enR0qy/w1FnCkupYRKF
        oKnqfFEfKoLf4i5CxMJcJmbvQ/gJ1s/8SKvMYKwieyDuK7WHtcyuDzlrsBdtkAnLR4sGf7JgG+q+OvNFUoNMOz6yucOnZLaGYEF3
        xjW5FEC9MXxEIbDuWtWu1VFUSzIgnNeu2BzvvHMrUaBtyrWC1WMTGtQIlNXKAmKJJZmIhxEZ7e1fu3WFvQ8RV/SHRj9oEi1GHZFv
        tQRpqKoKnqTQdqwem4sELi5Yy7HWV36X4acHNUMweqg/VnZhVZrESGaI+jAhGLKI5oa1ID0UD2HBGxJOkliyxjWuWMsZNqtKUOjF
        TdtnNDBH5AFKPDcsQOJxK5CdzQ18Q4JhoUZmDgT7orlLMrtERJqYxMJSbOfc0qD64kSgWAEFiYXs6MLfX/zL6d7K+b5LFhCyOtu6
        zk347JlnpIXF0ICDyqYMOl/Ar19YwW8XC7quBCxwyFhHPfxAX5qwRtT5QY+kqjSwJ+D91S1qgCOn2yen2ycrD67j8y1JQ7CprPLB
        NlUa5O4FHQkm1lf9wRD/1efyzIO3ZnCThnXkLSqdSzy5i+XU9VeF6lXOKGZVrCdbZ5UeUCQQDV+bkxD495B+RXwur68hKGKMGtxZ
        wpXw5eWLeD5CQ5bAeNMXblV75MtUzvy1eBqoAAdNULCkPxhSJtThkzTQqOKYgnneGoKOK24qWBe6WiuSIeQVjwJLCutbK6lYWEgg
        IjSw5JSlg7v36Ttz1g1nXKyhdfJEVpXR3v58ylA9x91G3GKi48qqWCj4NPhMRESdKeSkVgYEFTVEjo729uk7cwhEsh2ngD/A1rdJ
        GrBHbw0hX5Ap/gPwJBDFTKg0UPshVTSnISj0t1DYG5StJIn4qMdpoNJTzmXeQdwYPvJpWBtcrQ8Lh7ZMg789GLxxCCpscu9sbvjL
        rO5GNKuu9J1nCDkB+4Pti5MYrKyYlSd8hugKC/xq+IsflsLdhHzF/uj1LrvRoBnCikB3eSK5/PwBCIlCQyYi00TW3GENfzCy67ef
        wi9+qD4GVfbFVo6+tjJllDFh/W0n82j2PgQNk/Q5l4lcFNQeu6te9gvqTjsRFDpCxGKCTQ1x5VOGFWKZYSxEKA3FsfaNaUsYGWW1
        5O5TF2R0F4QQEHHLrKlILXxOFK3CAxzjiEp6FsNE19GYA8FO+RX8wk7FeN1gsS60la6L+aBAnEkQxtNJdMpoSxbgp9NFQe8FVYop
        OZMMkZ4y2grBIsO9gL5aN5UhEqGhzIasWon3Idrq5mwlaGquR12X70h8M3pyhRhUp1HZWqRlvwx+6xcrMzWrWG55NDi3/Y4EF9T1
        CXvr2rfYasIqRluTLcvW4I876k9cZAuWOI0sRtn/Rhm3fJFiWaUvKsuyze9ZIpFJlok0UizBxntZ11l35rYo1HLVi+C3WcoiUxa9
        ZIEmajXOTP1lAMv93Rv7WH+QAAAAAElFTkSuQmCC
        """.replacingOccurrences(of: "\n",
                                with: ""),
    ]
}

// Physical-device integration only. The HTTPS fixture also checks the observed
// message IDs in PostgreSQL, since the absence of a retry button alone is not proof.
@MainActor
final class PhoneFlow: XCTestCase {

    private struct Fixture: Decodable {
        let username: String
        let password: String
        let directId: String
        let groupId: String
        let fileName: String?
    }

    private let app = XCUIApplication()

    private func fixture() throws -> Fixture {
        let environment = ProcessInfo.processInfo.environment
        let data: Data
        if let raw = environment["JOBS_IM_PHONE_READY"], !raw.isEmpty {
            if raw.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("{") {
                data = Data(raw.utf8)
            } else {
                data = try Data(contentsOf: URL(fileURLWithPath: raw))
            }
        } else if let file = [Bundle(for: PhoneFlow.self), Bundle.main].compactMap({
            $0.url(forResource: "ready",
                   withExtension: "json")
        }).first {
            data = try Data(contentsOf: file)
        } else {
            throw XCTSkip("PhoneFlow requires an isolated HTTPS fixture (ready.json).")
        }
        let value = try JSONDecoder().decode(Fixture.self,
                                             from: data)
        guard !value.username.isEmpty,
              !value.password.isEmpty,
              UUID(uuidString: value.directId) != nil,
              UUID(uuidString: value.groupId) != nil,
              value.directId != value.groupId else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return value
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func button(
        _ labels: [String],
        in container: XCUIElement
    ) -> XCUIElement {
        return container.buttons.matching(NSPredicate(format: "label IN %@",
                                                      labels)).firstMatch
    }

    private func tap(
        _ element: XCUIElement,
        timeout: TimeInterval = 12,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout),
                      file: file,
                      line: line)
        XCTAssertTrue(element.isHittable,
                      file: file,
                      line: line)
        element.tap()
    }

    private func login(_ config: Fixture) {
        app.launchArguments = ["--language",
                               "zh-Hans",
                               "--theme",
                               "light"]
        app.launch()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let network = system.alerts.firstMatch
        let allow = button(["允许", "Allow", "允許"],
                           in: network)
        let networkText = NSPredicate(format: "label CONTAINS[c] '本地网络' OR "
                                       + "label CONTAINS[c] 'local network' OR "
                                       + "label CONTAINS[c] '區域網路'")
        if allow.waitForExistence(timeout: 4),
           network.label.contains("JobsIM") || network.staticTexts.matching(networkText).firstMatch.exists {
            allow.tap()
        }
        let settings = app.tables["settings.list"]
        if settings.waitForExistence(timeout: 2) {
            tap(app.navigationBars.buttons.firstMatch)
        }
        let user = app.textFields["auth.username"]
        XCTAssertTrue(user.waitForExistence(timeout: 15))
        let notice = app.staticTexts["auth.connectionNotice"]
        XCTAssertTrue(notice.waitForNonExistence(timeout: 20),
                      "HTTPS bootstrap unavailable")
        tap(user)
        if let old = user.value as? String,
           !old.isEmpty,
           old != user.placeholderValue {
            user.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue,
                                 count: old.count))
        }
        user.typeText(config.username)
        user.typeText("\n")
        let password = app.secureTextFields["auth.password"]
        XCTAssertTrue(password.waitForExistence(timeout: 5))
        password.typeText(config.password)
        tap(app.buttons["auth.primary"])

        // Never opt in to storing the temporary password on the test phone.
        let later = button(["以后再说", "暂不", "不存储", "Not Now", "Don’t Save", "Don't Save"],
                           in: system.alerts.firstMatch)
        if later.waitForExistence(timeout: 3) {
            later.tap()
        }
        let messages = app.buttons["消息"].firstMatch
        if !messages.waitForExistence(timeout: 12) || !messages.isHittable {
            app.terminate()
            app.launch()
        }
        tap(messages,
            timeout: 18)
        XCTAssertTrue(room(config.directId).waitForExistence(timeout: 25))
        XCTAssertTrue(room(config.groupId).waitForExistence(timeout: 25))
        capture("01-authenticated-inbox")
    }

    private func room(_ id: String) -> XCUIElement {
        return app.cells["conversation." + id.lowercased()].firstMatch
    }

    private func message(_ text: String) -> XCUIElement {
        return app.tables.descendants(matching: .any).matching(NSPredicate(format: "label == %@",
                                                                           text)).firstMatch
    }

    private func verifyAutomaticRead(_ label: String) {
        let retry = app.buttons["chat.retryRead"]
        XCTAssertFalse(retry.waitForExistence(timeout: 2),
                       "Visible messages in \(label) required manual read retry")
        XCTAssertFalse(app.buttons["chat.retryConnection"].exists)
    }

    private func backToInbox() {
        let banner = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            .descendants(matching: .any)["NotificationShortLookView"].firstMatch
        let back = app.navigationBars.buttons.firstMatch
        let inbox = app.buttons["messages.searchEntry"]
        // 系统横幅可能遮住返回按钮。不点击通知，不更改用户的通知设置。
        XCTAssertTrue(banner.waitForNonExistence(timeout: 15))
        tap(back)
        if !inbox.waitForExistence(timeout: 4),
           back.exists,
           banner.waitForNonExistence(timeout: 15) {
            tap(back)
        }
        XCTAssertTrue(inbox.waitForExistence(timeout: 10))
    }

    private func exchange(
        _ id: String,
        label: String
    ) {
        tap(room(id))
        let input = app.textViews["chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        XCTAssertTrue(message("Ready" + label).waitForExistence(timeout: 35))
        verifyAutomaticRead(label)
        capture("ready-" + label)
        tap(input)
        input.typeText("Hello" + label)
        tap(app.buttons["chat.send"])
        XCTAssertTrue(message("EchoHello" + label).waitForExistence(timeout: 40))
        XCTAssertTrue(message("Hello" + label).exists)
        verifyAutomaticRead(label)
        capture("sent-and-received-" + label)
        backToInbox()
    }

    private func tapPickerItem(_ element: XCUIElement) {
        // Files 的图标布局把单元格中心留给文件名，点图标才能可靠进入目录。
        if element.frame.height > 100 {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5,
                                                               dy: 0.25)).tap()
        } else {
            element.tap()
        }
    }

    private func selectProbe(_ name: String) {
        // The picker can hide file extensions. Match only the dedicated fixture name.
        let stem = (name as NSString).deletingPathExtension
        let exact = NSCompoundPredicate(orPredicateWithSubpredicates: [name, stem].map { filename in
            return NSPredicate(format: "label == %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@",
                               filename,
                               filename + ",",
                               filename + "，",
                               filename + "\n")
        })
        let item = app.cells.matching(exact).firstMatch
        let title = app.staticTexts.matching(exact).firstMatch
        if !item.waitForExistence(timeout: 2), !title.exists {
            let browse = button(["浏览", "瀏覽", "Browse"],
                                in: app)
            let localNames = ["On My iPhone", "我的 iPhone", "我的iPhone", "在我的 iPhone 上"]
            let local = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label IN %@",
                                      localNames))
                .firstMatch
            if !local.exists, browse.waitForExistence(timeout: 4) {
                browse.tap()
            }
            if !local.waitForExistence(timeout: 2), browse.exists {
                browse.tap()
            }
            if local.waitForExistence(timeout: 3) {
                local.tap()
            }
            let folder = app.cells.containing(.staticText,
                                              identifier: "JobsIM").firstMatch
            if folder.waitForExistence(timeout: 3) {
                tapPickerItem(folder)
                if !item.waitForExistence(timeout: 2), !title.exists, folder.exists {
                    tapPickerItem(folder)
                }
            } else if app.staticTexts["JobsIM"].exists {
                app.staticTexts["JobsIM"].firstMatch.tap()
            }
        }
        if item.waitForExistence(timeout: 3) {
            tapPickerItem(item)
        } else {
            tap(title)
        }
        let open = button(["打开", "開啟", "Open"],
                          in: app.navigationBars.firstMatch)
        if open.waitForExistence(timeout: 1), open.isHittable {
            open.tap()
        }
    }

    private func sendFile(_ config: Fixture) {
        let name = ProcessInfo.processInfo.environment["JOBS_IM_PHONE_FILE_NAME"]
            ?? config.fileName
            ?? "JobsIMProbe.txt"
        XCTAssertTrue(name == (name as NSString).lastPathComponent && name.count > 8)
        tap(room(config.directId))
        tap(app.buttons["chat.composerTools"])
        let pages = app.scrollViews["chat.composer.toolPages"]
        XCTAssertTrue(pages.waitForExistence(timeout: 5))
        let file = app.buttons["chat.composer.tool.file"]
        // Voice and video call controls can push File onto the next page.
        if !file.exists || !file.isHittable {
            pages.swipeLeft()
        }
        tap(file)
        selectProbe(name)
        XCTAssertTrue(message("FileOK").waitForExistence(timeout: 45))
        verifyAutomaticRead("FileOK")
        capture("attachment-verified")
        backToInbox()
    }

    private func searchAndSignOut(_ config: Fixture) {
        tap(app.buttons["messages.searchEntry"])
        let search = app.textFields["messages.search.field"]
        tap(search)
        search.typeText("EchoHelloGroup")
        let hit = app.tables.cells.matching(NSPredicate(format: "label CONTAINS %@",
                                                        "EchoHelloGroup")).firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 15))
        capture("search")
        backToInbox()
        let personal = app.buttons["tab.personal"].firstMatch
        tap(personal.exists ? personal : app.buttons[config.username].firstMatch)
        let logout = app.buttons["personal.logout"]
        XCTAssertTrue(logout.waitForExistence(timeout: 10))
        for _ in 0..<3 where !logout.isHittable {
            app.tables.firstMatch.swipeUp()
        }
        tap(logout)
        tap(app.alerts["退出登录"].buttons["退出登录"])
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 18))
        XCTAssertFalse(app.buttons["auth.returnToApp"].exists)
        capture("signed-out")
    }

    private func verifyHistoryAfterRelaunch(_ config: Fixture) {
        app.terminate()
        app.launch()
        tap(app.buttons["消息"].firstMatch,
            timeout: 20)
        tap(room(config.groupId))
        XCTAssertTrue(message("EchoHelloGroup").waitForExistence(timeout: 25))
        verifyAutomaticRead("RestoredGroup")
        capture("restored-group")
        backToInbox()
        tap(room(config.directId))
        XCTAssertTrue(message("EchoHelloOne").waitForExistence(timeout: 25))
        XCTAssertTrue(message("FileOK").waitForExistence(timeout: 25))
        verifyAutomaticRead("RestoredOne")
        capture("restored-direct")
        backToInbox()
    }

    private func runEncryptedRoundTrip() throws {
        continueAfterFailure = false
        let config = try fixture()
        defer {
            app.terminate()
        }
        login(config)
        exchange(config.directId,
                 label: "One")
        exchange(config.groupId,
                 label: "Group")
        sendFile(config)
        verifyHistoryAfterRelaunch(config)
        searchAndSignOut(config)
    }

    // 结果包中明确区分模拟器与真机，避免把模拟器的文件选择行为算作真机证据。
    #if targetEnvironment(simulator)
        func testSimulatorEncryptedRoundTrip() throws {
            try runEncryptedRoundTrip()
        }
    #else
        func testEncryptedRoundTrip() throws {
            try runEncryptedRoundTrip()
        }
    #endif
}
