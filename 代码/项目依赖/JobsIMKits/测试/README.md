# JobsIMKits · 测试入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、回归范围](#checks)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[各平台组件](../代码/项目代码/README.md)按各自工具链保留测试目录。SDK 发布验收与系统真机验证分别记录。

## 一、<span id="checks">回归范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 平台 | 复验入口 |
| --- | --- |
| RN | 在 [RN 组件](../代码/项目代码/RN/) 执行 `node --test session.test.mjs`。检查历史隔离、回执冲突、重试和退出。再按[示例](../代码/接入示例/README.md)打包双端 |
| Web | 独立工程的 `.github/Distribution/verify.mjs` 解包后在 Chrome 分别打开单聊和群聊、读取 100 条历史消息、发送并销毁面板 |
| HarmonyOS | 使用 Node.js 24 执行 [ArkTS 会话测试](../代码/项目代码/HarmonyOS/ArkTS/tests/ChatSession.test.mjs)，ArkUI 和仓颉应用另做设备验证 |
| Flutter | 在 [Flutter 组件](../代码/项目代码/Flutter/JobsIMHostChat/)运行 `flutter test` |
| iOS | 参考 [Swift](../代码/接入示例/iOS/Swift/SmokeHost/) 及 [Objective-C](../代码/接入示例/iOS/ObjectiveC/SmokeHost/) 临时宿主 |
| Android | 在 [Java](../代码/项目代码/Android/Java/) 和 [Kotlin](../代码/项目代码/Android/Kotlin/) 模块分别运行 Gradle 单元测试 |

[**2026-12-21 示例复验**](../.项目相关报告/资产盘点/README.md)　[各端宿主](../代码/接入示例/README.md)使用合成数据。Android API 36 模拟器中 Java 与 Kotlin 的单聊、聊天室均已发送消息并在关闭后重开核对。Web 通过离线 Chrome 的会话隔离和发送测试，Flutter 通过组件测试。RN 通过 TypeScript、会话测试和 iOS／Android 的 Expo 导出。在临时宿主用 React Native Web 验证发送、切换与返回，尚未上真机。切换聊天模式和官网三维交互已在 Chrome 复验。

独立项目使用自身工作流，JobsIM 仓内的同版副本由宿主回归。浏览器测试使用回环或模拟接口，不代表生产收发服务、原生界面或移动硬件的验收结果。

<a id="🔚" href="#前言">返回前言</a>
