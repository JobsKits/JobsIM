//
//  IMConversationListState.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import Foundation
import JobsIMCore  // 即时通讯基础模型与协议

@MainActor
enum IMConversationListState {

    private static let collection = "conversation-list-view"

    static func states(in namespace: IMNamespace) -> [String: IMJSON] {
        let entries = (try? IMSession.shared.store.list(collection,
                                                        namespace: namespace)) ?? []
        return Dictionary(entries.map {
            ($0["id"].text, $0)
        },
                          uniquingKeysWith: { first, _ in
                              first
                          })
    }

    static func save(
        _ changes: [String: IMJSON],
        conversation: String,
        in namespace: IMNamespace
    ) throws {
        let session = IMSession.shared
        guard session.namespace == namespace else {
            throw IMSession.SessionError.noInstance
        }
        var state = states(in: namespace)[conversation]?.fields ?? ["id": .string(conversation)]
        state.merge(changes) { _, latest in
            latest
        }
        try session.store.save([.object(state)],
                               collection: collection,
                               namespace: namespace)
    }

    static func acceptedMessages(
        _ conversation: String,
        in namespace: IMNamespace,
        groupMembership: IMJSON? = nil
    ) -> [IMJSON] {
        let session = IMSession.shared
        guard session.namespace == namespace else {
            return []
        }
        let cutoff = IMChatHistoryCutoff.load(conversation,
                                              namespace: namespace)
        return session.cachedMessages(conversation,
                                      groupMembership: groupMembership).filter { message in
                                          let status = message["status"].text
                                          return (status.isEmpty || status == "accepted" || status == "demo")
                && message["deleted"] != .bool(true) && message["contentUnavailable"] != .bool(true)
                && cutoff.map {
                    IMChatHistoryCutoff.includes(message,
                                                 after: $0)
                } != false
                                      }
    }

