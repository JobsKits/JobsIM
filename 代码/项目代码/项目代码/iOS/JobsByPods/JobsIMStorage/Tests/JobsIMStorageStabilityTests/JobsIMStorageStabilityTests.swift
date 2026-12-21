//
//  JobsIMStorageStabilityTests.swift
//  JobsIMStorageStabilityTests
//
//  Created by Jobs on 2026年12月17日，星期四.
//

import XCTest
import Foundation
import JobsIMCore     // 消息与账号命名空间
import JobsIMStorage  // 本地待发队列

final class JobsIMStorageStabilityTests: XCTestCase {

    func testOutboxReplayAfterReopenPreservesOriginalMessage() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: folder,
                                  withIntermediateDirectories: false)
        addTeardownBlock {
            try FileManager.default.removeItem(at: folder)
        }

        let path = folder.appendingPathComponent("outbox.sqlite").path
        let account = IMNamespace(profile: "stability",
                                  account: "sender",
                                  demo: false)
        let message = IMJSON.object([
            "clientMsgId": .string("send-1"),
            "sendAdmission": .string("original"),
            "text": .string("离线消息")
        ])
        do {
            let store = try IMLocalStore(path: path)
            try store.enqueue(message,
                              conversation: "chat",
                              namespace: account)
        }

        let reopened = try IMLocalStore(path: path)
        XCTAssertEqual(try reopened.pending(namespace: account),
                       [message])
        try reopened.enqueue(message,
                             conversation: "chat",
                             namespace: account)
        let changed = message.setting("text",
                                      .string("另一条消息"))
        XCTAssertThrowsError(try reopened.enqueue(changed,
                                                  conversation: "chat",
                                                  namespace: account)) { error in
            XCTAssertEqual(error as? IMLocalStore.StoreError,
                           .conflictingIdentity)
        }
        XCTAssertEqual(try reopened.pending(namespace: account),
                       [message])
    }
}
