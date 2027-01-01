# <span id="前言">JobsMobileDB · [**CocoaPods**](https://cocoapods.org/) 演示包</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：51（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**离线消息数据库演示**　[组件官网](https://jobskits.github.io/JobsOCBaseConfigDemo/byPods/JobsModules/JobsMobileDB/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

通过请求字典调用本地数据库核心，检查测试账号的离线消息状态和重启恢复结果。

**适用环境**　`JobsMobileDB 0.1.0-dev` · `iOS 13.0 及以上`　[JobsMobileDB.podspec](./JobsMobileDB.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　清单未列出额外的包依赖。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsMobileDB', :path => './JobsModules/JobsMobileDB@Pods'
```

**Swift Package Manager**　[Package.swift](./Package.swift) · 单独添加本地包并保留随包的 XCFramework。

[**Bazel**](https://bazel.build/)　在 OC byPods 工程根目录运行。首次构建先执行 `./bazelw run //:install_ocr`，再执行 `./bazelw run //:prepare`。

```shell
./bazelw build //JobsModules:JobsMobileDB
```

**调用示例**　directory 为预先创建的私有演示目录 NSURL，在工作队列中串行调用。明文样例限测试账号 A 和 B，勿传入真实消息。

```objc
#import <JobsMobileDB/JobsMobileDB.h>

NSDictionary *result = JMDBDemoExecute(@{
    @"dir": directory.path,
    @"account": @"A",
    @"action": @"status",
    @"page": @0
});
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsMobileDB"]
  P --> A["JMDBDemoExecute"]
  A --> B["SQLite 演示核心"]
```

**关键流程图**

```mermaid
flowchart LR
  A["测试请求字典"] --> B["JMDBDemoExecute"] --> C["SQLite 演示核心"] --> D["状态结果字典"]
```

**数据库与版本**　组件 0.1.0-dev 内置 SQLite 3.53.0，将 A、B 两个测试账号的明文消息写入宿主提供的演示目录，运行时版本未实测。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsMobileDB.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsMobileDB.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsModules/JobsMobileDB@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-31 · iOS 27.3 · iPhone 17 模拟器 · Xcode 27.3 · Debug。XCTest 通过 2 项，失败 0，跳过 0。验证无效输入被拒绝，重开数据库后待处理记录仍在，并能处理重复确认。 |
| 应用联验 | 0 / 5 |  **待验证产品宿主内原生写入、重开与重复投递。** |
<!-- /component-guide -->

本目录提供苹果端的 JobsMobileDB 本地组件。

## 一、<span id="本地组件声明">本地组件声明</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

把本目录放在宿主的 `JobsModules/JobsMobileDB@Pods` 下。在目标的 `Podfile` 内加入以下声明并执行 `pod install`。从工作空间打开应用。需要测试时在声明中追加 `, :testspecs => ['Stability']`。

```ruby
pod 'JobsMobileDB', :path => './JobsModules/JobsMobileDB@Pods'
```

## 二、<span id="接口调用与行为">接口调用与行为</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 的工作队列传入宿主创建的私有目录。账号固定为 A 或 B，仅用于明文回归。示例操作见[测试](./Tests/JobsMobileDBStabilityTests/JobsMobileDBStabilityTests.m)。

```objective-c
#import <JobsMobileDB/JobsMobileDB.h>

NSDictionary *result = JMDBDemoExecute(@{
    @"dir": directory.path,
    @"account": @"A",
    @"action": @"status",
    @"page": @0
});
```

[桥接](./Core/JMDBDemoBridge/JMDBDemoBridge.m)封装固定演示动作。自定义表和事务使用[原生通用包](../Apple/README.md)。一个应用只链接一套核心。新靶场使用此[模块声明](./JobsMobileDB.podspec)，旧靶场直接在应用目标编译桥接并链接同一核心。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
