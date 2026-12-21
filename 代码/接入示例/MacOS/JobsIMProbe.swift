//
//  JobsIMProbe.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Foundation

@main
struct JobsIMProbe {
    static func main() async {
        guard CommandLine.arguments.count == 3,
              let origin = URL(string: CommandLine.arguments[1]) else {
            print("用法：JobsIMProbe 服务地址 部署标识")
            exit(2)
        }
        do {
            let info = try await JobsIMBootstrap.load(from: origin,
                                                      expectedID: CommandLine.arguments[2])
            print(info.name)
        } catch {
            print(error.localizedDescription)
            exit(1)
        }
    }
}
