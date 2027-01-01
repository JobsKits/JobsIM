//
//  LoginHistory.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import CryptoKit
import Foundation
import Security

struct LoginScope: Equatable,
                   Sendable {

    fileprivate let ledger: String
    fileprivate let authority: String

    private static let installation: String = {
        let key = "loginHistory.installation"
        let defaults = UserDefaults.standard
        if let saved = defaults.string(forKey: key), UUID(uuidString: saved) != nil {
            return saved
        }
        let fresh = UUID().uuidString
        defaults.set(fresh,
                     forKey: key)
        return fresh
    }()

    init(
        instance: IMBootstrap,
        transport: IMTransport
    ) {
        let root = transport.root
        ledger = Self.digest([Self.installation, instance.deploymentID.lowercased(), instance.restoreEpoch])
        authority = Self.digest([root.host?.lowercased() ?? "", String(root.port ?? 443), transport.trustID])
    }

    func contactStarsKey(userID: String) -> String {
        return "contact-stars." + Self.digest([ledger, authority, userID])
    }

    func deletionKey(username: String) -> String {
        return "deletion." + Self.digest([ledger, authority, username])
    }

    private static func digest(_ fields: [String]) -> String {
        let data = Data(fields.joined(separator: "\u{0}").utf8)
        return Data(SHA256.hash(data: data)).base64EncodedString()
    }
}

actor LoginHistory {

    static let shared = LoginHistory()

    private struct Entry: Codable {

        let authority: String
        let username: String
        let userID: String
        var password: String?
    }

    func usernames(in scope: LoginScope) throws -> [String] {
        return try read(scope).filter { $0.authority == scope.authority }
            .map(\.username)
    }

    func password(
        in scope: LoginScope,
        username: String,
        userID: String? = nil
    ) throws -> String? {
        return try read(scope).first {
            $0.authority == scope.authority && $0.username == username &&
                (userID == nil || $0.userID == userID)
        }?.password
    }

    func record(
        in scope: LoginScope,
        user: IMUser,
        password: String?
    ) throws {
        var entries = try read(scope)
        entries.removeAll {
            $0.authority == scope.authority && ($0.username == user.username || $0.userID == user.id)
        }
        entries.insert(Entry(authority: scope.authority,
                             username: user.username,
                             userID: user.id,
                             password: password),
                       at: 0)
        try write(entries,
                  in: scope)
    }

    func forget(
        in scope: LoginScope,
        username: String,
        userID: String? = nil,
        passwordReset: Bool = false,
        removeUsername: Bool = false
    ) throws {
        var entries = try read(scope)
        // 换密码或找回后，同一实例经其它可信入口保存的旧密码也已失效。
        let matches: (Entry) -> Bool = { entry in
            if let userID {
                return entry.userID == userID
            }
            return entry.username == username && (passwordReset || entry.authority == scope.authority)
        }
        guard entries.contains(where: matches) else {
            return
        }
        if removeUsername {
            entries.removeAll(where: matches)
        } else {
            for index in entries.indices where matches(entries[index]) {
                entries[index].password = nil
            }
        }
        try write(entries,
                  in: scope)
    }

    private func query(_ scope: LoginScope) -> [String: Any] {
        let bundle = Bundle.main.bundleIdentifier ?? "JobsIM.MacOS.Tests"
        return [kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: bundle + ".LoginHistory.v1",
                kSecAttrAccount as String: scope.ledger,
                kSecAttrSynchronizable as String: false]
    }

    private func read(_ scope: LoginScope) throws -> [Entry] {
        var request = query(scope)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary,
                                         &item)
        if status == errSecItemNotFound {
            return []
        }
        guard status == errSecSuccess, let data = item as? Data,
              let entries = try? JSONDecoder.make().decode([Entry].self,
                                                           from: data) else {
            throw IMClientError("KEYCHAIN")
        }
        return entries
    }

    private func write(
        _ entries: [Entry],
        in scope: LoginScope
    ) throws {
        var request = query(scope)
        if entries.isEmpty {
            let status = SecItemDelete(request as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw IMClientError("KEYCHAIN")
            }
            return
        }
        let data = try JSONEncoder.make().encode(entries)
        let changes = [kSecValueData as String: data]
        var status = SecItemUpdate(request as CFDictionary,
                                   changes as CFDictionary)
        if status == errSecItemNotFound {
            request[kSecValueData as String] = data
            request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(request as CFDictionary,
                                nil)
        }
        guard status == errSecSuccess else {
            throw IMClientError("KEYCHAIN")
        }
    }
}
