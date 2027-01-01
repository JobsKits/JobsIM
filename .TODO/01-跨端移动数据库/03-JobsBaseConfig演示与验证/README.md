# <span id="前言">03　JobsBaseConfig 演示与验证</span>

## 🔥 前言

> 当前总行数：36（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

在各端基础工程中运行相同的离线消息演示，对照操作结果。

## 一、<span id="基础工程与入口">基础工程与入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[**JobsBaseConfig**](https://github.com/JobsKits/JobsBaseConfig) 同时承担技术实验、回归验证和对外演示。先接入每个原生平台的一个代表工程，再复用相同测试数据和断言扩展到其余宿主。2026-12-15 核对父仓 `.gitmodules` 的 12 个子仓，另列独立工作区 `JobsOCBaseConfigDemo@ByPods`。13 个首页均已登记 [JobsMobileDB 0.1.0-dev](../../../项目代码/项目依赖/JobsMobileDB/.测试/接入验证/Cpp/README.md)。11 个工程已从首页完成实际读写。鸿蒙保留编译和目录校验证据，运行验证待补。

**2026-12-20**　新包同步与各目标构建见[本轮验收](../../../.项目相关报告/测试/回归/20261220-组件升级/README.md)。下表保留首轮实测，不能替代本次编译证据。

