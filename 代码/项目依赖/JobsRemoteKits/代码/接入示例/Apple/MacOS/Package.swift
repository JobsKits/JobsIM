// swift-tools-version: 5.9
//
//  Package.swift
//  JobsRemoteKits
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import PackageDescription

let package = Package(name: "ConsentDemo",
                      platforms: [.macOS(.v12)],
                      dependencies: [.package(path: "../iOS")],
                      targets: [
                          .executableTarget(name: "ConsentDemo",
                                            dependencies: [.product(name: "ConsentExample",
                                                                    package: "iOS")],
                                            path: ".",
                                            exclude: ["CMakeLists.txt"],
                                            sources: ["ConsentDemo.swift"])
                      ])
