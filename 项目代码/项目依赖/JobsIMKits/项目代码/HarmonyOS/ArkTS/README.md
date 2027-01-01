# <span id="前言">JobsIMKits ArkTS 原生聊天组件</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、导入宿主](#install)
- [二、挂载与传输](#mount)
- [三、接入示例与验证](#example)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：27（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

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
- 宿主提交当前授权窗口的完整快照，增量需自行合并。组件按新顺序替换历史并保留尚未进入历史的发送回执。空快照清空历史。跨会话数据、同一服务端消息 ID 出现不同发送者或不同的非空 `clientMsgId` 时整页拒收，原快照和待发不变。回执冲突保留原请求供重试。
- `sendText` 接受原始文本与 `clientMsgId`。成功时返回权威消息及原 `clientMsgId`，失败时拒绝 Promise。服务端应按会话、发送者和 `clientMsgId` 做幂等处理。发送失败可重试同一请求。历史先确认该消息时，组件会清除待发状态并隔离原发送的迟到结果。
- 当前界面支持纯文本、手动刷新以及会话内待发。宿主可以提供跨运行期的待发持久化及联网策略。

## 三、<span id="example">接入示例与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[PortableChat.ets](../../../.测试/接入验证/HarmonyOS/ArkTS/PortableChat.ets) 是可复制到宿主页面中的挂载示例。[HostIndex.ets](../../../.测试/接入验证/HarmonyOS/ArkTS/HostIndex.ets) 是隔离测试宿主的首页，使用本地合成的异步历史和发送回执。将两份文件复制到宿主 `entry/src/main/ets/pages/`，把 `HostIndex.ets` 命名为 `Index.ets`，再编译宿主 HAP。

在具备 `--experimental-transform-types` 的 Node.js 24 环境下，可在本目录直接运行会话规则测试。

```bash
node --experimental-transform-types --test tests/ChatSession.test.mjs
```

2026-12-20 在 Node.js 24.24.0 运行 9 项会话规则测试全部通过，覆盖 10,000 条历史后连续 1,000 次回执、身份冲突恢复、重试、切换、补洞、缩窗、空快照和 UTF-8 的 16,384 字节上限。界面使用 `List` 和 `LazyForEach` 按需读取消息，待发或加载状态变化时复用当前列表。DevEco Studio API 26 已编译 HAR 和隔离宿主未签名 HAP。设备运行和 JobsIM 服务互通待验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
