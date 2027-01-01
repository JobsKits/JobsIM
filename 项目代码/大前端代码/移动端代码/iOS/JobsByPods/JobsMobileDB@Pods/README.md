# <span id="前言">JobsMobileDB · [**iOS**](https://developer.apple.com/ios/) 本地包</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：85（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**本地数据库**　[Swift 官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsMobileDB/) · [SwiftUI 官网](https://jobskits.github.io/JobsSwiftUIBaseConfigDemo/JobsByPods/JobsMobileDB/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

在本地文件中离线写入并重开核对数据。

**适用环境**　`JobsMobileDB 0.1.0-dev` · `iOS 15.0 及以上 · Swift 6.0`　[JobsMobileDB.podspec](./JobsMobileDB.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　清单未列出额外的包依赖。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsMobileDB', :path => 'JobsByPods/JobsMobileDB@Pods'
```

**调用示例**　在 @MainActor 的异步抛错函数中使用。file 是沙盒 URL，schema 需预先注册无参查询 list。仅用明文模拟数据，Pod 名为 JobsMobileDB，导入名为 JobsMobileDBKit。

```swift
import Foundation
import JobsMobileDBKit

let database = try await JobsMobileDB.open(file: file,
                                           configuration: schema)
do {
    let result = try await database.call(["op": "read", "stmt": "list", "values": []])
    print(result["rows"] ?? [])
} catch {
    await database.close()
    throw error
}
await database.close()
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsMobileDBKit"]
  P --> A["JobsMobileDB.open"]
  A --> B["调用注册的查询"]
```

**关键流程图**

```mermaid
flowchart LR
  A["沙盒文件与语句配置"] --> B["JobsMobileDB.open"] --> C["调用注册的查询"] --> D["返回结果并关闭"]
```

**数据库与版本**　组件 0.1.0-dev 内置 SQLite 3.53.0，通用连接使用宿主指定的本地数据，演示接口仅限 A、B 明文样例，运行时版本未实测。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsMobileDB.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsMobileDB.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsMobileDB@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。UIKit 基座 XCTest 通过 2 项，失败 0，跳过 0。重新打开数据库并重放同一写入请求后，离线消息仍只有一条，非法请求会返回错误。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。SwiftUI 基座 XCTest 通过 2 项，失败 0，跳过 0。重新打开数据库并重放同一写入请求后，离线消息仍只有一条，非法请求会返回错误。 |
| 应用联验 | 0 / 5 |  **待验证产品宿主内原生写入、重开与重复投递。** |
<!-- /component-guide -->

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
