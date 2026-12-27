//
//  IMMobileDBProbeTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#if DEBUG
import XCTest
@testable import JobsIM  // 仅验证宿主的模拟写入路径

@MainActor
final class IMMobileDBProbeTests: XCTestCase {

    func testOfflineWriteSurvivesReopenAndReplay() async throws {
        let verified = try await IMMobileDBProbe.checkPersistence()
        XCTAssertTrue(verified)
    }
}
#endif
