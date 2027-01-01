# JobsIM · 标准版离线界面

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、试着发一条消息](#try)
- [二、页面与正式前端对照](#screens)
- [三、数据和维护范围](#limits)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：27（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

双击 [index.html](./index.html) 或 [全端预览.html](./全端预览.html) 就能看标准版。无需启动项目、安装依赖或注册账号。换电脑时复制整个 `.UI/` 目录，用浏览器打开。

**加密演示**　聊天页可以模拟缺少密钥，观察发送暂停、草稿保留和重新核对设备。搜索在本页的示例记录中进行。预览不连接账号或生成真实密钥。实际加密范围见[单聊和群聊](../README.md#e2ee)。

**手机已读回执**　在单聊或群聊详情打开「分享已读状态」，用另一端发一条消息。手机读到最新时，当前会话的未读数自动清零。对端消息先显示单勾，页面完成模拟确认后改为双勾，期间无需点重试。两类会话各自设置，默认关闭。

## 一、<span id="try">试着发一条消息</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. 右侧默认展示 Web 通话设备。先试试把摄像头切到 USB、打开弱网提示，再点左侧会话列表中的 Lin。窄屏用上方按钮切换设备。
2. 在手机输入文字并发送，查看 Alex 收到的消息。点「模拟断网」，再从另一端回复。恢复连接后查看刚才的待发消息。
3. 从顶栏切换页面，保留本页操作。右上角可切换十种语言、明暗或跟随系统。点重置或刷新，回到本页初始样例。

## 二、<span id="screens">页面与正式前端对照</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 本地页面 | 可操作内容 | 对应前端 |
| --- | --- | --- |
| [移动端](./移动端.html) | 直板、折叠、展开，私聊、群聊、附件与个人中心 | [iOS](../项目代码/大前端代码/移动端代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [Android](../项目代码/大前端代码/移动端代码/Android/app/src/main/java/com/jobs/im/MainActivity.kt) · [HarmonyOS](../项目代码/大前端代码/移动端代码/HarmonyOS/entry/src/main/ets/pages/Index.ets) |
| [电脑端](./电脑端.html) | 在 macOS 和 Windows 间切换，搜索会话、发送与回复 | [MacOS](../项目代码/大前端代码/PC／Web端代码/MacOS/Sources/Desktop/ConversationView.swift) · [WindowsOS](../项目代码/大前端代码/PC／Web端代码/WindowsOS/MainWindow.xaml) |
| [Web 端](./Web端.html) | 选择联系人或群聊，查看消息、调整账号设置 | [Web](../项目代码/大前端代码/PC／Web端代码/Web/Src/App.tsx) |
| [登录注册](./登录注册.html) | 手机和电脑分别登录，也可注册、找回密码 | [账号界面](../项目代码/大前端代码/移动端代码/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift) |
| [命令行](./命令行.html) | 输入 `help` 或 `history 42`，查看命令与会话历史 | [CLI](../项目代码/大前端代码/CLI端代码/cmd/jobsim/main.go) |
| [搜索与收藏](./搜索与收藏.html) | 搜索 `IM-198`，点结果定位到原文。默认每页 50 条，可选 100 或 150 条 | [消息查找](../项目代码/大前端代码/PC／Web端代码/Web/Src/MessageLookup.tsx) |
| [管理端](./管理端.html) | 查注册用户、看服务状态、处理举报、调整功能开关。从「设置 → 内部日志平台」进入[日志查询](./管理端.html#admin-section-support-logs)，自动查近 15 分钟。点「消息发送失败」后查故障汇总，展开记录看时间线与建议回复。可按 Lin 查用户、提交并解决工单，在「工单与告警」把阈值设为 1 后确认模拟告警 | [工作台](../项目代码/大前端代码/PC／Web端代码/Web/Src/AdminWorkspace.tsx) · [查询页](../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogs.tsx) · [离线数据](./Src/admin-api.ts) |
| [内部日志平台](./内部日志平台.html) | 模拟技术客服，仅有「消息与媒体」「登录与同步」两个授权视图。在前者点「消息发送失败」或「网络异常」，点击时间柱缩小范围。可看当前请求、建单、试用规则建议，不能按用户查或设置阈值。收藏与历史只留在本页，刷新恢复样例 | [客服演示](../.官网/Src/demo-discover.js) |
| [通话设备](./通话设备.html) | 切换麦克风、摄像头和扬声器，查看弱网提示 | [设备面板](../项目代码/大前端代码/PC／Web端代码/Web/Src/VideoCallDevices.tsx) |
| [免费会员](./管理端.html) | 进入功能开关，修改 2 级的搜索或收藏上限并确认。用同一页顶栏切回「搜索与收藏」，查看 Alex 的可选条数 | [管理](../项目代码/大前端代码/PC／Web端代码/Web/Src/AdminMembership.tsx) · [用户端](../项目代码/大前端代码/PC／Web端代码/Web/Src/LookupMembership.tsx) |

## 三、<span id="limits">数据和维护范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 移动端共用一套操作演示。桌面外观、命令行和通话均在浏览器中模拟。页面不执行系统命令，不连接业务服务。请使用虚拟资料。
- 搜索与收藏另备 200 条历史消息，其中 160 条已收藏，便于观察分页。双端即时消息只在聊天样例中流转。单独双击另一个文件会新开独立会话。
- 浏览器允许时，仅保存本期语言和主题偏好。消息、附件和管理操作只留在当前页。字体、图标与图片见[资源说明](./NOTICES.txt)。
- [原型源码](./Src/)复用[官网交互](../.官网/Src/demo.js)、本期 Web 的管理与搜索组件和[客户端文案](../.官网/demo-inputs.mjs)。改动任一侧按[项目规约](../AGENTS.md#offline-ui)同步各端，执行[重建与回归](../.测试/前端/离线预览/README.md)。真实设备和服务另行验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
