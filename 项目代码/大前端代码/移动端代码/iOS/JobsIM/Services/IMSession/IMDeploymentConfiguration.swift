//
//  IMDeploymentConfiguration.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

struct IMDeploymentConfiguration: Decodable {

    let mode: String
    let url: String
    let deploymentId: UUID

    static func bundled(in bundle: Bundle = .main) -> IMDeploymentConfiguration? {
        guard let resource = bundle.url(forResource: "部署地址",
                                        withExtension: "json"),
              let data = try? Data(contentsOf: resource),
              data.count <= 4096,
              let value = try? JSONDecoder().decode(Self.self,
                                                    from: data),
              let origin = URLComponents(string: value.url),
              origin.scheme == "https",
              origin.host != nil,
              let port = origin.port,
              (1...65535).contains(port),
              origin.user == nil,
              origin.password == nil,
              origin.query == nil,
              origin.fragment == nil,
              origin.path.isEmpty,
              ["debug",
               "online"].contains(value.mode)
        else {
            return nil
        }
        return value
    }

    @MainActor
    func bundledTrust(in bundle: Bundle = .main) throws -> IMInstanceCertificate? {
        guard mode == "debug" else {
            return nil
        }
        #if DEBUG
            guard IMTrustStore.allowsLocalCode(for: url),
                  let archive = bundle.url(forResource: "信任证书",
                                           withExtension: "crt")
            else {
                return nil
            }
            let certificate = try Data(contentsOf: archive)
            guard certificate.count < 65536 else {
                throw IMSession.SessionError.invalidInstance
            }
            return try IMInstanceCertificate(address: url,
                                             certificate: certificate,
                                             verifiedFingerprint: IMInstanceCertificate.sha256Fingerprint(of: certificate))
        #else
            return nil
        #endif
    }
}

struct IMDeploymentImportReceipt {

    let origin: URL
    let deploymentID: UUID?
    let caFingerprint: String?
    let usesSystemTrust: Bool

    static func read(_ data: Data) throws -> Self {
        return try parse(JSONDecoder().decode(IMJSON.self,
                                              from: data))
    }

    static func parse(_ descriptor: IMJSON) throws -> Self {
        guard let parts = URLComponents(string: descriptor["url"].text),
              parts.scheme == "https",
              let host = parts.host,
              !host.isEmpty,
              parts.port.map({
                  (1...65535).contains($0)
              }) ?? true,
              parts.user == nil,
              parts.password == nil,
              parts.query == nil,
              parts.fragment == nil,
              ["",
               "/"].contains(parts.percentEncodedPath),
              let origin = parts.url else {
            throw URLError(.badURL)
        }
        let rawID = descriptor["deploymentId"].text
        let id = UUID(uuidString: rawID)
        let rawFingerprint = descriptor["caSha256"].text
        let fingerprint = normalizedFingerprint(rawFingerprint)
        let trust = descriptor["tlsTrust"].text
        let protocolVersion = descriptor["protocolVersion"].text
        guard (descriptor["deploymentId"] == .null || id != nil),
              (descriptor["caSha256"] == .null || fingerprint != nil),
              (descriptor["tlsTrust"] == .null || trust == "system"),
              (descriptor["protocolVersion"] == .null || protocolVersion == "1"),
              !(trust == "system" && fingerprint != nil) else {
            throw URLError(.cannotDecodeContentData)
        }
        return Self(origin: origin,
                    deploymentID: id,
                    caFingerprint: fingerprint,
                    usesSystemTrust: trust == "system")
    }

    static func normalizedFingerprint(_ text: String) -> String? {
        let hex = text.lowercased().filter {
            $0 != ":"
        }
        guard hex.utf8.count == 64,
              hex.utf8.allSatisfy({
                  (48...57).contains($0) || (97...102).contains($0)
              }) else {
            return nil
        }
        return hex
    }
}

