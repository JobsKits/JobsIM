//
//  IMSealedChat.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月31日，星期四.
//

import Security
import CryptoKit
import Foundation
#if os(iOS)
import JobsByUIKit  // JSON 工厂
#endif

enum IMSealFailure: String,
                    LocalizedError {

    case invalid = "sealedInvalid"
    case pending = "sealedPending"
    case missing = "sealedMissing"
    case changed = "sealedChanged"
    case unavailable = "sealedUnsupported"
    case noKey = "sealedNoKey"
    case tooLarge = "sealedTooLarge"

    var errorDescription: String? {
        return NSLocalizedString(rawValue,
                                 comment: "")
    }
}

private extension Data {

    var jose: String {
        return base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init(jose value: String) throws {
        let base = value.replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let suffix = String(repeating: "=",
                            count: (4 - base.utf8.count % 4) % 4)
        guard let bytes = Data(base64Encoded: base + suffix),
              bytes.jose == value else {
            throw IMSealFailure.invalid
        }
        self = bytes
    }
}

struct IMSealedDevice: Codable,
                       Equatable,
                       Sendable {

    let userId: String
    let kid: String
    let encryptionKey: String
    let signingKey: String
    let proof: String
    let status: String

    fileprivate var registration: [String: String] {
        return ["encryptionKey": encryptionKey,
                "signingKey": signingKey,
                "proof": proof]
    }

    fileprivate func verifiedKey() throws -> SecKey {
        let signing = try Data(jose: signingKey)
        guard !userId.isEmpty,
              !userId.contains("\n"),
              encryptionKey != signingKey,
              kid == Data(SHA256.hash(data: signing)).jose else {
            throw IMSealFailure.invalid
        }
        _ = try IMSealedKeys.importPublic(Data(jose: encryptionKey))
        let key = try IMSealedKeys.importPublic(signing)
        let statement = "JobsIM-device-v1\n\(userId)\n\(encryptionKey)\n\(signingKey)"
        guard SecKeyVerifySignature(key,
                                    .rsaSignatureMessagePKCS1v15SHA256,
                                    Data(statement.utf8) as CFData,
                                    try Data(jose: proof) as CFData,
                                    nil) else {
            throw IMSealFailure.invalid
        }
        return key
    }
}

private struct IMSealedKeys {

    let signing: SecKey
    let encryption: SecKey
    let device: IMSealedDevice

    // Security 对 RSA 公钥导出 PKCS#1。线路固定使用 2048 位 RSA、65537 和 X.509 SPKI。
    private static let prefix = Data([0x30, 0x82, 0x01, 0x22, 0x30, 0x0d, 0x06, 0x09,
                                      0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01,
                                      0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0f, 0x00])

    static func importPublic(_ bytes: Data) throws -> SecKey {
        let metadata: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass: kSecAttrKeyClassPublic,
            kSecAttrKeySizeInBits: 2048
        ]
        guard bytes.count == 294,
              bytes.starts(with: prefix),
              bytes.suffix(5) == Data([2, 3, 1, 0, 1]),
              let key = SecKeyCreateWithData(Data(bytes.dropFirst(prefix.count)) as CFData,
                                             metadata as CFDictionary,
                                             nil),
              SecKeyGetBlockSize(key) == 256 else {
            throw IMSealFailure.invalid
        }
        return key
    }

    private static func exportPublic(_ key: SecKey) throws -> Data {
        guard let publicKey = SecKeyCopyPublicKey(key),
              let encoded = SecKeyCopyExternalRepresentation(publicKey, nil) else {
            throw IMSealFailure.noKey
        }
        let spki = prefix + (encoded as Data)
        _ = try importPublic(spki)
        return spki
    }

