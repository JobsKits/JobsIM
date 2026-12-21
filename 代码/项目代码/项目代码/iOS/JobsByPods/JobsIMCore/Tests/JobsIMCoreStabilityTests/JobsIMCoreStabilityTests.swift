//
//  JobsIMCoreStabilityTests.swift
//  JobsIMCoreStabilityTests
//
//  Created by Jobs on 2026年12月17日，星期四.
//

import XCTest
import JobsIMCore  // 同步游标

final class JobsIMCoreStabilityTests: XCTestCase {

    func testCursorOrdersSequencesBeyondUInt64() throws {
        let previous = try XCTUnwrap(IMCursor(raw: "7:99999999999999999999",
                                              expectedEpoch: "7"))
        let next = try XCTUnwrap(IMCursor(raw: "7:100000000000000000000",
                                          expectedEpoch: "7"))
        XCTAssertTrue(next.isAtLeast(previous))
        XCTAssertFalse(previous.isAtLeast(next))
        XCTAssertTrue(next.isAtLeast(next))
    }

    func testCursorRejectsAnotherEpochAndLeadingZeros() throws {
        let previous = try XCTUnwrap(IMCursor(raw: "0",
                                              expectedEpoch: "7"))
        let restored = try XCTUnwrap(IMCursor(raw: "8:1",
                                              expectedEpoch: "8"))
        XCTAssertFalse(restored.isAtLeast(previous))
        XCTAssertNil(IMCursor(raw: "7:1",
                              expectedEpoch: "8"))
        XCTAssertNil(IMCursor(raw: "8:01",
                              expectedEpoch: "8"))
    }
}
