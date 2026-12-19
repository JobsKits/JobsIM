# JobsIMKits

[JobsIMKits 官网](https://jobskits.github.io/JobsIM/JobsIMKits/) · [JobsIM官网](https://jobskits.github.io/JobsIM/)

![Type Chat SDK](https://img.shields.io/badge/type-Chat%20SDK-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录结构](#structure)
- [二、Web 挂载](#web)
  - [2.1、宿主控制的一对一语音](#host-voice)
  - [2.2、宿主代注册与首次登录](#host-teacher)
- [三、Flutter 挂载](#flutter)
- [四、原生宿主接入](#native)
  - [4.1、宿主传输](#native-transport)
- [五、学术服务平台部署](#academic)
- [六、复制后验证](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

JobsIMKits 是 JobsIM 的宿主聊天组件包。整个目录可以拷贝或改名后交给其他项目，宿主按需挂载一对一单聊或群聊聊天室。组件随宿主运行，连接独立部署的 JobsIM 服务。

<span id="site">**官网体验**</span>　[演示页面](./Site/index.html)可切换单聊和聊天室，体验发消息并复制对应的接入示例。文字、图片和试发消息旁显示本地时间，切换会话或语言时保留原发送时间。试发内容仅保留在当前页面，刷新即清空。点击「[Web 单聊语音接入](./Site/index.html#host-voice)」可在同一页查看接入步骤和复制示例代码。演示无需登录，也不连接聊天服务。官网随 [JobsIM 主站](../代码/项目官网/README.md#github-pages)一起发布。

## 一、<span id="structure">目录结构</span>

```text
JobsIMKits/
├── LICENSE                 # 随包的 Apache-2.0 许可
├── jobsim-kits.json        # 接入版本和浏览器脚本 SHA-256
├── Site/                   # 静态官网和本地体验，宿主接入时无需复制
├── Web/
│   ├── DirectChat.js       # 单聊入口
│   ├── ChatRoom.js         # 聊天室入口
│   └── JobsIMHostChat.js  # 共享面板与经典脚本入口
├── Flutter/
│   └── JobsIMHostChat/    # 本地 Flutter 包
├── iOS/
│   ├── ObjectiveC/        # Objective-C UIKit Pod
│   └── Swift/             # Swift UIKit Pod
├── Android/
│   ├── Java/              # Java Android Library
│   └── Kotlin/            # Kotlin Android Library
└── HarmonyOS/
    ├── ArkTS/             # ArkTS ArkUI 模块
    └── Cangjie/           # 仓颉原生组件
```

## 二、<span id="web">Web 挂载</span>

宿主将 `Web/` 放进自己的可信同源静态目录。单聊从 `DirectChat.js` 导入，聊天室从 `ChatRoom.js` 导入。也可通过经典脚本加载 `JobsIMHostChat.js`，访问 `JobsIMDirectChat` 或 `JobsIMChatRoom`。两个入口分别要求目标声明 `kind: "direct"` 或 `kind: "group"`，目标类型由宿主的业务后端根据真实会话确认。

`mount` 的浮钮默认仅显示蓝底白色耳麦。鼠标悬停或键盘聚焦时展开本地化文字，触屏点按即可进入。宿主可用同步的 `beforeOpen()` 触发自己的登录入口，返回 `false` 时停止打开面板和解析会话。宿主切换语言时，调用返回对象的 `setLabel(文字)` 更新按钮，保留拖动位置与当前会话。自行绘制入口的宿主可导入 [`createSupportIcon`](./Web/JobsIMHostChat.js)，把返回的图标放在按钮文字前。纯图标按钮需由宿主提供本地化的 `aria-label`。[官网](../代码/项目官网/website.js)使用同一图标打开单聊面板。

```javascript
import { mount } from "./Web/DirectChat.js";
import { mountPanel as mountRoom } from "./Web/ChatRoom.js";

const direct = mount(directRoot, {
  label: "联系协调员",
  resolveTarget: resolveOrderDirectConversation,
});
const room = mountRoom(roomRoot, {
  resolveTarget: resolveAuthorizedGroupConversation,
});

function disposeChats() {
  direct.dispose();
  room.dispose();
}
```

`resolveTarget({signal})` 由宿主实现，返回 `kind`、`conversationId`、`title`、`listMessages`、`sendText`、`sendImage` 和 `loadImage`。聊天室的每条消息可带 `senderName` 用于区分成员。目标还可用 `senderLabel(message)` 将业务身份映射为用户可见名称。宿主后端在读写时校验当前身份、业务访问范围和群成员资格，稳定的 `clientId` 随原发送意图传递。宿主切到独立页时可选 `openingMode: "new-page"`，通过 `onNavigate` 交给自己的路由。

选择图片后，`sendImage({file, text, clientId, signal})` 同时接收图片与说明。宿主将两者作为一条消息提交，历史记录在同一 `id` 返回 `image: true` 和 `text`。图片接近可见区域时，组件自动调用 `loadImage({messageId, signal})` 获取授权预览，失败可重试。

发送文本或选定的附件时，面板立即显示本人气泡。发送失败可在气泡内点「重新发送」，由同一个 `clientId` 提交同一份文本和附件。宿主发送接口返回 `{ id }`，消息历史以同一 `id` 合并回执。宿主也可在本人的历史消息附上原 `clientId`，用于回执丢失时直接对账。等待中的意图只在当前面板内保存。宿主切换身份或会话时应销毁面板，再用已授权的目标挂载。

官网[联系我们](../需求/IM需求明细表.md/IM需求明细表.md#website-contact-kits)复用 Web 单聊面板。启用 `fileAttachments` 时，宿主提供 `sendFiles` 和授权下载地址，每次重发保留原附件编号及分片进度。面板也支持纯文本的 `textOnly`，可由宿主设定 `maxLength`、`labels` 与 `embedded`。访客会话的访问权限由官网服务端保存，组件不接收 JobsIM 登录凭据。当前官网接口会为访客自己发送的历史消息附上 `clientId`，可在写入回执丢失后直接对账。旧部署仍可沿原 `clientId` 重试，通过幂等回执返回的消息 ID 合并。

### 2.1、<span id="host-voice">宿主控制的一对一语音</span>

Web 单聊默认关闭语音。双方打开同一授权会话后，宿主在 `resolveTarget` 返回对象中加入下列属性。示例的 `chat` 是宿主请求方法，由宿主附带当前会话和业务对象标识。聊天室忽略这项配置。语音不可用时，原有文字留言与图片仍能独立使用。

```javascript
voiceCall: {
  signal({action, signal, ...fields}) {
    return chat(action, fields, {signal});
  }
}
```

宿主服务每次根据登录身份、业务状态和授权范围确认双方及允许的总时长，按[网关约定](../代码/项目代码/后端/Go/接口契约/README.md#host-chat-implementation)调用 `/api/host-chat` 并透传语音响应。撤回权限应同时拒绝之后的语音请求，切换目标时调用 `dispose()`。服务凭据、授权标识及额度留在后端。

双方在前台的安全来源中使用支持 [**WebRTC**](https://www.w3.org/TR/webrtc/) 的浏览器。点「语音通话」或「接听」后再申请麦克风，默认使用网关下发的 ICE 服务，也可用 `voiceCall.iceServers` 指定。跨网络通话按实际网络部署 STUN 或 TURN。接听方提交应答后开始连续倒计时，重拨沿用剩余时间。最后 5 秒播放三声提示音，受系统音量和浏览器音频策略影响。计时结束、撤权响应、挂断或卸载时释放媒体。服务端校验信令和时限，浏览器组件负责断开点对点连接，双方自行修改客户端绕过断开逻辑的场景需要另行部署可控媒体中继。

### 2.2、<span id="host-teacher">宿主代注册与首次登录</span>

受信宿主后台可为老师申请独立的 JobsIM 用户名和初始密码。仅首次创建的响应携带密码，宿主应当场完成私密交付，不写日志、浏览器存储或订单。老师用初始密码在 JobsIM 网页端登录并设置新密码后，才能登录宿主、接收会话和参与教学。初始密码遗失且尚未完成改密时，请由客服重新申请新账号。注册、状态查询和验密均由双方后端按[账号契约](../代码/项目代码/后端/Go/接口契约/README.md#host-teacher)交互。

## 三、<span id="flutter">Flutter 挂载</span>

把 `Flutter/JobsIMHostChat` 拷贝到宿主的 `Packages/JobsIMHostChat`，在宿主的 `pubspec.yaml` 声明本地依赖。

```yaml
dependencies:
  jobsim_host_chat:
    path: Packages/JobsIMHostChat
```

- 单聊导入 `package:jobsim_host_chat/jobsim_direct_chat.dart`，用 `JobsIMChatTarget(...)` 提供宿主适配器。用 `JobsIMDirectChatPanel(target: target)` 嵌入页面，也可使用 `JobsIMHostChat` 浮钮。
- 聊天室导入 `package:jobsim_host_chat/jobsim_chat_room.dart`，用 `JobsIMChatTarget.room(...)` 提供获授权的群会话适配器，挂载 `JobsIMChatRoom(target: target)`。

两个适配器都实现 `JobsIMTransport`，并由宿主提供翻译、主题、相册选择和页面导航。宿主退出账号、切换会话或离开页面时应释放前一界面。

## 四、<span id="native">原生宿主接入</span>

同一个宿主只需要选用自己的平台与语言。每个源码模块各自提供单聊、聊天室和接入示例。

| 平台 | 语言 | 接入方式 |
| --- | --- | --- |
| iOS | Objective-C | 在宿主 Podfile 用 `:path` 引入 [Objective-C UIKit Pod](./iOS/ObjectiveC/README.md) |
| iOS | Swift | 在宿主 Podfile 用 `:path` 引入 [Swift UIKit Pod](./iOS/Swift/README.md) |
| Android | Java | 在宿主 Gradle 选择 [Java Android Library](./Android/Java/README.md) |
| Android | Kotlin | 在宿主 Gradle 选择 [Kotlin Android Library](./Android/Kotlin/README.md) |
| HarmonyOS | ArkTS | 在 DevEco 工程导入 [ArkTS 组件](./HarmonyOS/ArkTS/README.md) |
| HarmonyOS | 仓颉 | 在仓颉应用模块导入 [仓颉组件](./HarmonyOS/Cangjie/README.md) |

### 4.1、<span id="native-transport">宿主传输</span>

宿主为每个组件绑定当前授权账号、会话 ID、会话类型和传输对象。传输按实例校验 HTTPS，服务端核验单聊双方或群成员权限。切换账号、实例或会话时，释放旧组件或绑定一个新目标，旧请求的响应只属于旧目标。宿主可按本平台导航把组件嵌在页面内或打开新页。

- **读取历史**。传输从宿主已授权的接口返回消息，保留稳定消息 ID、发送者 ID、客户端发送 ID、正文和顺序。聊天室可用成员名区分发言人。
- **发送文本**。透传本次的 `clientMsgId`。原单重试保留会话、ID 和文本，宿主传输可用查单或服务端幂等写入确认结果。刷新历史时，同会话、同发送者、同客户端 ID 的正式消息可确认原待发项。面板保留当前挂载期间的发送意图，跨进程待发由宿主持久化。
- **宿主扩展**。语言目录的 README 列出该模块支持的媒体接口、适用 SDK、默认主题及可替换文案。原生首版验收以历史与文本为共同基线。

宿主直接接 JobsIM 消息 API 时，发送适配器从当前授权会话取得发送准入和恢复代际，并在同一次意图中保留原请求的完整载荷。查单使用只读的 `message-results`，旧授权失效时按协议冻结原单。 [JobsIM 消息接口契约](../代码/项目代码/后端/Go/接口契约/README.md)

## 五、<span id="academic">学术服务平台部署</span>

MacOS／Windows 正常部署入口选择本目录，目录下应直接包含 `jobsim-kits.json`、`Web/` 和 `Flutter/`。部署验证清单与浏览器脚本 SHA-256，学术后端加载并复核同一份脚本。现行学术业务使用单聊组件绑定付款人与协调人员，聊天室入口可由其他宿主按群权限接入。

在学术服务部署入口拖入一次本目录并选择调试。部署会定位匹配的完整 JobsIM 工程，调用 `host-run` 启动本轮回环 HTTPS 服务并自动核验私有 `host-chat-ready.json`。已独立启动宿主调试实例时，可用 `ACADEMIC_JOBSIM_READY_FILE` 指向该实例的回执。线上模式使用独立服务的 HTTPS 根地址和宿主接入令牌。相关认证和凭据留在服务端。 [MacOS 宿主调试](../部署/MacOS/README.md#host-chat-debug-deployment) · [Windows 宿主调试](../部署/Windows/README.md#host-chat-debug-deployment) · [学术服务部署](../../学术服务平台/部署/README.md)

## 六、<span id="verification">复制后验证</span>

- 从无关工作目录将组件包完整拷贝到一个带空格的新目录。确认宿主的 Web import 或 Flutter `path` 只解析这份副本。
- 在经过授权的单聊或群聊中用两个账号核对消息列表、文本、图片和会话类型。测试缺少成员资格后宿主是否拒绝读写。关闭入口、切换账号或卸载时观察网络请求与页面是否退出。
- 在学术部署选择改名后的组件目录。对照清单中的 SHA-256 与同源组件响应。回执有效且 HTTPS 预检通过后才进入运行。调整共享脚本后更新内容摘要和消费方的对应副本，再运行 MacOS 部署 `unit` 检查核对真实组件包。 [部署测试](../测试/部署/MacOS/README.md#运行方式)
- 原生宿主从改名副本安装或编译，核对单聊和聊天室入口、错类型拒绝、原 ID 文本重试，并模拟生命周期变化后返回旧结果。构建、模拟器、设备和真实服务结果分别记录。 [验收台账](../需求/IM功能验收表.md/IM功能验收表.md#host-chat-acceptance) · [资产盘点](../项目相关报告/资产盘点/README.md#jobsim-kits-native-assets)

<a id="🔚" href="#前言">返回前言</a>