    private static func load(
        scope: String,
        role: String
    ) throws -> SecKey {
        var options: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits: 2048
        ]
        #if !JOBS_IM_SEALED_TEST
        let tag = Data("JobsIM.E2EE.v1.\(scope).\(role)".utf8)
        let query: [CFString: Any] = [
            kSecClass: kSecClassKey,
            kSecAttrApplicationTag: tag,
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass: kSecAttrKeyClassPrivate,
            kSecReturnRef: true
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary,
                                         &item)
        if status == errSecSuccess,
           let item, CFGetTypeID(item) == SecKeyGetTypeID() {
            return item as! SecKey
        }
        guard status == errSecItemNotFound else {
            throw IMSealFailure.noKey
        }
        // Mac 试用包使用临时签名，没有数据保护钥匙串的授权组。沿用登录凭据的本机钥匙串。
        #if os(macOS)
        options[kSecPrivateKeyAttrs] = [
            kSecAttrApplicationTag: tag,
            kSecAttrIsPermanent: true,
            kSecAttrIsExtractable: false
        ] as [CFString: Any]
        #else
        options[kSecPrivateKeyAttrs] = [
            kSecAttrApplicationTag: tag,
            kSecAttrIsPermanent: true,
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ] as [CFString: Any]
        #endif
        #endif
        guard let key = SecKeyCreateRandomKey(options as CFDictionary, nil) else {
            throw IMSealFailure.noKey
        }
        return key
    }

    static func sign(
        _ value: String,
        using key: SecKey
    ) throws -> String {
        guard let signature = SecKeyCreateSignature(key,
                                                    .rsaSignatureMessagePKCS1v15SHA256,
                                                    Data(value.utf8) as CFData,
                                                    nil) else {
            throw IMSealFailure.noKey
        }
        return (signature as Data).jose
    }

    init(
        scope: String,
        user: String
    ) throws {
        signing = try Self.load(scope: scope,
                                role: "sign")
        encryption = try Self.load(scope: scope,
                                   role: "decrypt")
        let spki = try Self.exportPublic(signing)
        let recipient = try Self.exportPublic(encryption).jose
        let statement = "JobsIM-device-v1\n\(user)\n\(recipient)\n\(spki.jose)"
        device = IMSealedDevice(userId: user,
                                kid: Data(SHA256.hash(data: spki)).jose,
                                encryptionKey: recipient,
                                signingKey: spki.jose,
                                proof: try Self.sign(statement,
                                                     using: signing),
                                status: "pending")
    }
}

struct IMSealedContent: Sendable {

    struct Attachment: Codable,
                       Sendable {

        let name: String
        let mime: String
        let data: String
        let caption: String

        var bytes: Data? {
            return try? Data(jose: data)
        }
    }

    let text: String
    var file: Attachment?
    var legacy = false
    var downloadable = false

    private static let prefix = "\0JIMFILE1."

    static func payload(
        text: String,
        bytes: Data? = nil,
        name: String = "",
        mime: String = ""
    ) throws -> String {
        guard !text.hasPrefix("\0"),
              text.utf8.count <= 16_384 else {
            throw IMSealFailure.invalid
        }
        guard let bytes else {
            return text
        }
        guard bytes.count <= 262_144 else {
            throw IMSealFailure.tooLarge
        }
        let value = Attachment(name: name,
                               mime: mime,
                               data: bytes.jose,
                               caption: text)
        try validate(value)
        let json = try JSONEncoder.make().encode(value)
        return prefix + String(decoding: json, as: UTF8.self)
    }

    private static func validate(_ value: Attachment) throws {
        guard !value.name.isEmpty,
              value.name.utf8.count <= 255,
              ![".", ".."].contains(value.name),
              value.name.rangeOfCharacter(from: .controlCharacters.union(CharacterSet(charactersIn: "/\\"))) == nil,
              value.caption.utf8.count <= 16_384,
              let bytes = value.bytes,
              (1...262_144).contains(bytes.count) else {
            throw IMSealFailure.invalid
        }
    }

    static func decode(_ text: String) throws -> Self {
        if text.hasPrefix(prefix) {
            let json = Data(text.dropFirst(prefix.count).utf8)
            let value = try JSONDecoder.make().decode(Attachment.self,
                                                      from: json)
            try validate(value)
            return Self(text: "📎 " + value.name + (value.caption.isEmpty ? "" : "\n" + value.caption),
                        file: value,
                        downloadable: true)
        }
        guard !text.hasPrefix("\0"),
              text.utf8.count <= 16_384 else {
            throw IMSealFailure.invalid
        }
        return Self(text: text)
    }
}

