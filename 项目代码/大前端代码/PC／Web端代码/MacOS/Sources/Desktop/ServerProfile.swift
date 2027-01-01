//
//  ServerProfile.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import CryptoKit
import Foundation

struct ServerProfile: Equatable {

    struct Receipt: Decodable,
                    Equatable {

        let url: String
        let deploymentId: String
        let caSha256: String?
        let tlsTrust: String?
        let protocolVersion: String?
        #if DEBUG
        let mode: String?
        let localInstance: String?
        #endif
    }

    var origin = ""
    private(set) var receipt: Receipt?
    private(set) var certificate: Data?
    private(set) var certificateName = ""

    mutating func importFile(_ url: URL) throws {
        let granted = url.startAccessingSecurityScopedResource()
        defer {
            if granted {
                url.stopAccessingSecurityScopedResource()
            }
        }
        guard url.isFileURL,
              let length = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              (1...1_048_576).contains(length) else {
            throw IMClientError("INVALID_RESPONSE")
        }
        let data = try Data(contentsOf: url)
        if url.pathExtension.lowercased() == "json" {
            let item = try JSONDecoder.make().decode(Receipt.self,
                                                     from: data)
            guard !item.deploymentId.isEmpty,
                  item.protocolVersion == nil || item.protocolVersion == "1",
                  item.tlsTrust == nil || item.tlsTrust == "system",
                  item.tlsTrust == nil || item.caSha256 == nil else {
                throw IMClientError("INVALID_RESPONSE")
            }
            _ = try IMClient(origin: item.url)
            self = ServerProfile(origin: item.url)
            receipt = item
        } else {
            guard receipt?.tlsTrust != "system" else {
                throw IMClientError("DEPLOYMENT_CHANGED")
            }
            _ = try IMClient(origin: origin,
                             caData: data)
            if let digest = receipt?.caSha256 {
                let der: Data
                if let pem = String(data: data,
                                    encoding: .utf8),
                   let decoded = Data(base64Encoded: pem.split(whereSeparator: \.isNewline).dropFirst().dropLast().joined()) {
                    der = decoded
                } else {
                    der = data
                }
                let hash = SHA256.hash(data: der).map {
                    String(format: "%02x",
                           $0)
                }.joined()
                guard hash == digest.lowercased().filter({ $0 != ":" }) else {
                    throw IMClientError("DEPLOYMENT_CHANGED")
                }
            }
            certificate = data
            certificateName = url.lastPathComponent
        }
    }

    mutating func clearCertificate() {
        certificate = nil
        certificateName = ""
    }

    func connect() async throws -> IMClient {
        guard receipt?.caSha256 == nil || certificate != nil else {
            throw IMClientError("INVALID_CA")
        }
        let client = try IMClient(origin: origin,
                                  caData: certificate)
        if let receipt {
            let instance = try await client.bootstrap()
            guard instance.deploymentID.lowercased() == receipt.deploymentId.lowercased() else {
                throw IMClientError("DEPLOYMENT_CHANGED")
            }
        }
        return client
    }
}
