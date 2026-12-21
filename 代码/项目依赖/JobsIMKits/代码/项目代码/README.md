# JobsIMKits · 平台组件

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、按平台接入](#platforms)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

此目录同时适用于独立项目、宿主内嵌副本与 SDK 压缩包。查看[示例宿主](../接入示例/README.md)，或从[项目说明](../../README.md)选择对应平台。集成脚本读取[组件清单](./jobsim-kits.json)，核对其中的 `webSHA256` 和 [Web 共享脚本](./Web/JobsIMHostChat.js) 后才载入组件。

## 一、<span id="platforms">按平台接入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 平台 | 入口 |
| --- | --- |
| Web | 复制整个 `Web/`，使用[单聊](./Web/DirectChat.js)和[聊天室](./Web/ChatRoom.js)入口 |
| RN | [React Native 文本单聊与聊天室](./RN/README.md) |
| Flutter | 引入[本地包](./Flutter/JobsIMHostChat/README.md) |
| iOS | 分别提供 [Objective-C](./iOS/ObjectiveC/README.md) 和 [Swift](./iOS/Swift/README.md) |
| Android | 分别提供 [Java](./Android/Java/README.md) 和 [Kotlin](./Android/Kotlin/README.md) |
| HarmonyOS | 分别提供 [ArkTS](./HarmonyOS/ArkTS/README.md) 和[仓颉](./HarmonyOS/Cangjie/README.md) |

组件目录不含业务账号或服务端配置。登录、授权、会话读写及凭据生命周期由宿主负责。修改公共脚本后请同步清单摘要，并复验单聊与群聊。

<a id="🔚" href="#前言">返回前言</a>
