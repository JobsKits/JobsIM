//
//  IMTrustStore.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMTrustStore {

    static let shared = IMTrustStore()

    struct Enrollment {

        let certificate: IMInstanceCertificate
        fileprivate let debugOnly: Bool
    }

    static func allowsLocalCode(for address: String) -> Bool {
        #if DEBUG
            guard let origin = URLComponents(string: address),
                  origin.scheme == "https",
                  let host = origin.host,
                  origin.percentEncodedHost == host,
                  let port = origin.port,
                  (1...65535).contains(port),
                  origin.user == nil,
                  origin.password == nil,
                  origin.query == nil,
                  origin.fragment == nil,
                  ["",
                   "/"].contains(origin.percentEncodedPath)
            else {
                return false
            }
            let parts = host.split(separator: ".",
                                   omittingEmptySubsequences: false)
            let octets = parts.compactMap { part -> UInt8? in
                guard let octet = UInt8(part),
                      String(octet) == part else {
                    return nil
                }
                return octet
            }
            guard parts.count == 4,
                  octets.count == 4 else {
                return false
            }
            return octets[0] == 10 || (octets[0] == 172 && (16...31).contains(octets[1]))
                || (octets[0] == 192 && octets[1] == 168)
        #else
            return false
        #endif
    }

    #if DEBUG
        static func localCode(for fingerprint: String) -> String? {
            guard let prefix = UInt32(fingerprint.prefix(8),
                                      radix: 16) else {
                return nil
            }
            let digits = String(prefix % 1_000_000)
            return String(repeating: "0",
                          count: 6 - digits.count) + digits
        }
    #endif

    static func prepareEnrollment(
        address: String,
        certificate: Data,
        verification: String,
        permitsLocalCode: Bool = true
    ) throws -> Enrollment {
        #if DEBUG
            let code = verification.trimmingCharacters(in: .whitespacesAndNewlines)
            if permitsLocalCode,
               allowsLocalCode(for: address),
               code.utf8.count == 6,
               code.utf8.allSatisfy({
                   (48...57).contains($0)
               }) {
                let fingerprint = try IMInstanceCertificate.sha256Fingerprint(of: certificate)
                guard code == localCode(for: fingerprint) else {
                    throw IMAPIError(status: 0,
                                     code: "FINGERPRINT_MISMATCH",
                                     message: "LAN CA verification code mismatch")
                }
                let anchor = try IMInstanceCertificate(address: address,
                                                       certificate: certificate,
                                                       verifiedFingerprint: fingerprint)
                return Enrollment(certificate: anchor,
                                  debugOnly: true)
            }
        #endif
        let anchor = try IMInstanceCertificate(address: address,
                                               certificate: certificate,
                                               verifiedFingerprint: verification)
        return Enrollment(certificate: anchor,
                          debugOnly: false)
    }

    func certificate(for address: String) -> IMInstanceCertificate? {
        #if DEBUG
            if Self.allowsLocalCode(for: address),
               let anchor = readCertificate(forKey: "debugInstanceCA:" + address) {
                return anchor
            }
        #endif
        return readCertificate(forKey: "instanceCA:" + address)
    }

    private func readCertificate(forKey key: String) -> IMInstanceCertificate? {
        guard let data = UserDefaults.standard.data(forKey: key),
              let value = try? JSONDecoder.make()
                  .decode(IMInstanceCertificate.self,
                          from: data)
        else {
            return nil
        }
        return try? IMInstanceCertificate(address: value.address,
                                          certificate: value.certificateDER,
                                          verifiedFingerprint: value.fingerprint)
    }

    func save(_ enrollment: Enrollment) throws {
        #if DEBUG
            if enrollment.debugOnly {
                UserDefaults.standard.set(try JSONEncoder.make()
                    .encode(enrollment.certificate),
                                          forKey: "debugInstanceCA:" + enrollment.certificate.address)
                return
            }
        #endif
        try save(enrollment.certificate)
    }

    #if DEBUG
        func saveDebugHandoffCertificate(_ certificate: IMInstanceCertificate) throws {
            guard Self.allowsLocalCode(for: certificate.address) else {
                throw IMSession.SessionError.invalidInstance
            }
            try save(Enrollment(certificate: certificate,
                                debugOnly: true))
        }
    #endif

    func save(_ certificate: IMInstanceCertificate) throws {
        UserDefaults.standard.set(try JSONEncoder.make()
            .encode(certificate),
                                  forKey: "instanceCA:" + certificate.address)
        #if DEBUG
            UserDefaults.standard.removeObject(forKey: "debugInstanceCA:" + certificate.address)
        #endif
    }
    func remove(_ address: String) {
        UserDefaults.standard.removeObject(forKey: "instanceCA:" + address)
        #if DEBUG
            UserDefaults.standard.removeObject(forKey: "debugInstanceCA:" + address)
        #endif
    }
}
