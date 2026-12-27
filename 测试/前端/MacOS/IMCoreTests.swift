//
//  IMCoreTests.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

@main
struct IMCoreTests {

    private struct CheckFailed: Error {

        let check: String
    }

    static func main() async {
        do {
            try await validateLocal()
            print("已通过 HTTPS 原点、实例证书格式和未登录访问检查")
            let env = ProcessInfo.processInfo.environment
            if env["JOBS_IM_TEST_ORIGIN"] == nil && env["JOBS_IM_TEST_CA"] == nil {
                print("未指定隔离实例，跳过实际联调")
                return
            }
            guard let origin = env["JOBS_IM_TEST_ORIGIN"],
                  let parts = URLComponents(string: origin),
                  parts.host == "127.0.0.1",
                  let port = parts.port,
                  port > 1024,
                  let caPath = env["JOBS_IM_TEST_CA"] else {
                throw CheckFailed(check: "仅接受显式指定的本机隔离实例和 CA")
            }
            let ca = try Data(contentsOf: URL(fileURLWithPath: caPath))
            try await integration(origin: origin,
                                  ca: ca)
            print("MacOS 原生网络层隔离实例联调通过")
        } catch let failure as CheckFailed {
            print("失败项目 \(failure.check)")
            exit(1)
        } catch let error as IMClientError {
            print("失败 \(error.status) \(error.code)")
            exit(1)
        } catch {
            print("测试出现本地错误，未打印账号、文件和凭据")
            exit(1)
        }
    }

    private static func require(
        _ valid: Bool,
        _ check: String
    ) throws {
        if !valid {
            throw CheckFailed(check: check)
        }
    }

