//
//  JobsMobileDBStabilityTests.swift
//  JobsMobileDBStabilityTests
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import XCTest
import JobsMobileDBKit  // 异步数据库连接

final class JobsMobileDBStabilityTests: XCTestCase {

    @MainActor
    func testReplayAfterReopen() async throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: folder,
                                  withIntermediateDirectories: false)
        defer {
            try? files.removeItem(at: folder)
        }

        let file = folder.appendingPathComponent("outbox.db")
        let schema: [String: Any] = [
            "scope": "stability",
            "migrations": [["CREATE TABLE outbox(body TEXT NOT NULL)"]],
            "statements": [
                "save": ["sql": "INSERT INTO outbox VALUES(?)", "args": "t", "cols": ""],
                "list": ["sql": "SELECT body FROM outbox", "args": "", "cols": "t"]
            ]
        ]
        let message = "离线消息 📨"
        let write: [String: Any] = [
            "op": "write", "id": "send-1",
            "steps": [["stmt": "save", "values": [message], "changes": 1]]
        ]

        for replay in [false,
                       true] {
            let db = try await JobsMobileDB.open(file: file,
                                                 configuration: schema)
            do {
                let receipt = try await db.call(write)
                XCTAssertEqual(receipt["replay"] as? Bool ?? false,
                               replay)
                let result = try await db.call(["op": "read", "stmt": "list", "values": []])
                XCTAssertEqual(result["rows"] as? [[String]],
                               [[message]])
            } catch {
                await db.close()
                throw error
            }
            await db.close()
        }
    }

    func testInvalidDemoRequestReturnsError() throws {
        let reply = try XCTUnwrap("{}".withCString(jmdb_demo_run))
        defer {
            jmdb_demo_release(reply)
        }
        let data = Data(String(cString: reply).utf8)
        let response = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(response["ok"] as? Bool,
                       false)
    }
}
