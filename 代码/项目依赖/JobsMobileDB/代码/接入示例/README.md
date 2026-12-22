# <span id="前言">JobsMobileDB 极简示例</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

按平台或框架选择入口。`Apple/iOS/` 自带本地组件，可以单独复制。桌面命令行、独立组件和其他示例请保留与[项目代码](../项目代码/README.md)的相对位置。所有示例均无需聊天服务、登录账号或综合靶场。

## 一、<span id="示例选择与依赖">示例选择与依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 运行 | 依赖声明 | 调用 | 核对结果 |
| --- | --- | --- | --- |
| [**iOS**](https://developer.apple.com/ios/) · [打开工程](./Apple/iOS/README.md) | [**CocoaPods**](https://cocoapods.org/) · [声明](./Apple/iOS/Podfile.deps) · [本地组件](./Apple/iOS/JobsByPods/JobsMobileDB@Pods/README.md) | <u>[**Swift**](https://www.swift.org/)</u> [写入](./Apple/iOS/Example/Outbox.swift) · [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) [读取](./Apple/iOS/Example/ReceiptReader/ReceiptReader.m) | 重启后编号保留，重复确认只生效一次 |
| [**MacOS**](https://www.apple.com/macos/) · [命令行](./Apple/MacOS/README.md) | [本地源码](./Apple/MacOS/CMakeLists.txt) | [写入和重开](./Apple/MacOS/main.m) | 读回唯一一条「离线笔记」，清理临时目录 |
| [**CocoaPods**](https://cocoapods.org/) · [回执组件](./Apple/CocoaPods/README.md) | [本地依赖](./Apple/CocoaPods/Podfile.deps) · [示例组件](./Apple/CocoaPods/JobsMobileDBExample.podspec) | [离线回执](./Apple/CocoaPods/OfflineReceipt.m) | 宿主传入私有目录，重开后无待发 |
| [**C++**](https://isocpp.org/) · [原生共用示例](./Cpp/README.md) | [源码构建](./Cpp/CMakeLists.txt) | [离线消息](./Cpp/Demo.cpp) | 账号隔离、事务回滚和回执重投通过 |
| [**Android**](https://developer.android.com/) · [运行](./Android/README.md) | [**Gradle**](https://gradle.org/) · [模块](./Android/settings.gradle) | [页面](./Android/app/src/main/java/com/jobs/mobiledb/example/MainActivity.java) | 离线写入，重开后核对待发，重复确认后只发送一条 |
| [**Flutter**](https://flutter.dev/) · [运行](./Flutter/README.md) | [**pub**](https://dart.dev/tools/pub/packages) · [路径依赖](./Flutter/pubspec.yaml) | [页面](./Flutter/lib/main.dart) | 1,000 条样例加一条离线消息，确认后总数仍为 1,001 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) · [运行](./HarmonyOS/README.md) | [**ohpm**](https://ohpm.openharmony.cn/) · [本地模块](./HarmonyOS/entry/oh-package.json5) | [页面](./HarmonyOS/entry/src/main/ets/pages/Index.ets) | 核对待发与已发。当前只做编译验证 |
| [React Native · Expo](./ReactNative/README.md) | [原生模块自动链接](./ReactNative/link.mjs) | [应用](./ReactNative/App.tsx) | 确认后重开，1,001 条记录中 1 条已发送 |
| [浏览器运行](./Web/README.md) | [**npm**](https://www.npmjs.com/) · [本地包](./Web/package.json) | [建表与读写](./Web/Store.mjs) | 输入一条笔记，刷新后重读，重复提交不增行 |

第一次试用可从浏览器开始。展开「查看接入代码」直接阅读正在执行的存储逻辑。各端的应用数据互相隔离。所有示例仅用于明文测试，避免写入真实信息。[实测和边界](../../.项目相关报告/独立示例/README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
