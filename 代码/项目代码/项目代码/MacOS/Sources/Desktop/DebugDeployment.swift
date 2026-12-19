//
//  DebugDeployment.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

#if DEBUG
import Foundation

enum DebugDeployment {

    // 复制到另一台电脑时只用签名包内资料，不去枚举电脑上的其他 JobsIM 实例。
    static func load(
        resources: URL? = Bundle.main.resourceURL,
        instances: URL? = nil,
        applicationSupport: URL = .applicationSupportDirectory
    ) throws -> ServerProfile? {
        guard let resources else {
            return nil
        }
        let address = resources.appending(path: "部署地址.json")
        let ca = resources.appending(path: "信任证书.crt")
        guard FileManager.default.fileExists(atPath: address.path) else {
            if FileManager.default.fileExists(atPath: ca.path) {
                throw IMClientError("INVALID_CA")
            }
            return nil
        }
        var bundled = try profile(address)
        guard let receipt = bundled.receipt else {
            throw IMClientError("INVALID_RESPONSE")
        }
        if receipt.mode == "online", receipt.tlsTrust == "system" {
            return bundled
        }
        guard receipt.mode == "debug" else {
            throw IMClientError("INVALID_RESPONSE")
        }
        try attach(ca,
                   to: &bundled)
        guard let key = receipt.localInstance,
              key.utf8.count == 16,
              key.allSatisfy({ $0.isASCII && $0.isHexDigit }) else {
            return bundled
        }
        let folder: URL
        if let instances {
            folder = instances.appending(path: key)
        } else {
            guard let resolved = try localFolder(for: key,
                                                 in: applicationSupport) else {
                return bundled
            }
            folder = resolved
        }
        let current = folder.appending(path: "frontend-build.json")
        guard FileManager.default.fileExists(atPath: current.path) else {
            return bundled
        }

        // 部署可能已换网。只接受与包内同一部署、地址和指纹相互匹配的一整套新资料。
        let fresh = try profile(current)
        guard fresh.receipt?.mode == "debug",
              fresh.receipt?.deploymentId.lowercased() == receipt.deploymentId.lowercased() else {
            throw IMClientError("DEPLOYMENT_CHANGED")
        }
        let connection = folder.appending(path: "connection.json")
        if !FileManager.default.fileExists(atPath: connection.path) && fresh.origin == bundled.origin {
            return bundled
        }
        var live = try profile(connection)
        guard live.origin == fresh.origin,
              live.receipt?.protocolVersion == "1",
              live.receipt?.deploymentId.lowercased() == receipt.deploymentId.lowercased() else {
            throw IMClientError("DEPLOYMENT_CHANGED")
        }
        try attach(folder.appending(path: "TLS/ca.crt"),
                   to: &live)
        return live
    }

    // 两处同 ID 时，即使只剩一张收据，也不能推断哪一个实例有效。
    private static func localFolder(
        for key: String,
        in support: URL
    ) throws -> URL? {
        var found: URL?
        for root in ["JobsSoftwareProjects/IMServer/Instances", "JobsIM/Instances"] {
            let candidate = support.appending(path: root).appending(path: key)
            do {
                let values = try candidate.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                guard values.isDirectory == true, values.isSymbolicLink != true, found == nil else {
                    throw IMClientError("DEPLOYMENT_CHANGED")
                }
                found = candidate
            } catch CocoaError.fileReadNoSuchFile {
                continue
            }
        }
        return found
    }

    private static func profile(_ address: URL) throws -> ServerProfile {
        var result = ServerProfile()
        try read(address,
                 limit: 4096,
                 into: &result)
        guard let receipt = result.receipt, UUID(uuidString: receipt.deploymentId) != nil,
              let target = URLComponents(string: result.origin),
              target.scheme == "https", target.port != nil, target.path.isEmpty else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result
    }

    private static func attach(
        _ certificate: URL,
        to profile: inout ServerProfile
    ) throws {
        guard let host = URLComponents(string: profile.origin)?.host,
              profile.receipt?.caSha256 != nil else {
            throw IMClientError("INVALID_CA")
        }
        let octets = host.split(separator: ".").compactMap { UInt8($0) }
        guard octets.count == 4, octets.map(String.init).joined(separator: ".") == host,
              octets[0] == 10 || (octets[0] == 172 && (16...31).contains(octets[1])) ||
              (octets[0] == 192 && octets[1] == 168) else {
            throw IMClientError("INVALID_ORIGIN")
        }
        try read(certificate,
                 limit: 65_535,
                 into: &profile)
    }

    private static func read(
        _ file: URL,
        limit: Int,
        into profile: inout ServerProfile
    ) throws {
        let values = try file.resourceValues(forKeys: [.isSymbolicLinkKey, .isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true,
              let size = values.fileSize, (1...limit).contains(size) else {
            throw IMClientError("INVALID_RESPONSE")
        }
        try profile.importFile(file)
    }
}
#endif
