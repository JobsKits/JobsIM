//
//  IMProfileContactDetailsService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

enum IMProfileContactKind: String,
                           CaseIterable {

    case email
    case phone

    var titleKey: String {
        return self == .email ? "profileEmail" : "profilePhone"
    }

    var symbol: String {
        return self == .email ? "envelope" : "phone"
    }

    var addTitleKey: String {
        return self == .email ? "profileAddEmail" : "profileAddPhone"
    }

    var collectionKey: String {
        return self == .email ? "emails" : "phones"
    }
}

struct IMProfileContactDetails {

    private(set) var bindings: IMJSON = .null

    mutating func updateBindings(_ result: IMJSON) {
        bindings = result
    }

    func verified(_ kind: IMProfileContactKind) -> [String] {
        return bindings[kind.rawValue].list.map {
            $0["value"].text
        }.filter {
            !$0.isEmpty
        }
    }

    private var values: [String: IMJSON]

    init() {
        values = ["emails": .array([]), "phones": .array([])]
    }

    init(_ response: IMJSON) throws {
        let keys = IMProfileContactKind.allCases.map(\.collectionKey)
        guard keys.allSatisfy({ key in
            guard case .array(let items) = response[key] else {
                return false
            }
            return items.allSatisfy {
                if case .string(let value) = $0 {
                    return !value.isEmpty
                }
                return false
            }
        }) else {
            throw IMSession.SessionError.invalidInstance
        }
        values = Dictionary(uniqueKeysWithValues: keys.map {
            ($0, response[$0])
        })
    }

    func listed(_ kind: IMProfileContactKind) -> [String] {
        let trusted = verified(kind)
        let others = values[kind.collectionKey]?.list.map(\.text) ?? []
        return trusted + others.filter { item in
            !trusted.contains {
                $0.caseInsensitiveCompare(item) == .orderedSame
            }
        }
    }

    mutating func append(
        _ value: String,
        to kind: IMProfileContactKind
    ) {
        let previous = listed(kind)
        if !previous.contains(value) {
            values[kind.collectionKey] = .array((previous + [value]).map(IMJSON.string))
        }
    }

    mutating func remove(
        _ value: String,
        from kind: IMProfileContactKind
    ) {
        values[kind.collectionKey] = .array(listed(kind).filter {
            $0 != value
        }.map(IMJSON.string))
    }

    var body: [String: IMJSON] {
        return values
    }
}

@MainActor
final class IMProfileContactDetailsService {

    private let session = IMSession.shared
    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private let owner = IMSession.shared.user["id"].text
    private static let path = "me/profile-contact-details"
    private static let cache = "own-profile-contact-details"

    private var isCurrent: Bool {
        return !owner.isEmpty && session.user["id"].text == owner
            && session.namespace == namespace && session.currentCredentialPair?.familyID == family
    }

    func cached() -> IMProfileContactDetails {
        guard isCurrent,
              session.demo || session.currentCredentialPair?.permitsCachedHistory(at: Date()) == true,
              let row = try? session.store.list(Self.cache,
                                                namespace: namespace).first,
              row["family"].text == (family ?? ""),
              let values = try? IMProfileContactDetails(row) else {
            return IMProfileContactDetails()
        }
        return values
    }

    func list() async throws -> IMProfileContactDetails {
        if session.demo {
            return cached()
        }
        var result = try IMProfileContactDetails(await request(method: "GET"))
        if let bindings = try? await request(path: "me/contact-bindings",
                                             method: "GET") {
            result.updateBindings(bindings)
        }
        try? remember(result)
        return result
    }

    func add(
        _ value: String,
        kind: IMProfileContactKind
    ) async throws -> IMProfileContactDetails {
        if session.demo {
            var next = cached()
            let prior = next.listed(kind)
            guard prior.contains(value) || prior.count < 20 else {
                throw IMAPIError(status: 409,
                                 code: "PROFILE_CONTACT_DETAILS_LIMIT",
                                 message: IMStrings.text("profileContactLimit"))
            }
            next.append(value,
                        to: kind)
            try remember(next)
            return next
        }
        let result = try IMProfileContactDetails(await request(method: "PUT",
                                                               body: [
                                                                   "kind": .string(kind.rawValue), "value": .string(value), "operation": .string("add"),
                                                               ]))
        try? remember(result)
        return result
    }

    func replace(
        _ previous: String,
        with value: String,
        kind: IMProfileContactKind
    ) async throws -> IMProfileContactDetails {
        if session.demo {
            var next = cached()
            next.remove(previous,
                        from: kind)
            next.append(value,
                        to: kind)
            try remember(next)
            return next
        }
        _ = try await request(method: "PUT",
                              body: ["kind": .string(kind.rawValue), "operation": .string("replace"),
                                     "previousValue": .string(previous), "value": .string(value)])
        return try await list()
    }

    func challenge(
        _ value: String,
        kind: IMProfileContactKind
    ) async throws -> String {
        return try await issue(value, kind: kind).id
    }

    func issue(
        _ value: String,
        kind: IMProfileContactKind
    ) async throws -> (id: String, simulated: Bool) {
        let result = try await request(path: "me/contact-bindings/challenges",
                                       method: "POST",
                                       body: ["kind": .string(kind.rawValue), "value": .string(value)])
        guard !result["challengeId"].text.isEmpty else {
            throw IMSession.SessionError.invalidInstance
        }
        return (result["challengeId"].text, result["simulated"] == .bool(true))
    }

    func verify(
        challenge: String,
        code: String
    ) async throws -> IMProfileContactDetails {
        let bindings = try await request(path: "me/contact-bindings/verify",
                                         method: "POST",
                                         body: ["challengeId": .string(challenge), "code": .string(code)])
        var details = try IMProfileContactDetails(await request(method: "GET"))
        details.updateBindings(bindings)
        try? remember(details)
        return details
    }

    func remove(
        _ value: String,
        kind: IMProfileContactKind
    ) async throws -> IMProfileContactDetails {
        if session.demo {
            var next = cached()
            next.remove(value,
                        from: kind)
            try remember(next)
            return next
        }
        let result = try IMProfileContactDetails(await request(method: "PUT",
                                                               body: [
                                                                   "kind": .string(kind.rawValue), "value": .string(value), "operation": .string("remove"),
                                                               ]))
        try? remember(result)
        return result
    }

    private func remember(_ result: IMProfileContactDetails) throws {
        guard isCurrent else {
            throw CancellationError()
        }
        let record = result.body.merging([
            "id": .string("own"), "family": .string(family ?? ""),
        ]) { _, value in
            value
        }
        try session.store.replace([.object(record)],
                                  collection: Self.cache,
                                  namespace: namespace)
    }

    private func request(
        path: String = IMProfileContactDetailsService.path,
        method: String,
        body: [String: IMJSON] = [:]
    ) async throws -> IMJSON {
        guard isCurrent else {
            throw CancellationError()
        }
        let response = try await session.action(path,
                                                method: method,
                                                body: body,
                                                synchronizationFamily: family)
        guard !Task.isCancelled,
              isCurrent else {
            throw CancellationError()
        }
        return response
    }
}
