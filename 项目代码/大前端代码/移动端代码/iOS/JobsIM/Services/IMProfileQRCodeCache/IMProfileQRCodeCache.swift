//
//  IMProfileQRCodeCache.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import ImageIO
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers
import JobsIMCore   // 即时通讯基础模型与协议
import JobsByUIKit  // UIKit 控件与配置封装

@MainActor
final class IMProfileQRCodeCache {

    struct Entry {

        let link: String
        let expires: Date
        let image: UIImage
    }

    static let shared = IMProfileQRCodeCache()
    static let didChange = Notification.Name("JobsIM.profileQRCodeCacheDidChange")

    private let session = IMSession.shared
    private let disk = IMProfileQRCodeDisk()
    private var scope: IMProfileQRCodeDisk.Scope?
    private var generation = 0
    private var active = false
    private var task: Task<Void, Never>?
    private var entries: [IMProfileQRKind: Entry] = [:]
    private(set) var unavailable = false

    func setActive(_ active: Bool) {
        self.active = active
        if !active {
            task?.cancel()
            task = nil
        }
        sessionDidChange()
    }

    func sessionDidChange() {
        let binding = currentScope()
        if binding != scope {
            generation += 1
            task?.cancel()
            task = nil
            scope = binding
            entries.removeAll()
            unavailable = false
            publish()
            if binding == nil {
                let generation = generation
                Task {
                    await disk.clear(generation: generation)
                }
            }
        }
        guard active,
              let binding,
              task == nil else {
            return
        }
        let generation = generation
        task = Task { [weak self] in
            await self?.refresh(binding,
                                generation: generation)
        }
    }

    func code(for kind: IMProfileQRKind) -> Entry? {
        guard let scope,
              currentScope() == scope,
              let entry = entries[kind],
              entry.expires > Date() else {
            return nil
        }
        return entry
    }

    #if DEBUG
        func clearForDebugReset(deployment: String) async throws {
            if scope?.deployment == deployment {
                generation += 1
                task?.cancel()
                task = nil
                scope = nil
                entries.removeAll()
                unavailable = false
                publish()
            }
            try await disk.clearForDebugReset(deployment: deployment,
                                              generation: generation)
        }
    #endif

    private func currentScope() -> IMProfileQRCodeDisk.Scope? {
        #if DEBUG
            let environment = ProcessInfo.processInfo.environment
            if session.demo,
               environment["JOBS_IM_SYNC_INJECTED_TESTS"] == "1",
               environment["JOBS_IM_PROFILE_QR_PREVIEW"] == "1" {
                return .init(namespace: session.namespace.key,
                             family: "",
                             deployment: "11111111-1111-1111-1111-111111111111",
                             preview: true)
            }
        #endif
        guard let pair = session.currentCredentialPair,
              pair.permitsCachedHistory(at: Date()),
              UUID(uuidString: session.deployment) != nil else {
            return nil
        }
        return .init(namespace: session.namespace.key,
                     family: pair.familyID,
                     deployment: session.deployment,
                     preview: false)
    }

    private func refresh(
        _ scope: IMProfileQRCodeDisk.Scope,
        generation: Int
    ) async {
        var records = await disk.load(scope: scope,
                                      generation: generation)
        guard isCurrent(scope,
                        generation: generation) else {
            return
        }
        apply(records,
              scope: scope)
        while isCurrent(scope,
                        generation: generation) {
            let now = Date()
            let current = records.filter { key, record in
                guard let kind = IMProfileQRKind(rawValue: key) else {
                    return false
                }
                return record.expires > now && entries[kind]?.link == record.link
            }
            if current.count != records.count {
                records = current
                apply(records,
                      scope: scope)
                await disk.save(records,
                                scope: scope,
                                generation: generation)
                guard isCurrent(scope,
                                generation: generation) else {
                    return
                }
            }
            var failed = false
            for kind in IMProfileQRKind.allCases where records[kind.rawValue] == nil {
                guard isCurrent(scope,
                                generation: generation) else {
                    return
                }
                do {
                    let pass = try await issue(kind,
                                               scope: scope)
                    guard isCurrent(scope,
                                    generation: generation) else {
                        return
                    }
                    guard pass.expires > Date() else {
                        failed = true
                        continue
                    }
                    records[kind.rawValue] = pass
                    apply(records,
                          scope: scope)
                    await disk.save(records,
                                    scope: scope,
                                    generation: generation)
                } catch {
                    guard isCurrent(scope,
                                    generation: generation) else {
                        return
                    }
                    failed = true
                }
            }
            if failed != unavailable {
                unavailable = failed
                publish()
            }
            let nextExpiry = records.values.map(\.expires).min()?.timeIntervalSinceNow ?? 15
            let delay = min(failed ? 15 : 300,
                            max(0.1,
                                nextExpiry))
            do {
                try await Task.sleep(for: .seconds(delay))
            } catch {
                return
            }
        }
        if !Task.isCancelled,
           generation == self.generation {
            task = nil
            sessionDidChange()
        }
    }

    private func isCurrent(
        _ expected: IMProfileQRCodeDisk.Scope,
        generation: Int
    ) -> Bool {
        return !Task.isCancelled && active && generation == self.generation && currentScope() == expected
    }

