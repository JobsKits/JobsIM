//
//  IMMobileDBProbe.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#if DEBUG
import Foundation
import JobsMobileDBKit  // 隔离的临时数据库验证

@MainActor
enum IMMobileDBProbe {

    // 没有调用方指定的路径、账号或消息入口，无法改写现有会话库。
    static func checkPersistence() async throws -> Bool {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: folder,
                                  withIntermediateDirectories: false)
        defer {
            try? files.removeItem(at: folder)
        }
        let file = folder.appendingPathComponent("probe.db")
        let configuration: [String: Any] = [
            "scope": "JobsIM/probe",
            "migrations": [["CREATE TABLE sample(body TEXT NOT NULL)"]],
            "statements": [
                "put": ["sql": "INSERT INTO sample VALUES(?)", "args": "t", "cols": ""],
                "read": ["sql": "SELECT body FROM sample", "args": "", "cols": "t"]
            ]
        ]
        let message = "sample-🍎"
        let write: [String: Any] = [
            "op": "write", "id": "offline",
            "steps": [["stmt": "put", "values": [message], "changes": 1]]
        ]
        let first = try await JobsMobileDB.open(file: file,
                                                configuration: configuration)
        do {
            _ = try await first.call(write)
        } catch {
            await first.close()
            throw error
        }
        await first.close()

        let reopened = try await JobsMobileDB.open(file: file,
                                                   configuration: configuration)
        do {
            let repeated = try await reopened.call(write)
            let result = try await reopened.call(["op": "read", "stmt": "read", "values": []])
            await reopened.close()
            return repeated["replay"] as? Bool == true && result["rows"] as? [[String]] == [[message]]
        } catch {
            await reopened.close()
            throw error
        }
    }
}
#endif
