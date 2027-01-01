// swift-tools-version: 5.9
//
//  Package.swift
//  JobsRemoteKits
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import PackageDescription

let package = Package(name: "JobsRemoteKits",
                      platforms: [.iOS(.v15),
                                  .macOS(.v12)],
                      products: [
                          .library(name: "JobsRemoteKits",
                                   targets: ["JobsRemoteKits"])
                      ],
                      targets: [.binaryTarget(name: "CJobsRemoteKits",
                                              path: "CJobsRemoteKits.xcframework"),
                                .target(name: "JobsRemoteKits",
                                        dependencies: ["CJobsRemoteKits"]),
                                .testTarget(name: "JobsRemoteKitsTests",
                                            dependencies: ["JobsRemoteKits"])])
