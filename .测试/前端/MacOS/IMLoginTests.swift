//
//  IMLoginTests.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation

@main
struct IMLoginTests {

    static func main() async {
        do {
            for weak in ["passwordpassword", "123456789012345", "1234567890123456", "qwertyuiopasdfgh", "letmeinletmeinletmein"] {
                guard IMClient.passwordIssue(weak.uppercased(),
                                             minimum: 15) == .common,
                      IMClient.passwordIssue(weak,
                                             minimum: 15,
                                             confirming: weak) == .common else {
                    throw IMClientError("REGISTRATION_COMMON_PASSWORD")
                }
            }
            guard IMClient.passwordIssue("AnotherFixturePassword",
                                         minimum: 15) == nil,
                  IMClient.passwordIssue("abc",
                                         minimum: 15,
                                         confirming: "abc") == .length,
                  IMClient.passwordIssue("passwordpassword",
                                         minimum: 15,
                                         confirming: "PasswordPassword") == .mismatch,
                  IMClient.passwordIssue("a",
                                         minimum: 15,
                                         confirming: "abc") == .mismatch,
                  IMClient.passwordIssue("",
                                         minimum: 15,
                                         confirming: "abc") == nil else {
                throw IMClientError("REGISTRATION_CONFIRMATION")
            }
            for declaration in [0, 3, 4, 5, 15] {
                let policy = IMBootstrap(deploymentID: "test",
                                         name: "JobsIM",
                                         restoreEpoch: "1",
                                         registrationPasswordMinimum: declaration,
                                         features: [:])
                let minimum = policy.passwordMinimum()
                guard minimum == (declaration == 4 ? 4 : 15),
                      policy.passwordMinimum(admin: true) == 15,
                      IMClient.passwordIssue(String(repeating: "界",
                                                    count: minimum - 1),
                                             minimum: minimum) == .length,
                      IMClient.passwordIssue(String(repeating: "界",
                                                    count: minimum),
                                             minimum: minimum) == nil else {
                    throw IMClientError("INSTANCE_PASSWORD_MINIMUM")
                }
            }
            try await localHistory()
            print("用户名历史、钥匙串读写、取消保存、跨地址和代次隔离通过")
            let env = ProcessInfo.processInfo.environment
            if env["JOBS_IM_TEST_ORIGIN"] == nil && env["JOBS_IM_TEST_CA"] == nil {
                return
            }
            guard let origin = env["JOBS_IM_TEST_ORIGIN"],
                  let url = URL(string: origin),
                  url.host == "127.0.0.1", let port = url.port, port > 1024,
                  let file = env["JOBS_IM_TEST_CA"] else {
                throw IMClientError("TEST_REQUIRES_ISOLATED_HTTPS")
            }
            let ca = try Data(contentsOf: URL(fileURLWithPath: file))
            try await recovery(origin: origin,
                               ca: ca)
            print("实例身份预检、恢复码拒绝、有效找回、原单重试和新密码登录通过")
        } catch let error as IMClientError {
            print("核对失败 \(error.code)")
            exit(1)
        } catch {
            print("本地验证未完成")
            exit(1)
        }
    }

    private static func scope(
        id: String,
        origin: String = "https://127.0.0.1:8443",
        epoch: String = "1"
    ) throws -> LoginScope {
        let instance = IMBootstrap(deploymentID: id,
                                   name: "JobsIM",
                                   restoreEpoch: epoch,
                                   registrationPasswordMinimum: 15,
                                   features: [:])
        return try LoginScope(instance: instance,
                              transport: IMTransport(origin: origin,
                                                     caData: nil))
    }

    private static func localHistory() async throws {
        let instance = UUID().uuidString
        let primary = try scope(id: instance)
        let changed = try scope(id: instance,
                                origin: "https://127.0.0.1:8444")
        let epoch = try scope(id: instance,
                              epoch: "2")
        let account = IMUser(id: UUID().uuidString,
                             username: "first",
                             displayName: "")
        let other = IMUser(id: UUID().uuidString,
                           username: "second",
                           displayName: "")
        let password = UUID().uuidString
        let vault = LoginHistory.shared
        do {
            try await vault.record(in: primary,
                                   user: account,
                                   password: password)
            try await vault.record(in: primary,
                                   user: other,
                                   password: nil)
            let reopened = LoginHistory()
            guard try await reopened.usernames(in: primary) == [other.username, account.username],
                  try await reopened.password(in: primary,
                                              username: account.username) == password,
                  try await reopened.password(in: primary,
                                              username: account.username,
                                              userID: other.id) == nil,
                  try await reopened.password(in: primary,
                                              username: other.username) == nil,
                  try await reopened.usernames(in: changed).isEmpty,
                  try await reopened.usernames(in: epoch).isEmpty,
                  try await reopened.usernames(in: scope(id: UUID().uuidString)).isEmpty else {
                throw IMClientError("LOGIN_SCOPE")
            }
            try await vault.record(in: changed,
                                   user: account,
                                   password: password)
            try await vault.forget(in: primary,
                                   username: account.username)
            guard try await vault.password(in: primary,
                                           username: account.username) == nil,
                  try await vault.password(in: changed,
                                           username: account.username) == password,
                  try await vault.usernames(in: primary).count == 2 else {
                throw IMClientError("LOGIN_FORGET")
            }
            try await vault.forget(in: primary,
                                   username: account.username,
                                   passwordReset: true)
            guard try await vault.password(in: changed,
                                           username: account.username) == nil else {
                throw IMClientError("LOGIN_RESET")
            }
        } catch {
            try? await cleanup([account, other],
                               in: primary)
            throw error
        }
        try await cleanup([account, other],
                          in: primary)
        guard try await vault.usernames(in: primary).isEmpty else {
            throw IMClientError("LOGIN_CLEANUP")
        }
    }