actor IMSealedChat {

    typealias Transport = @Sendable (String, [String: String]?) async throws -> Data

    struct Listing: Sendable {

        let own: IMSealedDevice
        let items: [IMSealedDevice]
        let changes: [IMSealedDevice]
    }

    private struct Roster: Decodable {

        let items: [IMSealedDevice]
        let missing: [String]?
    }

    private struct Signature: Codable,
                              Equatable {

        let alg: String
        let typ: String
        let kid: String
        let cid: String
        let uid: String
        let mid: String
    }

    private struct Recipient: Codable {

        struct Header: Codable {

            let kid: String
        }

        let header: Header
        let encrypted_key: String
    }

    private struct Envelope: Codable {

        let protected: String
        let recipients: [Recipient]
        let iv: String
        let ciphertext: String
        let tag: String
    }

    private static let protected = Data(#"{"alg":"RSA-OAEP-256","enc":"A256GCM"}"#.utf8).jose
    private let scope: String
    private let user: String
    private let request: Transport
    private var keys: IMSealedKeys?
    private var pinned: [String: Set<String>]
    private var changes = [String: IMSealedDevice]()
    private var senders = [String: IMSealedDevice]()

    init(
        instance: String,
        user: String,
        request: @escaping Transport
    ) {
        self.request = request
        self.user = user
        scope = Data(SHA256.hash(data: Data("\(instance)\n\(user)".utf8))).jose
        let saved = UserDefaults.standard.dictionary(forKey: "JobsIM.verified." + scope) as? [String: [String]]
        pinned = (saved ?? [:]).mapValues(Set.init)
    }

    private func identity() throws -> IMSealedKeys {
        if let keys {
            return keys
        }
        let local = try IMSealedKeys(scope: scope,
                                     user: user)
        keys = local
        return local
    }

    private func pin(_ device: IMSealedDevice) {
        changes[device.kid] = nil
        senders[device.kid] = device
        guard pinned[device.userId, default: []].insert(device.kid).inserted else {
            return
        }
        #if !JOBS_IM_SEALED_TEST
        UserDefaults.standard.set(pinned.mapValues {
            $0.sorted()
        }, forKey: "JobsIM.verified." + scope)
        #endif
    }

    func verify(_ device: IMSealedDevice) throws {
        guard changes[device.kid] == device else {
            throw IMSealFailure.changed
        }
        _ = try device.verifiedKey()
        pin(device)
    }

    @discardableResult
    func register() async throws -> IMSealedDevice {
        let local = try identity().device
        let data = try await request("e2ee/devices", local.registration)
        let result = try JSONDecoder.make().decode(IMSealedDevice.self,
                                                   from: data)
        guard result.kid == local.kid,
              result.userId == user,
              result.registration == local.registration else {
            throw IMSealFailure.invalid
        }
        pin(result)
        return result
    }

    func devices() async throws -> Listing {
        let own = try await register()
        let data = try await request("e2ee/devices", nil)
        let list = try JSONDecoder.make().decode(Roster.self,
                                                 from: data)
        for item in list.items {
            guard item.userId == user else {
                throw IMSealFailure.invalid
            }
            _ = try item.verifiedKey()
        }
        return Listing(own: own,
                       items: list.items,
                       changes: changes.values.sorted {
                           $0.kid < $1.kid
                       })
    }

    func authorize(_ target: IMSealedDevice) async throws {
        let local = try identity()
        guard target.userId == user,
              target.kid != local.device.kid,
              ["active", "pending"].contains(target.status) else {
            throw IMSealFailure.invalid
        }
        _ = try target.verifiedKey()
        let action = target.status == "pending" ? "approve" : "revoke"
        let content = "JobsIM-authorize-v1\n\(user)\n\(local.device.kid)\n\(target.kid)\n\(action)\n\(target.encryptionKey)"
        let data = try await request("e2ee/authorize", [
            "kid": local.device.kid,
            "target": target.kid,
            "action": action,
            "proof": try IMSealedKeys.sign(content,
                                            using: local.signing)
        ])
        let result = try JSONDecoder.make().decode([String: Bool].self,
                                                   from: data)
        guard result["ok"] == true else {
            throw IMSealFailure.invalid
        }
        if action == "approve" {
            pin(target)
        }
    }

    private func recipients(_ conversation: String) async throws -> [IMSealedDevice] {
        let own = try await register()
        guard own.status == "active" else {
            throw IMSealFailure.pending
        }
        guard UUID(uuidString: conversation) != nil else {
            throw IMSealFailure.invalid
        }
        let data = try await request("conversations/\(conversation)/e2ee", nil)
        let list = try JSONDecoder.make().decode(Roster.self,
                                                 from: data)
        guard list.missing?.isEmpty == true,
              list.items.contains(own),
              Set(list.items.map(\.kid)).count == list.items.count else {
            throw IMSealFailure.missing
        }
        let trustedBefore = pinned
        for item in list.items {
            guard item.status == "active" else {
                throw IMSealFailure.invalid
            }
            _ = try item.verifiedKey()
            if let trusted = trustedBefore[item.userId],
               !trusted.contains(item.kid) {
                changes[item.kid] = item
            } else {
                pin(item)
            }
        }
        guard list.items.allSatisfy({
            pinned[$0.userId]?.contains($0.kid) == true
        }) else {
            throw IMSealFailure.changed
        }
        return list.items
    }

    func seal(
        _ plaintext: String,
        conversation: String,
        message: String
    ) async throws -> String {
        guard !plaintext.isEmpty,
              plaintext.utf8.count <= 384 * 1024 else {
            throw IMSealFailure.tooLarge
        }
        if !plaintext.hasPrefix("\0JIMFILE1.") {
            guard !plaintext.hasPrefix("\0"), plaintext.utf8.count <= 16_384 else {
                throw IMSealFailure.invalid
            }
        }
        let roster = try await recipients(conversation)
        let local = try identity()
        let secret = SymmetricKey(size: .bits256)
        let box = try AES.GCM.seal(Data(plaintext.utf8),
                                   using: secret,
                                   authenticating: Data(Self.protected.utf8))
        var wrapped = [Recipient]()
        for device in roster {
            let publicKey = try IMSealedKeys.importPublic(Data(jose: device.encryptionKey))
            guard let encrypted = SecKeyCreateEncryptedData(publicKey,
                                                            .rsaEncryptionOAEPSHA256,
                                                            secret.withUnsafeBytes { Data($0) } as CFData,
                                                            nil) else {
                throw IMSealFailure.invalid
            }
            wrapped.append(Recipient(header: Recipient.Header(kid: device.kid),
                                     encrypted_key: (encrypted as Data).jose))
        }
        let envelope = Envelope(protected: Self.protected,
                                recipients: wrapped,
                                iv: Data(box.nonce).jose,
                                ciphertext: box.ciphertext.jose,
                                tag: box.tag.jose)
        let header = Signature(alg: "RS256",
                               typ: "JIM1",
                               kid: local.device.kid,
                               cid: conversation,
                               uid: user,
                               mid: message)
        let body = try JSONEncoder.make().encode(header).jose + "." + JSONEncoder.make().encode(envelope).jose
        let mac = try IMSealedKeys.sign(body,
                                        using: local.signing)
        let value = "JIM1." + body + "." + mac
        guard value.utf8.count <= 900 * 1024 else {
            throw IMSealFailure.tooLarge
        }
        return value
    }

    private func sender(
        _ kid: String,
        owner: String
    ) async throws -> IMSealedDevice {
        if let item = senders[kid], item.userId == owner {
            return item
        }
        guard try Data(jose: kid).count == 32 else {
            throw IMSealFailure.invalid
        }
        let data = try await request("e2ee/keys/" + kid, nil)
        let item = try JSONDecoder.make().decode(IMSealedDevice.self,
                                                 from: data)
        guard item.kid == kid, item.userId == owner else {
            throw IMSealFailure.invalid
        }
        _ = try item.verifiedKey()
        if (owner == user || pinned[owner] != nil),
           pinned[owner]?.contains(kid) != true {
            changes[kid] = item
            throw IMSealFailure.changed
        }
        return item
    }

    // 旧待发队列可能包含用户自己输入的 JIM1. 前缀。向网络交原单前必须验本机签名。
    func verifyOriginal(
        _ value: String,
        conversation: String,
        message: String
    ) throws {
        guard value.hasPrefix("JIM1."), value.utf8.count <= 900 * 1024 else {
            throw IMSealFailure.unavailable
        }
        let parts = value.split(separator: ".",
                                omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4, parts[1].utf8.count < 2048 else {
            throw IMSealFailure.invalid
        }
        let local = try identity()
        let header = try JSONDecoder.make().decode(Signature.self,
                                                   from: Data(jose: parts[1]))
        guard header == Signature(alg: "RS256",
                                  typ: "JIM1",
                                  kid: local.device.kid,
                                  cid: conversation,
                                  uid: user,
                                  mid: message),
              let key = SecKeyCopyPublicKey(local.signing),
              SecKeyVerifySignature(key,
                                    .rsaSignatureMessagePKCS1v15SHA256,
                                    Data((parts[1] + "." + parts[2]).utf8) as CFData,
                                    try Data(jose: parts[3]) as CFData,
                                    nil) else {
            throw IMSealFailure.invalid
        }
    }

    func open(
        _ value: String,
        conversation: String,
        message: String,
        owner: String
    ) async throws -> IMSealedContent {
        guard value.hasPrefix("JIM1.") else {
            return IMSealedContent(text: value,
                                   legacy: true)
        }
        let local = try identity()
        guard value.utf8.count <= 900 * 1024 else {
            throw IMSealFailure.invalid
        }
        pin(local.device)
        let parts = value.split(separator: ".",
                                omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4, parts[1].utf8.count < 2048 else {
            throw IMSealFailure.invalid
        }
        let header = try JSONDecoder.make().decode(Signature.self,
                                                   from: Data(jose: parts[1]))
        guard header == Signature(alg: "RS256",
                                  typ: "JIM1",
                                  kid: header.kid,
                                  cid: conversation,
                                  uid: owner,
                                  mid: message) else {
            throw IMSealFailure.invalid
        }
        let device = try await sender(header.kid,
                                      owner: owner)
        guard SecKeyVerifySignature(try device.verifiedKey(),
                                    .rsaSignatureMessagePKCS1v15SHA256,
                                    Data((parts[1] + "." + parts[2]).utf8) as CFData,
                                    try Data(jose: parts[3]) as CFData,
                                    nil) else {
            throw IMSealFailure.invalid
        }
        let box = try JSONDecoder.make().decode(Envelope.self,
                                                from: Data(jose: parts[2]))
        guard box.protected == Self.protected,
              box.recipients.contains(where: { $0.header.kid == header.kid }),
              Set(box.recipients.map(\.header.kid)).count == box.recipients.count,
              let key = box.recipients.first(where: {
                  $0.header.kid == local.device.kid
              }) else {
            throw IMSealFailure.noKey
        }
        guard let raw = SecKeyCreateDecryptedData(local.encryption,
                                                  .rsaEncryptionOAEPSHA256,
                                                  try Data(jose: key.encrypted_key) as CFData,
                                                  nil),
              CFDataGetLength(raw) == 32 else {
            throw IMSealFailure.invalid
        }
        let nonce = try Data(jose: box.iv)
        guard nonce.count == 12 else {
            throw IMSealFailure.invalid
        }
        let sealed = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: nonce),
                                           ciphertext: Data(jose: box.ciphertext),
                                           tag: Data(jose: box.tag))
        let plaintext = try AES.GCM.open(sealed,
                                         using: SymmetricKey(data: raw as Data),
                                         authenticating: Data(Self.protected.utf8))
        guard plaintext.count <= 384 * 1024,
              let text = String(data: plaintext,
                                encoding: .utf8) else {
            throw IMSealFailure.invalid
        }
        let result = try IMSealedContent.decode(text)
        pin(device)
        return result
    }
}
