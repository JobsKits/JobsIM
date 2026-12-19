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
            try await exerciseAccounts(profile)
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

    private static func login(
        _ profile: ServerProfile,
        username: String? = nil,
        password: String = UUID().uuidString
    ) async throws -> ChatSession {
        let client = try await profile.connect()
        let user = try await client.authenticate(username: username ?? "desk_" + IMClient.nonce().prefix(8),
                                                 password: password,
                                                 register: username == nil)
        return ChatSession(client: client,
                           user: user)
    }

    private static func exerciseAccounts(_ server: ServerProfile) async throws {
        let accounts = DesktopAccounts()
        let first = try await login(server)
        try await accounts.install(first,
                                   server: server,
                                   from: nil)
        guard let source = accounts.current, source.session === first else {
            throw Failed(step: "首个账号激活")
        }
        first.drafts["same"] = "first"
        first.incoming = { _ in }
        first.setForeground(true)
        try await waitForPresence(first,
                                  online: true)
        let secret = UUID().uuidString
        let second = try await login(server,
                                     password: secret)
        do {
            _ = try await login(server,
                                username: second.user.username)
            throw Failed(step: "错误密码被接受")
        } catch let error as IMClientError where error.status == 401 {}
        guard accounts.current?.id == first.id, first.drafts["same"] == "first" else {
            throw Failed(step: "账号添加失败时保留原会话")
        }
        var wrongTrust = server
        wrongTrust.clearCertificate()
        do {
            try await accounts.install(second,
                                       server: wrongTrust,
                                       from: source)
            throw Failed(step: "添加时错误接纳修改后的信任设置")
        } catch let error as IMClientError where error.code == "AUTH_CONTEXT_CHANGED" {}
        let inbox = try await first.client.direct(userID: first.user.id)
        first.open(inbox)
        first.drafts[inbox.id] = "账号切换前发给自己"
        first.enqueue(roomID: inbox.id)
        guard let pendingID = first.outbox.first?.id else {
            throw Failed(step: "切换前发送入队")
        }
        try await accounts.install(second,
                                   server: server,
                                   from: source)
        try await waitForPresence(first,
                                  online: false)
        for _ in 0..<100 where !first.outbox.isEmpty {
            try await Task.sleep(for: .milliseconds(50))
        }
        guard first.messages[inbox.id]?.first?.clientID == pendingID, first.outbox.isEmpty,
              second.selection == nil, second.messages.isEmpty, second.outbox.isEmpty else {
            throw Failed(step: "切换后待发原单和回包只属于原账号")
        }
        guard let target = accounts.current, target.session === second,
              accounts.choices.count == 2, first.incoming == nil, second.drafts.isEmpty else {
            throw Failed(step: "账户列表、草稿、提醒及前台租约隔离")
        }
        second.drafts["same"] = "second"
        try await accounts.activate(source,
                                    from: target)
        guard accounts.current?.id == source.id, first.drafts["same"] == "first" else {
            throw Failed(step: "切回原账号后保留原草稿")
        }
        accounts.finishLogout(target)
        accounts.hide(source,
                      from: source)
        guard accounts.current?.id == source.id, accounts.choices.count == 2 else {
            throw Failed(step: "拒绝迟到退出及隐藏当前账号")
        }
        accounts.hide(target,
                      from: source)
        guard accounts.choices.count == 1, try await second.client.profile().id == second.user.id else {
            throw Failed(step: "隐藏只影响本机切换条目")
        }
        let relogin = try await login(server,
                                      username: second.user.username,
                                      password: secret)
        try await accounts.install(relogin,
                                   server: server,
                                   from: source)
        guard accounts.current?.id == second.id, accounts.choices.count == 2,
              second.drafts["same"] == "second", first.drafts["same"] == "first" else {
            throw Failed(step: "重新添加时复用有效工作区和独立草稿")
        }
        print("已验证添加失败保留、信任变更拒绝、跨账号切换、隐藏后重登、待发与草稿和提醒隔离、原租约释放")
        try await accounts.activate(source,
                                    from: target)
        let third = try await login(server)
        do {
            try await accounts.install(third,
                                       server: server,
                                       from: target)
            throw Failed(step: "接纳迟到的添加结果")
        } catch is CancellationError {}
        let anotherDevice = try await login(server,
                                            username: second.user.username,
                                            password: secret)
        let device = try await second.client.session().deviceId
        try await anotherDevice.client.revokeDevice(device)
        do {
            try await accounts.activate(target,
                                        from: source)
            throw Failed(step: "切入已撤销登录")
        } catch let error as IMClientError where error.code == "ACCOUNT_SIGN_IN_REQUIRED" {}
        guard accounts.current?.id == source.id, accounts.choices.count == 1,
              try await first.client.profile().id == first.user.id else {
            throw Failed(step: "目标凭据失效时保留当前会话")
        }
        try await accounts.install(third,
                                   server: server,
                                   from: source)
        guard let selected = accounts.current, selected.id == third.id, await third.signOut() == nil else {
            throw Failed(step: "只登出已选账号")
        }
        accounts.finishLogout(selected)
        guard accounts.current == nil, try await first.client.profile().id == first.user.id,
              first.drafts["same"] == "first" else {
            throw Failed(step: "登出回到登录页，其他账号仍有效")
        }
        _ = await first.signOut()
        _ = await anotherDevice.signOut()
        print("已验证迟到结果拒绝、目标撤销、原登录保留、仅退出当前账号及无自动切换")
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
