//
//  IMRememberedLoginStore.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import CryptoKit
import Foundation
import JobsIMCore    // 即时通讯基础模型与协议
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMRememberedLoginStore {

    struct Candidate: Codable {

        let username: String
        let password: String
        let userID: String?
    }

    private struct Username: Codable,
                             Equatable {

        let value: String
        let userID: String?
    }

    private struct Record: Codable {

        var selected: String
        var candidates: [String: Candidate]
        var history: [Username]?

        var usernames: [Username] {
            var names = history ?? []
            let remembered = ([selected] + candidates.keys.sorted()).compactMap {
                candidates[$0]
            }
            for candidate in remembered where !names.contains(where: {
                $0.value == candidate.username
            }) {
                names.append(Username(value: candidate.username,
                                      userID: candidate.userID))
            }
            return names
        }

        mutating func rememberUsername(_ username: Username) {
            history = [username] + usernames.filter {
                $0.value != username.value
            }
        }
    }

    static let shared = IMRememberedLoginStore()
    private var usernameCache: [String: [String]] = [:]
    static let installationKey = "remembered-login-installation-v1"

    func successfulUsernames(for profile: String) throws -> [String] {
        guard !profile.isEmpty,
              IMSession.shared.profile == profile,
              !IMSession.shared.demo else {
            return []
        }
        guard let keys = activeKeys(for: profile) else {
            return []
        }
        if let cached = usernameCache[keys.primary] {
            return cached
        }
        let names = try read(profile)?.usernames.map(\.value) ?? []
        usernameCache[keys.primary] = names
        return names
    }

    func recordSuccessfulLogin(
        _ user: IMJSON,
        for profile: String
    ) throws {
        let session = IMSession.shared
        let name = user["username"].text
        let userID = user["id"].text
        guard !profile.isEmpty,
              session.profile == profile,
              !session.demo,
              !name.isEmpty,
              UUID(uuidString: userID) != nil,
              session.token != nil,
              session.user["id"].text == userID,
              session.user["username"].text == name else {
            throw IMSession.SessionError.noInstance
        }
        let username = Username(value: name,
                                userID: userID)
        var record = try read(profile) ?? Record(selected: "",
                                                 candidates: [:])
        guard record.history?.first != username else {
            return
        }
        record.rememberUsername(username)
        try write(record,
                  profile: profile)
    }

    func restore(
        for profile: String,
        username: String? = nil
    ) throws -> Candidate? {
        guard !profile.isEmpty,
              IMSession.shared.profile == profile,
              !IMSession.shared.demo,
              let record = try read(profile) else {
            return nil
        }
        let name = username.map(normalize) ?? record.selected
        return record.candidates[name]
    }

    func persistAfterVerifiedAuthentication(
        for profile: String,
        username: String,
        password: String,
        enabled: Bool
    ) throws {
        let name = normalize(username)
        guard enabled else {
            try forget(for: profile,
                       username: name)
            return
        }
        let session = IMSession.shared
        guard session.profile == profile,
              !session.demo,
              let pair = session.currentCredentialPair,
              pair.username == name,
              session.user["username"].text == name,
              !password.isEmpty,
              password.utf8.count <= 4096 else {
            throw IMSession.SessionError.noInstance
        }
        var record = try read(profile) ?? Record(selected: name,
                                                 candidates: [:])
        record.selected = name
        record.candidates[name] = Candidate(username: name,
                                            password: password,
                                            userID: pair.userID)
        record.rememberUsername(Username(value: name,
                                         userID: pair.userID))
        // 用户明确勾选的密码和账户索引一并存入本机解锁后可读的Keychain。
        try write(record,
                  profile: profile)
    }

    func forget(
        for profile: String,
        username: String? = nil
    ) throws {
        guard !profile.isEmpty else {
            return
        }
        guard let username else {
            try eraseRecord(for: profile)
            return
        }
        guard var record = try read(profile) else {
            return
        }
        let name = normalize(username)
        record.history = record.usernames
        record.candidates.removeValue(forKey: name)
        if record.selected == name {
            record.selected = record.candidates.keys.sorted().first ?? ""
        }
        try write(record,
                  profile: profile)
    }

    func forget(
        for profile: String,
        userID: String,
        legacyUsername: String,
        eraseHistory: Bool = false
    ) throws {
        guard !profile.isEmpty,
              UUID(uuidString: userID) != nil else {
            throw IMSession.SessionError.invalidInstance
        }
        guard var record = try read(profile) else {
            return
        }
        let name = normalize(legacyUsername)
        record.history = record.usernames.filter { username in
            if !eraseHistory {
                return true
            }
            if let owner = username.userID {
                return owner != userID
            }
            return username.value != name
        }
        record.candidates = record.candidates.filter { key, candidate in
            if let owner = candidate.userID {
                return owner != userID
            }
            // 旧记录没有UID，只能按已核验注销原单的用户名匹配，不能猜测其它账户归属。
            return name.isEmpty || key != name || normalize(candidate.username) != name
        }
        if record.candidates[record.selected] == nil {
            record.selected = record.candidates.keys.sorted().first ?? ""
        }
        try write(record,
                  profile: profile)
    }

    private func normalize(_ value: String) -> String {
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func digest(_ value: String) -> String {
        return SHA256.hash(data: Data(value.utf8)).map {
            String(format: "%02x",
                   $0)
        }.joined()
    }

    private func legacyKey(_ profile: String) -> String {
        return "remembered-login-v1:" + digest(profile)
    }

    private struct ActiveKeys {

        let primary: String
        let prior: [String]
    }

    private func profileLink(_ profile: String) -> String {
        return "remembered-login-instance:" + digest(profile)
    }

    private func activeKeys(for profile: String) -> ActiveKeys? {
        let session = IMSession.shared
        let defaults = UserDefaults.standard
        guard session.profile == profile,
              let scope = session.rememberedLoginScope,
              let address = URL(string: scope.address),
              let scheme = address.scheme,
              let host = address.host else {
            return nil
        }
        let defaultPort = scheme.lowercased() == "https" ? 443 : 80
        let origin = [scheme.lowercased(),
                      host.lowercased(),
                      String(address.port ?? defaultPort),
                      scope.deployment.uuidString.lowercased(),
                      scope.fingerprint].joined(separator: "\u{0}")
        let previousKey = "remembered-login-v2:" + digest(origin)
        let alias = defaults.string(forKey: profileLink(profile))
        let prior = scope.allowsLegacyMigration && alias == previousKey ? [previousKey,
                                                                           legacyKey(profile)] : []
        let installation: String
        if let existing = defaults.string(forKey: Self.installationKey),
           UUID(uuidString: existing) != nil {
            installation = existing
        } else {
            installation = UUID().uuidString
            defaults.set(installation,
                         forKey: Self.installationKey)
        }
        let identity = [origin,
                        scope.epoch,
                        installation].joined(separator: "\u{0}")
        return ActiveKeys(primary: "remembered-login-v3:" + digest(identity),
                          prior: prior)
    }

    private func read(_ profile: String) throws -> Record? {
        guard let keys = activeKeys(for: profile) else {
            return nil
        }
        var result = try readKey(keys.primary)
        for previous in keys.prior {
            guard let old = try readKey(previous) else {
                continue
            }
            if var record = result {
                record.candidates.merge(old.candidates) { current, _ in
                    current
                }
                if record.selected.isEmpty {
                    record.selected = old.selected
                }
                let existing = Set(record.usernames.map(\.value))
                record.history = record.usernames + old.usernames.filter {
                    !existing.contains($0.value)
                }
                result = record
            } else {
                result = old
            }
        }
        if let result,
           !keys.prior.isEmpty {
            try writeKey(result,
                         key: keys.primary)
            for previous in keys.prior {
                try IMKeychain.write(nil,
                                     key: previous)
                usernameCache.removeValue(forKey: previous)
            }
        }
        UserDefaults.standard.set(keys.primary,
                                  forKey: profileLink(profile))
        return result
    }

    private func readKey(_ key: String) throws -> Record? {
        guard let value = try IMKeychain.readValidated(key) else {
            return nil
        }
        return try JSONDecoder.make()
            .decode(Record.self,
                    from: Data(value.utf8))
    }

    private func write(
        _ record: Record,
        profile: String
    ) throws {
        guard let keys = activeKeys(for: profile) else {
            throw IMSession.SessionError.noInstance
        }
        try writeKey(record,
                     key: keys.primary)
        UserDefaults.standard.set(keys.primary,
                                  forKey: profileLink(profile))
    }

    private func writeKey(
        _ record: Record,
        key: String
    ) throws {
        if record.usernames.isEmpty,
           record.candidates.isEmpty {
            try IMKeychain.write(nil,
                                 key: key)
            usernameCache.removeValue(forKey: key)
            return
        }
        let bytes = try JSONEncoder.make()
            .encode(record)
        try IMKeychain.write(String(decoding: bytes,
                                    as: UTF8.self),
                             key: key)
        usernameCache[key] = record.usernames.map(\.value)
    }

    private func eraseRecord(for profile: String) throws {
        let defaults = UserDefaults.standard
        let link = profileLink(profile)
        var keys = [legacyKey(profile)]
        if let active = activeKeys(for: profile) {
            keys += [active.primary] + active.prior
        }
        if let saved = defaults.string(forKey: link) {
            keys.append(saved)
        }
        for key in Set(keys) {
            try IMKeychain.write(nil,
                                 key: key)
            usernameCache.removeValue(forKey: key)
        }
        defaults.removeObject(forKey: link)
    }
}