**同步范围**　[独立产品示例](../../../项目代码/项目依赖/JobsMobileDB/.接入示例/README.md)演示从安装到第一次读写。此表只统计综合靶场。[版本检查](../../../项目代码/项目依赖/JobsMobileDB/项目代码/Tools/README.md)还核对 JobsIM 各端声明。OC 老工程在主目标直接编译。两个 <u>[**Swift**](https://www.swift.org/)</u> 靶场通过 [**CocoaPods**](https://cocoapods.org/) 加载 `JobsByPods/JobsMobileDB@Pods`。其他工程使用本地包或自动链接模块。

**Demo 入口**　各子仓将通用移动数据库 Demo 并入首页「数据库」Section，点击条目直接打开演示页。已有分组沿用原入口和排序，缺少该分组的工程按本端约定补齐。示例源码和说明随该分组归档，共享核心只维护一份。

| 批次 | 工程中的语言或框架 | 接入与验证重点 |
| --- | --- | --- |
| 首批原生 | <u>[**Swift**](https://www.swift.org/)</u>、[**Kotlin**](https://kotlinlang.org/)、[**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) | 三端各一个入口，加载同一核心版本，重开核对数据，记录调用耗时。 |
| 同平台其他宿主 | [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html)、[**SwiftUI**](https://developer.apple.com/xcode/swiftui/)、[**Java**](https://www.java.com/)、[**仓颉**](https://cangjie-lang.cn/) | 验证复用已有桥接或调用公共接口的可行性，覆盖内存释放、线程及生命周期。 |
| 跨端应用 | [**Flutter**](https://flutter.dev/)、[**React Native**](https://reactnative.dev/)、[**uni-app**](https://uniapp.dcloud.net.cn/) | 分目标平台试验原生插件或外部函数接口，核对批量传输、取消和错误传播。 |
| 浏览器 | [**JavaScript**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript)、[**Vue 3**](https://vuejs.org/) | 评估 [**WebAssembly**](https://www.sqlite.org/wasm/doc/trunk/index.md) 与持久存储适配。未能运行共享核心时只演示相同协议并明确标识，不计入原生库成绩。 |

**每个 Demo 都能回答同一个问题**　用户生成一批模拟消息，离线发一条，重启后看见它仍在待发队列。恢复同步，重复投递同一个确认，再打开会话只能看到一条已发送消息。旁边展示实际核心版本、数据条数、耗时与核对结果。

## 二、<span id="验证方式与交付条件">验证方式与交付条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**演示即验证**　手动操作与自动测试调用同一套样例。支持分页、回滚、重开、切换测试账号和重置样例库。重置只作用于本 Demo 的隔离目录。单页沿用宿主语言、主题与无障碍设置。

<strong id="subrepo-checks">逐仓验收表</strong>

按 2026-12-13 的子仓清单登记，开工和接入 JobsIM 前复核 `.gitmodules` 和 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 新旧工程结对清单。两个分支分别在主工程和本地模块链接同一份静态库。逐仓从首页「数据库」Section 打开 Demo，核对入口唯一、页面可用、返回正常。每个子仓都要实际调用同一候选版本的共享核心，独立完成功能验证和压测。浏览器宿主单列环境与成绩，仅演示协议不能算通过。

| 验收工程 | 「数据库」入口 | 本地构建与功能 | 万条观察值（ms，按证据列顺序） | 0.1.0-dev 证据 |
| --- | --- | --- | --- | --- |
| `JobsBaseConfig@JobsAndroidJavaBaseConfigDemo` | 已登记 | API 36 模拟器全流程 | 5,809.35 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/AndroidJava-verification.json) |
| `JobsBaseConfig@JobsAndroidKotlinBaseConfigDemo` | 已登记 | API 36 模拟器全流程 | 1,368.69 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/AndroidKotlin-verification.json) |
| `JobsBaseConfig@JobsFlutterBaseConfigDemo` | [包接入复测](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Flutter-Package.json) | [**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 模拟器及浏览器通过。接入后重验三端构建和[网页交互](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Flutter-PackageBrowser.json)，919 项通过、2 项跳过 | 52.85／24.78／2,715.6 | [首轮构建](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Flutter-Build.json) · [苹果端](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Flutter-iOS.tsv) · [安卓端](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Flutter-Android.tsv) · [网页](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Flutter-Web.json) |
| `JobsBaseConfig@JobsHarmonyOSArkTSBaseConfigDemo` | 已登记 | HAP 编译、双架构检查通过，未运行 | 待测 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/HarmonyOSArkTS-verification.json) |
| `JobsBaseConfig@JobsHarmonyOSCangjieBaseConfigDemo` | 已登记 | 目录检查、原生双架构链接通过，缺专用 SDK 与插件，未编出 HAP | 待测 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/HarmonyOSCangjie-verification.json) |
| `JobsBaseConfig@JobsJavaScriptBaseConfigDemo` | 已登记 | 浏览器全流程，重开核对 200 页 | 3,248.5 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/JavaScript-Chrome.json) |
| `JobsBaseConfig@JobsOCBaseConfigDemo` | 已登记 | [**iOS**](https://developer.apple.com/ios/) 模拟器全流程 | 44.07 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/OC-实测记录.tsv) |
| `JobsOCBaseConfigDemo@ByPods`（独立工作区） | 已登记 | [**CocoaPods**](https://cocoapods.org/) 本地模块，[**iOS**](https://developer.apple.com/ios/) 模拟器全流程，主应用单测 24 项通过 | 57.25 | [实测](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/OC-ByPods-实测记录.tsv) · [构建](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/OC-ByPods-验证记录.json) |
| `JobsBaseConfig@JobsRNBaseConfigDemo` | [已构建](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/RN-Build.json) | [**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 模拟器全流程 | 56.0／76.7 | [苹果端](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/RN-iOS.tsv) · [安卓端](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/RN-Android.tsv) |
| `JobsBaseConfig@JobsSwiftBaseConfigDemo` | [本地组件复测](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Swift-CocoaPods.json) | [**iOS**](https://developer.apple.com/ios/) 模拟器全流程，本地组件 2 项通过，复测冷启、重开和确认，宿主单测 49 过、2 跳过 | 62.17 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Swift-实测记录.tsv) |
| `JobsBaseConfig@JobsSwiftUIBaseConfigDemo` | [本地组件复测](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/SwiftUI-CocoaPods.json) | [**iOS**](https://developer.apple.com/ios/) 模拟器全流程，两种构建配置各 2 项组件测试通过，复测冷启、重开和确认 | 51.06／72.40 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/SwiftUI-实测记录.tsv) |
| `JobsBaseConfig@JobsUniAppBaseConfigDemo` | 已登记 | H5 浏览器全流程，其他端仅提示运行条件 | 1,446.9 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/UniApp-Chrome.json) |
| `JobsBaseConfig@JobsVue3BaseConfigDemo` | 已登记 | 浏览器全流程，重开核对 200 页 | 2,881.7 | [记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/Vue3-Chrome.json) |

原生端记录来自 [**iOS**](https://developer.apple.com/ios/) 27.2 和 [**Android**](https://developer.android.com/) API 36 模拟器。浏览器用 [**Chrome**](https://www.google.com/chrome/) 159。两个安卓原生工程的万条记录为高负载下的本轮观测值。<u>[**Swift**](https://www.swift.org/)</u> 靶场 与 [**pub**](https://dart.dev/tools/pub/packages) 工程保留首轮完整操作的万条耗时。万条测试包含的操作随宿主而异，具体边界见[负载说明](../04-压测与同行对比/README.md)。[本地工作流语法记录](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/靶场验证/actionlint.txt)覆盖父仓与 12 个子仓的 18 份配置，另检查独立工作区 `byPods` 的两份配置。尚无这些改动的远端运行结果。

有未完成、未支持、失败或缺少证据的子仓时，先在 JobsBaseConfig 补齐适配、修复和复测，暂停真实聊天数据切换。隔离验证继续使用同版包。

**交付条件**　每个工程登记入口、依赖版本、设备、预期、实际结果和原始记录，区分已编译、模拟器通过、真机通过及未支持。分别更新所在工程的 README 和资产盘点。各子仓压测结论统一进入[压测文档](../04-压测与同行对比/README.md)。

[返回专项提纲](../README.md) · [查看排期](../../TODO.md) · <a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