    // 群目录只提供成员资格和群资料。预览即时读取，不把聊天正文写回目录缓存。
    static func groupDirectoryRow(_ group: IMJSON) -> IMJSON {
        let session = IMSession.shared
        let id = group["id"].text
        let namespace = session.namespace
        var row = group.setting("lastMessage",
                                .string(""))
            .setting("lastMessageType",
                     .null)
            .setting("lastMessageContactCard",
                     .null)
            .setting("groupPreviewTime",
                     .string(""))
        if let title = group.groupDisplayTitle {
            row = row.setting("title",
                              .string(title))
        }
        let view = session.personalStatesEnabled
            ? session.personalValue("conversation_view",
                                    conversation: id)
            : states(in: namespace)[id]?["fallbackView"]
        guard group["kind"].text == "group",
              group["state"].text != "dissolved",
              view?["hidden"] != .bool(true) else {
            return row
        }
        let visible = acceptedMessages(id,
                                       in: namespace,
                                       groupMembership: group["membershipGeneration"])
        guard let last = visible.max(by: { first, second in
            if let a = UInt64(first["creationEpoch"].text),
               let b = UInt64(second["creationEpoch"].text),
               let x = UInt64(first["creationSequence"].text),
               let y = UInt64(second["creationSequence"].text) {
                return (a, x) < (b, y)
            }
            return first["createdAt"].text < second["createdAt"].text
        }) else {
            return row
        }
        let kind = last["type"].text
        let text: String
        switch kind {
        /// 以本地化的附件类型作为会话摘要。
        case "image", "video", "audio", "file":
            text = "[" + IMStrings.text(kind) + "]"
        /// 显示转发聊天记录的摘要。
        case "forward":
            text = IMStrings.text("forwardChatHistory")
        /// 联系人名片使用专用摘要，其他消息读取正文。
        default:
            text = last["contactCard"] == .bool(true)
                ? "[" + IMStrings.text("contactCardPreview") + "]"
                : last["text"].text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !text.isEmpty else {
            return row
        }
        return row.setting("lastMessage",
                           .string(text))
            .setting("groupPreviewTime",
                     .string(last["createdAt"].text))
    }

    struct TabRoom {

        let generation: String
        let epoch: String
        let incoming: [String: IMJSON]
        let exactCount: Int?
        var readThrough: UInt64?
        var historyCursor: String?
        var readVersion: String?
        var sourceWatermark: String?

        var count: Int {
            exactCount ?? incoming.count
        }

        func visible(
            since marker: IMJSON,
            dismissedIDs: Set<String>
        ) -> Int {
            let unseen = incoming.filter {
                !dismissedIDs.contains($0.key)
            }
            if marker != .null,
               marker["generation"].text != generation {
                return count
            }
            guard marker != .null,
                  let baseline = Int(marker["count"].text),
                  baseline >= 0 else {
                return max(0,
                           count - (incoming.count - unseen.count))
            }
            let increase = exactCount.map {
                max(0,
                    $0 - baseline)
            } ?? 0
            guard let cursor = IMCursor(raw: marker["cursor"].text,
                                        expectedEpoch: epoch),
                  let sequence = UInt64(cursor.sequence) else {
                // Missing history evidence must not reclassify old IDs on a later download.
                return min(count,
                           max(increase,
                               count - baseline))
            }
            // A delayed history page can contain messages already included in the dismissed server count.
            let arrivals = unseen.values.filter {
                guard $0["creationEpoch"].text == epoch,
                      let created = UInt64($0["creationSequence"].text) else {
                    return false
                }
                return created > sequence
            }.count
            if let exactCount,
               let readThrough,
               readThrough >= sequence {
                return exactCount
            }
            return min(count,
                       max(arrivals,
                           increase))
        }
    }

    static func verifiedTabRead(
        _ read: IMJSON?,
        for conversation: IMJSON,
        in namespace: IMNamespace,
        cachedRead: IMJSON = .null
    ) -> IMJSON? {
        guard let read,
              (try? IMPersonalStateService.validateCurrent(read,
                                                           kind: "read",
                                                           conversation: conversation["id"].text,
                                                           namespace: namespace)) != nil,
              (try? IMPersonalStateService.requireObservedMembership(read,
                                                                     original: conversation["membershipGeneration"].text)) != nil else {
            return nil
        }
        if cachedRead["membershipGeneration"] == read["membershipGeneration"],
           let cachedVersion = UInt64(cachedRead["version"].text),
           let currentVersion = UInt64(read["version"].text),
           currentVersion < cachedVersion {
            return nil
        }
        return read
    }

    static func tabRooms(
        in namespace: IMNamespace,
        directReads: [String: IMJSON] = [:],
        tails: [String: String] = [:]
    ) -> [String: TabRoom] {
        let session = IMSession.shared
        guard session.namespace == namespace,
              !namespace.account.isEmpty,
              session.permitsCachedHistory(in: namespace)
        else {
            return [:]
        }
        let store = session.store
        let conversations = (try? store.list("conversations",
                                             namespace: namespace)) ?? []
        let local = states(in: namespace)
        let cutoffs = IMChatHistoryCutoff.forAccount(namespace)
        let authoritative = session.personalStatesEnabled
        let views = authoritative ? (try? store.list("self:conversation_view",
                                                     namespace: namespace)) ?? [] : []
        let reads = authoritative ? (try? store.list("self:read_state",
                                                     namespace: namespace)) ?? [] : []
        let observations = authoritative ? (try? store.list("self:read_observation",
                                                            namespace: namespace)) ?? [] : []
        let viewsByConversation = Dictionary(views.map {
            ($0["conversationId"].text, $0)
        },
                                             uniquingKeysWith: { first, _ in
                                                 first
                                             })
        let readsByConversation = Dictionary(reads.map {
            ($0["conversationId"].text, $0)
        },
                                             uniquingKeysWith: { first, _ in
                                                 first
                                             })
        let observationsByConversation = Dictionary(grouping: observations) {
            $0["conversationId"].text
        }
        return conversations.reduce(into: [String: TabRoom]()) { total, conversation in
            let id = conversation["id"].text
            let state = local[id] ?? .null
            let view = authoritative ? viewsByConversation[id] ?? .null : state["fallbackView"]
            guard !id.isEmpty,
                  conversation["kind"].text != "self",
                  conversation["readOnly"] != .bool(true),
                  view["hidden"] != .bool(true)
            else {
                return
            }
            let messages = (try? store.list("messages:" + id,
                                            namespace: namespace)) ?? []
            let unread = authoritative ? [] : ((try? store.list("unread:" + id,
                                                                namespace: namespace)) ?? [])
            let cachedRead = readsByConversation[id] ?? .null
            let direct = authoritative ? verifiedTabRead(directReads[id],
                                                         for: conversation,
                                                         in: namespace,
                                                         cachedRead: cachedRead) : nil
            let read = direct ?? cachedRead
            let observed = observationsByConversation[id] ?? []
            let ids = pendingIDs(messages,
                                 unread: unread,
                                 conversation: conversation,
                                 account: namespace.account,
                                 authoritative: authoritative,
                                 read: read,
                                 observations: observed,
                                 cutoff: cutoffs[id],
                                 explicitRead: state["readMarker"])
            let incoming = Dictionary(messages.filter {
                ids.contains($0["id"].text)
            }.map {
                ($0["id"].text, $0)
            },
                                      uniquingKeysWith: { first, _ in
                                          first
                                      })
            var exact = direct.flatMap {
                Int($0["unreadCount"].text)
            }
            if cutoffs[id] != nil {
                exact = exact.map {
                    min($0,
                        ids.count)
                }
            } else if state["readMarker"] != .null,
                      let count = exact {
                exact = min(count,
                            max(ids.count,
                                count - (Int(state["readCount"].text) ?? 0)))
            }
            total[id] = TabRoom(generation: conversation["membershipGeneration"].text,
                                epoch: namespace.restoreEpoch,
                                incoming: incoming,
                                exactCount: exact,
                                readThrough: direct?["readPoint"]["epoch"].text == namespace.restoreEpoch
                                    ? UInt64(read["readPoint"]["sequence"].text) : nil,
                                historyCursor: direct == nil ? nil : tails[id],
                                readVersion: direct?["version"].text,
                                sourceWatermark: direct?["countSourceWatermark"].text)
        }
    }

    static func readTabCounts(
        for rooms: [String: TabRoom],
        in namespace: IMNamespace
    ) async throws -> (reads: [String: IMJSON], tails: [String: String]) {
        let service = IMPersonalStateService()
        guard service.namespace == namespace else {
            throw CancellationError()
        }
        var reads = [String: IMJSON]()
        var tails = [String: String]()
        for (id, room) in rooms {
            try service.requireCurrent()
            do {
                let read = try await service.read("read",
                                                  conversation: id)
                guard (try? IMPersonalStateService.requireObservedMembership(read,
                                                                             original: room.generation)) != nil else {
                    continue
                }
                reads[id] = read
                // Only an unread count beyond known IDs needs independent conversation-order evidence.
                if let count = Int(read["unreadCount"].text),
                   count > room.incoming.count {
                    let tail = try await IMSession.shared.action("conversations/" + id + "/messages?tail=true&limit=1",
                                                                 method: "GET")
                    guard let cursor = IMCursor(raw: tail["cursor"].text,
                                                expectedEpoch: namespace.restoreEpoch) else {
                        continue
                    }
                    let checked = try await service.read("read",
                                                         conversation: id)
                    if checked == read {
                        tails[id] = cursor.raw
                    }
                    reads[id] = checked
                }
            } catch {
                try service.requireCurrent()
            }
        }
        try service.requireCurrent()
        return (reads, tails)
    }

    static func tabNotice(in namespace: IMNamespace) -> IMJSON {
        (try? IMSession.shared.store.list("message-tab-notices",
                                          namespace: namespace))?.first ?? .null
    }

    // 与 Tab 共用同一批来信的消除边界，手动标记只影响列表，重复标记会生成新代次。
    struct ListDismissal: Equatable {

        var incoming = [String: Int]()
        var manual = [String: IMJSON]()
        var messages = Set<String>()

        func applying(
            to item: IMJSON,
            view: IMJSON,
            unread: IMJSON
        ) -> IMJSON {
            let id = item["id"].text
            let suppressed = view["manualUnread"] == .bool(true)
                && manual[id]?.text == view["manualUnreadGeneration"].text
            let personal = suppressed ? view.setting("manualUnread",
                                                     .bool(false)) : view
            let count = incoming[id].map {
                IMJSON.number(Decimal($0))
            }
                ?? (suppressed && unread == .string("•") ? .number(0) : unread)
            return item.setting("personalView",
                                personal)
                .setting("unreadCount",
                         count)
        }
    }

    // Only the remaining dismissal is durable. A fresh direct result is always required to display a server total.
    static func reconciledNotice(
        _ notice: IMJSON,
        rooms: [String: TabRoom]
    ) -> IMJSON {
        var markers = notice["rooms"].fields
        for (id, room) in rooms {
            guard let count = room.exactCount,
                  var marker = markers[id],
                  marker["generation"].text == room.generation,
                  let previous = Int(marker["count"].text) else {
                continue
            }
            if let previousWatermark = UInt64(marker["watermark"].text),
               (room.sourceWatermark.flatMap(UInt64.init) ?? 0) < previousWatermark {
                continue
            }
            if let previousVersion = UInt64(marker["version"].text),
               (room.readVersion.flatMap(UInt64.init) ?? 0) < previousVersion {
                continue
            }
            if marker["cursor"] == .null,
               let cursor = room.historyCursor,
               marker["sourceCount"].text == String(count),
               let version = room.readVersion,
               marker["version"].text == version,
               let watermark = room.sourceWatermark,
               marker["watermark"].text == watermark {
                // A later refresh can complete the original boundary only while both sources are identical.
                marker = marker.setting("cursor",
                                        .string(cursor))
            }
            let sequence = IMCursor(raw: marker["cursor"].text,
                                    expectedEpoch: room.epoch).flatMap {
                                        UInt64($0.sequence)
                                    }
            let readPastMarker = sequence.map {
                $0 <= (room.readThrough ?? 0)
            } ?? false
            let remaining = readPastMarker ? 0 : min(previous,
                                                     count)
            markers[id] = marker.setting("count",
                                         .string(String(remaining)))
        }
        return markers == notice["rooms"].fields ? notice : notice.setting("rooms",
                                                                           .object(markers))
    }

    static func dismissTabRooms(
        _ rooms: [String: TabRoom],
        in namespace: IMNamespace
    ) throws {
        let session = IMSession.shared
        guard session.namespace == namespace else {
            throw CancellationError()
        }
        let previous = tabNotice(in: namespace)
        var markers = previous["rooms"].fields
        let previousIDs = Set(previous["messages"].list.map(\.text))
        let ids = Set(rooms.values.flatMap {
            $0.incoming.keys
        })
        var listRooms = [String: IMJSON]()
        var manual = [String: IMJSON]()
        let views: [IMJSON]
        if session.personalStatesEnabled {
            views = try session.store.list("self:conversation_view",
                                           namespace: namespace)
        } else {
            views = states(in: namespace).map { id, state in
                return state["fallbackView"].setting("conversationId",
                                                     .string(id))
            }
        }
        for view in views where view["manualUnread"] == .bool(true) {
            manual[view["conversationId"].text] = .string(view["manualUnreadGeneration"].text)
        }
        for (id, room) in rooms {
            let old = markers[id] ?? .null
            if room.count > 0 || previous["listRooms"][id] == .string(room.generation) {
                listRooms[id] = .string(room.generation)
            }
            if room.exactCount != nil,
               room.count > room.incoming.count {
                markers[id] = .object(["count": .string(String(room.count)),
                                       "sourceCount": .string(String(room.count)),
                                       "generation": .string(room.generation),
                                       "cursor": room.historyCursor.map(IMJSON.string) ?? .null,
                                       "version": room.readVersion.map(IMJSON.string) ?? .null,
                                       "watermark": room.sourceWatermark.map(IMJSON.string) ?? .null])
            } else if room.exactCount == nil,
                      old["generation"].text == room.generation,
                      let baseline = Int(old["count"].text),
                      baseline >= 0 {
                let additional = room.visible(since: old,
                                              dismissedIDs: previousIDs)
                markers[id] = old.setting("count",
                                          .string(String(baseline + min(additional,
                                                                        Int.max - baseline))))
            } else {
                markers.removeValue(forKey: id)
            }
        }
        try session.store.save([.object(["id": .string("dismissed"),
                                         "rooms": .object(markers),
                                         "listRooms": .object(listRooms),
                                         "manual": .object(manual),
                                         "messages": .array(ids.sorted().map(IMJSON.string))])],
                               collection: "message-tab-notices",
                               namespace: namespace)
    }

    static func countPendingIncoming(
        _ messages: [IMJSON],
        unread: [IMJSON],
        conversation: IMJSON,
        account: String,
        authoritative: Bool,
        read: IMJSON,
        observations: [IMJSON],
        cutoff: IMJSON?,
        explicitRead: IMJSON
    ) -> Int {
        pendingIDs(messages,
                   unread: unread,
                   conversation: conversation,
                   account: account,
                   authoritative: authoritative,
                   read: read,
                   observations: observations,
                   cutoff: cutoff,
                   explicitRead: explicitRead).count
    }

    private static func pendingIDs(
        _ messages: [IMJSON],
        unread: [IMJSON],
        conversation: IMJSON,
        account: String,
        authoritative: Bool,
        read: IMJSON,
        observations: [IMJSON],
        cutoff: IMJSON?,
        explicitRead: IMJSON
    ) -> Set<String> {
        let generation = conversation["membershipGeneration"]
        let point = read["membershipGeneration"] == generation && read["writable"] == .bool(true)
            ? read["readPoint"] : .null
        let observed = Set(observations.filter {
            $0["membershipGeneration"] == generation && $0["currentlyApplicable"] == .bool(true)
                && $0["eligibleAtObservation"] == .bool(true)
        }.map {
            $0["messageId"].text
        })
        let unreadIDs = Set(unread.map {
            $0["id"].text
        })
        return messages.reduce(into: Set<String>()) { total, message in
            let id = message["id"].text
            let sender = message["senderId"].text
            let status = message["status"].text
            guard !id.isEmpty,
                  !sender.isEmpty,
                  sender != account,
                  status.isEmpty || status == "accepted" || status == "demo",
                  message["deleted"] != .bool(true),
                  message["contentUnavailable"] != .bool(true),
                  cutoff.map({
                      IMChatHistoryCutoff.includes(message,
                                                   after: $0)
                  }) != false,
                  explicitRead == .null || IMChatHistoryCutoff.includes(message,
                                                                        after: explicitRead)
            else {
                return
            }
            if authoritative {
                guard !observed.contains(id),
                      let epoch = UInt64(message["creationEpoch"].text),
                      epoch > 0,
                      let sequence = UInt64(message["creationSequence"].text),
                      sequence > 0
                else {
                    return
                }
                let readEpoch = UInt64(point["epoch"].text) ?? 0
                let readSequence = UInt64(point["sequence"].text) ?? 0
                if epoch > readEpoch || epoch == readEpoch && sequence > readSequence {
                    total.insert(id)
                }
            } else if unreadIDs.contains(id) {
                total.insert(id)
            }
        }
    }

    static func countAfterExplicitRead(
        _ item: IMJSON,
        state: IMJSON,
        in namespace: IMNamespace
    ) -> IMJSON {
        guard state["readMarker"] != .null else {
            return item["unreadCount"]
        }
        let count = IMConversationCell.unreadCount(item.setting("personalView",
                                                                .null))
        let known = acceptedMessages(item["id"].text,
                                     in: namespace).filter {
                                         $0["senderId"].text != namespace.account
                && IMChatHistoryCutoff.includes($0,
                                                after: state["readMarker"])
                                     }.count
        let afterCount = max(0,
                             count - (Int(state["readCount"].text) ?? 0))
        return .number(Decimal(min(count,
                                   max(known,
                                       afterCount))))
    }

    static func readChanges(
        for item: IMJSON,
        in namespace: IMNamespace
    ) -> [String: IMJSON] {
        let messages = acceptedMessages(item["id"].text,
                                        in: namespace)
        let newest = messages.last ?? .null
        let marker = IMJSON.object([
            "creationEpoch": newest["creationEpoch"],
            "creationSequence": newest["creationSequence"],
            "createdAt": newest["createdAt"].text.isEmpty
                ? .string(ISO8601DateFormatter().string(from: Date())) : newest["createdAt"],
        ])
        return [
            "readMarker": marker,
            "readCount": .number(Decimal(IMConversationCell.unreadCount(item.setting("personalView",
                                                                                     .null)))),
        ]
    }
}
