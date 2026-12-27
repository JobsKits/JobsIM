//
//  RemoteSession.swift
//  JobsRemoteKits
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import Darwin
import CJobsRemoteKits  // Rust 会话与 C++ 坐标换算

/// 一个实例对应已核验的一位观看者和一块共享区域。身份、设备与本机确认由宿主负责。
public final class RemoteSession {

    public enum State: UInt32 {

        case idle
        case viewing
        case requested
        case control
    }

    private let handle: UInt32
    private let now: () -> Double

    public convenience init?() {
        self.init {
            return Double(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000
        }
    }

    internal init?(clock: @escaping () -> Double) {
        let handle = jr_new()
        guard handle != 0 else {
            return nil
        }
        self.handle = handle
        now = clock
    }

    deinit {
        jr_free(handle)
    }

    public var state: State {
        return State(rawValue: jr_state(handle,
                                        now())) ?? .idle
    }

    @discardableResult
    public func startViewing() -> Bool {
        return jr_start(handle) == 1
    }

    @discardableResult
    public func requestControl() -> Bool {
        return jr_request(handle) == 1
    }

    @discardableResult
    public func denyControl() -> Bool {
        return jr_deny(handle) == 1
    }

    /// 共享者本机同意后调用。返回本次许可版本，不可当作认证凭据。
    public func grantControl(milliseconds: Double) -> UInt32? {
        let revision = jr_grant(handle,
                                now(),
                                milliseconds)
        return revision == 0 ? nil : revision
    }

    @discardableResult
    public func revokeControl() -> Bool {
        return jr_revoke(handle) == 1
    }

    /// 在实际派发输入之前检查，成功时消耗该序号。
    public func accept(
        revision: UInt32,
        sequence: UInt32
    ) -> Bool {
        return jr_accept(handle,
                         revision,
                         sequence,
                         now()) == 1
    }

    @discardableResult
    public func stop() -> Bool {
        return jr_stop(handle) == 1
    }

    /// 偏移和显示长度使用同一单位，均以扣除黑边后的内容为准。
    public static func pixel(
        offset: Double,
        extent: Double,
        pixels: UInt32
    ) -> Int? {
        let position = jr_pixel(jr_map(offset,
                                       extent),
                                pixels)
        return position < 0 ? nil : Int(position)
    }
}
