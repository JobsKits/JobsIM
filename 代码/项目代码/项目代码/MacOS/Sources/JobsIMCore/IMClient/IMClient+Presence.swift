//
//  IMClient+Presence.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation

extension IMClient {

    private struct Presence: Decodable {

        let userId: String
        let online: Bool
    }

    func publishPresence(_ online: Bool) async throws {
        let body = try JSONEncoder.make().encode(["online": online])
        _ = try await request("me/presence",
                              body: body,
                              method: "PATCH")
    }

    func presence(for userIDs: [String]) async throws -> [String: Bool] {
        let ids = Set(userIDs.compactMap {
            UUID(uuidString: $0)?.uuidString.lowercased()
        }).sorted()
        var result: [String: Bool] = [:]
        for start in stride(from: 0,
                            to: ids.count,
                            by: 100) {
            try Task.checkCancellation()
            let batch = Array(ids[start..<min(start + 100, ids.count)])
            let body = try JSONEncoder.make().encode(["userIds": batch])
            let data = try await request("contacts/presence",
                                         body: body)
            let reply: List<Presence> = try decode(data)
            // 服务端不返回无权查看的联系人，不能把缺项渲染成离线。
            for item in reply.items where batch.contains(item.userId) {
                result[item.userId] = item.online
            }
        }
        return result
    }
}
