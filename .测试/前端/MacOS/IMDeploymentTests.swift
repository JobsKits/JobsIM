//
//  IMDeploymentTests.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

@main
@MainActor
struct IMDeploymentTests {

    private struct Failure: Error {

        let step: String
    }

    static func main() async {
        do {
            let args = CommandLine.arguments
            guard args.count == 3 || (args.count == 4 && args[3] == "--probe") else {
                throw Failure(step: "请传入局域网 Debug 和 Release 两个应用路径")
            }
            let debug = URL(fileURLWithPath: args[1]).appending(path: "Contents/Resources")
            let release = URL(fileURLWithPath: args[2]).appending(path: "Contents/Resources")
            try validateRoute()
            try await check(debug: debug,
                            release: release,
                            probe: args.count == 4)
        } catch let failure as Failure {
            print("验证失败 \(failure.step)")
            exit(1)
        } catch {
            print("验证失败，请检查构建产物与测试实例")
            exit(1)
        }
    }

    @MainActor
    private static func validateRoute() throws {
        guard FlightMark.duration <= 1.25 else {
            throw Failure(step: "品牌动画超时")
        }
        var previous = FlightFrame.position(0)
        for i in 1...2100 {
            let progress = Double(i) / 2100
            let frame = FlightFrame(progress: progress)
            let point = FlightFrame.position(progress)
            guard (-88...88).contains(point.x), (-73...25).contains(point.y),
                  frame.bubbleOpacity == 0 || FlightFrame.position(frame.flight) == .zero,
                  hypot(point.x - previous.x, point.y - previous.y) < 1 else {
                throw Failure(step: "纸飞机轨迹超出品牌区或发生跳变")
            }
            previous = point
        }
        guard previous == .zero, FlightFrame(progress: 1).bubbleOpacity == 1 else {
            throw Failure(step: "飞机未落回原标志中心")
        }
        print("纸飞机轨迹、边界和最终落位通过")
    }

    private static func check(
        debug: URL,
        release: URL,
        probe: Bool
    ) async throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appending(path: UUID().uuidString)
        try manager.createDirectory(at: root,
                                    withIntermediateDirectories: false)
        defer {
            try? manager.removeItem(at: root)
        }
        let released = try DebugDeployment.load(resources: release,
                                                instances: root)
        guard released == nil,
              let bundled = try DebugDeployment.load(resources: debug,
                                                     instances: root),
              let receipt = bundled.receipt,
              let fingerprint = receipt.caSha256,
              let ca = bundled.certificate else {
            throw Failure(step: "配置未正确隔离")
        }
        let config = root.appending(path: "部署地址.json")
        let certificate = root.appending(path: "信任证书.crt")
        let key = "0123456789abcdef"
        var input = ["mode": "debug", "deploymentId": receipt.deploymentId, "url": receipt.url,
                     "caSha256": fingerprint, "localInstance": key]
        try write(input,
                  to: config)
        try expectRefusal(root)
        try ca.write(to: certificate)
        input["caSha256"] = String(repeating: "0",
                                    count: 64)
        try write(input,
                  to: config)
        try expectRefusal(root)
        input["caSha256"] = fingerprint
        for address in ["http://10.1.2.3:444", "https://10.1.2.3", "https://im.example.org:443",
                        "https://127.0.0.1:443", "https://10.1.2.3:444/account"] {
            input["url"] = address
            try write(input,
                      to: config)
            try expectRefusal(root)
        }
        print("公开 CA、缺件、指纹、地址和 Release 隔离检查通过")

