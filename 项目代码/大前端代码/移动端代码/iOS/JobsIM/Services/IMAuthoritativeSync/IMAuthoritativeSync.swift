//
//  IMAuthoritativeSync.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月16日，星期一.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMStorage    // 即时通讯本地存储
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMAuthoritativeSync {

    typealias Request = @MainActor (String, String, [String: IMJSON]) async throws -> IMJSON

    private let store: IMLocalStore
    let namespace: IMNamespace
    private let request: Request
    private let isCurrent: () -> Bool
    private let didRestrict: () -> Void
    private let visibleConversation: () -> String?
    private var task: Task<Void, Error>?
    private var taskID: UUID?
    private let didBeginCatchUp: () -> Void
    private(set) var catchingUp = false {
        didSet {
            if catchingUp && !oldValue {
                didBeginCatchUp()
            }
        }
    }
    private let family: String
    private let didResolve: () -> Void
    private var reviewedThrough: Int64 = 0
    private var reviewAfter = Date.distantPast
    private var pullAfter = Date.distantPast
    private var review: Task<Void, Never>?
    private(set) var lifecycleID = UUID()

    init(
        store: IMLocalStore,
        namespace: IMNamespace,
        request: @escaping Request,
        isCurrent: @escaping () -> Bool,
        family: String = "",
        didBeginCatchUp: @escaping () -> Void = {},
        didResolve: @escaping () -> Void = {},
        didRestrict: @escaping () -> Void = {},
        visibleConversation: @escaping () -> String? = {
            nil
        }
    ) {
        self.store = store
        self.namespace = namespace
        self.request = request
        self.isCurrent = isCurrent
        self.family = family
        self.didBeginCatchUp = didBeginCatchUp
        self.didResolve = didResolve
        self.didRestrict = didRestrict
        self.visibleConversation = visibleConversation
    }

    func pause() {
        review?.cancel()
        review = nil
        task?.cancel()
        task = nil
        taskID = nil
        lifecycleID = UUID()
    }

    func cancel() {
        pause()
        try? store.syncRestrict(namespace: namespace,
                                reason: "SYNC_CONTEXT_CHANGED")
    }

    func run(waitForResults: Bool = true) async throws {
        if let task {
            return try await task.value
        }
        guard Date() >= pullAfter else {
            throw IMAPIError(status: 429,
                             code: "RATE_LIMITED",
                             message: "Retry later")
        }
        let runningID = UUID()
        let running = Task {
            do {
                try await synchronize()
                try current()
                catchingUp = false
                if review == nil,
                   Date() >= reviewAfter {
                    let lifecycle = lifecycleID
                    let job = Task {
                        await reconcile()
                        if lifecycleID == lifecycle {
                            review = nil
                        }
                    }
                    review = job
                    if waitForResults {
                        await job.value
                    }
                }
            } catch {
                if let failure = error as? IMAPIError,
                   failure.status == 429,
                   !Task.isCancelled,
                   let delay = failure.retryAfter {
                    pullAfter = Date().addingTimeInterval(delay)
                }
                let code =
                    (error as? IMSyncProtocol.Failure)?.code
                    ?? (error as? IMAPIError)?.code ?? "SYNC_UNAVAILABLE"
                if !Task.isCancelled,
                   isCurrent(),
                   !Self.isTemporaryAvailabilityFailure(error) {
                    let obsolete = ["SNAPSHOT_EXPIRED",
                                    "SNAPSHOT_INVALIDATED",
                                    "SYNC_SNAPSHOT_EXPIRED",
                                    "SYNC_SNAPSHOT_INVALIDATED",
                                    "SYNC_PERMISSION_CHANGED",
                                    "SYNC_PAGE_NOT_INSTALLABLE",].contains(code)
                    try? store.syncRestrict(namespace: namespace,
                                            reason: code,
                                            resetSnapshot: obsolete)
                    didRestrict()
                }
                throw error
            }
        }
        task = running
        taskID = runningID
        defer {
            if taskID == runningID {
                task = nil
                taskID = nil
            }
        }
        try await running.value
    }

    private static func isTemporaryAvailabilityFailure(_ error: Error) -> Bool {
        if let failure = error as? IMSyncProtocol.Failure,
           failure.code == "SYNC_NO_PROGRESS" {
            return true
        }
        if let failure = error as? IMAPIError {
            // Availability errors give no authoritative permission or history update.
            switch (failure.status, failure.code) {
            /// 网络异常、限流和指定的同步服务错误按暂时不可用处理。
            case (0, "TRANSPORT_UNKNOWN"), (429, _), (500, "INTERNAL"),
                 (502, ""), (503, ""), (504, ""), (503, "SYNC_SNAPSHOT_BUSY"),
                (503, "SYNC_STREAM_INCOMPLETE"), (503, "SYNC_RESPONSE_TOO_LARGE"),
                (409, "SYNC_EVENT_TOO_LARGE"), (409, "SYNC_METADATA_TOO_LARGE"):
                return true
            /// 其他错误不归入暂时不可用。
            default:
                return false
            }
        }
        guard let failure = error as? URLError else {
            return false
        }
        return [.notConnectedToInternet,
                .networkConnectionLost,
                .timedOut,
                .cannotFindHost,
                .cannotConnectToHost,
                .dnsLookupFailed,
                .dataNotAllowed].contains(failure.code)
    }

    private func current() throws {
        guard !Task.isCancelled,
              isCurrent() else {
            try IMSyncProtocol.refuse("SYNC_CONTEXT_CHANGED")
        }
    }

    private func call(
        _ path: String,
        method: String = "GET",
        body: [String: IMJSON] = [:]
    )
        async throws -> IMJSON {
        try current()
        let value = try await request(path,
                                      method,
                                      body)
        try current()
        return value
    }

    private func synchronize() async throws {
        try current()
        var state = try store.syncState(namespace: namespace)
        catchingUp = state["catchingUp"] == .bool(true)
        let bootstrap = try await call("bootstrap")
        guard bootstrap["deploymentId"] == state["scopeId"],
              bootstrap["restoreEpoch"] == state["restoreEpoch"]
        else {
            try IMSyncProtocol.refuse("SYNC_CONTEXT_CHANGED")
        }
        guard bootstrap["features"]["authoritative_sync"] == .bool(true),
              bootstrap["features"]["sync_jetstream"] == .bool(true)
        else {
            try IMSyncProtocol.refuse("SYNC_CAPABILITY_REQUIRED")
        }
        let supportsSelfState = bootstrap["features"]["sync_self_state"] == .bool(true)
        if state["schemaVersion"] == .string("2"),
           !supportsSelfState {
            try IMSyncProtocol.refuse("SYNC_CAPABILITY_REQUIRED")
        }
        state = try store.syncSelectSchema(namespace: namespace,
                                           expected: state,
                                           schema: supportsSelfState ? "2" : "1")
        let schema = state["schemaVersion"].text.isEmpty ? "1" : state["schemaVersion"].text
        var identity: [String: IMJSON] = [:]
        for key in ["scopeId",
                    "principalId",
                    "sourceContextId",
                    "deviceId",
                    "storeGeneration",
                    "restoreEpoch",] {
            identity[key] = state[key]
        }
        for key in ["scopeId",
                    "principalId",
                    "deviceId",
                    "storeGeneration"] {
            _ = try IMSyncProtocol.id(state[key])
        }
        guard state["sourceContextId"] == .string("personal"),
              try IMSyncProtocol.counter(state["restoreEpoch"]) > 0
        else {
            try IMSyncProtocol.refuse("SYNC_CONTEXT_CHANGED")
        }
        var registrationBody: [String: IMJSON] = [
            "requestId": state["registrationRequestId"],
            "storeGeneration": state["storeGeneration"],
        ]
        if schema == "2" {
            registrationBody["schemaVersion"] = .string("2")
        }
        let registration = try await call("sync/device",
                                          method: "PUT",
                                          body: registrationBody)
        try IMSyncProtocol.binding(registration,
                                   expected: .object(identity))
        guard registration["qualification"] == .string("transport_only"),
              registration["qualifiedAck"] == .bool(false)
        else {
            try IMSyncProtocol.refuse()
        }
        _ = try IMSyncProtocol.id(registration["streamId"])
        if schema == "2",
           registration["schemaVersion"] != .string("2") {
            try IMSyncProtocol.refuse("SYNC_UNSUPPORTED_SCHEMA")
        }
        if state["streamId"] != .null,
           state["streamId"] != registration["streamId"] {
            try IMSyncProtocol.refuse("SYNC_CONTEXT_CHANGED")
        }
        state = try store.syncUpdate(namespace: namespace,
                                     expected: state,
                                     next: state.setting("streamId",
                                                         registration["streamId"]))
        identity["streamId"] = registration["streamId"]
        let binding: IMJSON = .object(identity)
        let context = try await call("sync/context" + (schema == "2" ? "?schemaVersion=2" : ""))
        try IMSyncProtocol.binding(context,
                                   expected: binding)
        guard context["qualification"] == .string("transport_only"),
              context["qualifiedAck"] == .bool(false),
              context["afterReceiptEnabled"] == .bool(false)
        else {
            try IMSyncProtocol.refuse()
        }
        _ = try IMSyncProtocol.counter(context["head"])
        _ = try IMSyncProtocol.digest(context["permissionGeneration"])
        if schema == "2" {
            let included = Set(context["coverage"]["included"].list.map {
                $0.text
            })
            guard context["coverage"]["schemaVersion"] == .string("2"),
                  Set(["own_font_preference",
                       "own_conversation_views",
                       "own_read_points",
                       "own_read_observation_metadata"]).isSubset(of: included)
            else {
                try IMSyncProtocol.refuse("SYNC_COVERAGE_REQUIRED")
            }
        }
        if state["permissionGeneration"] != .null,
           state["permissionGeneration"] != context["permissionGeneration"] {
            try store.syncRestrict(namespace: namespace,
                                   reason: "SYNC_PERMISSION_CHANGED",
                                   resetSnapshot: true)
            didRestrict()
            state = try store.syncState(namespace: namespace)
        }
        if try IMSyncProtocol.counter(context["head"]) > IMSyncProtocol.counter(state["position"]) {
            catchingUp = true
            if state["catchingUp"] != .bool(true) {
                state = try store.syncUpdate(namespace: namespace,
                                             expected: state,
                                             next: state.setting("catchingUp",
                                                                 .bool(true)))
            }
        }
        var count = 0
        var seenCursors = Set<String>()
        var start = ContinuousClock.now
        if state["cursor"] == .null || !state["restriction"].text.isEmpty
            || state["permissionGeneration"] != context["permissionGeneration"] {
            catchingUp = true
            let boundary = try await snapshot(state,
                                              binding: binding)
            seenCursors.insert(boundary)
            state = try store.syncState(namespace: namespace)
            if state["catchingUp"] != .bool(true) {
                return
            }
            count = 1
        }
        seenCursors.insert(state["cursor"].text)
        while true {
            if count >= 8 || start.duration(to: .now) >= .seconds(2) {
                try await Task.sleep(for: .milliseconds(50))
                try current()
                count = 0
                start = .now
            }
            let raw = try await call(Self.changesPath(state["cursor"].text,
                                                      schema: schema))
            let delta = try IMSyncProtocol.changes(raw,
                                                   previous: state["position"],
                                                   epoch: state["restoreEpoch"],
                                                   permission: state["permissionGeneration"],
                                                   schema: schema)
            if delta["position"] != state["position"],
               !seenCursors.insert(delta["cursor"].text).inserted {
                try IMSyncProtocol.refuse("SYNC_NO_PROGRESS")
            }
            try current()
            try store.syncCommit(namespace: namespace,
                                 expected: state,
                                 next: completed(state,
                                                 delta: delta),
                                 projections: Self.projections(delta),
                                 events: delta["items"].list,
                                 proofs: [],
                                 replaceCloud: false,
                                 visibleConversation: schema == "2" ? nil : visibleConversation())
            guard delta["hasMore"] == .bool(true) else {
                return
            }
            catchingUp = true
            count += 1
            state = try store.syncState(namespace: namespace)
        }
    }

    private func snapshot(
        _ original: IMJSON,
        binding: IMJSON
    ) async throws -> String {
        var state = original
        // 兼容修复前保留的不可安装快照；正常重试必须申请新快照，不复用旧幂等请求。
        if state["restriction"] == .string("SYNC_PAGE_NOT_INSTALLABLE"),
           state["snapshotIntent"] != .null || state["manifest"] != .null {
            try store.syncRestrict(namespace: namespace,
                                   reason: "SYNC_PAGE_NOT_INSTALLABLE",
                                   resetSnapshot: true)
            state = try store.syncState(namespace: namespace)
        }
        let schema = state["schemaVersion"].text.isEmpty ? "1" : state["schemaVersion"].text
        if state["snapshotIntent"] == .null {
            let intent: IMJSON = .object([
                "requestId": .string(UUID().uuidString.lowercased()),
                "storeGeneration": state["storeGeneration"],
                "schemaVersion": .string(schema), "pageSize": .number(100),
            ])
            state = try store.syncUpdate(namespace: namespace,
                                         expected: state,
                                         next: state.setting("snapshotIntent",
                                                             intent))
        }
        let raw = try await call("sync/snapshots",
                                 method: "POST",
                                 body: state["snapshotIntent"].fields)
        let manifest = try IMSyncProtocol.manifest(raw,
                                                   binding: binding,
                                                   schema: schema)
        if state["manifest"] != .null,
           state["manifest"] != manifest {
            try IMSyncProtocol.refuse("SYNC_SNAPSHOT_INVALIDATED")
        }
        state = try store.syncUpdate(namespace: namespace,
                                     expected: state,
                                     next: state.setting("manifest",
                                                         manifest))
        var projections: [IMJSON] = []
        var verifiedPages: [IMJSON] = []
        var seen = Set<String>()
        for index in manifest["pageManifest"].list.indices {
            let page = try await call(
                "sync/snapshots/" + manifest["snapshotId"].text + "/pages/" + String(index))
            let values = try IMSyncProtocol.page(page,
                                                 manifest: manifest,
                                                 index: index)
            for value in values {
                guard seen.insert(try IMSyncProtocol.reference(value["ref"],
                                                               schema: schema)).inserted else {
                    try IMSyncProtocol.refuse("SYNC_DUPLICATE_REFERENCE")
                }
            }
            let staged: IMJSON = .object([
                "snapshotId": manifest["snapshotId"], "page": .number(Decimal(index)),
                "pageDigest": page["pageDigest"], "refs": page["refs"],
                "referenceEnvelope": page["referenceEnvelope"],
            ])
            state = try store.syncUpdate(namespace: namespace,
                                         expected: state,
                                         next: state,
                                         page: staged)
            verifiedPages.append(staged)
            projections.append(contentsOf: values)
        }
        let validation = try await call("sync/snapshots/" + manifest["snapshotId"].text + "/validate",
                                        method: "POST",
                                        body: [
                                            "pageDigests": .array(manifest["pageManifest"].list.map {
                                                $0["digest"]
                                            })
                                        ])
        let watermark = try IMSyncProtocol.validation(validation,
                                                      manifest: manifest)
        // 最终校验后再确认当前权限；正文和连续游标仍只在随后一次GRDB事务安装。
        let rawDelta = try await call(
            Self.changesPath(manifest["boundaryToken"].text,
                             schema: schema))
        let delta = try IMSyncProtocol.changes(rawDelta,
                                               previous: manifest["boundary"],
                                               epoch: manifest["restoreEpoch"],
                                               permission: manifest["permissionGeneration"],
                                               schema: schema)
        if delta["position"] != manifest["boundary"],
           delta["cursor"] == manifest["boundaryToken"] {
            try IMSyncProtocol.refuse("SYNC_NO_PROGRESS")
        }
        projections.append(contentsOf: Self.projections(delta))
        try current()
        _ = try IMSyncProtocol.validation(validation,
                                          manifest: manifest)
        let next = completed(state,
                             delta: delta).setting("classificationWatermark",
                                                   watermark)
        try store.syncCommit(namespace: namespace,
                             expected: state,
                             next: next,
                             projections: projections,
                             events: delta["items"].list,
                             proofs: [],
                             replaceCloud: true,
                             verifiedPages: verifiedPages)
        return manifest["boundaryToken"].text
    }

    private func reconcile() async {
        guard let batch = try? store.reconciliationBatch(namespace: namespace,
                                                         family: family,
                                                         after: reviewedThrough) else {
            return
        }
        for (row, original) in batch {
            guard isCurrent(),
                  !Task.isCancelled,
                  !catchingUp,
                  let conversation = try? IMSyncProtocol.id(original["conversationId"]) else {
                return
            }
            reviewedThrough = row
            do {
                let message = try await call("conversations/" + conversation + "/message-results",
                                             method: "POST",
                                             body: IMSession.wireFields(original.fields))
                guard !catchingUp,
                      let state = try store.syncStateIfPresent(namespace: namespace),
                      state["restriction"].text.isEmpty,
                      state["catchingUp"] != .bool(true) else {
                    return
                }
                try store.acknowledgeOriginal(original,
                                              message: message,
                                              namespace: namespace)
                didResolve()
            } catch is IMSealFailure {
                // 升级前的明文原单只在本机保留，不阻塞后面的密文核对。
                continue
            } catch let failure as IMAPIError where failure.status == 429 {
                reviewAfter = Date().addingTimeInterval(failure.retryAfter ?? 30)
                return
            } catch let failure as IMAPIError where [403,
                                                     404,
                                                     409].contains(failure.status) {
                continue
            } catch {
                // 查无和未知均保留原单，不能回滚已经持久化的收信。
                return
            }
        }
    }

    private func completed(
        _ state: IMJSON,
        delta: IMJSON
    ) -> IMJSON {
        return state.setting("catchingUp",
                             delta["hasMore"])
            .setting("cursor",
                     delta["cursor"])
            .setting("position",
                     delta["position"])
            .setting("permissionGeneration",
                     delta["permissionGeneration"])
            .setting("snapshotIntent",
                     .null)
            .setting("manifest",
                     .null)
    }

    private static func projections(_ delta: IMJSON) -> [IMJSON] {
        return delta["items"].list.filter {
            $0["kind"] == .string("reference")
        }.map {
            $0["projection"]
        }
    }

    private static func escape(_ value: String) -> String {
        let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?#/"))
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }

    private static func changesPath(
        _ cursor: String,
        schema: String
    ) -> String {
        return "sync/changes?cursor=" + escape(cursor) + "&limit=500"
            + (schema == "2" ? "&schemaVersion=2" : "")
    }
}
