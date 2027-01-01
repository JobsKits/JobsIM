//
//  IMClient+History.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

extension IMClient {

    struct HistoryWindow {

        let firstID: String
        let firstDate: Date
        let lower: UInt64
        let upper: UInt64
    }

    private struct Page: Decodable {

        let items: [IMMessage]
        let cursor: String
    }

    func hasOlder(conversationID: String) -> Bool {
        return (windows[conversationID]?.lower ?? 0) > 0
    }

    // 分页边界按事件序号推进。旧消息若刚被撤回，仍将它的最新投影交给 UI 按 ID 覆盖。
    func history(
        conversationID: String,
        before: String? = nil
    ) async throws -> [IMMessage] {
        let current = try session()
        let room = try await conversation(conversationID)
        let existing = windows[conversationID]
        var end: UInt64?
        if let before {
            if let existing, before == existing.firstID {
                end = existing.lower
            } else if let created = anchors[conversationID]?[before], created > 0 {
                end = created - 1
            } else {
                throw IMClientError("INVALID_CURSOR")
            }
        }
        if end == 0 {
            return []
        }
        var found: [String: IMMessage] = [:]
        var upper = existing?.upper ?? 0
        var lower = existing?.lower ?? UInt64.max
        repeat {
            let limit = min(100,
                            end ?? 100)
            let first = (end ?? limit) - limit
            let query = [URLQueryItem(name: "limit",
                                      value: String(limit)),
                         URLQueryItem(name: "after",
                                      value: "\(current.restoreEpoch):\(first)"),
                         URLQueryItem(name: "tail",
                                      value: end == nil ? "true" : "false")]
            let data = try await request("conversations/\(conversationID)/messages",
                                         query: query)
            let page: Page = try decode(data)
            let cursor = page.cursor.split(separator: ":")
            guard cursor.count == 2,
                  cursor[0] == current.restoreEpoch,
                  let last = UInt64(cursor[1]),
                  last >= first,
                  end == nil || last <= (end ?? 0),
                  rooms[conversationID]?.membershipGeneration == room.membershipGeneration else {
                throw IMClientError("INVALID_CURSOR")
            }
            let pageStart = end == nil && last > limit ? last - limit : first
            lower = page.items.isEmpty ? 0 : min(lower,
                                                 pageStart)
            upper = max(upper,
                        last)
            for item in page.items {
                guard item.conversationID == conversationID else {
                    throw IMClientError("INVALID_RESPONSE")
                }
                if let prior = found[item.id],
                   (UInt64(prior.version) ?? 0) > (UInt64(item.version) ?? 0) {
                    continue
                }
                let opened = try await displayMessage(item)
                guard credentials?.familyId == current.familyId,
                      rooms[conversationID]?.membershipGeneration == room.membershipGeneration else {
                    throw IMClientError("AUTH_CONTEXT_CHANGED")
                }
                found[item.id] = opened
            }
            // 断网期间若积累超过一页事件，补齐断点，避免错过早先页面里的撤回。
            if before == nil, let existing, existing.upper < pageStart {
                end = pageStart
            } else {
                break
            }
        } while !Task.isCancelled
        try Task.checkCancellation()
        let values = found.values.sorted { left, right in
            if let a = UInt64(left.creationEpoch),
               let b = UInt64(right.creationEpoch),
               let x = UInt64(left.creationSequence),
               let y = UInt64(right.creationSequence),
               a != b || x != y {
                return (a, x) < (b, y)
            }
            return (left.createdAt, left.id) < (right.createdAt, right.id)
        }
        for item in values {
            if let sequence = UInt64(item.creationSequence), sequence > 0 {
                anchors[conversationID, default: [:]][item.id] = sequence
            }
            try reconcile(item)
        }
        if let first = values.first,
           existing == nil || first.createdAt <= (existing?.firstDate ?? first.createdAt) {
            windows[conversationID] = HistoryWindow(firstID: first.id,
                                                   firstDate: first.createdAt,
                                                   lower: lower,
                                                   upper: upper)
        } else if let existing {
            windows[conversationID] = HistoryWindow(firstID: existing.firstID,
                                                   firstDate: existing.firstDate,
                                                   lower: lower,
                                                   upper: upper)
        }
        if let latest = values.last {
            preview(latest)
        } else if before == nil {
            previews[conversationID] = nil
        }
        return values
    }
}
