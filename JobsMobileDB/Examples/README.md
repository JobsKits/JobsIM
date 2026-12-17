# <span id="前言">JobsMobileDB 极简示例</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

每个工程只有一个业务页面。选一行，按「运行」打开，沿「依赖声明 → 调用」看如何接入。苹果端示例自带本地组件，可以单独复制。其他示例保留与 [Packages](../Packages/README.md) 的相对路径。所有示例均无需聊天服务、登录账号或综合靶场。

| 运行 | 依赖声明 | 调用 | 核对结果 |
| --- | --- | --- | --- |
| [**iOS**](https://developer.apple.com/ios/) · [打开工程](./iOS/README.md) | [**CocoaPods**](https://cocoapods.org/) · [声明](./iOS/Podfile.deps) · [本地组件](./iOS/JobsByPods/JobsMobileDB@Pods/README.md) | <u>[**Swift**](https://www.swift.org/)</u> [写入](./iOS/Example/Outbox.swift) · [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) [读取](./iOS/Example/ReceiptReader/ReceiptReader.m) | 重启后编号保留，重复确认只生效一次 |
| [**Android**](https://developer.android.com/) · [运行](./Android/README.md) | [**Gradle**](https://gradle.org/) · [模块](./Android/settings.gradle) | [页面](./Android/app/src/main/java/com/jobs/mobiledb/example/MainActivity.java) | 离线写入，重开后核对待发，重复确认后只发送一条 |
| [**Flutter**](https://flutter.dev/) · [运行](./Flutter/README.md) | [**pub**](https://dart.dev/tools/pub/packages) · [路径依赖](./Flutter/pubspec.yaml) | [页面](./Flutter/lib/main.dart) | 1,000 条样例加一条离线消息，确认后总数仍为 1,001 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) · [运行](./HarmonyOS/README.md) | [**ohpm**](https://ohpm.openharmony.cn/) · [本地模块](./HarmonyOS/entry/oh-package.json5) | [页面](./HarmonyOS/entry/src/main/ets/pages/Index.ets) | 核对待发与已发。当前只做编译验证 |
| [浏览器运行](./Web/README.md) | [**npm**](https://www.npmjs.com/) · [本地包](./Web/package.json) | [建表与读写](./Web/Store.mjs) | 输入一条笔记，刷新后重读，重复提交不增行 |

第一次试用可从浏览器开始。展开「查看接入代码」直接阅读正在执行的存储逻辑。各端的应用数据互相隔离。所有示例仅用于明文测试，避免写入真实信息。[实测和边界](../项目相关报告/独立示例/README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
