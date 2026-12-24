# JobsIMKits

![Type Chat SDK](https://img.shields.io/badge/type-Chat%20SDK-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、组件演示与交付](#product-capabilities)
- [二、目录结构](#structure)
- [三、Web 挂载](#web)
  - [3.1、宿主控制的一对一语音](#host-voice)
- [四、Flutter 挂载](#flutter)
- [五、原生宿主接入](#native)
  - [5.1、宿主传输](#native-transport)
- [六、复制后验证](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：88（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

JobsIMKits 提供一对一单聊和群聊聊天室，可嵌入宿主应用。

**支持平台**　支持 Web、iOS、Android，提供 Flutter 与 React Native 示例。鸿蒙组件的编译范围和真机验证状态见下文。

## 一、<span id="product-capabilities">组件演示与交付</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

组件展示会话，处理消息输入和失败重试。宿主负责登录和授权，并提供消息收发接口。组件包可以整体复制或改名，也可以按[平台清单](./代码/项目代码/README.md)选用所需模块。开发包保留 `代码/项目代码` 层级，官网及[测试入口](./测试/README.md)随源码提供。

- **支持平台**　[Web 浏览器](#web)及[原生应用](#native)，包括 [**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 和 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/)。
- **鸿蒙验证**　[ArkTS 组件](./代码/项目代码/HarmonyOS/ArkTS/README.md)已编译。[仓颉版](./代码/项目代码/HarmonyOS/Cangjie/README.md)仅完成会话核心交叉编译，完整界面待构建。两者均待真机验证。
- **跨端框架**　[Flutter](#flutter) 和 [React Native](./代码/项目代码/RN/README.md) 均有[接入示例](./代码/接入示例/README.md)，后者仅支持文本会话。

<span id="site">组件演示</span>　打开 [JobsIMKits 官网](https://jobskits.github.io/JobsIM/JobsIMKits/)或[离线首页](./官网/index.html)。顶栏可选跟随系统、白天或黑夜，默认跟随系统。浏览器会记住选择。顶部导航直达快速接入、[选择开发平台](./官网/index.html#platforms)、Web 单聊语音接入、回归测试报告和[工程评分](./官网/index.html#engineering-score)。窄屏展开「页面导航」可查看全部分组，滚动时顶栏常驻，当前组名停在顶栏下方，读完本组后移出。右下角只显示可用的方向，点击即到页首或页尾。拖动三维气泡或按左右方向键旋转，按 Home 复位。切换群聊会显示第三个参与者。在 `官网/Src` 执行 `npm ci` 和 `npm run build` 可从[场景源码](./官网/Src/Scene.js)重建离线脚本。查看[回归测试](./官网/index.html#test-report)，可切换单聊和聊天室、试发消息并复制接入代码。文字、图片和试发消息旁显示本地时间，切换会话或语言时保留原发送时间。演示无需登录，也不连接聊天服务，刷新页面会清空试发内容。[Web 单聊语音接入示例](./官网/index.html#host-voice)可在同一页查看。报告只列当期数据，蓝色小问号说明每项如何计数、测了什么。电脑悬停查看，移开即收起。手机轻点查看，再点或点空白处收起。

**组件交付**　在 JobsIMKits 独立项目中，CI 验收 `JobsIMKits-SDK.tar.gz`，Release 按版本标签创建草稿。构建说明见独立项目的 `.github/Distribution/README.md`。JobsIM 内嵌副本由宿主另行验收。本地编译、调试与离线接入文件放入 `发布包/`，由 Git 忽略。

## 二、<span id="structure">目录结构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
JobsIMKits/
├── LICENSE
├── README.md
├── 官网/                        # 静态体验页，随源码提供
├── TODO/TODO.md
├── 代码/
│   ├── 接入示例/                 # 六端宿主与示例页面
│   └── 项目代码/
│       ├── README.md
│       ├── jobsim-kits.json      # 接入版本和浏览器脚本 SHA-256
│       ├── Web/
│       │   ├── DirectChat.js
│       │   ├── ChatRoom.js
│       │   └── JobsIMHostChat.js
│       ├── Flutter/JobsIMHostChat/
│       ├── RN/                   # React Native · TypeScript
│       ├── iOS/                  # ObjectiveC、Swift
│       ├── Android/              # Java、Kotlin
│       └── HarmonyOS/            # ArkTS、Cangjie
└── 测试/                         # 源码测试入口
```

## 三、<span id="web">Web 挂载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将 `代码/项目代码/Web/` 整体复制到宿主的可信同源静态目录。单聊从 [DirectChat.js](./代码/项目代码/Web/DirectChat.js) 导入，聊天室从 [ChatRoom.js](./代码/项目代码/Web/ChatRoom.js) 导入。也可通过经典脚本加载 [JobsIMHostChat.js](./代码/项目代码/Web/JobsIMHostChat.js)，访问 `JobsIMDirectChat` 或 `JobsIMChatRoom`。两个入口分别要求目标声明 `kind: "direct"` 或 `kind: "group"`，目标类型由宿主后端根据真实会话确认。

`mount` 创建可拖动的浮钮，`mountPanel` 将聊天面板直接嵌入页面。浮钮默认仅显示蓝底白色耳麦。鼠标悬停或键盘聚焦时展开本地化文字，触屏点按即可进入。宿主可用同步的 `beforeOpen()` 触发自己的登录入口，返回 `false` 时停止打开面板和解析会话。宿主切换语言时，调用返回对象的 `setLabel(文字)` 更新按钮，保留拖动位置与当前会话。自定义入口可用 `createSupportIcon()` 创建同款图标，纯图标按钮需提供本地化的 `aria-label`。

下面的 `directRoot` 和 `roomRoot` 是宿主提供的页面容器，`resolveDirectConversation` 和 `resolveGroupConversation` 分别返回已授权的单聊和群聊会话。

```javascript
import { mount } from "./Web/DirectChat.js";
import { mountPanel as mountRoom } from "./Web/ChatRoom.js";

const direct = mount(directRoot, {
  label: "发起单聊",
  resolveTarget: resolveDirectConversation,
});
const room = mountRoom(roomRoot, {
  resolveTarget: resolveGroupConversation,
});

function disposeChats() {
  direct.dispose();
  room.dispose();
}
```

`resolveTarget({signal})` 由宿主实现，返回 `kind`、`conversationId`、`title`、`listMessages`、`sendText`、`sendImage` 和 `loadImage`。聊天室的每条消息可带 `senderName` 用于区分成员。目标还可用 `senderLabel(message)` 将业务身份映射为用户可见名称。宿主后端在读写时校验当前身份、业务访问范围和群成员资格，稳定的 `clientId` 随原发送意图传递。宿主切到独立页时可选 `openingMode: "new-page"`，通过 `onNavigate` 交给自己的路由。

选择图片后，`sendImage({file, text, clientId, signal})` 同时接收图片与说明。宿主将两者作为一条消息提交，历史记录在同一 `id` 返回 `image: true` 和 `text`。图片接近可见区域时，组件自动调用 `loadImage({messageId, signal})` 获取授权预览，失败可重试。

发送文本或选定的附件时，面板立即显示本人气泡。发送失败可在气泡内点「重新发送」，由同一个 `clientId` 提交同一份文本和附件。宿主发送接口返回 `{ id }`，消息历史以同一 `id` 合并回执。宿主也可在本人的历史消息附上原 `clientId`，用于回执丢失时直接对账。等待中的意图只在当前面板内保存。宿主切换身份或会话时应销毁面板，再用已授权的目标挂载。

启用 `fileAttachments` 时，通过 `maxCount` 和 `maxBytes` 限制附件数量与总大小，宿主提供 `sendFiles` 和 `attachmentURL(id)`。重发时保留原附件编号及分片进度。只收发文字时可设置 `textOnly: true`。宿主还可用 `maxLength`、`labels` 和 `embedded` 调整输入长度、文案和嵌入样式。

### 3.1、<span id="host-voice">宿主控制的一对一语音</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Web 单聊默认关闭语音。双方打开同一授权会话后，宿主在 `resolveTarget` 返回的单聊目标 `target` 上设置 `voiceCall`。示例的 `chat` 是宿主请求方法，由宿主附带当前会话和业务对象标识。聊天室忽略这项配置。语音不可用时，原有文字留言与图片仍能独立使用。

```javascript
target.voiceCall = {
  signal({ action, signal, ...fields }) {
    return chat(action, fields, { signal });
  },
};
```

宿主后端在每次信令请求中校验通话双方和允许的总时长，调用 `/api/host-chat` 并透传语音响应。撤权后拒绝后续语音请求。服务凭据、授权标识及额度留在后端。切换会话时调用 `dispose()` 释放旧组件。

双方在前台的安全来源中使用支持 [**WebRTC**](https://www.w3.org/TR/webrtc/) 的浏览器。点「语音通话」或「接听」后再申请麦克风，默认使用网关下发的 ICE 服务，也可用 `voiceCall.iceServers` 指定。跨网络通话按实际网络部署 STUN 或 TURN。接听方提交应答后开始连续倒计时，重拨沿用剩余时间。最后 5 秒播放三声提示音，受系统音量和浏览器音频策略影响。计时结束、撤权响应、挂断或卸载时释放媒体。服务端校验信令和时限，浏览器组件负责断开点对点连接，双方自行修改客户端绕过断开逻辑的场景需要另行部署可控媒体中继。

## 四、<span id="flutter">Flutter 挂载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将[随包组件](./代码/项目代码/Flutter/JobsIMHostChat/README.md)复制到 [**Flutter**](https://flutter.dev/) 宿主的 `Packages/JobsIMHostChat`，在宿主的 `pubspec.yaml` 声明本地依赖。

```yaml
dependencies:
  jobsim_host_chat:
    path: Packages/JobsIMHostChat
```

- 单聊导入 `package:jobsim_host_chat/jobsim_direct_chat.dart`，用 `JobsIMChatTarget(...)` 提供宿主适配器。用 `JobsIMDirectChatPanel(target: target)` 嵌入页面，也可使用 `JobsIMHostChat` 浮钮。
- 聊天室导入 `package:jobsim_host_chat/jobsim_chat_room.dart`，用 `JobsIMChatTarget.room(...)` 提供获授权的群会话适配器，挂载 `JobsIMChatRoom(target: target)`。

两个适配器都实现 `JobsIMTransport`，并由宿主提供翻译、主题、相册选择和页面导航。宿主退出账号、切换会话或离开页面时应释放前一界面。

## 五、<span id="native">原生宿主接入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 按宿主的平台和语言选择一个模块，每个模块都提供单聊、聊天室和接入示例。

| 平台 | 语言 | 接入方式 |
| --- | --- | --- |
| [**iOS**](https://developer.apple.com/ios/) | [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) | 在宿主 `Podfile` 用 `:path` 引入 [Objective-C UIKit Pod](./代码/项目代码/iOS/ObjectiveC/README.md) |
| iOS | <u>[**Swift**](https://www.swift.org/)</u> | 在宿主 `Podfile` 用 `:path` 引入 [Swift UIKit Pod](./代码/项目代码/iOS/Swift/README.md) |
| [**React Native**](https://reactnative.dev/) | TypeScript | 导入 [RN 组件](./代码/项目代码/RN/README.md)，见 [Expo 宿主](./代码/接入示例/RN/App.tsx) |
| [**Android**](https://developer.android.com/) | [**Java**](https://openjdk.org/) | 在宿主 [**Gradle**](https://gradle.org/) 工程中引入 [Java Android Library](./代码/项目代码/Android/Java/README.md) |
| Android | [**Kotlin**](https://kotlinlang.org/) | 在宿主 Gradle 工程中引入 [Kotlin Android Library](./代码/项目代码/Android/Kotlin/README.md) |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/) | ArkTS | 在 DevEco 工程导入 [ArkTS 组件](./代码/项目代码/HarmonyOS/ArkTS/README.md) |
| HarmonyOS | 仓颉 | 在仓颉应用模块导入 [仓颉组件](./代码/项目代码/HarmonyOS/Cangjie/README.md) |

### 5.1、<span id="native-transport">宿主传输</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

宿主为每个组件绑定当前授权账号、会话 ID、会话类型和传输对象。传输按实例校验 HTTPS，服务端核验单聊双方或群成员权限。切换账号、实例或会话时，释放旧组件或绑定一个新目标，旧请求的响应只属于旧目标。宿主可按本平台导航把组件嵌在页面内或打开新页。

- **读取历史**。传输从宿主已授权的接口返回消息，保留稳定消息 ID、发送者 ID、客户端发送 ID、正文和顺序。聊天室可用成员名区分发言人。
- **发送文本**。透传本次的 `clientMsgId`。原单重试保留会话、ID 和文本，宿主传输可用查单或服务端幂等写入确认结果。刷新历史时，同会话、同发送者、同客户端 ID 的正式消息可确认原待发项。面板保留当前挂载期间的发送意图，跨进程待发由宿主持久化。
- **宿主扩展**。语言目录的 README 列出该模块支持的媒体接口、适用 SDK、默认主题及可替换文案。原生首版验收以历史与文本为共同基线。

直接调用 JobsIM 消息接口时，发送适配器从当前授权会话取得发送准入和恢复代际，重试时保留原请求的完整载荷。使用只读的 `message-results` 查询发送结果。旧授权失效时，停止重发原请求。

## 六、<span id="verification">复制后验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 将组件包复制到带空格的新目录并改名，确认 Web 导入路径、Flutter 本地依赖或原生模块引用都指向这份副本。
- 核对 [Web 共享脚本](./代码/项目代码/Web/JobsIMHostChat.js)的 SHA-256 与[组件清单](./代码/项目代码/jobsim-kits.json)中的 `webSHA256` 一致。修改脚本时同步更新摘要。
- 用两个账号验证单聊和群聊的历史记录、文本收发及已启用的图片功能。确认会话类型不匹配时组件拒绝打开会话，移除成员后宿主拒绝该成员读写。
- 模拟发送失败并用原客户端消息 ID 重试，确认消息只出现一次。切换账号、切换会话或卸载组件后，确认旧请求的迟到响应不会显示在新会话中。

<a id="🔚" href="#前言">返回前言</a>
