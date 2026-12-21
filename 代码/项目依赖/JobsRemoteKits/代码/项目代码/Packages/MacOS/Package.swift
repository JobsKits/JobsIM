// swift-tools-version: 5.9
//
//  Package.swift
//  JobsPresenter
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import PackageDescription

let package = Package(name: "JobsPresenter",
                      platforms: [.macOS(.v12)],
                      dependencies: [.package(path: "../Apple")],
                      targets: [
                          .executableTarget(name: "JobsPresenter",
                                            dependencies: [.product(name: "JobsRemoteKits",
                                                                    package: "Apple")]),
                          .testTarget(name: "PresenterTests",
                                      dependencies: ["JobsPresenter"])
                      ])
