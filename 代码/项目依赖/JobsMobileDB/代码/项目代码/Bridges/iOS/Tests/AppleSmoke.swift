//
//  AppleSmoke.swift
//  JobsMobileDB
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import SQLite3
import Foundation

@main
struct AppleSmoke {

    @MainActor
    static func checkSubmitSnapshot(
        file: URL,
        config: [String: Any]
    ) async {
        let (lease, _) = await JMDBConnection.open(file,
                                                   configuration: config)
        guard let lease else {
            fatalError("Missing lease")
        }
        let body = NSMutableString(string: "before")
        let values = NSMutableArray(array: [["i": "1"],
                                            body])
        let steps = NSMutableArray(array: [["stmt": "put", "values": values, "changes": 1] as [String: Any]])
        let saved: Bool = await withCheckedContinuation { continuation in
            lease.submit(["op": "write", "id": "snapshot", "steps": steps]) { response in
                continuation.resume(returning: response["ok"] as? Bool == true)
            }
            body.setString("after")
            values.removeAllObjects()
            steps.removeAllObjects()
        }
        precondition(saved)
        let result = await lease.submit(["op": "read", "stmt": "get", "values": [["i": "2"]]])
        let rows = result["rows"] as? [[Any]]
        precondition(rows?.first?.last as? String == "before")
        let invalid = await lease.submit(["op": "read", "stmt": "get", "values": [Data()]])
        precondition(invalid["error"] as? String == "invalid")
        await lease.close()
    }

    @MainActor
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root,
                                                withIntermediateDirectories: false)
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let file = root.appendingPathComponent("mobile.db")
        let config: [String: Any] = [
            "scope": "ios/A",
            "migrations": [["CREATE TABLE sample(id INTEGER PRIMARY KEY, body TEXT NOT NULL)"]],
            "statements": [
                "put": ["sql": "INSERT INTO sample VALUES(?,?)", "args": "it", "cols": ""],
                "get": ["sql": "SELECT id,body FROM sample WHERE id<? ORDER BY id DESC", "args": "i", "cols": "it"]
            ]
        ]
        let first = try await JobsMobileDB.open(file: file,
                                                configuration: config)
        let base = Int64(9007199254740993)
        let steps: [[String: Any]] = (1...101).map { index in
            return ["stmt": "put", "values": [["i": String(base + Int64(index))],
                                              "内容🍎\0\(index)"], "changes": 1]
        }
        do {
            _ = try await first.call(["op": "write", "id": "bad", "steps": steps + [steps[0]]])
            fatalError("Expected rollback")
        } catch let error as JobsMobileDB.Failure {
            precondition(error.code == "constraint")
        }
        let save: [String: Any] = ["op": "write", "id": "first", "steps": steps]
        let wrote = try await first.call(save)
        precondition(wrote["replay"] as? Bool == false)
        await first.close()
        let db = try await JobsMobileDB.open(file: file,
                                             configuration: config)
        let receipt = try await db.call(["op": "resolve", "id": "first"])
        precondition(receipt["found"] as? Bool == true)
        let retry = try await db.call(save)
        precondition(retry["replay"] as? Bool == true)
        var index = 102
        for count in [50,
                      50,
                      1] {
            let page = try await db.call(["op": "read", "stmt": "get", "values": [["i": String(base + Int64(index))]]])
            let rows = page["rows"] as? [[Any]] ?? []
            precondition(rows.count == count)
            for row in rows {
                index -= 1
                precondition((row.first as? [String: String])?["i"] == String(base + Int64(index)))
                precondition(row.last as? String == "内容🍎\0\(index)")
            }
        }
        await db.close()
        await checkSubmitSnapshot(file: root.appendingPathComponent("snapshot.db"),
                                  config: config)
        print("PASS Swift → Objective-C → ABI 1, 101 rows, replay, rollback, mutable snapshot, engine",
              db.capabilities["engine"] ?? "",
              "system",
              String(cString: sqlite3_libversion()))
    }
}
