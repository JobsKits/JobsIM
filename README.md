# JobsIM

![Type Instant Messaging](https://img.shields.io/badge/type-Instant%20Messaging-475569) ![Deployment Self Hosted](https://img.shields.io/badge/deployment-Self%20Hosted-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、聊天、管理与集成](#product-capabilities)
- [二、分平台部署流程](#deployment)
- [三、模块与核心流程](#flows)
  - [3.1、前端架构](#frontend-architecture)
  - [3.2、后端架构](#backend-architecture)
- [四、依赖与运行条件](#toolchains)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：302（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[主站](https://jobskits.github.io/JobsIM/) · [基础版](https://jobskits.github.io/JobsIM/basic/) · [标准版](https://jobskits.github.io/JobsIM/standard/) · [发布工作流](https://github.com/JobsKits/JobsIM/blob/main/.github/workflows/jobsim-pages.yml)

推送 `标准版` 通过分发 CI 后，`main` 自动汇总两个版本最近通过验收的官网与配套组件站。

<span id="component-sites"></span>[iOS 组件官网目录](./项目代码/大前端代码/移动端代码/iOS/JobsByPods/README.md)列出 34 个 Swift 共享组件和本地数据库包的接入方式。只读文档与三维标志不改变聊天、通话或离线消息演示流程。[iOS 依赖清单](./项目代码/大前端代码/移动端代码/iOS/Podfile.deps)区分模板共享源码与本期自有组件。修改本地组件时以清单指向的源码为准。

<img src="./项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

JobsIM 是给个人与团队自托管的即时通讯软件。用自己的服务器收发消息、分享文件，并在不同设备接续会话。

- **单聊和群聊**　基础版和标准版都要求新消息使用[端到端加密](#e2ee)。缺少已授权设备或密钥校验失败时停止发送。各客户端仍在分项验证，详见[覆盖范围](./.项目相关报告/资产盘点/README.md#e2ee-current)。

- **离线看界面**　双击 [.UI/index.html](./.UI/index.html)，无需启动客户端或服务端。可在同一页操作手机与电脑、发送消息、模拟断网，或切换到管理端、搜索、CLI 与内部日志。标准版可切换通话设备、模拟弱网，并在管理端调整免费会员的搜索与收藏上限。已在 Chrome 断网验证本期 11 个本地入口。使用样例数据，详见[页面与前端对照](./.UI/README.md#screens)。

- **支持平台**　移动端提供 [**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 和 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/)，桌面端提供 MacOS 和 WindowsOS 原生试用版，另有 Web 浏览器和命令行（CLI）客户端。

## 一、<span id="product-capabilities">聊天、管理与集成</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **注册与身份绑定**　管理员可独立启用[注册图形验证码、邮箱绑定和手机短信验证码绑定](./部署/README.md#contact-verification)。[iOS 注册卡片](./项目代码/大前端代码/移动端代码/iOS/JobsIM/UI/IMAuthVC/README.md)可点图换题，过期自动刷新。普通用户注册、登录、找回和修改密码共用[实例密码下限](./.官网/README.md#deployment-modes)。本地调试至少 4 个字符，线上至少 15 个字符。注册成功后可继续绑定，也可稍后在「个人中心 → 我的档案 → 联系方式」操作。已验证且可投递的邮箱或手机号可用于找回密码。短信尚未接入，模拟操作只保存未验证号码。没有可用绑定时，移动端直接进入应用内客服。详见[交互规则](./.需求/IM需求明细表.md/IM需求明细表.md#verified-contact)与[接口契约](./项目代码/服务端代码/Go/接口契约/README.md#contact-recovery)。

- 联系人、单聊和群聊的[加密消息与小附件](#e2ee)。iOS 端在 [iPhone Duo 外屏和内屏](./.需求/IM需求明细表.md/IM需求明细表.md#ios-duo-layout)按可用宽度排版。短消息尽量一行显示，手动换行保留。
- [**WebRTC**](https://www.w3.org/TR/webrtc/) 一对一通话。iOS 和 Web 的单聊可选语音或视频，[CLI](./项目代码/大前端代码/CLI端代码/README.md#cli-calls) 在本机浏览器检测设备后拨打或接听。Android 和 HarmonyOS 支持视频。[验证范围](./.项目相关报告/资产盘点/README.md#direct-calls-20261217)
- iOS [系统来电](./项目代码/大前端代码/移动端代码/iOS/README.md#system-calls)通过 JobsCallKit 接入 CallKit 和 PushKit。当前个人团队签名可直接调试，前台来电检测和本地通知保留。后台唤醒需支持 APNs 的签名和服务端配置。签名真机的锁屏接听及双向媒体待验。
- 重连后按已提交的游标连续补页。iOS、Android、HarmonyOS、Web 和 CLI 按消息创建代际与会话序号显示历史。iOS 支持[待发恢复和按窗口读取历史](./项目代码/大前端代码/移动端代码/iOS/README.md#message-recovery)。[回归记录](./.项目相关报告/测试/回归/20261225-消息可靠性/README.md)区分本地验证、真机采样和待验场景。
- 移动端从「联系人」或「消息」进入聊天，按住左缘向右拖至屏幕约八成，可将对话[收进悬浮按钮](./.需求/IM需求明细表.md/IM需求明细表.md#park-chat)。悬浮按钮可拖到两侧吸附。单项点按直达，多项显示右上角红标和带头像的列表。左滑移除一项，摇动清空并振动，会话和消息保留。iOS 点「全部已读」同步清除三处本机提示。删除群聊会话会从联系人群聊中一并隐藏，有新消息时恢复。群成员头像右上角用红字标出群主和管理员，设置管理员后入口显示头像。
- [官网首页](./.官网/index.html)可横拖切换跨端介绍和[数据库与版本](./.官网/index.html#databases)。从「产品线」进入七端概览、[三期互动](./.官网/index.html#demo)或[版本与功能](./.官网/index.html#editions)。[中间件](./.官网/index.html#middleware)介绍 JobsMobileDB、JobsIMKits 和[邮箱验证中间件](./.官网/index.html#jobs-email-verification)。点击组件标题进入官网，带图标的 GitHub 链接在新标签页打开对应文档。悬停多端插画可看到纸飞机在设备间穿行。互动体验无需注册。手机可切换直板、折叠和展开，保留会话与草稿。移动端和原生 PC 端各自预填虚拟账号与密码，分别点「登录」即可体验。手机登录设置中点「外观」直接切换明暗，也可模拟注册和找回密码，并从手机个人中心查看档案、收藏、设置及切换账号。可在移动端、PC 端和 Web 端手动收发消息与附件，体验断网重连。标准版可切换 Web 通话设备和收藏分页。进阶版仅预览私密消息到期。操作均为[本页模拟](./.官网/README.md#demo)。
- [官网产品线](./.官网/README.md#products)按移动端、原生桌面端、浏览器和命令行介绍七种客户端。选择平台可查看对应的使用说明。[GitHub Pages 官网](https://jobskits.github.io/JobsIM/)由[主分支工作流](https://github.com/JobsKits/JobsIM/blob/main/.github/workflows/jobsim-pages.yml)汇总发布，详见[发布与验证](./.官网/README.md#github-pages)。
- [官网工程自评](./.官网/index.html#engineering-score)为 **75/100**。抽查 20 个检查点，15 项已有验证记录。详见[分项与待验范围](./.官网/README.md#engineering-score)。
- [MacOS](./项目代码/大前端代码/PC／Web端代码/MacOS/README.md) 和 [WindowsOS](./项目代码/大前端代码/PC／Web端代码/WindowsOS/README.md) 原生桌面客户端可独立连接服务器，试用账号登录、联系人、私聊和群聊。[调试版](./.项目相关报告/资产盘点/README.md#desktop-debug-deployment)自动填入当前部署地址并配置公开 CA。打开登录页可看到[纸飞机绕行落位](./.项目相关报告/资产盘点/原生桌面/JobsIM-Flight.mp4)。调试连接默认收起，可找回密码、选择记住密码或从历史选择账号。登录后在左上角打开[切换账号](./.项目相关报告/资产盘点/原生桌面/iOS功能对照.md#account-switch)，点「添加其他账户」可同时登录同一服务上的多个账号。各自的聊天和草稿独立，重启应用后需重新登录。用「设置」管理个人资料、隐私、设备、账号安全和数据。[与 iOS 的对照](./.项目相关报告/资产盘点/原生桌面/iOS功能对照.md#desktop-status) · [各端试用范围](./.项目相关报告/资产盘点/README.md#native-desktop)
- iOS 聊天在播放前显示语音时长，有文字时保留表情并把加号换为发送。工具面板与消息区同步升降。新群立即出现在联系人目录，位置发送时立即显示气泡，失败可用同一条原消息重发。视频使用首帧预览，撤回按钮显示剩余时间。联系人导航搜索出现时，完整标题左移避让。[各端实现与验证](./.项目相关报告/资产盘点/README.md#jobsim-mobile-daily-parity-20261212) · [iOS 客户端](./项目代码/大前端代码/移动端代码/iOS/README.md) · [聊天组件源码](./项目代码/大前端代码/移动端代码/iOS/JobsIM/UI/IMChatVC/README.md)
- 桌面 Web 提供独立双栏设置，手机浏览器沿用 iOS 设置的分组和操作路径。[Web 设置](./项目代码/大前端代码/PC／Web端代码/Web/README.md)
- [内部日志平台 · 日志查询](./项目代码/大前端代码/PC／Web端代码/Web/README.md#support-logs)位于管理后台的「设置」分组。实例从未配置视图时，管理员可直接查询近 24 小时的业务接口异常。技术客服仅能查询获授权的服务。查询页跟随界面语言，切换时保留查询条件和展开的明细。[试用日志查询](./.UI/管理端.html#admin-section-support-logs)默认显示近 15 分钟的异常。点「消息发送失败」或粘贴排查码，查看故障汇总、时间线与建议回复。客服可提交脱敏工单，管理员可按用户查、处理工单与配置 5xx 告警。网络自报单列。辅助分析默认使用规则，可选配本机模型。[配置视图与授权](./项目代码/服务端代码/Go/README.md#support-logs) · [本地联调与待验范围](./.项目相关报告/资产盘点/README.md#support-logs)
- [管理工作台](./项目代码/大前端代码/PC／Web端代码/Web/README.md#admin-workbench)可搜索功能，查看注册人数和在线占比，并定位十个服务角色的超载与故障。点击「注册人数」打开[注册用户表](./.项目相关报告/资产盘点/README.md#admin-registrations)，可按用户名或用户 ID 查找。[官网](./.官网/README.md#services)说明各角色的分工。接入方可用[只读监控接口](./项目代码/服务端代码/Go/接口契约/README.md#service-monitor)查看服务状态。
- 实例管理员可治理账号与举报，管理功能开关和启动图。功能开关显示当前和提交后的状态。正式模式使用验证器，调试后台在浏览器会话内保持登录，实例拒绝失效的旧会话标识时可自动补试登录。
- [JobsIMKits](./项目代码/项目依赖/JobsIMKits/README.md) 可把私聊或聊天室嵌入其他软件。宿主负责账号权限，JobsIM 独立提供通讯服务。Web 单聊可由宿主[按业务授权语音通话](./项目代码/项目依赖/JobsIMKits/README.md#host-voice)，双端显示剩余时间、临近结束时提示并自动挂断。重拨沿用同一次授权的截止时间。[验证范围](./.项目相关报告/资产盘点/README.md#host-voice)
- 受信宿主可[代注册老师账号](./项目代码/服务端代码/Go/接口契约/README.md#host-teacher)。老师凭首次交付的初始密码登录 JobsIM 网页，设置新密码后才能进入会话或通过宿主验密。[Flutter 聊天面板](./项目代码/项目依赖/JobsIMKits/项目代码/Flutter/JobsIMHostChat/README.md)沿用宿主主题，区分加载中和暂无消息，收发双方使用不同气泡。消息区居中展示空态，输入框支持一至三行。

- [项目官网](./.官网/README.md)在「[数据库与版本](./.官网/index.html#databases)」按平台逐行展示实际导入的[系统框架与模块](./.官网/README.md#databases)，在 `/website/` 展示 [**Three.js**](https://threejs.org/) 地球。鼠标移入时纸飞机绕行一圈后停回原位，也可拖动地球或点击放飞。[三个官网一起部署](./.官网/README.md#self-hosted-sites)，JobsMobileDB 板块直接展示[架构图](#jobs-mobile-db-architecture)。还可查看[五端接入示例](./项目代码/项目依赖/JobsMobileDB/.接入示例/README.md)和 [JobsIMKits 的使用时限](./.官网/README.md#jobsim-kits)。官网和客户端沿用同一枚[蓝色气泡纸飞机图标](./项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)。[验证范围](./.项目相关报告/资产盘点/README.md#website-2)
- 官网页头可切换十种语言和三种主题。[互动体验](./.官网/index.html#demo)中的手机可单独切换语言和明暗，登录后仍保留选择。首屏的部署入口二维码可悬停放大。访客点击右下角蓝底白色耳麦打开「联系我们」，可发起文字或文件咨询，管理员在后台「官网咨询」查看和回复。

[JobsMobileDB](./项目代码/项目依赖/JobsMobileDB/README.md) 已接入 JobsBaseConfig 的 12 个子仓和独立的 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 新工程 `JobsOCBaseConfigDemo@ByPods`，其中 11 个工程完成首页实测。[逐仓记录](./.TODO/01-跨端移动数据库/03-JobsBaseConfig演示与验证/README.md#subrepo-checks)列明鸿蒙编译边界。查看[各端接入示例](./项目代码/项目依赖/JobsMobileDB/.接入示例/README.md)、[Apple 本地组件演示](./项目代码/项目依赖/JobsMobileDB/.测试/接入验证/Apple/CocoaPods/README.md)或[三处同步检查](./项目代码/项目依赖/JobsMobileDB/项目代码/Tools/README.md)。JobsIM 的 [**iOS**](https://developer.apple.com/ios/) 客户端通过 [**CocoaPods**](https://cocoapods.org/) 加载 [JobsByPods 本地组件](./项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsMobileDB@Pods/README.md)。各端用隔离样例核对新包，真实会话继续使用原有存储。

**[三期功能对照](./.官网/index.html#editions)**　当前工作区 `JobsIM@2` 对应分支 `标准版`，继承 `基础版`。基础版仍在测试收尾。[标准版首批](./.需求/IM需求明细表.md/IM需求明细表.md#standard-first)已接入 Web 私聊通话设备切换、弱网提示、后台免费会员等级和搜索／收藏分页。[操作入口](./项目代码/大前端代码/PC／Web端代码/Web/README.md#standard-edition)和[分项实测](./.需求/IM功能验收表.md/IM功能验收表.md#standard-first-tests)区分了浏览器模拟、数据库联测和待验真机。标准版后续计划增加[屏幕共享与远程控制](./.需求/IM需求明细表.md/IM需求明细表.md#standard-remote-desktop)，进阶版继承标准版。[两者共用的独立组件](./.TODO/02-远程控制/README.md)与 JobsIMKits、JobsMobileDB 并列，JobsRemoteKits 和 JobsRelayKits 已随源码放入项目依赖，基础版不编译或启动远控服务。

基础版修复逐级合入已启动的后续版本，标准版独有功能留在标准版及其后继。进阶版启动时才从标准版切出 `advanced`（JobsIM@3）。各期[官网](./.官网/README.md#editions)同步展示最新进度，由 `main` 发布。三个实施阶段与客户端平台、会员等级分别管理。

[七端接入指南](./.接入示例/README.md) · [网页指南](./.接入示例/index.html) · [接口参考](./.接入示例/api.html) · [产品范围](./.需求/README.md) · [通信和弱网常见问题](./.需求/FAQ.md/FAQ.md) · [各端数据库与版本](./.官网/README.md#databases) · [项目官网说明](./.官网/README.md)

[JobsIM官网](https://jobskits.github.io/JobsIM/)　·　[JobsIMKits 官网](https://jobskits.github.io/JobsIM/JobsIMKits/)　·　[JobsMobileDB 官网](https://jobskits.github.io/JobsIM/JobsMobileDB/)

- **验证范围**　[鸿蒙端](./项目代码/大前端代码/移动端代码/HarmonyOS/README.md)已生成未签名 HAP，[WindowsOS x64](./项目代码/大前端代码/PC／Web端代码/WindowsOS/README.md) 已完成交叉构建，两端均待目标设备运行验证。
- **服务端部署**　[部署脚本](./部署/README.md#systems)覆盖 MacOS、Windows、Ubuntu、Debian、Rocky Linux 和 Alibaba Cloud Linux。

[构建与发布](./.github/Distribution/README.md)交付五个服务端与 Web 平台包，另验收 `项目代码/项目依赖/` 内的 JobsIMKits 和 JobsMobileDB。四个组件各有独立工程和发布流程，详见[项目依赖](./项目代码/项目依赖/README.md)。前后端、iOS 与 Pages 工作流独立保留。`.发布包/` 留给本地编译、调试和离线部署，各级 `.项目相关报告/` 仅供本机查阅，两者都由 Git 忽略。版本发布默认创建草稿。

## 二、<span id="deployment">分平台部署流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**基础版和标准版分别部署。**　[分期部署与目录搬迁](./部署/README.md#edition-state)说明六系统如何选择实例、保留原数据和检查本期 Web 依赖。两期使用默认端口时分开运行。

服务可部署于 MacOS、Windows 和四个 Linux 发行版。[官网部署模式对照](./.官网/index.html#deployment)列出本地调试和线上模式的访问方式、证书、用户密码及管理员登录要求。自托管首页按本次构建标出当前模式。MacOS 双击入口默认启用[终端配色](./部署/MacOS/README.md#terminal-colors)，区分阶段、成功、警告与错误，日志保留纯文本。[各系统入口](./部署/README.md#systems)列出成对的部署与反部署流程图。脚本包与包内脚本同名，例如 `【RockyLinux】部署.sh` 和 `【RockyLinux】反部署.sh`。调试可只开放局域网，也可在证明 HTTPS 回源后开启临时穿透。正式模式使用正式域名和证书。[完整部署说明](./部署/README.md) · [MacOS 现有双库升级](./部署/MacOS/【MacOS】部署.command/README.md#postgresql-upgrade)

**移动端手动启动**　看到「移动端构建资料已就绪」后，在本期工程手动运行 iOS、Android 或鸿蒙任一端。三端共用[本轮部署地址和公开证书](./部署/README.md#mobile-build-handoff)，无需先连接手机。正式上线只提供正式地址与实例身份。

[项目代码](./项目代码/README.md)下的服务端代码、大前端代码和项目依赖平级。命令行是独立聊天前端，与移动端、PC／Web 端并列。

部署完成后按回车，在运行菜单选择[命令行用户端（CLI）](./项目代码/大前端代码/CLI端代码/README.md#use)，在独立终端输入 `help` 即可打开中文 [**fzf**](https://formulae.brew.sh/formula/fzf) 菜单。选择「注册」，输入用户名后直接设置密码。仅本次登录时，账号仍保存在服务器，关闭终端后需重新登录。[调试实例归零](./部署/README.md#database-reset)会同步清理本机该实例的 [CLI 登录记录和消息库](./项目代码/大前端代码/CLI端代码/README.md#cli-local-state)，包括未发送的消息。已有账号可选择登录或找回密码。登录后提示符显示当前用户名，按 ↑、↓ 可找回命令和菜单选择。输入 `chat` 选择已有会话或好友，确认后才新建单聊。聊天自动收信，成功发送时不输出回执，失败后输入 `/error` 查看详情。可添加好友、处理申请、查看和修改资料，进入[单聊或群聊](./项目代码/大前端代码/CLI端代码/README.md#terminal-chat)。[**Windows**](https://www.microsoft.com/windows/) 会打开新的[**命令提示符（CMD）**](https://learn.microsoft.com/zh-cn/windows-server/administration/windows-commands/cmd)。原窗口保留访问地址、二维码和服务菜单。关掉客户端后服务继续运行，停止本轮服务仍在原窗口操作。

<details>
<summary>MacOS</summary>

```mermaid
flowchart TD
    A["双击 .command 快捷入口"] --> M{"部署模式"}
    M -->|调试| D["选局域网或临时穿透，选择保留或归零业务库和本机 CLI 数据"]
    M -->|正式| P["配置正式 HTTPS"]
    M -->|取消| X["退出"]
    D --> T["准备 MacOS 原生工具，识别现有实例主版本"]
    P --> T
    T --> B["准备业务库与独立恢复日志库，构建和启动服务"]
    B --> H{"实例与 HTTPS 探测"}
    H -->|失败| F["显示日志入口"]
    H -->|通过| C{"需要临时穿透？"}
    C -->|否| O["输出访问地址和二维码"]
    C -->|是| W["验证公开 HTTPS，失败可等待、重试或回退局域网"]
    W --> O
    O --> Z{"三端构建资料核验通过？"}
    Z -->|是| Y["提示手动运行 iOS、Android 或鸿蒙"]
    Z -->|否| N["提示资料未就绪，保留手动导入途径"]
    Y --> K["回车进入运行菜单"]
    N --> K
    K -->|CLI| L["另开终端进入中文菜单，原窗口保留部署结果"]
```

[平台快捷入口和配置](./部署/MacOS/README.md#deployment-flow)

</details>

<details>
<summary>Windows</summary>

```mermaid
flowchart TD
    A["双击 CMD 快捷入口，进入 PowerShell"] --> M{"部署模式"}
    M -->|调试| D["选局域网或临时穿透，选择保留或归零业务库和本机 CLI 数据"]
    M -->|正式| P["配置正式 HTTPS"]
    M -->|取消| X["退出"]
    D --> T["选择匹配的 PostgreSQL 工具，检查 PowerShell 运行环境"]
    P --> T
    T --> B["准备业务库与独立恢复日志库，构建和启动服务"]
    B --> H{"实例与 HTTPS 探测"}
    H -->|失败| F["显示日志入口"]
    H -->|通过| C{"需要临时穿透？"}
    C -->|否| O["输出访问地址和二维码"]
    C -->|是| W["验证公开 HTTPS，失败可等待、重试或回退局域网"]
    W --> O
    O --> Z{"三端构建资料核验通过？"}
    Z -->|是| Y["提示手动运行 iOS、Android 或鸿蒙"]
    Z -->|否| N["提示资料未就绪，保留手动导入途径"]
    Y --> K["回车进入运行菜单"]
    N --> K
    K -->|CLI| L["新开 CMD 进入中文菜单，原窗口保留部署结果"]
```

[平台快捷入口和配置](./部署/Windows/README.md#deployment-flow)

</details>

<details>
<summary>Ubuntu</summary>

```mermaid
flowchart TD
    A["从 Ubuntu 快捷入口启动 Bash"] --> M{"部署模式"}
    M -->|调试| D["选局域网或临时穿透，选择保留或归零业务库和本机 CLI 数据"]
    M -->|正式| P["配置正式 HTTPS"]
    M -->|取消| X["退出"]
    D --> T["准备 Ubuntu 原生工具，核对实例与端口"]
    P --> T
    T --> B["准备业务库与独立恢复日志库，构建和启动服务"]
    B --> H{"实例与 HTTPS 探测"}
    H -->|失败| F["显示日志入口"]
    H -->|通过| C{"需要临时穿透？"}
    C -->|否| O["输出访问地址和二维码"]
    C -->|是| W["验证公开 HTTPS，失败可等待、重试或回退局域网"]
    W --> O
    O --> Z{"三端构建资料核验通过？"}
    Z -->|是| Y["提示手动运行 iOS、Android 或鸿蒙"]
    Z -->|否| N["提示资料未就绪，保留手动导入途径"]
    Y --> K["回车进入运行菜单"]
    N --> K
    K -->|CLI| L["另开终端进入中文菜单，原窗口保留部署结果"]
```

[平台快捷入口和配置](./部署/Ubuntu/README.md#deployment-flow)

</details>

<details>
<summary>Debian</summary>

```mermaid
flowchart TD
    A["从 Debian 快捷入口启动 Bash"] --> M{"部署模式"}
    M -->|调试| D["选局域网或临时穿透，选择保留或归零业务库和本机 CLI 数据"]
    M -->|正式| P["配置正式 HTTPS"]
    M -->|取消| X["退出"]
    D --> T["准备 Debian 原生工具，核对实例与端口"]
    P --> T
    T --> B["准备业务库与独立恢复日志库，构建和启动服务"]
    B --> H{"实例与 HTTPS 探测"}
    H -->|失败| F["显示日志入口"]
    H -->|通过| C{"需要临时穿透？"}
    C -->|否| O["输出访问地址和二维码"]
    C -->|是| W["验证公开 HTTPS，失败可等待、重试或回退局域网"]
    W --> O
    O --> Z{"三端构建资料核验通过？"}
    Z -->|是| Y["提示手动运行 iOS、Android 或鸿蒙"]
    Z -->|否| N["提示资料未就绪，保留手动导入途径"]
    Y --> K["回车进入运行菜单"]
    N --> K
    K -->|CLI| L["另开终端进入中文菜单，原窗口保留部署结果"]
```

[平台快捷入口和配置](./部署/Debian/README.md#deployment-flow)

</details>

<details>
<summary>Rocky Linux</summary>

```mermaid
flowchart TD
    A["从 Rocky Linux 快捷入口启动 Bash"] --> M{"部署模式"}
    M -->|调试| D["选局域网或临时穿透，选择保留或归零业务库和本机 CLI 数据"]
    M -->|正式| P["配置正式 HTTPS"]
    M -->|取消| X["退出"]
    D --> T["准备 Rocky Linux 原生工具，核对实例与端口"]
    P --> T
    T --> B["准备业务库与独立恢复日志库，构建和启动服务"]
    B --> H{"实例与 HTTPS 探测"}
    H -->|失败| F["显示日志入口"]
    H -->|通过| C{"需要临时穿透？"}
    C -->|否| O["输出访问地址和二维码"]
    C -->|是| W["验证公开 HTTPS，失败可等待、重试或回退局域网"]
    W --> O
    O --> Z{"三端构建资料核验通过？"}
    Z -->|是| Y["提示手动运行 iOS、Android 或鸿蒙"]
    Z -->|否| N["提示资料未就绪，保留手动导入途径"]
    Y --> K["回车进入运行菜单"]
    N --> K
    K -->|CLI| L["另开终端进入中文菜单，原窗口保留部署结果"]
```

[平台快捷入口和配置](./部署/RockyLinux/README.md#deployment-flow)

</details>

<details>
<summary>Alibaba Cloud Linux</summary>

```mermaid
flowchart TD
    A["从 Alibaba Cloud Linux 快捷入口启动 Bash"] --> M{"部署模式"}
    M -->|调试| D["选局域网或临时穿透，选择保留或归零业务库和本机 CLI 数据"]
    M -->|正式| P["配置正式 HTTPS"]
    M -->|取消| X["退出"]
    D --> T["准备 Alibaba Cloud Linux 原生工具，核对实例与端口"]
    P --> T
    T --> B["准备业务库与独立恢复日志库，构建和启动服务"]
    B --> H{"实例与 HTTPS 探测"}
    H -->|失败| F["显示日志入口"]
    H -->|通过| C{"需要临时穿透？"}
    C -->|否| O["输出访问地址和二维码"]
    C -->|是| W["验证公开 HTTPS，失败可等待、重试或回退局域网"]
    W --> O
    O --> Z{"三端构建资料核验通过？"}
    Z -->|是| Y["提示手动运行 iOS、Android 或鸿蒙"]
    Z -->|否| N["提示资料未就绪，保留手动导入途径"]
    Y --> K["回车进入运行菜单"]
    N --> K
    K -->|CLI| L["另开终端进入中文菜单，原窗口保留部署结果"]
```

[平台快捷入口和配置](./部署/AlibabaCloudLinux/README.md#deployment-flow)

</details>

## 三、<span id="flows">模块与核心流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**<span id="e2ee">谁能读到聊天正文？</span>**

只用 [**HTTPS**](https://developer.mozilla.org/zh-CN/docs/Glossary/HTTPS) 和 [**WSS**](https://www.rfc-editor.org/rfc/rfc6455.html#section-11.1.2) 时，网络上的旁观者看不到明文，服务器收到消息后仍能读取正文。[**端到端加密（E2EE）**](https://ssd.eff.org/module/communicating-others)把加密提前到发送设备。单聊发给双方已授权的设备，群聊发给当前成员已授权的设备。服务器校验签名、核对接收设备并投递密文，接收设备验证后才解密。即使有人拿到服务器保存的密文，单靠这些数据也读不到正文。

两期均[强制加密](./.需求/IM需求明细表.md/IM需求明细表.md#e2ee-baseline)，保留 HTTPS 用于提交和补拉，WSS 用于更新提示。缺少成员密钥、设备变更尚未复核或客户端不支持时，停止发送，不会退回明文。可在[官网演示](./.官网/index.html#demo)打开「模拟缺少密钥」试发，体验草稿被保留。演示只在浏览器本页模拟，不执行真实加密。

- **首次信任**　账号首次登记的设备会自动获授权，此后新设备要由已有授权设备批准。登录本身不会补发旧密钥。首次联系或设备变化时，请在 Web 会话顶部点锁图标，通过其他可信渠道和对方核对指纹。若账号在首次登记前就被他人控制，系统可能把对方的设备认作首台设备。
- **保护范围**　撤销设备会停止为它加密新消息，已经收到的副本、截图和旧记录仍需妥善保管。当前协议没有前向保密，设备长期解密私钥一旦泄露，过去发给该设备的密文也可能被解开。升级前的历史不追溯加密。服务器仍能看到会话、设备和投递时间等信息。音视频通话另行验证。
- **当前限制**　[Web](./项目代码/大前端代码/PC／Web端代码/Web/Src/E2EEProtocol.ts)、[CLI](./项目代码/大前端代码/CLI端代码/README.md#e2ee)、iOS、Android、HarmonyOS 和桌面端的单条消息最多携带一个 256 KiB 的加密附件。Web 和 CLI 的纯文字上限为 16 KiB（UTF-8）。按会话成员设备数封装后的整条密文不能超过 900 KiB。正文搜索仅限已同步的本机内容。原文编辑、转发、云草稿写入和旧版个人迁移暂停。
- **验证情况**　[iPhone 13 实测](./.测试/前端/iOS/README.md#encrypted-phone-flow)已覆盖登录、单聊和三人群收发、私聊小文件、自动已读、重启后查看历史和本机搜索，使用独立测试实例。Web 已与 Swift、Android JVM、.NET、CLI 和 HarmonyOS 主机适配代码验证附件双向互解。[CLI 测试](./.测试/CLI/README.md#e2ee)使用独立设备密钥和本地模拟服务。各平台真机收发、系统凭据库及跨端组合见[逐端验收记录](./.项目相关报告/资产盘点/README.md#e2ee-current)。

**客户端、网关、服务和存储**

```mermaid
flowchart TD
    A["Web main.tsx / App.tsx"] -->|同源Cookie＋CSRF| G["网关 cmd/jobsimd/main.go"]
    B["iOS AppDelegate / SceneDelegate"] -->|HTTPS Bearer| G
    C["Android MainActivity.kt"] -->|HTTPS Bearer| G
    D["HarmonyOS EntryAbility.ets / Index.ets"] -->|HTTPS Bearer| G
    E["CLI cmd/jobsim/main.go"] -->|HTTPS Bearer| G
    MAC["MacOS SwiftUI / AppKit"] -->|HTTPS Bearer| G
    WIN["WindowsOS WPF"] -->|HTTPS Bearer| G
    G -->|域间HTTP＋服务鉴权| I["identity / directory / conversation"]
    G -->|域间HTTP＋服务鉴权| M["message / media / control / governance"]
    I --> P[(业务PostgreSQL)]
    M --> P
    I --> J["journal / operations.go"]
    I --> N["NATS JetStream（内部事件）"]
    M --> N
    N --> S["sync 权威快照／连续增量"]
    G --> S
    S --> P
    M --> J
    J --> Q[(独立journal PostgreSQL)]
    M --> F[(受控媒体／导出文件卷)]
    I -.->|可选，限 iOS 来电| APNS["Apple 推送服务"]
    X["外部支付／普通消息推送／地图等"] -.->|后续标段，未接入| G
```

**消息发送与断线恢复**

```mermaid
flowchart TD
    A["前端发送入口 App.tsx / IMSession / ChatModel / local.go"] --> B[固定clientMsgId与restoreEpoch]
    B --> K{"成员与设备密钥齐全且已核对？"}
    K -->|否| STOP["暂停发送，留在本机"]
    K -->|是| ENC["发送端加密正文并签名"]
    ENC --> C["本机保留原标识与密文"]
    C -->|HTTPS 发送密文| D["服务端校验签名、设备清单、权限与幂等"]
    D --> E[业务消息事务与独立journal交接]
    E --> F[返回密文与游标]
    E -->|WSS 提醒，HTTPS 补拉| V["接收设备验签后解密，无法验证时保留占位"]
    F --> G["本地消息／游标原子更新，移除已确认队列"]
    E -->|响应丢失| H[保留原ID和原载荷]
    H --> R["原完整body／会话路由只读message-results"]
    R -->|200且本地事务再核原意图| G
    R -->|未知／503／查无结果，保留队列| H
    H -->|仅用户显式重试并重验原资格| D
    A -->|服务器恢复代次变化| I[归档旧缓存、冻结旧队列、重新认证]
    I --> J[重新拉取权威历史；不可用正文保留占位]
```

**转发引用的生命周期**（已有引用的处理规则，新加密消息暂停转发）

```mermaid
stateDiagram-v2
    [*] --> active: 原源版本与资格验证后入库
    active --> invalidating: 源内容变化、撤权或恢复代际失效
    invalidating --> unavailable: 排空派生持有者并提交占位／版本事件
    unavailable --> [*]: 不由重新入群或旧凭据恢复
```

**<span id="jobs-mobile-db-architecture">[JobsMobileDB](./项目代码/项目依赖/JobsMobileDB/README.md) 跨端架构</span>**

[原生应用](./项目代码/项目依赖/JobsMobileDB/项目代码/Packages/README.md)和[浏览器](./项目代码/项目依赖/JobsMobileDB/项目代码/Bridges/Web/README.md)共用 [**C++**](https://isocpp.org/) 核心。[**Flutter**](https://flutter.dev/) 按运行平台选择[对应的桥接方式](./项目代码/项目依赖/JobsMobileDB/项目代码/Packages/Flutter/README.md)。操作回执只确认本机提交，待同步任务由宿主处理。

```mermaid
flowchart TD
    Mobile["iOS · Android · HarmonyOS"] --> Native["原生桥接 · C ABI"]
    Flutter["Flutter"] --> Native
    Flutter --> Wasm["WebAssembly · OPFS"]
    Web["Web"] --> Wasm
    Native --> Core["JobsMobileDB · C++17"]
    Wasm --> Core
    Core --> Store[("SQLite 事务")]
    Store --> Data["业务记录"]
    Store --> Queue["待同步任务"]
    Store --> Receipt["操作回执"]
    Core -.->|按操作 ID 核对| Receipt
```

### 3.1、<span id="frontend-architecture">前端架构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```mermaid
flowchart LR
    W["Web：React / 同源管理后台"] --> C["登录、会话、消息、媒体与设置"]
    A["iOS / Android / HarmonyOS 原生界面"] --> C
    L["Go CLI"] --> C
    MAC["MacOS SwiftUI / AppKit"] --> M1["独立客户端内存会话、联系人和聊天记录"]
    WIN["WindowsOS WPF"] --> M1
    M1 -->|发送前加密| KEY["客户端签名与设备公钥校验"]
    C --> O["会话状态、待发队列与同步客户端"]
    O --> D[("本地缓存：IndexedDB、GRDB、Room、RDB 或 SQLite")]
    O -->|发送前加密| KEY
    KEY -->|HTTPS 密文／WSS 更新提示| R["JobsIM 网关"]
    C -->|一对一媒体| M["WebRTC"]
```

[各端源码与模块](./项目代码/README.md) · [当前功能和验收范围](./.项目相关报告/资产盘点/README.md)

### 3.2、<span id="backend-architecture">后端架构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```mermaid
flowchart TD
    G["Go HTTPS 同源网关"] --> I["身份、目录和会话"]
    G --> E["签名与接收设备校验、密文投递、媒体与治理"]
    G --> S["同步"]
    I --> P[("业务 PostgreSQL 19.x")]
    E --> P
    S --> P
    E --> A[("受控附件与导出文件")]
    I --> J["独立恢复日志服务"]
    E --> J
    J --> Q[("恢复日志 PostgreSQL 19.x")]
    E --> N["NATS JetStream"]
    N --> S
```

[后端接口与域划分](./项目代码/服务端代码/Go/README.md) · [开放协议与安全约束](./项目代码/服务端代码/Go/接口契约/README.md)

## 四、<span id="toolchains">依赖与运行条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[**MacOS**](https://www.apple.com/macos/) 部署会核对工具版本，复用本机已达标的 [**NATS**](https://nats.io/) 等工具。缺失或落后时先检查已有安装包，见[工具缓存与复用](./部署/MacOS/README.md#tool-cache)。

<span id="local-directories">**本机目录**</span>　`.hvigor/` 保存鸿蒙构建日志和报告。`.impeccable/` 记录界面设计选择，保留配色依据。`.jobsim-local/` 供[部署和反部署](./部署/MacOS/README.md)识别当前实例和历史引用，`mobile/` 存放本期移动端构建资料。请保留实例引用。目录存在不代表服务仍在运行。

| 单元 | 版本和主要依赖 | 声明 |
| --- | --- | --- |
| 部署与后端 | [**Go**](https://go.dev/) 模块要求 1.27.0，部署解析官方稳定版本。两套 [**PostgreSQL**](https://www.postgresql.org/) 使用 19.x，本机已校验 19.0。pgx 5.13.0、nats.go 1.56.0，Go HTTPS 和 NATS JetStream | [后端 go.mod](./项目代码/服务端代码/Go/go.mod) · [按系统单独复制](./部署/README.md#standalone) · [内嵌版本解析](./部署/README.md#tool-versions) |
| Web | [**Node.js**](https://nodejs.org/) ≥22.12，React／ReactDOM 19.3.1、TypeScript 7.0.2、Vite 8.3.8、Mermaid 12.4.1、Three.js 0.180.0、lucide-react 1.73.0 | [npm 锁文件](./项目代码/大前端代码/PC／Web端代码/Web/package-lock.json) |
| 项目官网 | [**Node.js**](https://nodejs.org/) ≥22.12、[**Three.js**](https://threejs.org/) 0.180.0、[**TopoJSON Client**](https://github.com/topojson/topojson-client) 3.1.0、[**World Atlas**](https://github.com/topojson/world-atlas) 2.0.2、[**esbuild**](https://esbuild.github.io/) 0.25.12。图表复用 Web 的 [**Mermaid**](https://mermaid.js.org/) | [构建依赖](./.官网/package.json) · [锁文件](./.官网/package-lock.json) |
| iOS | iOS 16+、Xcode 27.x（实测 27.3）、Swift 6、CocoaPods 1.17.0。业务、传输和自有 UI 使用 Swift，HTTP 通过 JobsNetworking 1.0.1 及 Alamofire 5.12.2。GRDB 7.11.1、SnapKit 5.0.1。移动目录后需[逐期刷新工作区依赖](./项目代码/大前端代码/移动端代码/iOS/README.md#relocate-pods) | [自研与外部 Pod 分组](./项目代码/大前端代码/移动端代码/iOS/README.md#pod-groups) · [组件测试](./.测试/前端/iOS/README.md#pod-stability) · [iOS 工程说明](./项目代码/大前端代码/移动端代码/iOS/README.md) · [Xcode 依赖安装、更新与终端提示](./项目代码/大前端代码/移动端代码/iOS/README.md#native-project-support) · [官方 CDN 下载重试](./项目代码/大前端代码/移动端代码/iOS/Scripts/ScriptsByPods/README.md#trunk-retry) · [Podfile.lock](./项目代码/大前端代码/移动端代码/iOS/Podfile.lock) |
| Android | minSdk 26、compile／target 37、Java 17 目标。Kotlin 2.4.20、AGP 9.3.1、Gradle 9.5.0、Room 2.8.5、BundledSQLite 2.7.1 | [Android 构建声明](./项目代码/大前端代码/移动端代码/Android/app/build.gradle.kts) · [Gradle wrapper](./项目代码/大前端代码/移动端代码/Android/gradle/wrapper/gradle-wrapper.properties) |
| HarmonyOS | CLT 6.1.1.280、SDK 6.1.1.125／API 24、最低兼容 API 12、Hvigor 6.24.2、随工具链的 Node.js 18.20.1 | [鸿蒙工具链](./项目代码/大前端代码/移动端代码/HarmonyOS/工具链/README.md) |
| CLI | Go 1.27，modernc SQLite 1.62.0、x/term 0.48.0 | [CLI go.mod](./项目代码/大前端代码/CLI端代码/go.mod) · [第三方许可](./项目代码/大前端代码/CLI端代码/第三方许可/清单.json) |
| MacOS 桌面 | MacOS 14+、Swift 6、SwiftUI、AppKit、URLSession | [Xcode 工程](./项目代码/大前端代码/PC／Web端代码/MacOS/JobsIM.xcodeproj/project.pbxproj) |
| WindowsOS 桌面 | C#、.NET 11、Windows 专用 WPF、HttpClient，win-x64 | [工程配置](./项目代码/大前端代码/PC／Web端代码/WindowsOS/JobsIM.csproj) |

<strong id="dependencies">许可与来源</strong>。项目自有代码采用 Apache-2.0。第三方范围见 [Go 许可](./项目代码/服务端代码/Go/第三方依赖/README.md)、[iOS 逐项清单](./项目代码/大前端代码/移动端代码/iOS/Dependencies/ThirdPartyLicenses.json)和 [Web 资源出处](./项目代码/大前端代码/PC／Web端代码/Web/Public/资源出处.md)。

<strong id="statistics">工程统计</strong>　按[统计脚本说明](./.测试/工程统计/统计项目.mjs/README.md)生成本期的[项目统计](./.项目相关报告/项目统计/README.md)。完整验证见[项目报告](./.项目相关报告/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
