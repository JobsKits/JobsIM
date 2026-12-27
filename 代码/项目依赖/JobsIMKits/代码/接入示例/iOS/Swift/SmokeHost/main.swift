//
//  main.swift
//  JobsIMKitsSwift SmokeHost
//
//  Created by Jobs on 2026年12月4日，星期五.
//

import UIKit
import JobsIMKitsSwift  // 即时通讯 Swift 接口

@MainActor
final class HarnessTransport: JobsIMSwiftMediaTransport {

    var ids: [String] = []
    var imageIDs: [String] = []
    var confirmOriginal = false
    var pending: CheckedContinuation<JobsIMSwiftMessage, any Error>?
    let picture = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+kq0cAAAAASUVORK5CYII=")!

    func loadMessages(conversationID: String) async throws -> [JobsIMSwiftMessage] {
        let initial = JobsIMSwiftMessage(id: "first",
                                         conversationID: conversationID,
                                         senderID: "peer",
                                         senderName: "Member fixture",
                                         text: "Authorized history")
        let foreign = JobsIMSwiftMessage(id: "hidden",
                                         conversationID: "another",
                                         senderID: "other",
                                         senderName: "Other",
                                         text: "Wrong conversation")
        guard conversationID == "group",
              ids.count == 3,
              let original = ids.last else {
            return [initial,
                    initial,
                    foreign]
        }
        let recovered = JobsIMSwiftMessage(id: "recover",
                                           conversationID: conversationID,
                                           clientMessageID: original,
                                           senderID: confirmOriginal ? "self" : "peer",
                                           senderName: "Visible sender",
                                           text: "Old conversation")
        return [initial,
                recovered,
                foreign]
    }
    func sendText(
        _ text: String,
        conversationID: String,
        clientMessageID: String
    ) async throws -> JobsIMSwiftMessage {
        ids.append(clientMessageID)
        if ids.count == 1 {
            throw NSError(domain: "Fixture",
                          code: 1)
        }
        if ids.count >= 3 {
            return try await withCheckedThrowingContinuation {
                pending = $0
            }
        }
        return JobsIMSwiftMessage(id: "accepted",
                                  conversationID: conversationID,
                                  clientMessageID: clientMessageID,
                                  senderID: "self",
                                  senderName: "Me",
                                  text: text)
    }
    func pickImage(from presenter: UIViewController) async throws -> Data? {
        picture
    }
    func sendImage(
        _ image: Data,
        conversationID: String,
        clientMessageID: String
    ) async throws -> JobsIMSwiftMessage {
        guard image == picture else {
            throw NSError(domain: "Fixture",
                          code: 2)
        }
        imageIDs.append(clientMessageID)
        return JobsIMSwiftMessage(id: "image",
                                  conversationID: conversationID,
                                  clientMessageID: clientMessageID,
                                  senderID: "self",
                                  senderName: "Me",
                                  text: "",
                                  imageData: image)
    }
}

@MainActor
final class TestApp: UIResponder,
                     UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        configurationForConnecting session: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Smoke",
                                                 sessionRole: session.role)
        configuration.delegateClass = TestScene.self
        return configuration
    }
}

