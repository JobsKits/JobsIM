//
//  IMDesktopTests.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

@main
@MainActor
struct IMDesktopTests {

    private struct Failed: Error {

        let step: String
    }

    static func main() async {
        do {
            let env = ProcessInfo.processInfo.environment
            guard let origin = env["JOBS_IM_TEST_ORIGIN"],
                  let url = URLComponents(string: origin),
                  url.scheme == "https", url.host == "127.0.0.1",
                  let port = url.port, port > 1024,
                  let ca = env["JOBS_IM_TEST_CA"] else {
                throw Failed(step: "仅允许显式指定的独立 HTTPS 回环实例和测试证书")
            }
            var profile = ServerProfile(origin: origin)
            try profile.importFile(URL(fileURLWithPath: ca))
            try await exercise(profile)
            print("桌面会话测试通过")
        } catch let error as Failed {
            print("失败项目 \(error.step)")
            exit(1)
        } catch let error as IMClientError {
            print("失败 \(error.status) \(error.code)")
            exit(1)
        } catch {
            print("桌面测试失败，未打印账号、地址或凭据")
            exit(1)
        }
    }

    private static func login(_ profile: ServerProfile) async throws -> ChatSession {
        let client = try await profile.connect()
        let user = try await client.authenticate(username: "desk_" + IMClient.nonce().prefix(8),
                                                 password: UUID().uuidString,
                                                 register: true)
        return ChatSession(client: client,
                           user: user)
    }

    private static func exercise(_ profile: ServerProfile) async throws {
        let owner = try await login(profile)
        let peer = try await login(profile)
        owner.setForeground(true)
        try await waitForPresence(owner,
                                  online: true)
        guard try await peer.client.presence(for: [owner.user.id]).isEmpty else {
            throw Failed(step: "非好友在线状态不可见")
        }
        try await owner.client.requestContact(userID: peer.user.id)
        await peer.refreshContacts()
        guard let invite = peer.requests.first(where: { $0.user.id == owner.user.id }) else {
            throw Failed(step: "新好友申请")
        }
        try await peer.client.respond(requestID: invite.id,
                                      accept: true)
        let room = try await owner.client.direct(userID: peer.user.id)
        let saved = try await owner.client.direct(userID: owner.user.id)
        owner.open(saved)
        owner.drafts[saved.id] = "本地草稿"
        owner.open(room)
        await owner.sync()
        guard owner.contacts.contains(where: { $0.id == peer.user.id }),
              owner.currentRoom?.id == room.id, owner.currentRoom?.canSend == true,
              owner.presence[peer.user.id] == false else {
            throw Failed(step: "联系人和私聊可发送权限")
        }
        peer.setForeground(true)
        try await waitForPresence(peer,
                                  online: true)
        await owner.refreshContacts()
        guard owner.presence[peer.user.id] == true else {
            throw Failed(step: "好友上线")
        }
        peer.setForeground(false)
        try await waitForPresence(peer,
                                  online: false)
        guard peer.presence.isEmpty else {
            throw Failed(step: "退到后台清理在线状态")
        }
        peer.setForeground(true)
        peer.setForeground(false)
        peer.setForeground(true)
        try await waitForPresence(peer,
                                  online: true)
        print("已验证前台上线、后台释放、快速切换和好友可见范围")
        owner.drafts[room.id] = String(repeating: "测",
                                       count: 5500)
        owner.enqueue(roomID: room.id)
        guard owner.outbox.isEmpty, owner.drafts[room.id] != nil else {
            throw Failed(step: "超限时保留草稿")
        }
        owner.drafts[room.id] = "隔离消息 👋"
        owner.enqueue(roomID: room.id)
        guard let original = owner.outbox.first else {
            throw Failed(step: "发送入队")
        }
        owner.deliver(original)
        owner.selection = saved.id
        for _ in 0..<100 where !owner.outbox.isEmpty {
            try await Task.sleep(for: .milliseconds(100))
        }
        guard owner.outbox.isEmpty,
              owner.drafts[room.id] == nil,
              owner.drafts[saved.id] == "本地草稿",
              owner.messages[saved.id]?.isEmpty != false else {
            throw Failed(step: "切换会话时的草稿和回包隔离")
        }
        owner.selection = room.id
        await owner.sync()
        await peer.sync()
        guard let item = owner.messages[room.id]?.first,
              item.clientID == original.id, item.text == "隔离消息 👋",
              owner.messages[room.id]?.count == 1,
              peer.messages[room.id]?.first?.id == item.id else {
            throw Failed(step: "轮询合并与收发去重")
        }
        print("已验证证书、好友申请、会话切换、超长输入保护、发送去重和收件")
        await owner.recall(item)
        await peer.sync()
        guard owner.messages[room.id]?.first?.recalled == true,
              peer.messages[room.id]?.first?.recalled == true,
              peer.messages[room.id]?.first?.text.isEmpty == true else {
            throw Failed(step: "撤回后的双端投影")
        }
        try await exerciseContacts(owner: owner,
                                   peer: peer)
        let first = await owner.signOut()
        let second = await peer.signOut()
        guard first == nil, second == nil,
              owner.messages.isEmpty, owner.drafts.isEmpty, owner.outbox.isEmpty,
              owner.rooms.isEmpty, owner.contacts.isEmpty, owner.selection == nil else {
            throw Failed(step: "退出时清空会话")
        }
        print("已验证撤回与退出清理")
    }

    private static func waitForPresence(
        _ session: ChatSession,
        online: Bool
    ) async throws {
        for _ in 0..<50 {
            let status = try await session.client.presence(for: [session.user.id])
            if status[session.user.id] == online {
                return
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw Failed(step: "前后台在线租约")
    }

    private static func exerciseContacts(
        owner: ChatSession,
        peer: ChatSession
    ) async throws {
        let target = peer.user.id
        let scope = try await owner.client.loginScope()
        let key = scope.contactStarsKey(userID: owner.user.id)
        defer {
            UserDefaults.standard.removeObject(forKey: key)
        }
        owner.setStarred(true,
                         userID: target)
        let restored = ChatSession(client: owner.client,
                                   user: owner.user)
        await restored.refreshContacts()
        guard restored.starred == [target], peer.starred.isEmpty else {
            throw Failed(step: "星标本机持久化和账号隔离")
        }
        try await owner.client.setBlocked(true,
                                          userID: target)
        let mine = try await owner.client.relationship(userID: target)
        let theirs = try await peer.client.relationship(userID: owner.user.id)
        guard mine.friend, mine.blockedByMe, !theirs.blockedByMe,
              try await owner.client.presence(for: [target]).isEmpty else {
            throw Failed(step: "拉黑归属和好友保留")
        }
        try await owner.client.setBlocked(false,
                                          userID: target)
        let unblocked = try await owner.client.relationship(userID: target)
        guard unblocked.friend, !unblocked.blockedByMe else {
            throw Failed(step: "解除拉黑")
        }
        try await owner.removeContact(userID: target)
        await peer.refreshContacts()
        guard owner.contacts.isEmpty, peer.contacts.isEmpty, owner.starred.isEmpty,
              UserDefaults.standard.object(forKey: key) == nil else {
            throw Failed(step: "删除好友并清理本机星标")
        }
        print("已验证本机星标、服务端拉黑与解除、删除好友")
    }
}
