//
//  Contract.swift
//  JobsPresenter
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import XCTest
import CoreGraphics
@testable import JobsPresenter

final class Contract: XCTestCase {
    func testScopeAndRevocation() throws {
        var time = 12.0
        let session = try XCTUnwrap(Presenter<String>(clock: { time }))
        var sent = 0
        session.start(room: "A",
                      label: "sample.pdf")
        session.request()
        session.allow(nil)
        XCTAssertEqual(session.phase, .requested)
        session.allow("doc")
        let grant = session.grant
        XCTAssertNotEqual(grant, 0)
        func attempt(
            _ seq: UInt32,
            _ target: String?,
            _ room: String = "A"
        ) {
            let input = Message(type: "navigate",
                                room: room,
                                label: nil,
                                operation: .next,
                                grant: grant,
                                sequence: seq,
                                url: nil)
            session.perform(input,
                            selected: target) { _, _ in
                sent += 1
            }
            time += 0.2
        }
        attempt(1, "doc", "other")
        XCTAssertEqual(sent, 0)
        attempt(1, "doc")
        attempt(1, "doc")
        XCTAssertEqual(sent, 1)
        attempt(2, "different")
        XCTAssertEqual(session.phase, .viewing)
        session.request()
        session.allow("doc")
        attempt(3, "doc")
        XCTAssertEqual(sent, 1)
        session.check(nil)
        XCTAssertEqual(session.phase, .viewing)
        session.request()
        session.allow("doc")
        for _ in 1...31 {
            time += 1
            session.refresh()
            session.check("doc")
        }
        XCTAssertEqual(session.phase, .viewing)
        session.request()
        session.allow("doc")
        time += 5
        attempt(4, "doc")
        XCTAssertNil(session.room)
        XCTAssertEqual(sent, 1)
    }

    func testEventConstructionWithoutPosting() {
        for action in [Navigation.previous, .next] {
            let keys = Preview.events(action)
            XCTAssertEqual(keys.map { $0.type }, [.keyDown, .keyUp])
            XCTAssertEqual(keys.first?.getIntegerValueField(.keyboardEventKeycode), action == .previous ? 116 : 121)
        }
        for action in [Navigation.up, .down] {
            XCTAssertTrue(Preview.events(action).isEmpty)
        }
    }
}
