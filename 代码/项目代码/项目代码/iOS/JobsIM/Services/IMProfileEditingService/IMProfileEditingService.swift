//
//  IMProfileEditingService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

enum IMProfileEdit {

    static func fields(_ record: IMJSON) -> [String: IMJSON] {
        return normalize(Dictionary(uniqueKeysWithValues: ["username",
                                                           "displayName",
                                                           "signature",
                                                           "birthday",
                                                           "address"].map {
                                                               ($0, .string(record[$0].text))
                                                           }))
    }

    static func normalize(_ fields: [String: IMJSON]) -> [String: IMJSON] {
        return fields.reduce(into: [:]) { result, field in
            switch field.key {
            /// 提交基础资料前去掉首尾空白和换行。
            case "username", "displayName", "birthday", "address":
                result[field.key] = .string(field.value.text.trimmingCharacters(in: .whitespacesAndNewlines))
            /// 个性签名保留用户输入的空白与换行。
            case "signature":
                result[field.key] = .string(field.value.text)
            /// 忽略不属于本次编辑范围的字段。
            default:
                break
            }
        }
    }

    static func intentChanges(_ record: IMJSON) -> [String: IMJSON] {
        if case .object(let changes) = record["changes"] {
            return normalize(changes)
        }
        // Manual-save intents already on disk contained all fields.
        return fields(record)
    }
}

extension IMSession {

    func updateOwnProfile(changes requested: [String: IMJSON]) async throws {
        guard !profileMutationInProgress,
              !authentication.loggingOut else {
            throw IMAPIError(status: 409,
                             code: "ACCOUNT_OPERATION_BUSY",
                             message: IMStrings.text("accountOperationBusy"))
        }
        let changes = IMProfileEdit.normalize(requested)
        let name = changes["username"]?.text
        let display = changes["displayName"]?.text
        let bio = changes["signature"]?.text
        let birthday = changes["birthday"]?.text
        let address = changes["address"]?.text
        guard !changes.isEmpty,
              name.map({
                  $0.range(of: "^[A-Za-z0-9_]{3,32}$",
                           options: .regularExpression) != nil
              }) ?? true,
              display.map({
                  !$0.isEmpty && $0.utf8.count <= 200
              }) ?? true,
              bio.map({
                  $0.unicodeScalars.count <= 200
              }) ?? true,
              birthday.map({
                  $0.isEmpty || $0.range(of: #"^\d{4}-\d{2}-\d{2}$"#,
                                         options: .regularExpression) != nil
              }) ?? true,
              address.map({
                  $0.unicodeScalars.count <= 200
              }) ?? true
        else {
            throw SessionError.invalidInstance
        }
        let ns = namespace
        if demo {
            let result = changes.reduce(user) { profile, field in
                profile.setting(field.key,
                                field.value)
            }
            try store.save([result],
                           collection: "demo-profile",
                           namespace: ns)
            user = result
            return
        }
        guard let pair = currentCredentialPair else {
            throw SessionError.noInstance
        }
        profileMutationInProgress = true
        defer {
            profileMutationInProgress = false
        }
        let collection = "profile-editing-outbox"
        let pending = try store.list(collection,
                                     namespace: ns).first {
                                         $0["id"].text == "own-profile"
                                     }
        if let pending,
           IMProfileEdit.intentChanges(pending) != changes {
            throw IMAPIError(status: 409,
                             code: "PROFILE_ORIGINAL_PENDING",
                             message: IMStrings.text("accountOperationBusy"))
        }
        var intent =
            pending
            ?? .object([
                "id": .string("own-profile"), "requestId": .string(UUID().uuidString),
                "changes": .object(changes), "expectedUsername": .string(user["username"].text),
                "familyId": .string(pair.familyID),
                "state": .string("prepared"),
            ])
        guard intent["familyId"].text == pair.familyID else {
            throw SessionError.noInstance
        }
        try store.save([intent],
                       collection: collection,
                       namespace: ns)
        func current() throws {
            guard namespace == ns,
                  currentCredentialPair?.familyID == pair.familyID else {
                throw SessionError.noInstance
            }
        }
        if let name,
           intent["expectedUsername"].text != name,
           intent["state"].text != "renamed" {
            do {
                let result = try await action("me/username",
                                              method: "PATCH",
                                              body: [
                                                  "username": .string(name), "expectedUsername": intent["expectedUsername"],
                                                  "requestId": intent["requestId"],
                                              ],
                                              synchronizationFamily: pair.familyID)
                try current()
                guard result["requestId"] == intent["requestId"],
                      result["user"]["id"].text == pair.userID
                else {
                    throw SessionError.invalidInstance
                }
                if result["current"] != .bool(true) {
                    let latest = try await action("me",
                                                  method: "GET",
                                                  synchronizationFamily: pair.familyID)
                    try current()
                    try authentication.updateCurrentUser(latest)
                    try store.remove("own-profile",
                                     collection: collection,
                                     namespace: ns)
                    throw profileSaveConflict()
                }
                intent = intent.setting("state",
                                        .string("renamed"))
                try store.save([intent],
                               collection: collection,
                               namespace: ns)
            } catch let error as IMAPIError {
                if namespace == ns,
                   error.status == 400
                        || ["USERNAME_TAKEN",
                            "USERNAME_RESERVED",
                            "USERNAME_CHANGED"].contains(error.code) {
                    try store.save([
                        intent.setting("id",
                                       intent["requestId"]).setting("failureCode",
                                                                    .string(error.code))
                    ],
                                   collection: "profile-editing-history",
                                   namespace: ns)
                    try store.remove("own-profile",
                                     collection: collection,
                                     namespace: ns)
                }
                throw error
            }
        }
        try current()
        let currentFields = IMProfileEdit.fields(user)
        let body = changes.filter {
            $0.key != "username" && currentFields[$0.key] != $0.value
        }
        if !body.isEmpty {
            let value = try await action("me",
                                         method: "PATCH",
                                         body: body,
                                         synchronizationFamily: pair.familyID)
            try current()
            guard value["id"].text == pair.userID else {
                throw SessionError.invalidInstance
            }
        }
        let verified = try await action("me",
                                        method: "GET",
                                        synchronizationFamily: pair.familyID)
        try current()
        guard verified["id"].text == pair.userID else {
            throw SessionError.invalidInstance
        }
        try authentication.updateCurrentUser(verified)
        try store.remove("own-profile",
                         collection: collection,
                         namespace: ns)
        let confirmed = IMProfileEdit.fields(verified)
        guard changes.allSatisfy({
            confirmed[$0.key] == $0.value
        }) else {
            throw profileSaveConflict()
        }
    }

    private func profileSaveConflict() -> IMAPIError {
        return IMAPIError(status: 409,
                          code: "PROFILE_SAVE_CONFLICT",
                          message: IMStrings.text("profileSaveConflict"))
    }
}
