//
//  IMSimulatorCapture.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月17日，星期四.
//

#if targetEnvironment(simulator)
    import Darwin
    import Foundation

    @MainActor
    final class IMSimulatorCapture {

        enum Failure: Error {

            case unavailable
            case interrupted
            case invalidPacket
            case captureFailed(String)
        }

        // 读操作串行进行。关闭时只 shutdown，等阻塞读返回后再由 FileHandle 回收描述符。
        private final class Channel: @unchecked Sendable {

            private let file: FileHandle
            private let queue = DispatchQueue(label: "JobsIM.simulator.capture",
                                              qos: .userInitiated)
            private var buffer = Data()

            init(command: UInt8) throws {
                let fd = socket(AF_UNIX,
                                SOCK_STREAM,
                                0)
                guard fd >= 0 else {
                    throw Failure.unavailable
                }
                file = FileHandle(fileDescriptor: fd,
                                  closeOnDealloc: true)
                var address = sockaddr_un()
                address.sun_family = sa_family_t(AF_UNIX)
                address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
                let path = "/tmp/com.jobs.im.capture.\(getuid())/v1"
                withUnsafeMutableBytes(of: &address.sun_path) { bytes in
                    bytes.copyBytes(from: path.utf8)
                }
                let result = withUnsafePointer(to: &address) { pointer in
                    pointer.withMemoryRebound(to: sockaddr.self,
                                              capacity: 1) { endpoint in
                        Darwin.connect(fd,
                                       endpoint,
                                       socklen_t(endpoint.pointee.sa_len))
                    }
                }
                var uid = uid_t()
                var gid = gid_t()
                var flag: Int32 = 1
                var code = command
                guard result == 0,
                      getpeereid(fd,
                                 &uid,
                                 &gid) == 0,
                      uid == getuid(),
                      setsockopt(fd,
                                 SOL_SOCKET,
                                 SO_NOSIGPIPE,
                                 &flag,
                                 socklen_t(MemoryLayout.size(ofValue: flag))) == 0,
                      Darwin.write(fd,
                                   &code,
                                   1) == 1 else {
                    throw Failure.unavailable
                }
            }

            func stop() {
                shutdown(file.fileDescriptor,
                         SHUT_RDWR)
            }

            func next() async throws -> Data {
                return try await withCheckedThrowingContinuation { continuation in
                    queue.async { [self] in
                        do {
                            while true {
                                if let end = buffer.firstIndex(of: 10) {
                                    let packet = Data(buffer[..<end])
                                    buffer.removeSubrange(...end)
                                    continuation.resume(returning: packet)
                                    return
                                }
                                guard buffer.count < 1_048_576 else {
                                    throw Failure.invalidPacket
                                }
                                // read(upToCount:) 在部分系统上会等待填满缓冲区，首帧不能等下一批。
                                var bytes = [UInt8](repeating: 0,
                                                    count: 65_536)
                                let size = Darwin.read(file.fileDescriptor,
                                                       &bytes,
                                                       bytes.count)
                                if size < 0 && errno == EINTR {
                                    continue
                                }
                                guard size > 0 else {
                                    throw Failure.interrupted
                                }
                                buffer.append(contentsOf: bytes.prefix(size))
                            }
                        } catch {
                            continuation.resume(throwing: error)
                        }
                    }
                }
            }
        }

        private var channel: Channel?
        private var reading = false
        private(set) var ready = false
        #if DEBUG
            var useTestPackets = false

            func probeForTesting() async throws -> Data {
                let probe = try Channel(command: 80)
                defer {
                    probe.stop()
                }
                return try await probe.next()
            }
        #endif

        func stop() {
            ready = false
            channel?.stop()
            channel = nil
        }

        func handle(
            _ command: String,
            mode: IMVideoCallVC.Mode
        ) async throws -> [String: Any] {
            if command == "stop" {
                stop()
                return [:]
            }
            guard !reading else {
                throw Failure.unavailable
            }
            if command == "start",
               channel == nil {
                var code: UInt8 = mode == .audio ? 65 : 86
                #if DEBUG
                    if useTestPackets {
                        code = mode == .audio ? 85 : 84
                    } else if ProcessInfo.processInfo.environment["JOBS_IM_RTC_FIXTURE"] == "1" {
                        throw Failure.unavailable
                    }
                #endif
                channel = try Channel(command: code)
            } else if command != "read" || !ready {
                throw Failure.unavailable
            }
            guard let active = channel else {
                throw Failure.unavailable
            }
            reading = true
            defer {
                reading = false
            }
            do {
                let data = try await active.next()
                guard channel === active,
                      let packet = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw Failure.interrupted
                }
                if let reason = packet["error"] as? String {
                    throw Failure.captureFailed(reason)
                }
                if command == "start",
                   packet["ok"] as? Bool == true {
                    ready = true
                    return ["ok": true]
                }
                if command == "read" {
                    if let audio = packet["audio"] as? String {
                        return ["audio": audio]
                    }
                    if mode == .video,
                       let video = packet["video"] as? String {
                        return ["video": video]
                    }
                }
                throw Failure.invalidPacket
            } catch {
                stop()
                throw error
            }
        }
    }
#endif
