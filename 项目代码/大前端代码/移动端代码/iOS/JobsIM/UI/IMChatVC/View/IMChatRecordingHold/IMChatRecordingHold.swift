//
//  IMChatRecordingHold.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import Foundation
import CoreGraphics

struct IMChatRecordingHold {

    struct Finished: Sendable {

        let id: UUID
        let file: URL?
    }

    private(set) var id: UUID?
    private(set) var started = false
    private var file: URL?
    private var allowedSends = Set<UUID>()

    mutating func begin(
        at point: CGPoint,
        in button: CGRect
    ) -> UUID? {
        guard id == nil,
              button.contains(point) else {
            return nil
        }
        let hold = UUID()
        id = hold
        return hold
    }

    mutating func prepareFile(
        _ url: URL,
        for hold: UUID
    ) {
        guard id == hold else {
            return
        }
        file = url
    }

    mutating func didStart(_ hold: UUID) {
        guard id == hold,
              file != nil else {
            return
        }
        started = true
    }

    mutating func move(
        to point: CGPoint,
        in button: CGRect
    ) -> Finished? {
        guard point.y < button.minY else {
            return nil
        }
        return finish(send: false)
    }

    mutating func release(
        at point: CGPoint,
        in button: CGRect
    ) -> Finished? {
        return finish(send: point.y >= button.minY)
    }

    mutating func finish(send: Bool) -> Finished? {
        guard let id else {
            return nil
        }
        if send && started {
            allowedSends.insert(id)
        }
        let result = Finished(id: id,
                              file: file)
        self.id = nil
        file = nil
        started = false
        return result
    }

    mutating func takeSendPermission(_ hold: UUID) -> Bool {
        return allowedSends.remove(hold) != nil
    }

    mutating func revokePendingSends() {
        allowedSends.removeAll()
    }
}