    private func issue(
        _ kind: IMProfileQRKind,
        scope: IMProfileQRCodeDisk.Scope
    ) async throws -> IMProfileQRCodeDisk.Record {
        let token: String
        let expires: Date
        if scope.preview {
            token = "demo-" + kind.rawValue + "-" + UUID().uuidString
            let requested = ProcessInfo.processInfo.environment["JOBS_IM_PROFILE_QR_PREVIEW_TTL"].flatMap(Int.init)
            let lifetime = requested.flatMap {
                (10...300).contains($0) ? $0 : nil
            } ?? 300
            expires = Date().addingTimeInterval(TimeInterval(lifetime))
        } else {
            let response = try await session.action("me/profile-code",
                                                    body: ["purpose": .string(kind.rawValue)],
                                                    synchronizationFamily: scope.family)
            token = response["code"].text
            guard let deadline = IMSyncProtocol.date(response["expiresAt"].text),
                  deadline > Date() else {
                throw IMSession.SessionError.invalidInstance
            }
            expires = deadline
        }
        guard let link = IMProfileQRPayload.url(kind: kind,
                                                deployment: scope.deployment,
                                                code: token),
              let png = await disk.render(link) else {
            throw IMSession.SessionError.invalidInstance
        }
        return .init(link: link,
                     expires: expires,
                     png: png)
    }

    private func apply(
        _ records: [String: IMProfileQRCodeDisk.Record],
        scope: IMProfileQRCodeDisk.Scope
    ) {
        var next: [IMProfileQRKind: Entry] = [:]
        for kind in IMProfileQRKind.allCases {
            guard let record = records[kind.rawValue],
                  record.expires > Date(),
                  let payload = IMProfileQRPayload(record.link),
                  payload.kind == kind,
                  payload.deployment == scope.deployment,
                  let image = entries[kind]?.link == record.link ? entries[kind]?.image : UIImage(data: record.png) else {
                continue
            }
            next[kind] = Entry(link: record.link,
                               expires: record.expires,
                               image: image)
        }
        entries = next
        publish()
    }

    private func publish() {
        NSObject.post(Self.didChange.rawValue,
                      object: self)
    }
}

// 缓存只包含当前账户的短期链接与已渲染位图，不进入应用备份。
actor IMProfileQRCodeDisk {

    struct Scope: Codable,
                  Equatable,
                  Sendable {

        let namespace: String
        let family: String
        let deployment: String
        let preview: Bool
    }

    struct Record: Codable,
                   Sendable {

        let link: String
        let expires: Date
        let png: Data
    }

    private struct Snapshot: Codable {

        let scope: Scope
        let codes: [String: Record]
    }

    private let file: URL
    private var generation = 0
    private lazy var renderer = CIContext(options: [.cacheIntermediates: false])

    init(file: URL? = nil) {
        self.file = file ?? FileManager.default.urls(for: .cachesDirectory,
                                                     in: .userDomainMask)[0]
            .appendingPathComponent("JobsIM-ProfileQRCodes.plist")
    }

    func load(
        scope: Scope,
        generation: Int
    ) -> [String: Record] {
        guard accept(generation),
              !scope.preview,
              let data = try? Data(contentsOf: file),
              data.count <= 1024 * 1024 else {
            return [:]
        }
        guard let snapshot = try? PropertyListDecoder().decode(Snapshot.self,
                                                               from: data),
              snapshot.scope == scope else {
            try? FileManager.default.removeItem(at: file)
            return [:]
        }
        return snapshot.codes
    }

    func save(
        _ codes: [String: Record],
        scope: Scope,
        generation: Int
    ) {
        guard accept(generation),
              !scope.preview else {
            return
        }
        if codes.isEmpty {
            try? FileManager.default.removeItem(at: file)
            return
        }
        guard let data = try? PropertyListEncoder().encode(Snapshot(scope: scope,
                                                                    codes: codes)) else {
            return
        }
        try? data.write(to: file,
                        options: [.atomic, .completeFileProtection])
    }

    func clear(generation: Int) {
        guard accept(generation) else {
            return
        }
        try? FileManager.default.removeItem(at: file)
    }

    #if DEBUG
        func clearForDebugReset(
            deployment: String,
            generation: Int
        ) throws {
            guard accept(generation),
                  let data = try? Data(contentsOf: file),
                  let snapshot = try? PropertyListDecoder().decode(Snapshot.self,
                                                                   from: data),
                  snapshot.scope.deployment == deployment else {
                return
            }
            do {
                try FileManager.default.removeItem(at: file)
            } catch let error as CocoaError where error.code == .fileNoSuchFile {
        }
        }
    #endif

    private func accept(_ generation: Int) -> Bool {
        guard !Task.isCancelled,
              generation >= self.generation else {
            return false
        }
        self.generation = generation
        return true
    }

    func render(_ link: String) -> Data? {
        guard !Task.isCancelled else {
            return nil
        }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(link.utf8)
        filter.correctionLevel = "H"
        guard let output = filter.outputImage,
              let code = renderer.createCGImage(output,
                                                from: output.extent) else {
            return nil
        }
        let scale = 8
        let quietZone = 4 * scale
        let size = (code.width + 8) * scale
        let gray = CGColorSpaceCreateDeviceGray()
        guard let context = CGContext(data: nil,
                                      width: size,
                                      height: size,
                                      bitsPerComponent: 8,
                                      bytesPerRow: 0,
                                      space: gray,
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else {
            return nil
        }
        context.setFillColor(gray: 1,
                             alpha: 1)
        context.fill(CGRect(x: 0,
                            y: 0,
                            width: size,
                            height: size))
        context.interpolationQuality = .none
        context.draw(code,
                     in: CGRect(x: quietZone,
                                y: quietZone,
                                width: code.width * scale,
                                height: code.height * scale))
        guard let image = context.makeImage() else {
            return nil
        }
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(bytes,
                                                                 UTType.png.identifier as CFString,
                                                                 1,
                                                                 nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination,
                                   image,
                                   nil)
        return CGImageDestinationFinalize(destination) ? bytes as Data : nil
    }
}
