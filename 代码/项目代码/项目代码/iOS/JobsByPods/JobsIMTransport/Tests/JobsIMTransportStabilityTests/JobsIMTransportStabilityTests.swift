//
//  JobsIMTransportStabilityTests.swift
//  JobsIMTransportStabilityTests
//
//  Created by Jobs on 2026年12月17日，星期四.
//

import XCTest
import Foundation
import JobsIMTransport  // 核对实例地址和证书校验

final class JobsIMTransportStabilityTests: XCTestCase {

    func testInvalidOriginsAreRejectedBeforeCertificateParsing() {
        let addresses = ["http://im.example/api",
                         "https://user@im.example/api",
                         "https://im.example/api?next=other",
                         "https://im.example/api#fragment"]
        for address in addresses {
            XCTAssertThrowsError(try IMInstanceCertificate(address: address,
                                                           certificate: Data(),
                                                           verifiedFingerprint: "")) { error in
                XCTAssertEqual((error as? IMAPIError)?.code,
                               "INVALID_ORIGIN",
                               address)
            }
        }
    }

    func testMatchingFingerprintCannotMakeInvalidCertificateTrusted() {
        /// PEM 内容为 abc，指纹匹配，但解码后的字节不是 X.509 证书。
        let pem = """
        -----BEGIN CERTIFICATE-----
        YWJj
        -----END CERTIFICATE-----
        """
        let fingerprint = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        XCTAssertThrowsError(try IMInstanceCertificate(address: "https://im.example/api",
                                                       certificate: Data(pem.utf8),
                                                       verifiedFingerprint: fingerprint)) { error in
            XCTAssertEqual((error as? IMAPIError)?.code,
                           "INVALID_CA")
        }
    }
}
