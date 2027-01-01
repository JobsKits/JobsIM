//
//  RemoteSessionTests.swift
//  JobsRemoteKitsTests
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import XCTest
@testable import JobsRemoteKits  // 本机授权、撤销与坐标映射

final class RemoteSessionTests: XCTestCase {

    func testConsentIsolationAndExpiry() throws {
        var time = 100.0
        let first = try XCTUnwrap(RemoteSession {
            time
        })
        let second = try XCTUnwrap(RemoteSession())
        XCTAssertFalse(first.requestControl())
        XCTAssertTrue(first.startViewing())
        XCTAssertNil(first.grantControl(milliseconds: 500))
        XCTAssertTrue(first.requestControl())
        XCTAssertEqual(first.state,
                       .requested)
        XCTAssertTrue(first.denyControl())
        XCTAssertEqual(first.state,
                       .viewing)
        XCTAssertTrue(first.requestControl())
        let grant = try XCTUnwrap(first.grantControl(milliseconds: 500))
        XCTAssertEqual(first.state,
                       .control)
        XCTAssertTrue(first.accept(revision: grant,
                                   sequence: 1))
        XCTAssertFalse(first.accept(revision: grant,
                                    sequence: 1))
        XCTAssertTrue(second.startViewing())
        XCTAssertFalse(second.accept(revision: grant,
                                     sequence: 2))
        XCTAssertTrue(first.revokeControl())
        XCTAssertEqual(first.state,
                       .viewing)
        XCTAssertFalse(first.accept(revision: grant,
                                    sequence: 2))
        XCTAssertTrue(first.requestControl())
        let replacement = try XCTUnwrap(first.grantControl(milliseconds: 500))
        XCTAssertFalse(first.accept(revision: grant,
                                    sequence: 3))
        time = 600
        XCTAssertFalse(first.accept(revision: replacement,
                                    sequence: 1))
        XCTAssertEqual(first.state,
                       .viewing)
        XCTAssertTrue(first.stop())
        XCTAssertEqual(first.state,
                       .idle)
    }

    func testVisibleImageEdges() {
        XCTAssertEqual(RemoteSession.pixel(offset: 0,
                                           extent: 320,
                                           pixels: 1920),
                       0)
        XCTAssertEqual(RemoteSession.pixel(offset: 160,
                                           extent: 320,
                                           pixels: 1920),
                       960)
        XCTAssertEqual(RemoteSession.pixel(offset: 320,
                                           extent: 320,
                                           pixels: 1920),
                       1919)
        XCTAssertNil(RemoteSession.pixel(offset: 321,
                                         extent: 320,
                                         pixels: 1920))
        XCTAssertNil(RemoteSession.pixel(offset: 0,
                                         extent: 0,
                                         pixels: 100))
    }

    func testReleasingSessionsReturnsCapacity() throws {
        for _ in 0..<1024 {
            let session = try XCTUnwrap(RemoteSession())
            XCTAssertTrue(session.startViewing())
        }
    }
}
