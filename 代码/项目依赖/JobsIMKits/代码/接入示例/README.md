# JobsIMKits · 接入示例

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、各端示例入口](#%E5%90%84%E7%AB%AF%E7%A4%BA%E4%BE%8B%E5%85%A5%E5%8F%A3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：17（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从[各端组件](../项目代码/README.md)选择语言，再将本页示例放到临时宿主。示例使用合成消息，真实接入时由宿主提供已授权的会话和传输接口。

## 一、<span id="各端示例入口">各端示例入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 平台 | 示例入口 | 接入与验证 |
| --- | --- | --- |
| Android · Java / Kotlin | [Java 入口](./Android/Java/JavaChat.java) · [Kotlin 入口](./Android/Kotlin/KotlinChat.kt) | 用 Android Studio 打开 Android 目录，或用 Gradle 9.8.2、JDK 21 和 SDK 37 运行 `gradle :app:assembleDebug`。主菜单可切换两种语言 |
| Flutter | [应用](./Flutter/lib/main.dart) · [组件测试](./Flutter/test/example_test.dart) | 进入 Flutter，运行 `flutter pub get` 和 `flutter test`。可在临时副本运行 `flutter create --empty --platforms=ios,android --project-name jobsim_example .` 生成宿主后启动，保留相对依赖路径 |
| Web | [浏览器入口](./Web/index.html) | 双击打开，发送消息后往返两个会话核对独立历史 |
| RN | [Expo 宿主](./RN/App.tsx) · [传输接口](../项目代码/RN/README.md) | 在 RN 运行 `npm install`、`npm run check`、`npm start`。用 `npm run bundle` 验证双端打包。修改本地包后重新安装依赖 |
| iOS · Swift | [临时宿主](./iOS/Swift/SmokeHost/main.swift) | 按 [Swift 组件说明](../项目代码/iOS/Swift/README.md)连接本地 Pod，配套使用 [Scene.plist](./iOS/Swift/SmokeHost/Scene.plist) |
| iOS · Objective-C | [临时宿主](./iOS/ObjectiveC/SmokeHost/main.m) | 按 [Objective-C 组件说明](../项目代码/iOS/ObjectiveC/README.md)连接本地 Pod，配套使用 [Scene.plist](./iOS/ObjectiveC/SmokeHost/Scene.plist) |
| HarmonyOS · ArkTS | [页面](./HarmonyOS/ArkTS/PortableChat.ets)和[宿主](./HarmonyOS/ArkTS/HostIndex.ets) | 将两个文件放在同一目录，按 [ArkTS 说明](../项目代码/HarmonyOS/ArkTS/README.md)设置首页 |
| HarmonyOS · 仓颉 | [页面](./HarmonyOS/Cangjie/portable_chat.cj) | 按[仓颉说明](../项目代码/HarmonyOS/Cangjie/README.md)调整包名，注入单聊与聊天室目标 |

浏览器体验见[官网](../../官网/index.html)，各端测试范围见[测试说明](../../测试/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
