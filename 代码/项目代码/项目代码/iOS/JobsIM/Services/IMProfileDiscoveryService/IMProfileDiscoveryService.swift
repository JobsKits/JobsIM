//
//  IMProfileDiscoveryService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
struct IMProfileDiscoveryService {

    private let session = IMSession.shared
    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID

    func usernameSearchAllowed() async throws -> Bool {
        return try await discoverySetting(nil)
    }

    func setUsernameSearchAllowed(_ allowed: Bool) async throws -> Bool {
        return try await discoverySetting(allowed)
    }

    private func discoverySetting(_ allowed: Bool?) async throws -> Bool {
        try requireCurrent()
        if session.demo {
            let collection = "demo-username-discovery"
            if let allowed {
                try session.store.save([.object(["id": .string("own"), "allowed": .bool(allowed)])],
                                       collection: collection,
                                       namespace: namespace)
                return allowed
            }
            return try session.store.list(collection,
                                          namespace: namespace).first?["allowed"] != .bool(false)
        }
        let value = try await session.action("me/profile-discovery",
                                             method: allowed == nil ? "GET" : "PUT",
                                             body: allowed.map {
                                                 ["allowed": .bool($0)]
                                             } ?? [:])
        try requireCurrent()
        guard case .bool(let result) = value["allowed"] else {
            throw IMSession.SessionError.invalidInstance
        }
        return result
    }

    func requireCurrent() throws {
        guard !namespace.account.isEmpty,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              session.demo || family != nil
        else {
            throw IMSession.SessionError.noInstance
        }
    }

    static func localizedFailure(_ error: Error) -> String {
        guard let failure = error as? IMAPIError else {
            return error.localizedDescription
        }
        switch failure.code {
        /// 提示对方已关闭用户名搜索。
        case "USERNAME_DISCOVERY_DISABLED":
            return IMStrings.text("usernameSearchDeclined")
        /// 提示个人二维码已过期。
        case "PROFILE_CODE_EXPIRED":
            return IMStrings.text("profileQRExpired")
        /// 提示不能通过个人码添加自己。
        case "PROFILE_CODE_SELF":
            return IMStrings.text("profileQRSelf")
        /// 提示个人码对应的联系人当前不可用。
        case "PROFILE_CODE_OWNER_UNAVAILABLE":
            return IMStrings.text("profileQRContactUnavailable")
        /// 个人码不可用或用途不符时提示二维码无效。
        case "PROFILE_CODE_UNAVAILABLE", "PROFILE_CODE_PURPOSE":
            return IMStrings.text("profileQRInvalid")
        /// 未知错误沿用原有的本地化描述。
        default:
            return error.localizedDescription
        }
    }

    nonisolated static func usernames(in text: String) -> [String] {
        let pattern = #"(?<![A-Za-z0-9_@.])@([A-Za-z0-9_]{3,32})(?![A-Za-z0-9_@])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }
        let source = text as NSString
        let matches = regex.matches(in: text,
                                    range: NSRange(location: 0,
                                                   length: source.length))
        var seen = Set<String>()
        return matches.prefix(20).compactMap {
            let name = source.substring(with: $0.range(at: 1))
            return seen.insert(name).inserted ? name : nil
        }
    }
}