    private static func cleanup(
        _ users: [IMUser],
        in scope: LoginScope
    ) async throws {
        for user in users {
            try await LoginHistory.shared.forget(in: scope,
                                                 username: user.username,
                                                 userID: user.id,
                                                 removeUsername: true)
        }
    }

    private static func recovery(
        origin: String,
        ca: Data
    ) async throws {
        let name = "desk_" + UUID().uuidString.lowercased().prefix(8)
        let current = UUID().uuidString
        let owner = try IMClient(origin: origin,
                                 caData: ca)
        let user = try await owner.authenticate(username: name,
                                                password: current,
                                                register: true)
        let scope = try await owner.loginScope()
        let minimum = await owner.instance?.passwordMinimum() ?? 15
        let replacement = String(UUID().uuidString.prefix(minimum))
        let requestID = IMClient.nonce()
        let code: String
        do {
            try await LoginHistory.shared.record(in: scope,
                                                 user: user,
                                                 password: current)
            let codes = try await owner.recoveryCodes(requestID: requestID)
            guard let first = codes.first else {
                throw IMClientError("NO_RECOVERY_CODE")
            }
            code = first
        } catch {
            try? await cleanup([user],
                               in: scope)
            throw error
        }
        try await cleanup([user],
                          in: scope)
        try await owner.logout()
        let client = try IMClient(origin: origin,
                                  caData: ca)
        do {
            let different = try Self.scope(id: UUID().uuidString)
            _ = try await client.authenticate(username: name,
                                              password: current,
                                              register: false,
                                              expectedScope: different)
            throw IMClientError("WRONG_SCOPE_ACCEPTED")
        } catch let error as IMClientError where error.code == "DEPLOYMENT_CHANGED" {
            // 本机范围不符时，密码不会送达服务端。
        }
        do {
            let different = try Self.scope(id: UUID().uuidString)
            try await client.recoverPassword(username: name,
                                             proof: code,
                                             isGrant: false,
                                             password: replacement,
                                             requestID: IMClient.nonce(),
                                             expectedScope: different)
            throw IMClientError("WRONG_RECOVERY_SCOPE_ACCEPTED")
        } catch let error as IMClientError where error.code == "DEPLOYMENT_CHANGED" {
            // 在其他实例下拒绝发送恢复码，随后原码仍可使用。
        }
        do {
            try await client.recoverPassword(username: name,
                                             proof: UUID().uuidString,
                                             isGrant: false,
                                             password: replacement,
                                             requestID: IMClient.nonce())
            throw IMClientError("WRONG_RECOVERY_CODE_ACCEPTED")
        } catch let error as IMClientError where error.code == "RECOVERY_REJECTED" {
            // 错误恢复码未消费原有恢复材料。
        }
        do {
            try await client.recoverPassword(username: name,
                                             proof: code,
                                             isGrant: false,
                                             password: String(replacement.dropLast()),
                                             requestID: IMClient.nonce())
            throw IMClientError("SHORT_RECOVERY_PASSWORD_ACCEPTED")
        } catch let error as IMClientError where error.code == "RECOVERY_PASSWORD" {
            // 密码过短不能消费恢复码。
        }
        let recoveryID = IMClient.nonce()
        for _ in 0..<2 {
            try await client.recoverPassword(username: name,
                                             proof: code,
                                             isGrant: false,
                                             password: replacement,
                                             requestID: recoveryID)
        }
        guard await client.credentials == nil else {
            throw IMClientError("UNEXPECTED_SESSION")
        }
        let reopened = try await client.authenticate(username: name,
                                                     password: replacement,
                                                     register: false,
                                                     expectedScope: scope)
        guard reopened.id == user.id else {
            throw IMClientError("ACCOUNT_CHANGED")
        }
        try await client.logout()
    }
}
