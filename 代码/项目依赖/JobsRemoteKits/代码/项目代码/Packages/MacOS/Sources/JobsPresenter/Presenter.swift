//
//  Presenter.swift
//  JobsPresenter
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import Foundation
import JobsRemoteKits

enum Navigation: String, Decodable {
    case previous, next, up, down
}

struct Message: Decodable {
    let type: String
    let room: String?
    let label: String?
    let operation: Navigation?
    let grant: UInt32?
    let sequence: UInt32?
    let url: String?
}

final class Presenter<Target: Equatable> {
    private let core: RemoteSession
    private let clock: () -> TimeInterval
    private var heartbeat = 0.0
    private var deadline = 0.0
    private var lastAction = -Double.infinity
    private var target: Target?
    private(set) var room: String?
    private(set) var label = ""
    private(set) var grant: UInt32 = 0

    var phase: RemoteSession.State {
        return core.state
    }

    var seconds: Int {
        return max(0, Int(ceil(deadline - clock())))
    }

    init?(
        clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    ) {
        guard let core = RemoteSession() else {
            return nil
        }
        self.core = core
        self.clock = clock
    }

    func start(
        room: String,
        label: String
    ) {
        guard self.room == nil, !room.isEmpty, !label.isEmpty, core.startViewing() else {
            return
        }
        self.room = room
        self.label = label
        heartbeat = clock()
    }

    func refresh() {
        if clock() - heartbeat > 4 {
            stop()
            return
        }
        heartbeat = clock()
    }

    func request() {
        guard room != nil else {
            return
        }
        core.requestControl()
    }

    // Only the non-activating panel may approve. No wire message grants control.
    func allow(_ selected: Target?) {
        guard room != nil,
              phase == .requested,
              let selected,
              clock() - heartbeat <= 4,
              let revision = core.grantControl(milliseconds: 30_000) else {
            return
        }
        target = selected
        grant = revision
        deadline = clock() + 30
    }

    func revoke() {
        if phase == .requested {
            core.denyControl()
        } else {
            core.revokeControl()
        }
        grant = 0
        target = nil
    }

    func check(_ selected: Target?) {
        guard room != nil else {
            return
        }
        if clock() - heartbeat > 4 || clock() < heartbeat {
            stop()
        } else if grant != 0 && (phase != .control || target != selected || clock() >= deadline) {
            revoke()
        }
    }

    func perform(
        _ input: Message,
        selected: Target?,
        deliver: (Navigation, Target) -> Void
    ) {
        check(selected)
        guard let room,
              input.room == room,
              input.type == "navigate",
              let target,
              let operation = input.operation,
              let sequence = input.sequence,
              input.grant == grant,
              clock() - lastAction >= 0.1,
              core.accept(revision: grant,
                          sequence: sequence) else {
            return
        }
        lastAction = clock()
        deliver(operation, target)
    }

    func stop() {
        core.stop()
        grant = 0
        target = nil
        room = nil
        label = ""
    }
}
