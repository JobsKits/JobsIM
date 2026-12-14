# <span id="前言">03　JobsBaseConfig 演示与验证</span>

<img src="../../../代码/项目代码/项目代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

[**JobsBaseConfig**](https://github.com/JobsKits/JobsBaseConfig) 同时承担技术实验、回归验证和对外演示。先接入每个原生平台的一个代表工程，再复用相同测试数据和断言扩展到其余宿主。下表按 2026-12-13 本机 12 个工程归组，均为计划。

**Demo 入口**　各子仓将通用移动数据库 Demo 并入首页「数据库」Section，点击条目直接打开演示页。已有分组沿用原入口和排序，缺少该分组的工程按本端约定补齐。示例源码和说明随该分组归档，共享核心只维护一份。

| 批次 | 工程中的语言或框架 | 接入与验证重点 |
| --- | --- | --- |
| 首批原生 | <u>[**Swift**](https://www.swift.org/)</u>、[**Kotlin**](https://kotlinlang.org/)、[**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) | 三端各一个入口，加载同一核心版本，重开核对数据，记录调用耗时。 |
| 同平台其他宿主 | [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html)、[**SwiftUI**](https://developer.apple.com/xcode/swiftui/)、[**Java**](https://www.java.com/)、[**仓颉**](https://cangjie-lang.cn/) | 验证复用已有桥接或调用公共接口的可行性，覆盖内存释放、线程及生命周期。 |
| 跨端应用 | [**Flutter**](https://flutter.dev/)、[**React Native**](https://reactnative.dev/)、[**uni-app**](https://uniapp.dcloud.net.cn/) | 分目标平台试验原生插件或外部函数接口，核对批量传输、取消和错误传播。 |
| 浏览器 | [**JavaScript**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript)、[**Vue 3**](https://vuejs.org/) | 评估 [**WebAssembly**](https://www.sqlite.org/wasm/doc/trunk/index.md) 与持久存储适配。未能运行共享核心时只演示相同协议并明确标识，不计入原生库成绩。 |

**每个 Demo 都能回答同一个问题**　用户生成一批模拟消息，离线发一条，重启后看见它仍在待发队列。恢复同步，重复投递同一个确认，再打开会话只能看到一条已发送消息。旁边展示实际核心版本、数据条数、耗时与核对结果。

**演示即验证**　手动操作与自动测试调用同一套样例。支持分页、回滚、重开、切换测试账号和重置样例库。重置只作用于本 Demo 的隔离目录。单页沿用宿主语言、主题与无障碍设置。

<strong id="subrepo-checks">逐仓验收表</strong>

按 2026-12-13 的子仓清单登记，开工和接入 JobsIM 前复核 `.gitmodules`。逐仓从首页「数据库」Section 打开 Demo，核对入口唯一、页面可用、返回正常。每个子仓都要实际调用同一候选版本的共享核心，独立完成功能验证和压测。浏览器宿主单列环境与成绩，仅演示协议不能算通过。

| JobsBaseConfig 子仓 | 「数据库」分组入口 | 功能验证 | 压测 | 版本与报告 |
| --- | --- | --- | --- | --- |
| `JobsBaseConfig@JobsAndroidJavaBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsAndroidKotlinBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsFlutterBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsHarmonyOSArkTSBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsHarmonyOSCangjieBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsJavaScriptBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsOCBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsRNBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsSwiftBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsSwiftUIBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsUniAppBaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |
| `JobsBaseConfig@JobsVue3BaseConfigDemo` | 未接入 | 未验证 | 未压测 |  |

有未完成、未支持、失败或缺少证据的子仓时，先在 JobsBaseConfig 补齐适配、修复和复测，暂不接入 JobsIM。

**交付条件**　每个工程登记入口、依赖版本、设备、预期、实际结果和原始记录，区分已编译、模拟器通过、真机通过及未支持。分别更新所在工程的 README 和资产盘点。各子仓压测结论统一进入[压测文档](../04-压测与同行对比/README.md)。

[返回专项提纲](../README.md) · [查看排期](../../TODO.md) · <a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
