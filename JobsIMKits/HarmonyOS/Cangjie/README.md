# <span id="前言">JobsIMKits 仓颉原生聊天组件</span>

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

随宿主运行的仓颉 ArkUI 和 CJPM 源码包，提供 `JobsIMDirectChat` 单聊和 `JobsIMChatRoom` 聊天室。将本目录整体复制到仓颉宿主，物理目录可以改名 [Apache-2.0 许可](./LICENSE)。

## 一、<span id="install">导入宿主</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 用具备配套仓颉开发工具的 DevEco Studio 创建或打开鸿蒙仓颉应用模块。应用需保留其模板提供的 ArkUI 和目标架构构建配置。 [华为仓颉模块指南](https://developer.huawei.com/consumer/cn/doc/cangjie-guides-V5/add_cangjie_module-V5/)
- 将本目录复制到宿主根目录，例如 `dependencies/ChatKit`。在宿主的 `entry/cjpm.toml` 中新增本地依赖，保持包名 `jobsimkitschats`，按实际位置填写相对应用模块的路径。

  ```toml
  [dependencies.jobsimkitschats]
  path = "../dependencies/ChatKit"
  ```

- 在应用源码中导入 `jobsimkitschats.*` 与 `jobsimkitschats.arkui.*`，由 DevEco Studio 编译宿主。
- 如果本地 CJPM 依赖无法解析宿主模板的 ArkUI 宏库，可直接把源码放入应用包。根据宿主 `cjpm.toml` 的 `src-dir`，将 `src/chat.cj` 放入其根目录，将 `src/arkui/chat_panels.cj` 放入对应的 `arkui/`。以默认模板包名为例，前者的包声明改为 `package ohos_app_cangjie_entry`，后者改为 `package ohos_app_cangjie_entry.arkui`，并将后者导入核心类型的语句换成 `import ohos_app_cangjie_entry.*`。示例页面相应导入 `ohos_app_cangjie_entry.arkui.*`，同一工程只选一种接入方式。 [华为仓颉模块指南](https://developer.huawei.com/consumer/cn/doc/cangjie-guides-V5/add_cangjie_module-V5/)

## 二、<span id="mount">挂载与传输</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 单聊要求 `ChatKind.Direct`，聊天室要求 `ChatKind.Group`。宿主传入已授权的 `ChatTarget`、唯一 ID 生成函数以及关闭回调。

  ```cangjie
  import jobsimkitschats.*
  import jobsimkitschats.arkui.*

  // 两处分别放在宿主的单聊和聊天室挂载点。
  JobsIMDirectChat(config: ChatConfig(directTarget, makeClientId, closeChat))
  JobsIMChatRoom(config: ChatConfig(roomTarget, makeClientId, closeChat))
  ```

- `ChatTransport` 由宿主接入已授权的 HTTPS 服务。`listMessages` 按从旧到新返回当前会话的文本消息，含服务端消息 ID、会话 ID、发送者 ID、可选的显示名和可用于对账的 `clientMsgId`。缺省的显示名、标题或历史 `clientMsgId` 使用空字符串。
- `sendText` 传输原始文本和组件提供的 `clientMsgId`，成功返回已落库消息并保留原 ID，失败返回 `None`。网络任务结束后，由宿主在 UI 线程调用一次回调。宿主为网络请求设置超时，服务端按会话、发送者和 `clientMsgId` 做幂等处理。用户重试复用原文本及 ID。历史先确认本人发送的记录时会清除待发及隔离原发送的迟到结果。
- 挂载期间的 `ChatConfig` 是固定快照。切换账号、授权或会话时，用新的挂载键重建组件。可使用示例中的 `ForEach` 键机制。宿主键应在每次授权或身份切换时变化。组件关闭或卸载后，会丢弃旧回调。
- 当前界面支持纯文本、手动刷新及会话内待发。宿主可提供跨运行期的待发持久化及联网策略。

## 三、<span id="example">接入示例与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[portable_chat.cj](./examples/portable_chat.cj) 提供宿主页内的两个打开入口。可复制到宿主的仓颉源码目录，将首行包名改为当前应用模块所用的包名，再传入宿主的已授权目标和 ID 生成函数。

会话核心已用官方仓颉编译器 1.2.1 从源码编译并在 MacOS 上运行规则测试。可在本目录复验。

```bash
source "$CANGJIE_MAC_SDK/envsetup.sh"
verify_dir="$(mktemp -d)"
cjc src/chat.cj tests/SessionSmoke.cj -o "$verify_dir/chat-session-smoke"
"$verify_dir/chat-session-smoke"
```

复制改名的会话核心也已通过鸿蒙 ARM64 交叉编译。以鸿蒙版仓颉语言 SDK 和 DevEco 对应的 OpenHarmony Native SDK 复验时，在独立终端运行以下命令。

```bash
source "$CANGJIE_OHOS_SDK/envsetup.sh"
build_dir="$(mktemp -d)"
cjc --target aarch64-linux-ohos \
  --sysroot "$OHOS_NATIVE_SDK/sysroot" \
  -B"$OHOS_NATIVE_SDK/llvm/bin" \
  --output-type=staticlib src/chat.cj -o "$build_dir/libjobsimkitschats.a"
```

鸿蒙 ArkUI 构建需要配套的 DevEco 仓颉组件、ArkUI 库及 `@ohos/cangjie-build-support`。DevEco Studio API 26 的本机安装缺少该构建插件与鸿蒙仓颉 ArkUI SDK，完整组件和宿主 HAP 待在具备配套工具链的环境编译及运行。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