    private static func validateLocal() async throws {
        let standard = IMDialingRegion.initial(region: nil)
        try require(standard.id == "CN" && standard.prefix == "+86",
                    "未知系统地区默认中国")
        let regions = IMDialingRegion.all
        try require(regions.count == 245 && Set(regions.map(\.id)).count == regions.count,
                    "区号清单完整且国家代码唯一")
        for region in regions {
            let body = "5550123"
            let full = region.prefix + body
            try require(region.internationalNumber(body) == full && region.split(full)?.region == region,
                        "区号重叠时保留所选地区")
        }
        let local = IMDialingRegion.initial(region: "CH")
        try require(local.caption == "🇨🇭 +41" && local.internationalNumber("00 1 (202) 555-0123") == "+12025550123",
                    "国家选择与国际号码粘贴")
        try require(local.internationalNumber("+86 138-0013-8000") == "+8613800138000" &&
                    local.internationalNumber("not a phone") == nil,
                    "手机号码标准化")
        for query in ["中国", "+86", "CN", "China", "Chine", "🇨🇳"] {
            let matches = IMDialingRegion.matching(query,
                                                   locale: Locale(identifier: "fr"))
            try require(matches.contains { $0.id == "CN" },
                        "区号筛选")
        }
        for email in [false, true] {
            for phone in [false, true] {
                for available in [false, true] {
                    let features = ["email_otp": email,
                                    "sms_otp": phone,
                                    "sms_recovery": available]
                    try require(IMBootstrap.supportsRecovery(features) == (email || (phone && available)),
                                "模拟短信不应阻塞找回密码转客服")
                }
            }
        }
        try require(!IMBootstrap.supportsRecovery(["sms_otp": true]),
                    "缺少真实发信能力声明时默认转客服")
        let decoder = JSONDecoder()
        let captcha = try decoder.decode(IMClient.RegistrationCaptcha.self,
                                         from: Data(#"{"captchaId":"first","imageBase64":"aW1hZ2U="}"#.utf8))
        try require(captcha.captchaId == "first" && captcha.imageBase64 == "aW1hZ2U=",
                    "图形码字段")
        let sms = try decoder.decode(IMClient.ContactChallenge.self,
                                    from: Data(#"{"challengeId":"demo","simulated":true}"#.utf8))
        let email = try decoder.decode(IMClient.ContactChallenge.self,
                                      from: Data(#"{"challengeId":"mail"}"#.utf8))
        try require(sms.simulated == true && email.simulated != true,
                    "真实挑战与模拟短信区分")
        let result = try decoder.decode(IMClient.ContactBindings.self,
                                        from: Data(#"{"email":[],"phone":[],"delivery":{"email":true,"phone":false},"simulated":true}"#.utf8))
        try require(result.simulated == true && result.phone.isEmpty && result.delivery["phone"] == false,
                    "模拟短信不能签发已验证联系方式")
        for value in ["http://127.0.0.1", "file:///tmp", "https://a@b", "https://a/password",
                      "https://a/?secret", "https://a#fragment", "https://server:0", "https://a%2fb"] {
            do {
                _ = try IMClient(origin: value)
                throw CheckFailed(check: "错误原点被放行")
            } catch let error as IMClientError where error.code == "INVALID_ORIGIN" {
                continue
            }
        }
        do {
            _ = try IMClient(origin: "https://127.0.0.1",
                             caData: Data("untrusted".utf8))
            throw CheckFailed(check: "错误证书被放行")
        } catch let error as IMClientError where error.code == "INVALID_CA" {
            // 解析证书失败即拒绝，与系统根无关。
        }
        let client = try IMClient(origin: "https://127.0.0.1")
        do {
            _ = try await client.conversations()
            throw CheckFailed(check: "未登录请求")
        } catch let error as IMClientError where error.code == "AUTH_REQUIRED" {
            return
        }
    }

    private static func integration(
        origin: String,
        ca: Data
    ) async throws {
        let untrusted = try IMClient(origin: origin)
        do {
            _ = try await untrusted.bootstrap()
            throw CheckFailed(check: "未导入隔离 CA 仍信任该实例")
        } catch let error as IMClientError where error.code == "TLS" {
            print("已拒绝未授权的隔离根证书")
        }
        let owner = try IMClient(origin: origin,
                                 caData: ca)
        let info = try await owner.bootstrap()
        try require(!info.deploymentID.isEmpty && info.registrationPasswordMinimum > 0,
                    "实例启动合同")
        print("已连接隔离实例")
        let password = UUID().uuidString
        let username = "mac_" + UUID().uuidString.lowercased().prefix(8)
        let registrationID = IMClient.nonce()
        let me = try await owner.authenticate(username: username,
                                              password: password,
                                              register: true,
                                              requestID: registrationID)
        try await replayAuthentication(origin: origin,
                                       ca: ca,
                                       owner: owner,
                                       username: username,
                                       password: password,
                                       requestID: registrationID,
                                       register: true)
        _ = try await owner.contacts()
        _ = try await owner.conversations()
        try await owner.refresh()
        print("已注册、读取通讯录和会话、旋转凭据")
        let (peer, first) = try await friend(owner: owner,
                                             me: me,
                                             origin: origin,
                                             ca: ca)
        let (other, second) = try await friend(owner: owner,
                                               me: me,
                                               origin: origin,
                                               ca: ca)
        let list = try await owner.contacts()
        try require(Set(list.map(\.id)) == Set([first.id, second.id]),
                    "两位好友")
        let direct = try await owner.direct(username: first.username)
        let existing = try await owner.direct(userID: first.id)
        try require(existing.id == direct.id && direct.kind == "direct",
                    "私聊复用")
        let requestID = IMClient.nonce()
        let group = try await owner.group(title: "隔离会话",
                                          memberIDs: [first.id, second.id],
                                          requestID: requestID)
        let repeated = try await owner.group(title: "隔离会话",
                                             memberIDs: [second.id, first.id],
                                             requestID: requestID)
        try require(group.id == repeated.id && group.kind == "group",
                    "建群原单")
        print("已完成联系人申请与接受、私聊和建群")
        try await messages(owner: owner,
                           peer: peer,
                           room: direct)
        try await media(owner: owner,
                        peer: other,
                        room: group)
        try await peer.logout()
        try await other.logout()
        try await owner.logout()
        let loginID = IMClient.nonce()
        let restored = try await owner.authenticate(username: username,
                                                    password: password,
                                                    register: false,
                                                    requestID: loginID)
        try await replayAuthentication(origin: origin,
                                       ca: ca,
                                       owner: owner,
                                       username: username,
                                       password: password,
                                       requestID: loginID,
                                       register: false)
        let rooms = try await owner.conversations()
        try require(restored.id == me.id && rooms.contains(where: {
            return $0.id == group.id
        }),
                    "重新登录并恢复会话列表")
        try await owner.logout()
        print("已验证退出、重新登录和注册登录原单重试")
    }

    private static func replayAuthentication(
        origin: String,
        ca: Data,
        owner: IMClient,
        username: String,
        password: String,
        requestID: String,
        register: Bool
    ) async throws {
        let repeatClient = try IMClient(origin: origin,
                                        caData: ca)
        _ = try await repeatClient.authenticate(username: username,
                                                password: password,
                                                register: register,
                                                requestID: requestID)
        let family = try await owner.session().familyId
        let replay = try await repeatClient.session().familyId
        try require(family == replay,
                    "重复认证沿用原会话")
    }

    private static func friend(
        owner: IMClient,
        me: IMUser,
        origin: String,
        ca: Data
    ) async throws -> (IMClient, IMUser) {
        let client = try IMClient(origin: origin,
                                  caData: ca)
        let username = "mac_" + UUID().uuidString.lowercased().prefix(8)
        let user = try await client.authenticate(username: username,
                                                 password: UUID().uuidString,
                                                 register: true)
        let found = try await owner.users(query: username)
        try require(found.contains(where: {
            return $0.id == user.id
        }),
                    "按用户名检索")
        try await owner.requestContact(userID: user.id)
        let invitations = try await client.pendingContacts()
        guard let invitation = invitations.first(where: {
            return $0.user.id == me.id
        }) else {
            throw CheckFailed(check: "收到好友申请")
        }
        try await client.respond(requestID: invitation.id,
                                 accept: true)
        return (client, user)
    }

    private static func messages(
        owner: IMClient,
        peer: IMClient,
        room: IMConversation
    ) async throws {
        let original = IMClient.nonce()
        let message = try await owner.send(conversationID: room.id,
                                           text: "隔离验证 👋",
                                           clientID: original)
        let repeated = try await owner.send(conversationID: room.id,
                                            text: message.text,
                                            clientID: original)
        try require(message.id == repeated.id,
                    "同原单重复发送")
        do {
            _ = try await owner.send(conversationID: room.id,
                                     text: "不同正文",
                                     clientID: original)
            throw CheckFailed(check: "原单异参")
        } catch let error as IMClientError where error.code == "IDEMPOTENCY_CONFLICT" {
            print("已核对原单重复与异参冲突")
        }
        let last = try await owner.send(conversationID: room.id,
                                        text: "撤回样本",
                                        clientID: IMClient.nonce())
        let history = try await peer.history(conversationID: room.id)
        try require(history.map(\.id) == [message.id, last.id],
                    "另一端历史去重与顺序")
        let earlier = try await peer.history(conversationID: room.id,
                                             before: last.id)
        try require(earlier.map(\.id) == [message.id],
                    "历史分页")
        let rooms = try await peer.conversations()
        try require(rooms.first(where: {
            return $0.id == room.id
        })?.lastMessage == last.text,
                    "会话预览")
        _ = try await owner.recall(message: last)
        let fresh = try await peer.history(conversationID: room.id)
        try require(fresh.count == 2 && fresh.last?.recalled == true && fresh.last?.text == "",
                    "撤回占位")
        print("已验证双方历史、分页、预览与撤回")
        for index in 1...101 {
            _ = try await owner.send(conversationID: room.id,
                                     text: "历史分页 \(index)",
                                     clientID: IMClient.nonce())
        }
        _ = try await owner.recall(message: message)
        let catchUp = try await peer.history(conversationID: room.id)
        try require(catchUp.contains(where: {
            return $0.id == message.id && $0.recalled && $0.text.isEmpty
        }),
                    "跨百条事件后老消息的撤回占位")
        try require(catchUp.contains(where: {
            return $0.text == "历史分页 1"
        }),
                    "覆盖断网期间的百条以上事件")
        let latest = try await owner.history(conversationID: room.id)
        let canLoad = await owner.hasOlder(conversationID: room.id)
        try require(canLoad && latest.first?.id == message.id,
                    "更新事件指向旧消息时仍可翻页")
        let older = try await owner.history(conversationID: room.id,
                                            before: latest.first?.id)
        let allIDs = Set((latest + older).map(\.id))
        let canLoadMore = await owner.hasOlder(conversationID: room.id)
        try require(allIDs.count == 103 && !canLoadMore,
                    "按事件游标翻页不遗漏")
        print("已验证 103 条消息跨页、断点补齐和老消息撤回")
    }

    private static func media(
        owner: IMClient,
        peer: IMClient,
        room: IMConversation
    ) async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "测试-" + IMClient.nonce() + ".txt")
        let bytes = Data("隔离附件的完整内容".utf8)
        try bytes.write(to: file,
                        options: .withoutOverwriting)
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        let clientID = IMClient.nonce()
        let message = try await owner.sendFile(conversationID: room.id,
                                               fileURL: file,
                                               clientID: clientID)
        let repeated = try await owner.sendFile(conversationID: room.id,
                                                fileURL: file,
                                                clientID: clientID)
        try require(repeated.id == message.id && repeated.attachmentID == message.attachmentID,
                    "同原单不重复上传附件")
        let incoming = try await peer.history(conversationID: room.id)
        guard let id = incoming.last?.attachmentID, message.attachmentID == id else {
            throw CheckFailed(check: "群附件接收")
        }
        let result = try await peer.download(attachmentID: id)
        try require(result == bytes,
                    "附件下载逐字节核对")
        print("已验证群聊稳定上传与鉴权下载")
    }
}