@MainActor
final class TestScene: UIResponder,
                       UIWindowSceneDelegate {

    var window: UIWindow?
    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else {
            return
        }
        let group = JobsIMSwiftConversation(id: "group",
                                            title: "Group fixture",
                                            kind: .group,
                                            currentUserID: "self")
        let direct = JobsIMSwiftConversation(id: "direct",
                                             title: "Direct fixture",
                                             kind: .direct,
                                             currentUserID: "self")
        let transport = HarnessTransport()
        let window = UIWindow(windowScene: windowScene)
        let panel = JobsIMSwiftChatPanel.room(group,
                                              transport: transport) {
            $0 == .sendFailed ? "Original state unknown" : nil
        }!
        window.rootViewController = panel
        self.window = window
        window.makeKeyAndVisible()
        Task {
            let outcome = await exercise(panel,
                                         group: group,
                                         direct: direct,
                                         transport: transport)
            let path = FileManager.default.temporaryDirectory.appendingPathComponent("jobsim-kits-smoke.json")
            try? JSONSerialization.data(withJSONObject: outcome).write(to: path)
        }
    }
    func find<T: UIView>(
        _ type: T.Type,
        id: String,
        in parent: UIView
    ) -> T? {
        if parent.accessibilityIdentifier == id {
            return parent as? T
        }
        return parent.subviews.lazy.compactMap {
            self.find(type,
                      id: id,
                      in: $0)
        }.first
    }
    func waits(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<50 {
            if condition() {
                return true
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return false
    }
    func exercise(
        _ panel: JobsIMSwiftChatPanel,
        group: JobsIMSwiftConversation,
        direct: JobsIMSwiftConversation,
        transport: HarnessTransport
    ) async -> [String: Bool] {
        let table = find(UITableView.self,
                         id: "JobsIMKits.messages",
                         in: panel.view)!
        let status = find(UILabel.self,
                          id: "JobsIMKits.status",
                          in: panel.view)!
        let loaded = await waits {
            table.numberOfRows(inSection: 0) == 1
        }
        let row = panel.tableView(table,
                                  cellForRowAt: IndexPath(row: 0,
                                                          section: 0))
        let name = (row.contentConfiguration as? UIListContentConfiguration)?.secondaryText
        let other = JobsIMSwiftChatPanel.direct(direct,
                                                transport: transport)
        other?.loadViewIfNeeded()
        let directTable = other.flatMap {
            find(UITableView.self,
                 id: "JobsIMKits.messages",
                 in: $0.view)
        }
        let directLoaded = await waits {
            directTable?.numberOfRows(inSection: 0) == 1
        }
        let directRow = other.flatMap { controller in
            directTable.map {
                controller.tableView($0,
                                     cellForRowAt: IndexPath(row: 0,
                                                             section: 0))
            }
        }
        let directSenderHidden = (directRow?.contentConfiguration as? UIListContentConfiguration)?.secondaryText == nil
        panel.sendText("Original content")
        let failed = await waits {
            status.text == "Original state unknown" && table.numberOfRows(inSection: 0) == 2
        }
        panel.retry()
        let retried = await waits {
            transport.ids.count == 2 && status.isHidden && table.numberOfRows(inSection: 0) == 2
        }
        let stable = transport.ids.first == transport.ids.last
        let image = find(UIButton.self,
                         id: "JobsIMKits.addImage",
                         in: panel.view)!
        image.sendActions(for: .touchUpInside)
        let imageAccepted = await waits {
            transport.imageIDs.count == 1 && table.numberOfRows(inSection: 0) == 3
        }
        panel.sendText("Old conversation")
        let held = await waits {
            transport.pending != nil
        }
        panel.refresh()
        let visiblePeer = await waits {
            let entry = panel.tableView(table,
                                        cellForRowAt: IndexPath(row: 1,
                                                                section: 0)).contentConfiguration as? UIListContentConfiguration
            return entry?.text == "Old conversation" && table.numberOfRows(inSection: 0) == 3 && !status.isHidden
        }
        transport.confirmOriginal = true
        panel.refresh()
        let reconciled = await waits {
            table.numberOfRows(inSection: 0) == 2 && status.isHidden
        }
        transport.pending?.resume(throwing: NSError(domain: "Fixture",
                                                    code: 20))
        transport.pending = nil
        try? await Task.sleep(for: .milliseconds(100))
        let ignoredFailure = table.numberOfRows(inSection: 0) == 2 && status.isHidden
        panel.sendText("Unmount original")
        let unmountHeld = await waits {
            transport.pending != nil
        }
        panel.invalidate()
        transport.pending?.resume(returning: JobsIMSwiftMessage(id: "late",
                                                                conversationID: group.id,
                                                                clientMessageID: transport.ids.last,
                                                                senderID: "self",
                                                                senderName: "Me",
                                                                text: "Late"))
        transport.pending = nil
        try? await Task.sleep(for: .milliseconds(100))
        return [
            "directEntry": directLoaded && directSenderHidden,
            "groupEntryRejectsWrongKind": JobsIMSwiftChatPanel.room(direct,
                                                                    transport: transport) == nil && JobsIMSwiftChatPanel.direct(group,
                                                                                                                                transport: transport) == nil,
            "scopedDeduplicatedHistory": loaded,
            "groupSender": name == "Member fixture",
            "failureAndStableExplicitRetry": failed && retried && stable,
            "hostSelectedImageAndAcceptedMessage": imageAccepted,
            "historyRejectsOtherSenderWithSameID": held && visiblePeer,
            "historyConfirmsOwnOriginalAndIgnoresLateFailure": reconciled && ignoredFailure,
            "invalidateFencesLateResult": unmountHeld && table.numberOfRows(inSection: 0) == 0 && panel.title == nil && !status.isHidden
        ]
    }
}
UIApplicationMain(CommandLine.argc,
                  CommandLine.unsafeArgv,
                  nil,
                  NSStringFromClass(TestApp.self))
