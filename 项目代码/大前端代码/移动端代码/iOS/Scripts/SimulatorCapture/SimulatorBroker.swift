//
//  SimulatorBroker.swift
//  JobsIMCapture
//
//  Created by Jobs on 2026年12月17日，星期四.
//

import AppKit
import Foundation
import Darwin

// 模拟器和 Mac 属于不同的应用授权环境。仅接受当前用户的 JobsIM 模拟器进程。
enum SimulatorBroker {

    @MainActor
    static func run() -> Never {
        // 保持应用事件循环可用，重复打开助手时由 Launch Services 复用当前实例。
        let application = NSApplication.shared
        DispatchQueue.global(qos: .userInitiated).async {
            listenForCalls()
        }
        application.run()
        exit(0)
    }

    private static func listenForCalls() -> Never {
        umask(0o077)
        let directory = "/tmp/com.jobs.im.capture.\(getuid())"
        var info = stat()
        guard (mkdir(directory, 0o700) == 0 || errno == EEXIST),
              lstat(directory, &info) == 0, info.st_uid == getuid(),
              info.st_mode & (S_IFMT | 0o777) == (S_IFDIR | 0o700) else {
            exit(1)
        }
        let lock = open(directory + "/owner", O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard lock >= 0, flock(lock, LOCK_EX | LOCK_NB) == 0 else {
            exit(0)
        }
        let path = directory + "/v1"
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        withUnsafeMutableBytes(of: &address.sun_path) { bytes in
            bytes.copyBytes(from: path.utf8)
        }
        let server = socket(AF_UNIX, SOCK_STREAM, 0)
        guard server >= 0, fcntl(server, F_SETFD, FD_CLOEXEC) == 0 else {
            exit(1)
        }
        unlink(path)
        let result = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self,
                                      capacity: 1) { endpoint in
                bind(server, endpoint, socklen_t(endpoint.pointee.sa_len))
            }
        }
        guard result == 0, listen(server, 4) == 0 else {
            exit(1)
        }
        while true {
            let client = accept(server, nil, nil)
            guard client >= 0 else {
                if errno == EINTR {
                    continue
                }
                exit(1)
            }
            autoreleasepool {
                serve(FileHandle(fileDescriptor: client,
                                 closeOnDealloc: true))
            }
        }
    }

    private static func simulatorApp(_ fd: Int32) -> URL? {
        var uid = uid_t()
        var gid = gid_t()
        var pid = pid_t()
        var length = socklen_t(MemoryLayout.size(ofValue: pid))
        var path = [CChar](repeating: 0,
                           count: Int(4 * MAXPATHLEN))
        guard getpeereid(fd, &uid, &gid) == 0, uid == getuid(),
              getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, &pid, &length) == 0,
              proc_pidpath(pid, &path, UInt32(path.count)) > 0 else {
            return nil
        }
        let url = URL(fileURLWithPath: String(cString: path)).resolvingSymlinksInPath()
        let app = url.deletingLastPathComponent()
        let root = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Developer/CoreSimulator/Devices")
            .resolvingSymlinksInPath()
        guard url.path.hasPrefix(root.path + "/"), url.lastPathComponent == "JobsIM",
              app.lastPathComponent == "JobsIM.app",
              app.deletingLastPathComponent().deletingLastPathComponent().path.hasSuffix("/data/Containers/Bundle/Application"),
              Bundle(url: app)?.bundleIdentifier == "com.jobs.im" else {
            return nil
        }
        return app
    }

    private static func serve(_ client: FileHandle) {
        let fd = client.fileDescriptor
        defer {
            try? client.close()
        }
        var input = pollfd(fd: fd,
                           events: Int16(POLLIN),
                           revents: 0)
        var command: UInt8 = 0
        guard let app = simulatorApp(fd), poll(&input, 1, 1000) > 0,
              Darwin.read(fd, &command, 1) == 1 else {
            return
        }
        let mode: String
        switch command {
        case 65:
            mode = "audio"
        case 86:
            mode = "video"
        case 84, 85, 80:
            guard FileManager.default.fileExists(atPath: app.appendingPathComponent("PlugIns/JobsIMTests.xctest").path) else {
                return
            }
            mode = command == 80 ? "--probe" : (command == 85 ? "--pipe-test-audio" : "--pipe-test")
        default:
            return
        }
        // 每条连接拥有独立的采集进程。对端退出、挂断或崩溃，标准输入随即 EOF。
        let child = Process()
        child.executableURL = Bundle.main.executableURL
        child.arguments = [mode]
        child.standardInput = client
        child.standardOutput = client
        child.standardError = FileHandle.nullDevice
        child.terminationHandler = { _ in }
        try? child.run()
    }
}
