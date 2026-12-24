# <span id="前言">JobsIM Web</span>

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、工程范围](#jobs-toc-heading-2)
  - [1.1、宿主聊天组件](#web-host-chat)
  - [1.2、隔离数据库验证](#jobs-toc-heading-4)
- [二、准备与运行](#jobs-toc-heading-5)
- [三、数据与故障处理](#jobs-toc-heading-6)
- [四、视觉、依赖与验证](#jobs-toc-heading-7)
- [五、快照与连续增量](#web-authoritative-sync)
- [六、本人状态与文本云草稿](#web-self-state)
- [七、正式本人导出入口](#web-personal-export)
- [八、本人主动改密与原请求恢复](#web-password-change)
- [九、本人注销与无普通会话的数据权利入口](#web-account-deletion)
- [十、群治理、邀请与入群原责任](#web-group-governance)
- [十一、普通聊天迁移](#web-personal-migration)
- [十二、语音录制与媒体播放续点](#web-audio-messages)
- [十三、逐存储收讫协商](#web-receipt-context)
- [十四、附件原单队列与本机停止待发](#web-durable-attachments)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：152（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、工程范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

<img src="./Public/Logo.svg" width="72" alt="JobsIM">

标准浏览器客户端，使用 [**React**](https://react.dev/)、[**TypeScript**](https://www.typescriptlang.org/) 和 [**CSS**](https://www.w3.org/Style/CSS/)。移动客户端另用各平台原生工程，不把网页封装为移动 App。进入登录或注册页时，[纸飞机标志](./Src/App.tsx)播放一次[入场动效](./Src/styles.css)，切换表单时重播，系统开启减少动效时保留静态图标。产品范围见[现行需求](../../../../需求/README.md)。

已落盘会话、联系人与申请、群聊、文本和附件、回复、编辑、撤回、表情回应、置顶、收藏、转发、搜索、设备、恢复码、个人名称、头像、举报、群治理、本机未读、十种语言、字号、白天／黑夜／跟随系统。界面只表示当前实现，完整第一阶段验收以[实现进度](../../../../.项目相关报告/实现进度/README.md)为准。

桌面 Web 与手机 H5 使用同一前端、同一 API 和身份围栏。手机按触控能力与可见宽度显示会话列表／聊天单栏，返回入口保持可用；支持安全区、可见视口偏移和键盘使布局视口同步变短的情况。短视口压紧输入区，保留消息阅读区、附件、录音、发送和连接状态；预览超高时在输入区内滚动。极短视口保留窄滚动阅读区，置顶条随历史滚动，允许滚到完整一行消息；不承诺极短窗口的舒适阅读。捏合缩放保留原布局，已读观察按实际可见视口与消息容器交集保守裁剪。

[H5 专项](../../../../测试/前端/Web/h5-browser.cjs/README.md)覆盖 Chrome 触控模拟、四种尺寸、三档字号、十种语言和三种主题；iOS／Android 真机键盘、安全区与麦克风验收独立记录。

桌面设置使用独立双栏工作区。手机和触控平板按 iOS 的基础设置、隐私、账号管理、存储与数据组织成可折叠分组，语言点选后返回，字号从底部面板立即调整。两端沿用非秘密的主题、语言及字号偏好；设置地址保存在浏览器导航记录。用户名发现、入群确认和待确认邀请使用同一实例的服务端接口。通知遵循浏览器许可，通知预览按实例和账号默认关闭。 [界面源码](./Src/SettingsWorkspace.tsx) · [交付记录](../../../../.项目相关报告/资产盘点/README.md#web-desktop-settings-layout)

左下角头像打开个人中心。顶部显示当前头像、显示名称和「@用户名」。名称输入框旁可保存，极窄屏会自动换行。底部提供设置、切换账号和退出登录，退出仍需二次确认。短窗口可在弹窗内纵向滚动。[个人中心需求](../../../../需求/IM需求明细表.md/IM需求明细表.md#web-personal-center-layout)

<span id="standard-edition">**标准版首批**</span>

[首批范围](../../../../需求/IM需求明细表.md/IM需求明细表.md#standard-first)包括浏览器私聊通话设备、弱网提示和免费会员的搜索／收藏分页。免费等级由当前实例分配，与产品版本、付费订阅分开。

| 入口 | 怎么用 | 默认与限制 |
| --- | --- | --- |
| 私聊 → 语音通话／视频通话 → [通话设备](./Src/VideoCallDevices.tsx) | 接通后展开面板，选择已授权麦克风，视频另可选摄像头。浏览器支持 `setSinkId` 且有可选输出时可切换耳机或扬声器。设备变化自动刷新，也可点「刷新设备」。 | 沿用浏览器默认输入和系统默认输出。纯语音不采集视频。切换保留静音与镜头开关，成功后释放旧轨道。拒绝授权或切换失败时提示重试。`Esc` 先收起展开的面板。 |
| [通话窗口](./Src/VideoCall.tsx) → 网络不稳定 | 接通后约每 2 秒查看连接统计。连续两次采样异常时显示提示，恢复后自动收起。 | 往返时延至少 400 毫秒，或同一接收流采样间隔内总包数至少 20 且丢包率至少 5%，任一满足即为异常。提示不触发挂断，媒体继续由浏览器自适应。设备选择和统计仅用于当次通话，挂断后停止监测并释放采集。 |
| `/admin/#admin-section-capabilities` → 功能开关 → [免费会员管理](./Src/AdminMembership.tsx) | 先设置最高等级和各级名称，再逐级勾选搜索、收藏，填写每页上限。按用户 ID 添加分配，选择等级和本地到期时间，留空为长期。 | 初始为 0～3 级，最高等级可设为 1～100，名称为 1～40 个字符。未分配或到期用 0 级，改为 0 级可撤销分配。缩减最高等级时，逐人指定超出范围者的新等级。 |
| 用户端 → [搜索／收藏](./Src/MessageLookup.tsx) → 每页条数 | 看当前免费等级及名称，可选 50、100 和当前功能获准的更高上限。切换条数从首屏重查已提交的条件。 | 每次打开默认 50 条。面板可见时约每 50 秒刷新[本人权益](./Src/LookupMembership.tsx)，返回前台立即复核。选择不写入本地存储。 |

**发布前核对**

- 只有服务端声明 `membership_policy` 时才显示会员入口及用户端等级。后台无写权限时只读。搜索与收藏的基础上限均为每页 100 条，0 级也可提高到 101～200 条。高等级自动继承低等级额度并标明来源，可继续提高。对应功能停用时保留既有配置，预览标明停用。
- 点「预览变更」核对各级有效额度和受影响的显式分配数。修改 0 级名称或额度会同时影响默认及到期用户，界面单独提醒。预览有效期 10 分钟，改动草稿后须重新预览。确认发布时按当前实例要求完成二次验证。历史版本可载入为草稿，保留当前用户分配，核对后按当前版本重新发布。
- 同一管理员切换后台侧栏时保留草稿、预览和待核对的原单，整页刷新或退出登录会清除这些内存状态。结果未确认时点「核对原结果」，沿用原请求。已显示发布版本但刷新失败时只需重新加载。已发布的策略与分配由服务端保存。
- 基础版服务端未声明会员能力时不请求等级。读取失败或停用会员扩展时按 50 条请求。超过 100 条的分页因额度变化、参数上限或依赖暂不可用被拒时，沿原查询和游标按 50 条重试一次。普通权限拒绝不重试，搜索与收藏仍受各自开关和消息可读范围限制。

[浏览器回归与数据库联调](../../../../测试/前端/Web/README.md#standard-edition-tests)已覆盖上述首批的定向场景。通话使用合成轨道，真实设备、跨网络通话及原生端扩展另验。

<span id="admin-workbench">**管理工作台**</span>

管理员从 `/admin/` 进入工作台。在侧栏底部、账号头像上方收起或展开菜单，窄屏从顶部操作。快捷入口按当前权限展示。输入栏目名称、服务名或职责可同时筛选快捷入口和服务卡，例如输入「媒体」定位文件服务。选择「告警」只看异常角色。切换栏目保留原有深链接。

点「注册人数」卡片的任意位置，或聚焦后按回车，打开[注册用户表](./Src/AdminRegistrations.tsx)（`/admin/#admin-section-workbench/registered`）。按注册时间从新到旧列出昵称、用户名、用户 ID、注册时间和在线状态，每页 20 人。在表内输入用户名（可带 `@`）或用户 ID，稍停或按回车即可跨页查找。清除搜索恢复首屏，点「刷新」更新当前页。点左上方「工作台」或使用浏览器返回可继续此前的工作台筛选。表内查询仅在当前页面使用。[注册明细规则](../../../../需求/IM需求明细表.md/IM需求明细表.md#admin-registrations)

服务卡片随可用宽度自动换列。鼠标移入时当前卡片放大 5%，移出复原。开启减少动态效果时只显示阴影。触屏可直接滚动查看全部服务。

环图内是注册人数，图例列出在线、离线人数和占比。前台每 5 秒检查十个角色，也可点「刷新」。橙色表示超载，红色表示故障。标签页重新可见时立即查询。失联、结果过期或不完整时显示「未知」，人数不可用时隐藏环图。搜索、菜单收放和监控数据不写入本地存储。[统计与探针规则](../../后端/Go/接口契约/README.md#service-monitor) · [实测记录](../../../../.项目相关报告/资产盘点/README.md#admin-workbench)

进入 `/admin/` 时，确认未登录后自动打开一次登录框，由管理员手动提交。关闭后可从侧栏重新打开。已有会话、正式环境首次设置和连接失败时不自动弹出。

部署后的 `/admin/` 顶部 JobsIM 字标与图标垂直居中，默认字号为 24px。可用管理员身份打开「开屏图片」，预览并发布 JPEG 或 PNG（最多 3 MiB），也可确认撤下当前图。iOS 在完整下载并校验后于下次冷启动显示新图。

同一部署机使用浏览器直接打开本机局域网或回环 HTTPS 后台，证书已受信任且实例处于调试模式时，登录弹窗会填入受管调试账密。也可从部署终端的「后端管理页面」使用一次性预填。调试部署的 Web 管理员在浏览器会话内保持登录。主动退出、浏览器清除会话 Cookie、权限撤销、安全或恢复代际变化，以及切换到正式模式仍使其会话失效。调试后台重新登录时，如果实例明确拒绝已失效的旧会话标识，表单自动补试一次，并保留原认证请求的核对记录。

后台「功能开关」从实例读取当前状态。点开项目后可同时看到当前与提交后的状态。保存成功后列表更新。网络中断时界面核对原请求，保留结果待确认的操作。

[三个官网](../../../../官网/README.md#self-hosted-sites)随 Web 构建发布到 `/website/`、`/website/JobsIMKits/` 和 `/website/JobsMobileDB/`。Web 锁文件包含构建数据库图示用的 Three.js 0.180.0。旧 Web 缓存缺少它时可复用 JobsMobileDB 官网同版本依赖。修改地球场景后，先按[官网构建说明](../../../../官网/README.md#deployment)重建场景脚本，再构建 Web。官网、客户端和后台共用[纸飞机图标](./Public/Logo.svg)。

部署后的 Web 客户端可从「设置 → 连接与帮助 → 常见问题」在新标签页打开当前实例的 `/website/#faq`。官网问答无需登录。 [详细 FAQ](../../../../需求/FAQ.md/FAQ.md) · [项目官网说明](../../../../官网/README.md)

管理员可在 `/admin/#admin-section-website-contact` 打开「官网咨询」，从独立咨询列表查看访客消息、下载附件及回复。该入口需要当前实例启用官网咨询与有效管理员身份，回复另受后台写权限约束。会话列表与当前会话各有「刷新」按钮，浏览器页面可见时也会同步最新列表和已打开咨询。桌面回复区位于会话面板底部，长消息历史可独立滚动。窄屏可通过页面滚动使用回复、附件和发送操作。正文限 2000 个 Unicode 字符。回复失败后保留草稿，原文重试沿用原请求标识。草稿仅保存在当前后台模块的内存中。 [需求](../../../../需求/IM需求明细表.md/IM需求明细表.md#website-contact-kits) · [浏览器验收入口](../../../../测试/前端/Web/browser.cjs/README.md)

### 1.1、<span id="web-host-chat">宿主聊天组件</span>

老师使用宿主后台代注册的用户名和初始密码在 JobsIM 用户端登录。首次验证后，登录框会锁定用户名，要求两次输入新密码。选择「修改密码」后才建立会话。新密码需 15～128 个字符，与初始密码不同。关闭登录框后可重新开始，尚未完成改密时无法通过宿主验密。账号由宿主绑定，昵称仍可单独编辑。[代注册契约](../../后端/Go/接口契约/README.md#host-teacher)

JobsIM 独立 Web 构建将 [JobsIMKits 源码](../../../项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js)发布为 `/JobsIMHostChat.js`。宿主可把组件包拷入自己的工程，通过可信同源入口加载脚本。组件将浮动按钮和聊天面板置于 Shadow DOM，使用宿主提供的传输函数。宿主 CSP 需要允许该脚本、组件内联样式和私有图片预览使用的 `blob:`。默认文案为简体中文。 [组件包说明](../../../项目依赖/JobsIMKits/README.md)

`JobsIMHostChat.mount(root, {label, openingMode, beforeOpen, resolveTarget, onNavigate, onImageSent, renderActions})` 返回 `open()`、`close()`、`dispose()`。省略 `openingMode` 时按 `same-page` 在当前页面右下角打开小窗，浮钮可拖动。宿主可通过同步的 `beforeOpen()` 返回 `false`，先引导用户登录。指定 `new-page` 后，组件把目标交给 `onNavigate(target)`，由宿主导航。新页可用 `JobsIMHostChat.mountPanel(root, options)` 挂载完整面板，返回 `dispose()`。

`resolveTarget({signal})` 提供 `conversationId`、可选 `title` 和四个异步传输函数。`listMessages({signal})` 返回按时间排序的 `{id, own, senderName?, text?, image?, createdAt?}` 数组。`sendText({text, clientId, signal})` 和 `sendImage({file, text, clientId, signal})` 返回已提交的 `{id}`，重试沿用原 `clientId`。图片和说明同时提交，历史中同一条记录含 `image: true` 和 `text`。图片接近可见区域时组件自动调用 `loadImage({messageId, signal})` 获取授权图片 `Blob`。宿主应在认证、权限或上下文变化时结束原组件，传输函数按 `signal` 取消请求并对已知的认证或权限失败保留 HTTP 状态。

`onImageSent({conversationId, messageId})` 在真实发送响应后触发。宿主可用 `renderActions(container, {conversationId})` 挂载业务区并返回清理函数。业务区通过命名插槽呈现，用宿主样式渲染。关闭、卸载和切换上下文时结束旧业务区及载入任务，释放图片 URL。聊天及图片回执由 JobsIM 负责，业务动作通过宿主服务处理。 [接口与配置](../../后端/Go/接口契约/README.md#host-chat-implementation)


私聊输入区的「视频通话」和「语音通话」按钮打开 [**WebRTC**](https://www.w3.org/TR/webrtc/) 通话面板。来电在 Web 前台显示，接听前仅展示邀请信息。语音只申请麦克风且可静音，视频另可开关摄像头，页面结束通话时释放设备。两种通话均使用当前实例的 HTTPS 信令。 [单机 ICE／TURN 配置](../../后端/Go/README.md#run)

原生聊天使用实例构建中的 `/rtc-call/?conversationId=<id>&locale=<语言>`，已声明 `audio: true` 的桥接可用 `mode=audio` 打开语音，省略模式时按视频处理。来电页面可加 `incoming=1`。新版 iOS 桥接声明 `fullscreen: true` 后启用全屏界面。去电自动拨号，来电需明确接听，结束时通知原生关闭。旧桥接、浏览器和 CLI 保留原有操作。该页面把通话信令交给 `window.JobsIMCallBridge.request(path, method, body?)`，关闭时调用 `close()`。iOS 以当前可信实例加载。Android 和 HarmonyOS 通过固定的原生组件域呈现页面及所需静态资源，客户端沿已登记的 CA 发起 HTTPS 获取。原生端持有认证会话，桥接只向获权通话页面开放当次会话范围内的操作。 [双端联调入口](../../../../测试/前端/Web/video-call.cjs/README.md)

iOS 原生全屏通话用独立播放器播放远端音频。两个画面都只挂视频轨道，[小窗拖动与换位](./Src/CallVideoGestures.tsx)不重新采集或重建连接。声明 `backgroundAudio: true` 的 iOS 桥通过 `callState(status)` 接收状态变更。已接通的语音进入后台后由原生发送心跳，返回时网页重新核对状态并恢复播放。

已接通通话遇到对端进程退出时，网页观察 ICE 与连接状态。持续断连 4.5 秒后发送挂断并结束页面，期间恢复则取消计时。此宽限期从浏览器首次报告断连时开始。已进入后台的原生语音由 iOS 继续管理。聊天中同一次通话只有一条记录，结束后更新结果，隐藏普通文字的编辑操作和标记。

仅 iOS 模拟器声明 `simulatorCapture: true`，由[采集桥](./Src/SimulatorCapture.ts)向 Mac 请求实时输入。收到首批 24 kHz 单声道音频和视频所需的首张画面后才发起或接听。断流、权限失败或页面关闭时停止采集，不回退到模拟设备。真机和普通浏览器仍由系统提供媒体轨道。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">1.2、隔离数据库验证</span><!-- jobs-toc:heading-end -->

[**npm**](https://www.npmjs.com/) 从[本地包](../../../项目依赖/JobsMobileDB/代码/项目代码/Packages/Web/README.md)解析依赖。执行 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1 npm run build:mobile-db` 后运行[回归](../../../../测试/前端/Web/mobile-db.cjs)。该模式仅向 `Build/MobileDB` 输出[验证入口](./Src/MobileDBProbe.ts)，普通构建不包含该入口和数据库文件。验证只写入独立的 `jobsim-probe.db`，显式关闭再读。原聊天存储不变。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">二、准备与运行 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

需要 Node.js 22.12 以上和 npm；包版本由 `package-lock.json` 锁定。

```sh
./Scripts/准备环境.command/准备环境.command --check
./Scripts/准备环境.command/准备环境.command
JOBS_IM_FRONTEND_BUILD_RECEIPT="/path/to/frontend-build.json" npm run build
```

准备脚本将依赖写入用户缓存，通过工程内的 `node_modules` 链接引用。缓存根目录可用 `JOBSIM_WEB_CACHE` 指定；不会升级全局 Node/npm。启动器从自身路径解析工程，直接执行 npm 时需在本目录运行。

<span id="local-https"></span>开发地址为 `https://127.0.0.1:5178`，预览默认使用 `https://127.0.0.1:4173`。设置 `JOBS_IM_DEPLOY_STATE` 后，入口复用实例 `TLS/server.crt` 和 `TLS/server.key`。独立开发可用 `JOBSIM_DEV_TLS_CERT` 和 `JOBSIM_DEV_TLS_KEY` 指定覆盖 `127.0.0.1` 的证书和私钥。首次打开页面前，请核对并信任公开 CA。 [本地浏览器信任](../../../../部署/README.md#local-browser-trust)

`/api` 代理仅使用 HTTPS，默认请求 `https://127.0.0.1:8443`。使用原生部署时，在 `JOBSIM_API` 填入终端显示的实际 HTTPS 地址。代理默认使用指定部署实例的公开 CA，可通过 `JOBSIM_CA_FILE` 指定其他受控 CA。证书和主机名始终校验。

```sh
export JOBS_IM_DEPLOY_STATE="/终端显示的实例目录"
export JOBSIM_API="https://终端显示的主机和端口"
npm run dev
# 构建完成后也可使用 npm run preview
```

生产构建输出 `Dist/`。部署时在健康检查通过后将本轮 `frontend-build.json` 经 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 传入 Vite。产物仅记录 `mode`、带明确端口的 HTTPS `url` 和 `deploymentId`。Go 网关的 `--web-dir` 指向该目录进行同源部署。无有效收据时，正常构建在编译前停止。独立开发与隔离测试可显式使用 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1`。 [部署入口](../../../../部署/README.md)

侧栏「连接服务器」优先填入当前页面的 HTTPS 源。提交时按 HTTPS 源处理，重试当前站点或打开目标站点。按站点保存通过 HTTPS 实例检查的近期地址，点选只回填草稿。浏览器 API、会话和历史均沿用当前页面的来源。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">三、数据与故障处理 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

打开网页时先检查当前服务器与登录会话。已有会话按服务端授权恢复，未登录显示登录和连接服务器入口。已登录后连接中断时，页面保留该账户的本地草稿和待发送队列，重新连接后继续按原账号、会话与消息标识对账。浏览器测试通过测试目录中的独立接口夹具提供测试会话。

真实消息先将稳定 `clientMsgId`、原 body／准入、草稿和 Outbox 写入 IndexedDB 严格持久事务，完成后才发送；网络未知保留原意图，先只读查原结果，不生成新 ID 或自动重发。缓存按服务器 origin、deploymentId、用户、personal、restoreEpoch 和服务器 deviceId 隔离。上游 AT／RT 留在 BFF，浏览器仅持有 HttpOnly／Secure Cookie；CSRF、密码和OTP本人凭据仅在内存，浏览器不保存密码、OTP或刷新凭据。需要恢复的状态动作保留独立原请求／原准入；它们不混入普通消息视图、导出或认证凭据。

普通API等待已有刷新、或因access过期完成刷新后，继续核对本次原认证快照；同family的generation轮换可继续，期间换登录则以`AUTH_REQUEST_ABORTED`停止。旧业务body不能重新绑定后继family发送；合法冷启动公开上下文学习仍由既有门禁限定。[本轮原身份围栏证据](../../../../.项目相关报告/测试/前端/Web/20261117-原身份等待围栏/README.md)保留有效修前反例、修后测试输入与私有构建。

服务端恢复数据改变 `restoreEpoch` 后，旧消息队列被冻结；旧缓存单独归档，历史重新拉取，不把旧操作变成新消息。页面关闭会提示尚存草稿／Outbox。浏览器存储能力和配额仍受系统限制，不能据此宣称达到强保护等级。

API 普通超时默认5秒，可在构建／开发时用 `VITE_API_TIMEOUT_MS` 配置为500～30000毫秒；启动探测3秒，普通附件请求120秒。普通附件上限64 MiB，图片另受服务端20 MiB限制。聊天相册视频使用专用分片接口，每片最多2 MiB。Logo、图标、字体随包提供；自托管头像和图片异步加载，未就绪或失败保留本地Logo。每个动态列表提供完整空态及重新加载入口。

未读按新消息ID去重，编辑／反应不重复计数。有 `sync_self_state` 时只提交聚焦前台、无模态且通过真实命中检测的可见气泡ID，绑定原成员代际；不把打开会话或滚到底当全部已读。本人连续读点与稀疏观察由服务端合并，精确未读来自实时GET，失败显示 `~N` 本机估算；手动未读是独立标记。尚无S2的原S1仍使用本机阅读显示规则。通知默认不展示正文，个人静音停止相应本机通知，浏览器不支持通知也不阻断入库；不宣称外部推送或对方公开已读。

群成员移除／退出固定使用原看到的membershipGeneration；退出后该会话旧待发队列在严格事务中冻结，重新入群不自动恢复。群改名结果未知先刷新权威状态；转让及新治理动作使用原nonce／所见版本／actor与target代际，只查原结果，明确重试不换原body，真实转让不走ownerId PATCH。举报先保存原操作ID与理由，再提交；刷新或丢响应后沿原ID核对，不额外持久化被举报消息的原文预览。

头像先持久化原文件、操作ID、资料版本与恢复代次，再上传；未知结果沿原操作核对。历史头像操作返回 `current=false` 时仍重新读取当前资料，不能用旧结果回滚头像。独立后台 `/admin/` 采用左侧目录和右侧内容区，窄屏将目录放到内容上方。未登录时入口卡只显示「登录」。菜单保留各栏目图标，通过背景和右侧箭头标出选中项。以服务端部署模式为准，正式上线的管理员登录与后台治理写操作使用验证器，调试模式使用账号和密码登录。功能修改保留同一请求与授权对账。恢复后的 `contentUnavailable` 消息显示占位，不开放正文或附件动作。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">四、视觉、依赖与验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

页面采用安静的绿色会话工作区，桌面分栏，窄屏进入单个会话；保留键盘焦点、对话框焦点约束、输入法确认键、减少动效偏好与图片尺寸。素材来源与许可见[资源出处](./Public/资源出处.md)。

浏览器和真实 HTTPS 联调脚本位于[独立测试目录](../../../../测试/前端/Web/README.md)。构建通过不等于完整需求验收；未启用的第三方能力及强保护能力按服务端能力开关处理。

启动检查等待身份生命周期锁时，身份切换取消沿既有错误处理收束，不产生未处理的拒绝或提交旧身份结果；其他失败仍显示原错误提示。附件事务在请求已中止后保留原存储失败，二次中止不覆盖原配额错误。当前源码的页面异常门禁及构建见[回归证据](../../../../.项目相关报告/测试/回归/20261118-全项目回归/Web鸿蒙/summary.json)，真实HTTPS与麦克风验收仍单列。

源码的类型检查、协议反例、认证／同步／本人状态／独立草稿恢复／正式导出浏览器回归与独立生产构建见[前序回归报告](../../../../.项目相关报告/测试/回归/20261116-全项目回归/Web-CLI.md)。本人主动改密已接下节独立入口及[新源码证据](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Web改密.md)；注入HTTP与真实HTTPS分别记录，登录／恢复表单不替代主动改密。

联系人详情按本人关系只读响应显示删除好友、拉黑／解黑和明确重开入站申请；不从对方资料推断私人策略。申请／重开先严格保存原ID，刷新后沿原ID核对；删除／拉黑前冻结此会话旧队列，不因重新加友重放。新消息保存原 `sendAdmission`，重试先实时核对实例能力且不替换原资格；旧资格被拒绝后持久冻结，无快照旧意图仅可对支持此合同的服务查原结果。

搜索与本人收藏使用服务端签名游标分页，明确提供加载更多、完整空态和重新加载；收藏不再借空搜索查询。打开结果前分别重新鉴权会话与原消息，支持前100会话之外的合法来源，撤回结果只显示当前占位。

结构化提及由用户明确勾选成员，名单与原消息事务一起持久化；普通@文字不产生提及。已显示的未读提及每轮最多20条轮转重验当前权威投影，block后不依赖新消息事件清旧提醒，编辑不会重复加数。群公告引用本群来源的contentVersion，个人收藏／反应／置顶不使公告失效；内容变更／失权／到期后不展示旧预览。公告原操作先严格落盘，未知结果先查原操作，已成结果不重复发布，旧结果也不回滚当前公告。

普通转发先重新核源contentVersion，变化后由用户重新选择；原proof、目标sendAdmission、ID及epoch严格事务入队，不复制正文／附件ID／回复／提及。已提交丢响应先纯查确认；未到达时只由明确重试在404后沿同ID／body再投。已缓存转发按批精确GET重新投影，源失效／依赖未知清正文与URL，离线不回退旧投影。媒体只使用当前转发消息的固定同源附件路径。[限定证据](../../../../测试/前端/Web/forward.cjs/README.md)区分真实API和测试静态文件供给。

## 五、<span id="web-authoritative-sync">快照与连续增量</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

服务端明确启用 `authoritative_sync` 后，客户端先严格保存物理存储实例 UUID 和原登记请求，绑定本人、部署、personal、恢复代际及服务器 device。完整快照逐页验证原始 reference／body envelope 的 SHA-256、对象版本及完整清单，再验证最终权限，取得首次连续增量后才原子安装正文投影与游标。页缺失、摘要错误、存储异常、迟到身份、权限变化或新恢复代际均不能提交半份快照。网络未知保持原快照请求，明确过期或失效后另取新切面，旧暂存保留。

初次校验期间显示重新加载入口，暂停正式消息发送。原 Outbox 与草稿保留；旧页面保存只能合并草稿，不能回滚新投影。未知或缺项不当作删除，先把原合法普通正文留在不供云视图展示的隔离持有者；明确 global 同事务清理当前／隔离／旧设备视图的正文和媒体侧信。global 是终态，不能被晚到的原文或更高版本“复活”。转发投影正文不进普通持久缓存，展示前重新精确鉴权，未验证项可逐条重新加载。

同步消息只有本人／原 ID 还不足以销队列：必须携原完整 body 向只读 `message-results` 查得 200，并在提交事务中再次核对本人、会话路由及仍未改变的原意图，才能移除对应队列；查无结果、冲突或未知不转成创建消息 POST。清空消息库后不能凭旧 Cookie 继承原存储登记，须重新证明身份。已有登记／暂存／游标责任时，服务端关闭同步能力也不会绕回旧历史轮询。

完整业务消息DTO中的global同样立即生效，先核原消息／会话路由、原写入client ID及本人归属，再清持久持有者和当前引用预览；不等待下一轮同步。迟到forward和私有附件不能越过新事实代际，媒体完成前重读共享ledger。IDB写失败时先清当前RAM并限制云视图，原事实保留在本轮内存待重试，不冒充持久成功；崩溃／断电故障边界另验。辅助原请求查单503／超时只产生零proof，保留原队列，不阻挡已验证global提交。

没有同步责任、且服务端未启用本能力的已有开发环境继续使用原历史接口；这不等于完整同步验收。S1 coverage 不包含本人状态；实际启用S2后按下一节处理。附件原件、qualified ACK与after_receipt分别按其独立合同验收，不以同步游标代替收讫。正式导出与普通迁移见后续独立章节；协议／存储／投影测试与真实 HTTPS 的范围分别见[测试入口](../../../../测试/前端/Web/README.md)。

## 六、<span id="web-self-state">本人状态与文本云草稿</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

服务端实际支持 `sync_self_state` 时自动选择schema2，旧控制、原envelope和stage归档，同一物理UUID登记新stream；本地数据库版本不变，原消息Outbox不重写。本人metadata与游标同严格事务提交，owner revision与对象version分开；偏好、会话视图、本人read／observation和draft分别保存，不把精确实时计数混入快照cut。

| 入口 | 行为与默认值 | 持久化／边界 |
| --- | --- | --- |
| 侧栏筛选 | 默认收件箱不列归档／隐藏；全部、归档、隐藏可找回；原pinnedRank排序 | 归档／隐藏不删除消息或授回云权限，筛选为本页状态 |
| 会话详情“我的同步状态” | 置顶、一天静音、归档、隐藏、手动未读；无记录为服务端v0默认 | PATCH核用户所见version；手动未读另核自身generation，正常阅读不清标记 |
| 设置字号 | 小／标准／大；本机默认标准，S2使用本人的当前服务端偏好 | 语言与主题仍为本机设置，不宣称已跨端同步 |
| 云草稿 | 明确保存当前独立文本及可选回复引用；单份不超过16KiB，不上传附件队列 | 先核所见云version，变化先刷新；回复精确GET核原contentVersion与dr1，不持久quote正文 |
| 采纳／清空／复制 | 云草稿不自动覆盖本机输入；采纳非空独立文本同时退出旧编辑／回复并清@；清云草稿仍保留当前本机输入 | namespace、文本、编辑／回复／提及快照CAS；不自动发送或修改原Outbox |
| 原操作恢复 | 完整原body／method／nonce先落私有意图，结果未知先纯查；明确重试仍保原proof、CAS和epoch | `prepared`待确认，`retired`停止原发布并允许精确GET恢复独立文字；旧成功`current=false`不回滚现值 |
| 设置→独立草稿恢复 | 从本人私有draft metadata的非当前／只读会话和本库pending／prepared／retired原draft操作发现候选；默认仅标识，不预览旧正文 | 点选精确GET后只显示当前获准ownedText及GET.recovery；不伪造Conversation、不授回云历史，不把原操作ownedText当当前值 |

元数据位于独立 `sync-personal|namespace`，原动作在 `self-state-operations|namespace`；普通Space、消息导出与认证库不携带这些恢复资格。原操作跨正常同步guard轮换可继续核原事实，切换family／设备／epoch不能补绑；能力撤回停止写，不降级借旧协议。前台观察使用真实气泡hit-test且排除模态，读点按原成员期核验；当前Web仍为transport-only，不向后端声明native断电耐久资格。

具体代码：[协议](./Src/SelfStateProtocol.ts)、[原操作服务](./Src/SelfStateActions.ts)、[面板](./Src/SelfStatePanel.tsx)、[事务](./Src/SyncStore.ts)、[主流程](./Src/App.tsx)。验证范围与原始失败见[当前本人状态报告](../../../../.项目相关报告/测试/前端/Web/20261116-S2本人状态/README.md)，不把代码存在或局部通过写成全部I完成。

恢复入口由[SelfDraftRecovery](./Src/SelfDraftRecovery.tsx)实现。复制前重取并比对所见版本／独立文字／恢复operation；清空要明确确认，再将所见version交原服务CAS。本页只核对原单时固定`resume(false)`，404／未知不顺手PUT／DELETE或替换旧proof。没有自动采纳、切到另一个会话或发送动作；本机其它输入及正式Outbox不变。family／namespace切换、页面销毁与迟到请求都有原上下文及mount代际检查，排队动作不借新账号继续。

原channel仍pending／prepared且结果未知时，既有服务会阻止新的清空操作；保留原意图并提供只读核对／重载，不擅自退休或重投旧写。十语、白天／黑夜／跟随系统沿用当前主题；完整空态、重载及选择态可见。私有metadata／原操作继续用既有IndexedDB键，不新增库／迁移；当前GET只在组件RAM，不把来源引用或quote复制进恢复展示。

本轮[10组独立恢复浏览器证据与私有生产构建](../../../../.项目相关报告/测试/前端/Web/20261116-独立草稿恢复/README.md)使用真实Chrome／React／IndexedDB／Web Locks，HTTP函数及剪贴板接收端为显式注入，全部`/api`网络阻断；未连接E2或其它后端。新包`index-D_uZ6muW.js`不追认旧D5包11真实HTTPS／26本地结果；实际服务加载切换及离群文字真接口待owner独立窗口。

## 七、<span id="web-personal-export">正式本人导出入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置页新增本人导出面板。新建前核当前实例与恢复代际及 `chat_export`，完整 `{requestId,restoreEpoch}` 原请求和摘要先写入严格 IndexedDB 事务；创建结果未知只查 `data-export-results`，仅用户明确重试且查无原结果时沿同一原 body 提交。任务记录只含原请求／摘要、时间、任务ID和独立取消原单，不保存聊天正文、制品字节、下载票或密钥。列表明确是此浏览器记录，清站点数据不会代替服务端取消。

任务状态逐次取当前本人结果，刷新未知立即收起旧下载入口；新建与下载在能力撤回后停止，已有任务仍能核对或按原取消请求收尾。family／namespace／epoch、挂载代际、请求次序、严格事务和实际Web Locks共同限制迟到结果及排队动作，不借新账户继续。

任务时间优先使用所选语言的浏览器Intl格式；浏览器没有该语言数据时使用本地时区的`YYYY-MM-DD HH:mm`，不自动显示宿主语言。日期回退的失败反例与修复后19组组件验证见[当前回归](../../../../.项目相关报告/测试/回归/20261116-全项目回归/Web-CLI.md)。

下载每次重取当前ready状态及RAM短票，经统一BFF `apiFile` 携family与下载票header取得Blob；上游AT／RT仍不进入JS，票不进URL、DOM或持久库。只接受ZIP MIME、安全服务端文件名和有界完整ZIP目录，截断、超限或未知不触发下载。对象URL在交付后及组件销毁时回收；“交给浏览器”不宣称已落设备磁盘。已保存ZIP无法由后续服务器取消远程删除。

本轮代码与边界见[独立入口](../../../../测试/前端/Web/data-export.cjs/README.md)及[中央报告](../../../../.项目相关报告/测试/前端/Web/20261116-正式本人导出/README.md)。资源恢复后，锁定TypeScript7检查、18组实际Chrome注入及独立生产包`index-D15iqubR.js`构建通过，三张实际截图已检查；HTTP与保存端为显式注入，不证明真实HTTPS／用户磁盘落盘。未将后端2b58或旧S2／恢复包证据外推为本包完整交付。

## 八、<span id="web-password-change">本人主动改密与原请求恢复</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置页“修改本人密码”使用[后端2.3协议](../../后端/Go/接口契约/README.md#own-password-change)。新建需当前已登录本人、原family／device／恢复代际及实时`own_password_change`；输入当前密码、新密码及再次确认，管理员提供验证器OTP，并明确确认全部设备需重新登录。可以显示／隐藏密码；提交、换原请求、换family或组件销毁时清空表单。新密码按NFC的15～128码点／最多512字节校验，不trim显著空格，不以恢复码代替本人当前密码。

| 入口 | 默认／持久化 | 生命周期与未知结果 |
| --- | --- | --- |
| 修改密码 | 默认不发起；原nonce／用户名／本人／family／device／epoch／namespace与状态先严格IDB提交 | 新建先匿名查原结果，明确未见才以原family＋CSRF首写；不自动refresh，不把后来登录的凭据用于旧原单 |
| 本浏览器原请求／重新加载 | 使用既有JobsIM v1／spaces的独立`password-changes\|origin\|deployment`键；输入本人用户名查本地非秘密记录 | 不持久密码对、OTP、原密码请求body或无钥摘要；不自动联网查单、重投或换nonce；清站点数据会丢失本机恢复入口 |
| 只核对原结果 | 本人重新输入原规范化密码对；固定原nonce／用户／device／epoch | 专用transport始终`credentials:omit`，无family／CSRF／OTP；未知404只保原责任，不创建改密 |
| 明确重试原请求 | 重新输入原证明并确认；先纯查原单 | 已prepared可匿名续原责任；未见原单只允许原family／本人／设备仍相同且cap可用的明确授权。另一个当前family不得发布旧原意图 |
| 结果与重新登录 | `pending`／`changed`／`retired`／未知分列，所有代际保留字符串 | unknown原责任阻止该family普通API及冷BFF自动学习；成功仅停止原family并退休原namespace，转新登录，不自动代登录。历史结果不清后继Cookie／身份／namespace |

十语与三主题沿用现有设置和语义色；原请求列表有完整空态、重载和更多入口。纯结果查询和历史续尾无Cookie，即使收到Set-Cookie也不影响后来登录；首次有凭据的改密与现有登录／刷新共用生命周期及刷新WebLocks。原AT／RT仍只在BFF服务端。

本地真实浏览器反例、表单截图、精确输入和构建边界见[闭环报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Web改密.md)；未把注入服务或私有构建当作已更新实际运行服务、真实TOTP／journal或用户账户验收。

## 九、<span id="web-account-deletion">本人注销与无普通会话的数据权利入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置页可申请注销；登录／注册／恢复弹窗也可打开“注销本人账号”，无普通会话仍能核对、查询和在服务端冷静期内取消既有申请。新建必须当前本人原family／device／恢复代际、当前密码及明确确认，管理员另需OTP。接受或结果未知后停用原family，成功取消仍需重新登录，不恢复旧会话。

| 入口 | 默认／持久化 | 生命周期与未知结果 |
| --- | --- | --- |
| 申请注销 | 默认不提交；严格IDB保存原nonce、本人／用户名、family、device、epoch、namespace及尝试状态 | 先匿名只查原结果；新建才携原family与CSRF，不自动refresh。明确404不自动创建；原family之外不能首次授权旧请求 |
| 本浏览器记录／重新加载 | `account-deletions\|origin\|deployment`，复用现有JobsIM v1／spaces；仅非秘密元数据 | 原申请、注销ID／所见版本、服务端截止和原取消nonce分列；密码／恢复码／OTP／proof／原证明body及无钥hash不落盘 |
| 只核对原申请／明确重试 | 重新输入当时原密码，原请求／device／epoch固定 | 只查匿名`deletion-results`，404零写；已prepared可匿名续原责任，首次未见仍只允许原family。额外依赖403保unknown，不能据状态码解除冷family门禁 |
| 验明本人并查询 | 当前密码或一枚恢复码，管理员密码需新OTP；也可登记已有注销ID与所见版本 | 匿名获取query-only RAM证明，再查当前原单。恢复码会消费；query证明可据服务端当前版本恢复取消未知，界面不自动重基取消写 |
| 取消注销 | 明确确认，原取消nonce先持久化，使用当前精确版本的cancel-only证明 | 结果未知先核对；无既成取消且服务端仍requested时，用户可沿原nonce明确再试，不换新取消ID。取消后仍需新登录 |

历史查询与续尾始终`credentials:omit`，无普通family／CSRF，不让迟到响应清后继Cookie。新建共用生命周期／refresh WebLocks；普通API和冷BFF context学习会检查持久注销责任。表单提交、切换记录／凭据类型／family及销毁时清空凭据；十语、白天／黑夜／跟随系统继承当前设置，列表有完整空态、重载和更多入口。

完成注销后，当前密码／MFA／恢复码已删除，不能再据注销ID与旧密码新签证明。已有原创建完整上下文与原密码可继续只查该原单；之前签出的query证明在其短期有效期内仍可观察终态。跨浏览器仅持注销ID／旧密码不能冒充已完成后的本人恢复资格。代码与23组真实浏览器、改密22／导出19／认证16／App8回归和独立构建见[实现报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Web注销.md)；真实HTTPS与真实账号注销另验。

## 十、<span id="web-group-governance">群治理、邀请与入群原责任</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

群详情增加全员禁言、普通成员慢速、容量、目标成员禁言／解除、管理员任免、原资格转让和解散；只在服务端所见role和state允许时开放。`canRecover`仅在当前admin有独立operator grant且群owner_unavailable时显示恢复表单，OTP与step-up只RAM，不能靠普通账号恢复自动取得群主。成员、邀请、申请都支持更多页；审批主显当前公开姓名／账号，时间与申请态次级，已抹除者占位。

| 入口 | 默认／持久化 | 原请求与生命周期 |
| --- | --- | --- |
| 群设置／成员动作 | 默认取服务端快照；全员禁言关、慢速0、容量200来自服务端，用户不提交则不写 | 在用户确认前固定群version、actor MG／RG；选目标时复制其原MG／RG。确认后不默默重取或替换资格；角色ABA、退重入和版本改变拒旧 |
| 创建／撤销邀请及审批 | 原nonce和非秘密body先严格IDB提交；期限、次数、审批项显式 | 管理动作同样带原群与actor代际。撤销／审批按governance/operations原actor＋nonce只查，不把他人列表结果当自己的原事实 |
| 本浏览器原群操作 | 既有JobsIM v1／spaces内`group-operations\|origin\|deployment\|userId`，原family／device／epoch／namespace继续固定 | 原组404零POST；用户明确重试只沿原body。重新登录可核对旧actor事实，但不同family／device／epoch不能首次发布旧原单；失效原单不自动重基 |
| 复制邀请 | 明确点击才重新取当前邀请并复制标准`JobsIM-Invite-1:<base64 UTF8 JSON>` | token只RAM／用户剪贴板，不进原body、URL或本地记录；复制前已撤销／过期／用尽则拒绝 |
| 新会话→凭邀请码入群 | 输入同实例分享码，默认需明确确认；原入群责任只保存nonce与inviteId | 提交后清输入，未知先GET原结果；404不自动创建。冷启动明确重试需重新填同一码，不换nonce／invite，不保存token或hash |

服务端冻结邀请creator的成员、角色、安全及恢复四项代际；join／approve都重核，旧0未知邀请不升级，退出／降权再升／改密／封禁／注销再取消或恢复不会复活旧邀请。完整字段见[群协议](../../后端/Go/接口契约/群治理/README.md)。

十语与三主题继承当前设置，每个动态列表有完整空态和重载。群专项现有29组实际React／IndexedDB／WebLocks反例，包括两处共享transport等待期间的跨family拒绝与同family轮换，见[原身份围栏证据](../../../../.项目相关报告/测试/前端/Web/20261117-原身份等待围栏/README.md)。前序群业务及Go真实PG分轮证据仍见[群Web报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Web群治理.md)。浏览器HTTP、身份和剪贴板为明确夹具；实际后端当前包与真实账号联调另记录，不以旧包或本地断言代表全项目验收。

## 十一、<span id="web-personal-migration">普通聊天迁移</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置→普通聊天迁移提供此设备接收／发送、加密文件队列、本人原请求及本机历史。按[后端普通迁移合同](../../后端/Go/接口契约/普通迁移/README.md)请求实时能力，不以正式导出ZIP代替迁移包。源与目标需同实例、同本人、当前epoch下不同device及各自真实physical store；Web始终transport_only，不继承原收讫资格、不恢复发送队列、不自动删除源数据。

目标用当前密码／管理员OTP生成配对码，源选择1～256条已确认内容、最多64个原件，制作总JSON不超过128MiB的加密包。转发仅当前可证明文本／附件描述，不能借源对象别名复制原件；Web没有cloud_only合格收讫证明时明确拒绝。只保存原nonce、身份／family／device／store、所见消息ID／CV／模式及普通内容摘要；密码、OTP、配对proof和解密key仅RAM，不持久化秘密或其hash。

未知先查原结果，not_found零创建；明确重试才沿原选择、目标及nonce发送。新family／device／store可以查看本人的既有责任，不能首次发布旧意图。目标先核manifestEnvelope原字节SHA、capsule SHA、AES-GCM与完整对象描述，密文可隔离暂存，密钥通过独立HTTPS重新验密取得。最终5秒整批授权后，比较原认证／store／guard／membership与已见global，严格IDB事务一次发布独立历史；不改sync cursor、Outbox或qualification。较新本地历史不会被旧包覆盖。

global事实清除已导入正文／Blob及相应密文暂存；取消只退出未交付暂存，源和已导入历史保留。服务端installed_reported不证明浏览器实际磁盘耐久，界面区分本机提交与服务器报告未知。关闭入口、切换身份或进入后台销毁RAM证明和输入；十语、三主题、四类动态列表均有完整空态／重载／更多入口。断开连接时保留原数据，恢复连接和认证后可继续迁移。

迁移专项33组真实浏览器反例及后续共享输入下33组复验均通过，零未处理异常；原子abort首轮的二次abort异常及修后输入分别保留。转发历史仅持久零正文与普通textDigest，阅读时实时核当前投影；global订阅即时隐藏，已观测权限变化及定时纯GET重核会清除RAM旧投影。installed_reported仅查已有事实，不重复取key／capsule。当前收讫兼容增量的全站类型与私有构建已通过，其余业务结果仍按对应输入分列；真实HTTPS另验，独立双tab认证失败不据后续通过抹除。逐项结果见[普通迁移实现记录](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Web普通迁移.md)。

## 十二、<span id="web-audio-messages">语音录制与媒体播放续点</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

聊天输入区可显式“录制语音”，仅此时申请麦克风。使用浏览器原生MediaRecorder，按实际支持探测Opus WebM与MP4；默认至少1秒、最长5分钟、单条上限8 MiB。停止后先试听，明确发送才交附件原单队列；取消、麦克风中断、隐藏／离页、换会话／回复／编辑／身份或组件销毁都会停止活动track。等待许可时取消，迟到返回的stream也立即关闭。无安全上下文、录音API或支持格式时，解释限制并保留附件选择入口。

明确发送前试听只在RAM；确认后先用严格IDB事务保存原Blob、manifest、消息原body与身份，成功才清试听并上传，存储失败保留试听且零HTTP。恢复与取消入口见[附件原单队列](#web-durable-attachments)。服务端响应必须确认audio类型，客户端不靠文件名／MIME把视频伪装成语音。Opus WebM需包含真实轨道分类的新后端包，现有运行服务未由本轮替换。

音频／视频的倍速、播放续点和“已播放”是本机体验，不产生服务端已读、收讫或附件耐久资格。持久续点绑定本人完整namespace、原消息、contentVersion和实际媒体字节SHA；每次显式播放重新核消息权限与媒体路径，身份变化、撤回、失权或global停止旧播放并撤Blob URL。合法位置可在重挂载时恢复，不自动播放。转发媒体不保存持久续点；无有限时长的浏览器媒体不能保存可靠续点，会明确提示。

续点位于同一JobsIM v1／spaces的`playback-checkpoints|namespace`，最多256条，只存消息标识、版本／摘要、位置／时长、本机已播放标记和时间，不保存URL、正文、文件名或凭据。读写同事务核global与auth活动／冻结门禁；global在原严格事务内清理未挂载namespace和archive的相应项。晚到旧内容版本或不同摘要不得覆盖／删除新合法位置。十语和三主题继承当前设置，错误附明确重试。

初始音频候选的[22组纯规则、19组真实浏览器及构建证据](../../../../.项目相关报告/测试/前端/Web/20261117-Web基础音频/README.md)包含实际App演示录音入口、真实MediaRecorder合成音轨和严格IDB，没有使用真实麦克风或真实API；该冻包仍是16 MiB／上传前RAM候选，不能覆盖本节后续8 MiB及耐久队列源码。新候选的独立验证状态见[附件耐久发送报告](../../../../.项目相关报告/测试/前端/Web/20261117-附件耐久发送/README.md)，不以旧包标FE-028／FE-053／FE-069或基础版整体完成。

## 十三、<span id="web-receipt-context">逐存储收讫协商</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置→本机收讫资格读取精确当前registered physical store的`qualified-receipts-v1`合同。服务器七项运行保护、服务器观察到的本库资格、浏览器本端未验证的耐久状态分别显示；不从server ready或部署批准列表推断浏览器已可靠保存。旧同步仍为transport_only，默认cloud_history，cursor／Outbox不变，不提交正文／原件ACK或启用收讫后删除。

高级查询可保存原声明六字段并只核对storage-results，未知保留原nonce／body，404不创建、不换编号；严格兼容旧七字段／新版成对flag九字段原结果，历史快照不替换当前资格。单条消息只读本人原冻结目标、DG／manifest及累计事实，不推断全范围完成。关闭、后台或身份变化取消请求并清RAM；十语、三主题、空态／重载／分页沿现有设置。当前定向13组Chrome、TypeScript和私有构建通过；生产包原轮英文白天／藏文黑夜界面已核。实际输入、独立认证失败及未完成的浏览器等价耐久实证见[实现记录](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Web逐存储收讫.md)。

## 十四、<span id="web-durable-attachments">附件原单队列与本机停止待发</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

普通附件与录音确认共用输入区“附件待发原单”。先将原Blob、SHA-256、固定上传requestId／消息clientMsgId、原user／device／family／epoch／namespace、会话／准入／回复CV写入同库`attachment-sends|namespace`严格事务，再请求实时`stable-upload-v1`能力。每个本人scope最多32项、保留Blob总量64 MiB；语音单条8 MiB，配额或写失败不上传，不自动淘汰唯一原文件。不保存密码、OTP、AT／RT或CSRF。

移动浏览器的工具面板进入聊天时已准备好，按加号打开，时间线随输入栏调整。输入文字时保留表情并使用发送按钮。键盘回车可换行。个人资料顶部向下拉展开头像历史，继续下拉保持轮播位置，向上拉收起。联系人星标保存在当前本机账号范围内，可在本人上方展开和收起。[跨端盘点](../../../../.项目相关报告/资产盘点/README.md#jobsim-mobile-daily-parity-20261212)

相册视频没有应用级总大小或时长上限。选择后在当前聊天展示首帧、服务端已确认百分比和可暂停／继续的圆环。网页以原始文件的切片调用 `/api/media/video-uploads`，按同一上传编号和服务端字节偏移继续。浏览器本地只保留上传描述和 JPEG 首帧。断线重试耗尽、关闭或重载页面后，仍可在原聊天看到首帧和红色中断标记。服务端收齐文件后，消息沿用原 clientMsgId 入发送队列。已送达的消息从原附件权限下读取 JPEG，浏览器无法解码本地素材时，缩略图取决于接收端的编解码支持。

重新打开页面只列本机原单；用户可“只核对原结果”，不会创建上传或入Outbox。明确继续才沿同nonce、同manifest与同bytes重试；prepared只有原对象ID，committed完整校验后先持久收据，再与原Outbox同事务标enqueued，继续保留Blob。服务器验证接受原消息后精确释放原文件；未知、旧family或namespace退休均不借后来登录发送。当前同本人可导出旧文件或明确在本机停止原待发，不携新身份请求旧HTTP。无稳定上传能力时保留原单，不回退旧非幂等上传。

“停止本机待发并删除原文件”需明确确认；与原Outbox同严格事务精确核原namespace／本人／会话／clientMsgId／body，冻结原队列并清Blob，保留最小原责任。队列缺失或body已变先核对，不能误冻结另一条。最终创建消息POST与本机取消共用短WebLock；确认取消后禁止新的创建回调，已在途／已接受的服务器消息仍可能存在，可继续纯查，不把关闭面板当取消。

global在权威事实事务内按完整会话＋client映射清原件；坏holder保原文件并留下精确namespace／archive的清理待办，界面明确提示、可重载。独立`attachment-erasure|personal scope`只保user／conversation／client／server四个标识，任务GC后也拒同原责任复活；坏floor保留并设repair，prepare／更新／linked入队／最终发布均拒写。已验证completed的原注销同事务擦除此本人所有epoch／device内容，保注销收据与最小拒旧事实；导入的无原identity收据不能按用户名猜删。

前序附件冻结候选通过41项真实Chrome／严格IDB／WebLocks验证与三项有效修前反例；global6、Outbox10、认证16和音频19另轮通过，英文白天及藏文黑夜390px的5张原单截图已核。其后Cleanup／ReceiptContext两Src增量已有14纯规则、声明兼容13组与注销查询清理3项定点IDB、新类型及统一最终包；82产品输入、7个Public与11个产物对应已核，新JS为`index-B3U1AnNU.js`。源码／运行入口／私有成品与各自冻结证明见[独立报告](../../../../.项目相关报告/测试/前端/Web/20261117-附件耐久发送/README.md)，旧41／CCq包独立保留，未重跑或追认为新源全矩阵。未替换当前运行服务；真实HTTPS／账号／麦克风仍另验，不把strict事务等同系统断电耐久或qualified ACK。另轮双tab认证失败未归因，固定五次诊断专项未复现，原失败与全部尝试保留。

<a id="🔚" href="#前言">回到首页</a>