        input["url"] = receipt.url
        try write(input,
                  to: config)
        let folder = root.appending(path: key)
        try manager.createDirectory(at: folder.appending(path: "TLS"),
                                    withIntermediateDirectories: true)
        let next = "https://192.168.100.90:4444"
        let address = folder.appending(path: "frontend-build.json")
        let local = folder.appending(path: "connection.json")
        try write(["mode": "debug", "deploymentId": receipt.deploymentId, "url": next],
                  to: address)
        try write(["protocolVersion": "1", "deploymentId": receipt.deploymentId, "url": next, "caSha256": fingerprint],
                  to: local)
        try ca.write(to: folder.appending(path: "TLS/ca.crt"))
        let updated = try DebugDeployment.load(resources: root,
                                               instances: root)
        guard updated?.origin == next, updated?.certificate == ca else {
            throw Failure(step: "同一实例地址和证书未一起更新")
        }
        let support = root.appending(path: "隔离 Application Support")
        let copied = try DebugDeployment.load(resources: root,
                                              applicationSupport: support)
        guard copied?.origin == receipt.url else {
            throw Failure(step: "本机无同 ID 实例时未使用包内配置")
        }
        for path in ["JobsIM/Instances", "JobsSoftwareProjects/IMServer/Instances"] {
            let parent = support.appending(path: path)
            let candidate = parent.appending(path: key)
            try manager.createDirectory(at: parent,
                                        withIntermediateDirectories: true)
            try manager.copyItem(at: folder,
                                 to: candidate)
            let resolved = try DebugDeployment.load(resources: root,
                                                    applicationSupport: support)
            guard resolved?.origin == next, resolved?.certificate == ca else {
                throw Failure(step: "未识别本机部署目录 \(path)")
            }
            try manager.removeItem(at: candidate)
        }
        let old = support.appending(path: "JobsIM/Instances/\(key)")
        let current = support.appending(path: "JobsSoftwareProjects/IMServer/Instances/\(key)")
        try manager.copyItem(at: folder,
                             to: current)
        try manager.createDirectory(at: old,
                                    withIntermediateDirectories: false)
        do {
            _ = try DebugDeployment.load(resources: root,
                                         applicationSupport: support)
            throw Failure(step: "新旧目录冲突时不应自动选用任一实例")
        } catch let issue as IMClientError where issue.code == "DEPLOYMENT_CHANGED" {
            print("新旧部署目录、无本机实例和同 ID 冲突检查通过")
        }
        let explicit = try DebugDeployment.load(resources: root,
                                               instances: root,
                                               applicationSupport: support)
        guard explicit?.origin == next else {
            throw Failure(step: "显式实例目录应优先于默认目录")
        }
        try write(["mode": "debug", "deploymentId": UUID().uuidString, "url": next],
                  to: address)
        try expectRefusal(root)
        try write(["mode": "online", "deploymentId": receipt.deploymentId,
                   "url": "https://im.example.org:443", "tlsTrust": "system"],
                  to: config)
        try manager.removeItem(at: certificate)
        let online = try DebugDeployment.load(resources: root,
                                              instances: root)
        guard online?.origin == "https://im.example.org:443", online?.certificate == nil else {
            throw Failure(step: "公网地址应使用系统信任")
        }
        print("同实例换址、拒绝跨实例和系统信任检查通过")

        if probe {
            guard let actual = try DebugDeployment.load(resources: debug) else {
                throw Failure(step: "当前调试配置不可用")
            }
            _ = try await actual.connect()
            input["deploymentId"] = UUID().uuidString
            input["localInstance"] = nil
            try write(input,
                      to: config)
            try ca.write(to: certificate)
            guard let wrong = try DebugDeployment.load(resources: root,
                                                       instances: root) else {
                throw Failure(step: "构造身份不符样本")
            }
            do {
                _ = try await wrong.connect()
                throw Failure(step: "错误实例身份未被拒绝")
            } catch let issue as IMClientError where issue.code == "DEPLOYMENT_CHANGED" {
                print("真实 HTTPS 身份匹配及拒绝错误部署 ID 通过，未登录")
            }
        }
    }

    private static func write(
        _ object: [String: String],
        to file: URL
    ) throws {
        try JSONEncoder.make().encode(object).write(to: file)
    }

    private static func expectRefusal(_ root: URL) throws {
        do {
            _ = try DebugDeployment.load(resources: root,
                                         instances: root)
        } catch {
            return
        }
        throw Failure(step: "错误的地址或证书未被拒绝")
    }
}
