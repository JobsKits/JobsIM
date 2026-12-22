# <span id="前言">JobsMobileDB · [**iOS**](https://developer.apple.com/ios/) 本地包</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：45（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本地组件为苹果端宿主提供离线写入和重开核对能力。

## 一、<span id="本地组件与测试">本地组件与测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将本目录放入宿主的 `JobsByPods/JobsMobileDB@Pods`。在应用目标的 `Podfile.deps` 声明[本地组件](./JobsMobileDB.podspec)，由 `Podfile` 加载该清单。使用 [**CocoaPods**](https://cocoapods.org/) 执行 `pod install`，再用 [**Xcode**](https://developer.apple.com/xcode) 打开宿主的 `.xcworkspace`。组件将连接和样例接口统一导出为 `JobsMobileDBKit`，宿主无需另行链接静态库。

```ruby
pod 'JobsMobileDB', :path => 'JobsByPods/JobsMobileDB@Pods', :testspecs => ['Stability']
```

[组件测试](./Tests/JobsMobileDBStabilityTests/JobsMobileDBStabilityTests.swift)验证重开、重复提交和无效请求。只运行应用时不会执行测试。

## 二、<span id="写入、重开与适用范围">写入、重开与适用范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**写入与重开**　在 <u>[**Swift**](https://www.swift.org/)</u> 应用中，把新的沙盒文件 URL 交给下面的函数。重复执行同一写入会返回已有回执。

```swift
import Foundation
import JobsMobileDBKit

@MainActor
func roundTrip(_ file: URL) async throws -> Bool {
    let schema: [String: Any] = [
        "scope": "sample",
        "migrations": [["CREATE TABLE note(body TEXT NOT NULL)"]],
        "statements": [
            "save": ["sql": "INSERT INTO note VALUES(?)", "args": "t", "cols": ""],
            "list": ["sql": "SELECT body FROM note", "args": "", "cols": "t"]
        ]
    ]
    let writer = try await JobsMobileDB.open(file: file,
                                            configuration: schema)
    do {
        _ = try await writer.call([
            "op": "write", "id": "sample-1",
            "steps": [["stmt": "save", "values": ["offline"], "changes": 1]]
        ])
    } catch {
        await writer.close()
        throw error
    }
    await writer.close()
    let reader = try await JobsMobileDB.open(file: file,
                                            configuration: schema)
    do {
        let result = try await reader.call(["op": "read", "stmt": "list", "values": []])
        await reader.close()
        return result["rows"] as? [[String]] == [["offline"]]
    } catch {
        await reader.close()
        throw error
    }
}
```

[**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 中导入 `@import JobsMobileDBKit;`，按[连接头文件](./Core/JMDBConnection.h)依次调用 `openURL:configuration:completion:`、`submit:completion:`、`closeWithCompletion:`。异步回调在主队列交付。[异步封装](./Core/JobsMobileDB.swift)复用同一个连接，取消请求后如写入结果不明，按原操作 ID 查询回执。

**适用范围**　0.1.0-dev，最低 [**iOS**](https://developer.apple.com/ios/) 15。随附 [**XCFramework**](https://developer.apple.com/documentation/xcode/creating-a-multi-platform-binary-framework-bundle) 覆盖真机 arm64 及模拟器 arm64、x86_64，内置 [**SQLite**](https://www.sqlite.org/) 3.53.0。演示专用接口 `jmdb_demo_run` 限制为 A、B 两个样例账号。通用连接支持应用自己的建表与操作配置。此版只处理明文模拟数据，勿传入业务库或真实账号目录。详见[许可](./LICENSE)及[第三方声明](./ThirdPartyNotices.txt)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
