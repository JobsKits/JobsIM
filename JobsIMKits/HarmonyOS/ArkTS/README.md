# <span id="前言">JobsIMKits ArkTS 原生聊天组件</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、导入宿主](#install)
- [二、挂载与传输](#mount)
- [三、接入示例与验证](#example)

</details>
<!-- jobs-toc:end -->

---

随宿主运行的 ArkUI 源码 HAR 模块，提供 `JobsIMDirectChat` 单聊和 `JobsIMChatRoom` 聊天室。将本目录整体复制到宿主，物理目录可以改名 [Apache-2.0 许可](./LICENSE)。

## 一、<span id="install">导入宿主</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 在 HarmonyOS Stage 项目中，将目录复制为 `dependencies/ChatKit`。在宿主根 `build-profile.json5` 的 `modules` 数组加入模块。

  ```json5
  { "name": "jobsim_kits", "srcPath": "./dependencies/ChatKit" }
  ```

- 在宿主应用模块，例如 `entry/oh-package.json5`，添加本地依赖并运行 `ohpm install --all`。

  ```json5
  "dependencies": {
    "jobsim_kits": "file:../dependencies/ChatKit"
  }
  ```

- 工程最低兼容版本可设置为 HarmonyOS 5.0／API 12。目标 SDK 应与安装的 DevEco Studio 和宿主工程配置一致。需要二进制 HAR 时，可在宿主中对 `jobsim_kits` 执行 `assembleHar`。

## 二、<span id="mount">挂载与传输</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 在宿主页面传入服务端已授权的 `ChatTarget`。单聊要求 `ChatKind.Direct`，聊天室要求 `ChatKind.Group`。`onClose` 由宿主关闭局部面板或返回上一页。

  ```typescript
  import { JobsIMDirectChat, JobsIMChatRoom } from 'jobsim_kits';

  // 两处分别放在宿主的单聊和聊天室挂载点。
  JobsIMDirectChat({ target: directTarget, onClose: () => this.closeChat() })
  JobsIMChatRoom({ target: roomTarget, onClose: () => this.closeChat() })
  ```

- `ChatTarget` 绑定 `conversationId`、`currentUserId`、会话类型、可选的名称及 `transport`。身份交换、接入授权和 HTTPS 请求由宿主负责。切换当前账号、授权或会话时，传入新的 `ChatTarget` 对象。卸载会关闭绑定，隔离先前尚未完成的请求。
- `listMessages` 异步返回当前会话从旧到新的文本历史。每条消息使用服务端消息 `id`，带会话 ID 和发送者 ID。聊天室可传群名 `title` 及成员显示名 `senderName`。如历史包含本人发送的消息，保留其 `clientMsgId` 供断网后对账。
- `sendText` 接受原始文本与 `clientMsgId`。成功时返回权威消息及原 `clientMsgId`，失败时拒绝 Promise。服务端应按会话、发送者和 `clientMsgId` 做幂等处理。发送失败可重试同一请求。历史先确认该消息时，组件会清除待发状态并隔离原发送的迟到结果。
- 当前界面支持纯文本、手动刷新以及会话内待发。宿主可以提供跨运行期的待发持久化及联网策略。

## 三、<span id="example">接入示例与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[PortableChat.ets](./examples/PortableChat.ets) 是可复制到宿主页面中的挂载示例。[HostIndex.ets](./tests/HostIndex.ets) 是隔离测试宿主的首页，使用本地合成的异步历史和发送回执。将两份文件复制到宿主 `entry/src/main/ets/pages/`，把 `HostIndex.ets` 命名为 `Index.ets`，再编译宿主 HAP。

在具备 `--experimental-transform-types` 的 Node.js 24 环境下，可在本目录直接运行会话规则测试。

```bash
node --experimental-transform-types --test tests/ChatSession.test.mjs
```

已用 DevEco Studio API 26 将改名复制件编译为 HAR，并将示例编译进隔离宿主未签名 HAP。会话规则测试覆盖会话类型拒绝、历史去重、原 ID 重试、历史对账与迟到回执。宿主 HAP 的设备运行和 JobsIM 服务互通待验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
