# <span id="前言">JobsMobileDB 本地包</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<span id="component-sites"></span>**离线组件官网**　[Swift](./Apple/.官网/index.html) · [Objective-C](./CocoaPods/.官网/index.html) · [Flutter](./Flutter/.官网/index.html)。查看各自的接入路径、存储范围和测试证据。

按宿主选择一套包。当前版本为 `0.1.0-dev`，内置 [**SQLite**](https://www.sqlite.org/) 3.53.0。用本地路径安装，无需从公共仓库下载 JobsMobileDB。一个应用只链接一套核心。

## 一、<span id="宿主与工具选择">宿主与工具选择</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 工具 | 入口 | 能力 |
| --- | --- | --- |
| [**CocoaPods**](https://cocoapods.org/) | [苹果端通用组件](./Apple/README.md) | <u>[**Swift**](https://www.swift.org/)</u> 和 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 连接、迁移、读写及回执 |
| [**Gradle**](https://gradle.org/) | [**Android**](https://developer.android.com/) · [本地库](./Android/README.md) | 通用异步调用和固定样例共用同一核心 |
| [**ohpm**](https://ohpm.openharmony.cn/) | [鸿蒙本地模块](./HarmonyOS/README.md) | [**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 原生异步桥和离线样例 |
| [**npm**](https://www.npmjs.com/) | [浏览器包](./Web/README.md) | 自定义迁移与语句、重开和回执，综合靶场可选载入完整演示 |
| [**pub**](https://dart.dev/tools/pub/packages) | [**Flutter**](https://flutter.dev/) · [路径依赖](./Flutter/README.md) | 移动与浏览器样例共用同一组离线消息操作 |
| [**CocoaPods**](https://cocoapods.org/) | [本地演示包](./CocoaPods/README.md) | OC 新工程使用固定样例桥接和模块测试 |
| [**Expo**](https://expo.dev/) | [原生演示模块](./Expo/README.md) | [**React Native**](https://reactnative.dev/) 自动链接本地模块，提供异步演示入口 |

[极简项目](../../.接入示例/README.md)通过本地路径接入。<u>[**Swift**](https://www.swift.org/)</u> 工程使用 [Apple](./Apple/README.md) 在 `JobsByPods/JobsMobileDB@Pods` 下的副本。两个苹果端组件同名，分别供通用宿主和纯 OC 靶场使用，选择其中一个即可。接入新应用时先查看对应的声明和调用。演示专用包的参数是预设动作，不能将其当成任意业务查询接口。[三处同步](../Tools/README.md) · [版本清单](./Checksums.json)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