#if DEBUG
    struct IMDebugDeploymentHandoff: Decodable {

        let issuedAt: Int64
        let connection: IMJSON
        let certificate: Data

        static let incoming = URL.libraryDirectory.appending(path: "JobsIM-Debug-Deployment.json")
        private static let applied = URL.libraryDirectory.appending(path: "JobsIM-Debug-Deployment-Applied.json")
        private static let sequenceKey = "debugDeploymentHandoff.processedAt"
        static let maximumSize = 96 * 1024

        struct Candidate {

            let deploymentID: UUID
            let certificate: IMInstanceCertificate
        }

        private struct Acknowledgment: Encodable {

            let issuedAt: Int64
            let url: String
            let deploymentId: UUID
            let caSha256: String
        }

        func isNewer(
            than previous: Int64,
            now: Date = Date()
        ) -> Bool {
            let received = TimeInterval(issuedAt)
            let current = now.timeIntervalSince1970
            return issuedAt > previous && received >= current - 86_400 && received <= current + 120
        }

        @MainActor
        func verifiedCandidate() throws -> Candidate {
            let receipt = try IMDeploymentImportReceipt.parse(connection)
            let address = receipt.origin.absoluteString
            guard connection["protocolVersion"].text == "1",
                  let deploymentID = receipt.deploymentID,
                  let fingerprint = receipt.caFingerprint,
                  !receipt.usesSystemTrust,
                  IMTrustStore.allowsLocalCode(for: address),
                  !certificate.isEmpty,
                  certificate.count <= 65_536
            else {
                throw IMSession.SessionError.invalidInstance
            }
            let trust = try IMInstanceCertificate(address: address,
                                                  certificate: certificate,
                                                  verifiedFingerprint: fingerprint)
            return Candidate(deploymentID: deploymentID,
                             certificate: trust)
        }

        static func read() throws -> (value: Self, bytes: Data) {
            let bytes = try IMDeploymentImportFiles.read(incoming,
                                                         limit: maximumSize)
            return (try JSONDecoder.make()
                .decode(Self.self,
                        from: bytes), bytes)
        }

        static var processedSequence: Int64 {
            return Int64(UserDefaults.standard.string(forKey: sequenceKey) ?? "") ?? 0
        }

        func markProcessed() {
            UserDefaults.standard.set(String(max(Self.processedSequence,
                                                 issuedAt)),
                                      forKey: Self.sequenceKey)
        }

        func writeAcknowledgment(for candidate: Candidate) throws {
            let acknowledgment = Acknowledgment(issuedAt: issuedAt,
                                                url: candidate.certificate.address,
                                                deploymentId: candidate.deploymentID,
                                                caSha256: candidate.certificate.fingerprint)
            try JSONEncoder.make()
                .encode(acknowledgment).write(to: Self.applied,
                                              options: .atomic)
        }
    }
#endif

struct IMDeploymentImportFiles {

    var address: URL?
    var certificate: URL?

    private static let selectionKey = "deploymentImport.selection"
    private static let noCertificate = "none"

