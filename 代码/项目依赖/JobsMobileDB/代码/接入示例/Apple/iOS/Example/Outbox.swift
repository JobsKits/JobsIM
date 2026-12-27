//
//  Outbox.swift
//  JobsMobileDBExample
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import Foundation
import JobsMobileDBKit  // 异步数据库连接

@MainActor
enum Outbox {

    // 这份样例仅保留最近一条消息。操作回执分别按写入和确认的 ID 去重。
    private static let configuration: [String: Any] = [
        "scope": "example",
        "migrations": [["CREATE TABLE outbox(slot INTEGER PRIMARY KEY, token TEXT, state TEXT)"]],
        "statements": [
            "send": ["sql": "INSERT OR REPLACE INTO outbox VALUES(1,?,'pending')", "args": "t", "cols": ""],
            "ack": ["sql": "UPDATE outbox SET state='sent' WHERE token=? AND state='pending'", "args": "t", "cols": ""],
            "current": ["sql": "SELECT token,state FROM outbox WHERE slot=1", "args": "", "cols": "tt"]
        ]
    ]

    private static func file() throws -> URL {
        let directory = try FileManager.default.url(for: .applicationSupportDirectory,
                                                    in: .userDomainMask,
                                                    appropriateFor: nil,
                                                    create: true)
        return directory.appendingPathComponent("example.db")
    }

    static func write(
        _ statement: String,
        token: String
    ) async throws {
        let connection = try await JobsMobileDB.open(file: file(),
                                                     configuration: configuration)
        let request: [String: Any] = [
            "op": "write", "id": statement + token,
            "steps": [["stmt": statement, "values": [token], "changes": 1]]
        ]
        do {
            _ = try await connection.call(request)
            if statement == "ack" {
                let duplicate = try await connection.call(request)
                guard duplicate["replay"] as? Bool == true else {
                    throw CocoaError(.fileWriteUnknown)
                }
            }
        } catch {
            await connection.close()
            throw error
        }
        await connection.close()
    }

    static func read() async throws -> (token: String, pending: Bool)? {
        let reply = await ReceiptReader.read(try file(),
                                             configuration: configuration)
        guard let rows = reply["rows"] as? [[String]] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard let row = rows.first else {
            return nil
        }
        guard row.count == 2,
              ["pending",
               "sent"].contains(row[1]) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return (row[0], row[1] == "pending")
    }
}
