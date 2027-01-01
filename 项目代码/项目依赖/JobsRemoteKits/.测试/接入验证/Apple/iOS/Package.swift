// swift-tools-version: 5.9
//
//  Package.swift
//  JobsRemoteKits
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import PackageDescription

let package = Package(name: "ConsentExample",
                      platforms: [.iOS(.v15),
                                  .macOS(.v12)],
                      products: [
                          .library(name: "ConsentExample",
                                   targets: ["ConsentExample"])
                      ],
                      dependencies: [.package(path: "../../../../项目代码/Packages/Apple")],
                      targets: [
                          .target(name: "ConsentExample",
                                  dependencies: [.product(name: "JobsRemoteKits",
                                                          package: "Apple")],
                                  path: ".",
                                  sources: ["Consent.swift"])
                      ])
