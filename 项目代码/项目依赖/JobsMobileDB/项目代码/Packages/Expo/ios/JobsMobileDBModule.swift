//
//  JobsMobileDBModule.swift
//  JobsMobileDBModule
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import Foundation
import ExpoModulesCore  // Expo 原生模块桥接
import JobsMobileDB     // 移动数据库接口

public final class JobsMobileDBModule: Module {

    public func definition() -> ModuleDefinition {
        Name("JobsMobileDBDemo")

        AsyncFunction("run") { (json: String) throws -> String in
            guard var input = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let root = try FileManager.default.url(for: .applicationSupportDirectory,
                                                   in: .userDomainMask,
                                                   appropriateFor: nil,
                                                   create: true)
            input["dir"] = root.path
            let bytes = try JSONSerialization.data(withJSONObject: input)
            let text = String(decoding: bytes,
                              as: UTF8.self)
            guard let output = text.withCString({
                jmdb_demo_run($0)
            }) else {
                throw CocoaError(.fileReadUnknown)
            }
            defer {
                jmdb_demo_release(output)
            }
            return String(cString: output)
        }
    }
}
