//
//  Consent.swift
//  JobsRemoteKits
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import JobsRemoteKits  // 共享端本机会话

/// 检查本地授权流程。返回 true 表示本次决定得到执行。
public func checkConsent(approved: Bool) -> Bool {
    guard let session = RemoteSession() else {
        return false
    }
    defer {
        _ = session.stop()
    }
    guard session.startViewing(),
          session.requestControl() else {
        return false
    }
    guard approved else {
        return session.denyControl() && session.state == .viewing
    }
    guard let grant = session.grantControl(milliseconds: 30_000) else {
        return false
    }
    return session.accept(revision: grant,
                          sequence: 1)
        && !session.accept(revision: grant,
                           sequence: 1)
        && session.revokeControl()
        && !session.accept(revision: grant,
                           sequence: 2)
}
