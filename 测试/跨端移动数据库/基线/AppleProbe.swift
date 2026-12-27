//
//  AppleProbe.swift
//  JobsIMStorageReplay
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import Foundation
import GRDB  // 使用现有 GRDB 驱动复测队列与连接池

@main
enum AppleProbe {

    static let query = "SELECT body FROM records WHERE namespace=? AND collection=? ORDER BY "
    static let page = query + "ordering DESC,id DESC LIMIT 50"
    static let old = query + "ordering,id"

    static func now() -> Double {
        return Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000
    }

    static func open(
        _ path: String,
        concurrent: Bool
    ) throws -> any DatabaseWriter {
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: """
                PRAGMA journal_mode=WAL;
                PRAGMA synchronous=FULL;
                PRAGMA foreign_keys=ON;
                PRAGMA secure_delete=ON;
                PRAGMA busy_timeout=5000;
                PRAGMA fullfsync=ON;
                PRAGMA checkpoint_fullfsync=ON;
                """)
            let mode = try String.fetchOne(db,
                                           sql: "PRAGMA journal_mode")
            let sync = try Int.fetchOne(db,
                                        sql: "PRAGMA synchronous")
            precondition(mode == "wal" && sync == 2)
        }
        if concurrent {
            return try DatabasePool(path: path,
                                    configuration: config)
        }
        return try DatabaseQueue(path: path,
                                 configuration: config)
    }

    static func read(
        _ store: any DatabaseWriter,
        query: String,
        requested: Double
    ) throws -> [String: Double] {
        return try store.read { db in
            let begin = now()
            let rows = try Row.fetchAll(db,
                                        sql: query,
                                        arguments: ["a",
                                                    "hot"])
            let fetched = now()
            let values = try rows.map { row in
                return try JSONDecoder.make()
                    .decode(IMJSON.self,
                            from: row["body"] as Data)
            }
            let end = now()
            let recent = query == old ? Array(values.suffix(50).reversed()) : values
            precondition(recent.count == 50)
            let includesSend = recent.first?["id"].text == "m100010011"
            var number = 9998
            for (index, value) in recent.enumerated() {
                precondition(value["namespace"].text == "a" && value["conversationId"].text == "hot")
                precondition(value["text"].text.hasPrefix("a"))
                if index == 0 && includesSend {
                    continue
                }
                precondition(value["id"].text == "m\(100000000 + number)")
                number -= 1
                if number % 5 == 0 {
                    number -= 1
                }
            }
            return ["rows": Double(rows.count), "query_ms": fetched - begin,
                    "decode_ms": end - fetched, "read_queue_ms": begin - requested,
                    "ready_ms": end - requested, "page_includes_send": includesSend ? 1 : 0]
        }
    }

    static func pull(
        _ db: Database,
        first: Int,
        last: Int
    ) throws {
        try db.execute(sql: "INSERT OR IGNORE INTO records SELECT * FROM staging WHERE rowid BETWEEN ? AND ?",
                       arguments: [first,
                                   last])
        try db.execute(sql: "UPDATE progress SET position=? WHERE namespace='a'",
                       arguments: [last])
    }

    static func run(
        _ path: String,
        mode: String,
        round: Int
    ) async throws -> Data {
        let split = mode == "split"
        let store = try open(path,
                             concurrent: split)
        let query = mode == "original" ? old : page
        let limit = split ? 64 : 1045
        let plan = try await store.write { db in
            let marker = try Int.fetchOne(db,
                                          sql: "PRAGMA application_id")
            precondition(marker == 1246585430)
            if mode != "original" {
                try db.execute(sql: "CREATE INDEX recent ON records(namespace,collection,ordering,id)")
            }
            let steps = try Row.fetchAll(db,
                                         sql: "EXPLAIN QUERY PLAN " + query,
                                         arguments: ["a",
                                                     "hot"])
            return steps.map { row in
                return row["detail"] as String
            }
        }
        let (start, pending) = try await store.write { db in
            try pull(db,
                     first: 1,
                     last: 32)
            let requested = now()
            let work: Task<[String: Double], Error>? = split ? Task.detached {
                return try read(store,
                                query: query,
                                requested: requested)
            } : nil
            try pull(db,
                     first: 33,
                     last: limit)
            return (requested, work)
        }
        var metrics = split ? [:] : try read(store,
                                             query: query,
                                             requested: start)
        let queued = now()
        let commit = try await store.write { db in
            try db.execute(sql: "INSERT INTO records SELECT * FROM staging WHERE rowid=1046")
            try db.execute(sql: "INSERT INTO outbox SELECT namespace,id,body FROM staging WHERE rowid=1046")
            return now()
        }
        let saved = now()
        for first in stride(from: limit + 1,
                            through: 1045,
                            by: limit) {
            try await store.write { db in
                try pull(db,
                         first: first,
                         last: min(1045,
                                   first + limit - 1))
            }
        }
        if let pending {
            metrics = try await pending.value
        }
        try store.close()
        let reopened = try open(path,
                                concurrent: false)
        let version = try await reopened.read { db in
            let count = try Int.fetchOne(db,
                                         sql: "SELECT count(*) FROM records WHERE namespace='a'")
            let progress = try Int.fetchOne(db,
                                            sql: "SELECT position FROM progress")
            let ids = try String.fetchAll(db,
                                          sql: "SELECT id FROM outbox")
            precondition(count == 11024 && progress == 1045 && ids == ["m100010011"])
            return try String.fetchOne(db,
                                       sql: "SELECT sqlite_version() || ' ' || sqlite_source_id()")
        }
        let latest = try read(reopened,
                              query: page,
                              requested: now())
        precondition(latest["page_includes_send"] == 1)
        try reopened.close()
        var result: [String: Any] = metrics
        result["mode"] = mode
        result["round"] = round
        result["send_queue_ms"] = queued - start
        result["commit_ms"] = saved - commit
        result["send_ms"] = saved - start
        result["engine"] = version
        result["plan"] = plan
        result["verified"] = true
        return try JSONSerialization.data(withJSONObject: result,
                                          options: [.sortedKeys])
    }

    static func main() async throws {
        let seed = CommandLine.arguments[1]
        let modes = ["original",
                     "page",
                     "split"]
        for round in 0 ..< 3 {
            for step in 0 ..< 3 {
                let path = NSTemporaryDirectory() + "/JobsIM-" + UUID().uuidString + ".db"
                try FileManager.default.copyItem(atPath: seed,
                                                 toPath: path)
                let sample = try await run(path,
                                           mode: modes[(step + round) % 3],
                                           round: round + 1)
                print(String(decoding: sample,
                             as: UTF8.self))
                try FileManager.default.removeItem(atPath: path)
            }
        }
    }
}