    static let documents: URL = {
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-test-empty-deployment-import") {
                return URL.temporaryDirectory.appending(path: UUID().uuidString,
                                                        directoryHint: .isDirectory)
            }
        #endif
        return URL.documentsDirectory
    }()
    private static var copiedFiles: URL {
        return URL.applicationSupportDirectory.appending(path: "DeploymentImport",
                                                         directoryHint: .isDirectory)
    }

    static func defaults() -> Self {
        let localFolders = preferredFolders() + [documents]
        let local = localFolders.lazy.compactMap { folder -> Self? in
            guard let address = file(in: folder,
                                     named: ["部署地址.json",
                                             "connection.json"]) else {
                return nil
            }
            return Self(address: address,
                        certificate: file(in: folder,
                                          named: ["信任证书.crt",
                                                  "ca.crt"]))
        }.first
        let previous = UserDefaults.standard.dictionary(forKey: selectionKey) as? [String: String] ?? [:]
        let address = restored(previous["address"])
        let certificate = restored(previous["certificate"])
        if address != nil {
            return Self(address: address,
                        certificate: certificate)
        }
        if let local {
            return local
        }
        return Self(address: Bundle.main.url(forResource: "部署地址",
                                             withExtension: "json"),
                    certificate: Bundle.main.url(forResource: "信任证书",
                                                 withExtension: "crt"))
    }

    private static func preferredFolder(for selected: URL?) -> URL {
        if let selected,
           relativePath(selected,
                        under: documents) != nil {
            let folder = selected.deletingLastPathComponent()
            if folder.standardizedFileURL != documents.standardizedFileURL {
                return folder
            }
        }
        return preferredFolders().first ?? documents
    }

    static func browsingFolders(for selected: URL?) -> [URL] {
        let root = documents.resolvingSymlinksInPath().standardizedFileURL
        let preferred = preferredFolder(for: selected).resolvingSymlinksInPath().standardizedFileURL
        guard let relative = relativePath(preferred,
                                          under: root) else {
            return [root]
        }
        var folders = [root]
        var parent = root
        let keys: Set<URLResourceKey> = [.isDirectoryKey,
                                         .isSymbolicLinkKey]
        for component in relative.split(separator: "/") {
            let child = parent.appending(path: String(component),
                                         directoryHint: .isDirectory)
            guard let properties = try? child.resourceValues(forKeys: keys),
                  properties.isDirectory == true,
                  properties.isSymbolicLink != true else {
                break
            }
            folders.append(child)
            parent = child
        }
        return folders
    }

    static func displayPath(_ url: URL) -> String {
        if let local = relativePath(url,
                                    under: documents) {
            return "JobsIM/" + local
        }
        if relativePath(url,
                        under: Bundle.main.bundleURL) != nil {
            return "JobsIM.app/" + url.lastPathComponent
        }
        return url.lastPathComponent
    }

    static func read(_ url: URL) throws -> Data {
        return try read(url,
                        limit: 65_536)
    }

    fileprivate static func read(
        _ url: URL,
        limit: Int
    ) throws -> Data {
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        let keys: Set<URLResourceKey> = [.isRegularFileKey,
                                         .isSymbolicLinkKey,
                                         .fileSizeKey]
        let values = try url.resourceValues(forKeys: keys)
        guard values.isRegularFile == true,
              values.isSymbolicLink != true,
              let size = values.fileSize,
              size > 0,
              size <= limit else {
            throw URLError(.cannotDecodeContentData)
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer {
            try? handle.close()
        }
        guard let bytes = try handle.read(upToCount: limit + 1),
              !bytes.isEmpty,
              bytes.count <= limit else {
            throw URLError(.cannotDecodeContentData)
        }
        return bytes
    }

    static func stagePickedFile(_ file: URL) throws -> URL {
        let bytes = try read(file)
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString,
                                                         directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory,
                                                withIntermediateDirectories: true)
        let destination = directory.appending(path: file.lastPathComponent,
                                              directoryHint: .notDirectory)
        do {
            try bytes.write(to: destination,
                            options: .atomic)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
        return destination
    }

    func remember(
        addressData: Data,
        certificateData: Data?
    ) throws {
        guard let address else {
            return
        }
        let defaults = UserDefaults.standard
        let previous = defaults.dictionary(forKey: Self.selectionKey) as? [String: String] ?? [:]
        let folder = Self.copiedFiles.appending(path: UUID().uuidString,
                                                directoryHint: .isDirectory)
        let selection: [String: String]
        do {
            let addressReference = try Self.reference(address,
                                                      data: addressData,
                                                      in: folder,
                                                      slot: "address")
            let certificateReference: String
            if let certificate,
               let certificateData {
                certificateReference = try Self.reference(certificate,
                                                          data: certificateData,
                                                          in: folder,
                                                          slot: "certificate")
            } else {
                certificateReference = Self.noCertificate
            }
            selection = ["address": addressReference, "certificate": certificateReference]
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        defaults.set(selection,
                     forKey: Self.selectionKey)
        for oldPath in previous.values where !selection.values.contains(oldPath) {
            Self.removeOwnedCopy(oldPath)
        }
    }

    private static func reference(
        _ file: URL,
        data: Data,
        in folder: URL,
        slot: String
    ) throws -> String {
        if let local = relativePath(file,
                                    under: documents) {
            return "documents/" + local
        }
        if let resource = relativePath(file,
                                       under: Bundle.main.bundleURL) {
            return "bundle/" + resource
        }
        if let cached = relativePath(file,
                                     under: copiedFiles) {
            return "copies/" + cached
        }
        let slotDirectory = folder.appending(path: slot,
                                             directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: slotDirectory,
                                                withIntermediateDirectories: true)
        try data.write(to: slotDirectory.appending(path: file.lastPathComponent),
                       options: .atomic)
        return "copies/" + folder.lastPathComponent + "/" + slot + "/" + file.lastPathComponent
    }

    private static func removeOwnedCopy(_ reference: String) {
        let parts = reference.split(separator: "/")
        guard parts.count == 4,
              parts[0] == "copies",
              UUID(uuidString: String(parts[1])) != nil,
              parts[2] == "address" || parts[2] == "certificate",
              let file = restored(reference) else {
            return
        }
        let slot = file.deletingLastPathComponent()
        let folder = slot.deletingLastPathComponent()
        try? FileManager.default.removeItem(at: slot)
        if (try? FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty) == true {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    private static func restored(_ reference: String?) -> URL? {
        guard let reference,
              let separator = reference.firstIndex(of: "/") else {
            return nil
        }
        let folder: URL
        switch reference[..<separator] {
        /// 从应用文档目录还原文件地址。
        case "documents":
            folder = documents
        /// 从应用资源包还原文件地址。
        case "bundle":
            folder = Bundle.main.bundleURL
        /// 从本地副本目录还原文件地址。
        case "copies":
            folder = copiedFiles
        /// 未知的目录标记无法还原为文件地址。
        default:
            return nil
        }
        let file = folder.appending(path: String(reference[reference.index(after: separator)...]))
        guard relativePath(file,
                           under: folder) != nil else {
            return nil
        }
        return regularFile(file)
    }

    private static func file(
        in folder: URL,
        named names: [String]
    ) -> URL? {
        return names.lazy.compactMap {
            regularFile(folder.appending(path: $0))
        }.first
    }

    private static func regularFile(_ file: URL) -> URL? {
        let values = try? file.resourceValues(forKeys: [.isRegularFileKey,
                                                        .isSymbolicLinkKey])
        return values?.isRegularFile == true && values?.isSymbolicLink != true ? file : nil
    }

    private static func preferredFolders() -> [URL] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey,
                                         .isSymbolicLinkKey,
                                         .contentModificationDateKey]
        let children = (try? FileManager.default.contentsOfDirectory(at: documents,
                                                                     includingPropertiesForKeys: Array(keys),
                                                                     options: .skipsHiddenFiles)) ?? []
        return children.compactMap { entry -> (url: URL, changed: Date)? in
            guard entry.lastPathComponent.range(of: "^JobsIM-LAN-[A-Za-z0-9]{8}$",
                                                options: .regularExpression) != nil,
                  let values = try? entry.resourceValues(forKeys: keys),
                  values.isDirectory == true,
                  values.isSymbolicLink != true else {
                return nil
            }
            return (entry, values.contentModificationDate ?? .distantPast)
        }.sorted {
            $0.changed == $1.changed ? $0.url.lastPathComponent < $1.url.lastPathComponent : $0.changed > $1.changed
        }.map(\.url)
    }

    private static func relativePath(
        _ url: URL,
        under folder: URL
    ) -> String? {
        let prefix = folder.resolvingSymlinksInPath().standardizedFileURL.path + "/"
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        guard path.hasPrefix(prefix) else {
            return nil
        }
        return String(path.dropFirst(prefix.count))
    }
}

enum IMRemoteCertificate {

    private final class NoRedirects: NSObject,
                                     URLSessionTaskDelegate {

        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    static func downloadURL(from text: String) -> URL? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = value.contains("://") ? value : "https://" + value
        guard var parts = URLComponents(string: address),
              parts.scheme == "https",
              let host = parts.host,
              !host.isEmpty,
              parts.user == nil,
              parts.password == nil,
              parts.query == nil,
              parts.fragment == nil,
              ["",
               "/",
               "/ca.crt"].contains(parts.percentEncodedPath)
        else {
            return nil
        }
        parts.path = "/ca.crt"
        return parts.url
    }

    static func download(from text: String) async throws -> Data {
        guard let url = downloadURL(from: text) else {
            throw URLError(.badURL)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        let session = URLSession(configuration: configuration,
                                 delegate: NoRedirects(),
                                 delegateQueue: nil)
        defer {
            session.finishTasksAndInvalidate()
        }
        var request = URLRequest(url: url)
        request.setValue("true",
                         forHTTPHeaderField: "ngrok-skip-browser-warning")
        let (stream, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              response.expectedContentLength < 65536
        else {
            throw URLError(.badServerResponse)
        }
        var result = Data()
        for try await byte in stream {
            guard result.count < 65535 else {
                throw URLError(.dataLengthExceedsMaximum)
            }
            result.append(byte)
        }
        guard !result.isEmpty else {
            throw URLError(.zeroByteResource)
        }
        return result
    }
}
