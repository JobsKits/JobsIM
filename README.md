# JobsIM

![JobsIM](./代码/项目代码/项目代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、工程入口](#engineering)
- [二、运行与验证](#run)
- [三、维护边界](#ownership)
- [四、工具与运行条件](#toolchains)
- [五、项目统计](#statistics)
  - [5.1、历史与页面](#jobs-toc-heading-7)
  - [5.2、后端与运行规模](#jobs-toc-heading-8)
  - [5.3、自有代码行数](#jobs-toc-heading-9)
- [六、模块与核心流程](#flows)
- [七、功能与工程边界](#feature-boundaries)
- [八、依赖与许可](#dependencies)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

2026-11-26 至 27 的 JobsIM 部署、账号和 iOS 交互维护归基础版。阶段继承、前置能力与数据／权限校核见[基础版范围与合同校核](./项目相关报告/实现进度/20261127-基础版范围校核.md)。

JobsIM 是面向个人和小团队的自托管即时通讯软件，目前在研，由 Jobs 维护。第一阶段先打通基础聊天和部署闭环。iOS、Android、HarmonyOS分别采用原生工程，Web为同时适配桌面与手机H5的React/TypeScript应用，CLI与后端使用Go。已有需求统一归入[需求目录](./需求/README.md)，不复制第二套版本。

当前iOS以[原生交互与验证](./项目相关报告/测试/前端/iOS/20261118-UI整改/README.md)交付联系人／消息／当前账户三Tab、图片毛玻璃认证卡片、独立登录设置、档案与动态头像源码及竖排图文空态。历史冻结build-31通过118项隔离单元及同候选4项模拟器UI：认证卡片禁手滑／44pt触控／键盘Next、独立设置与退出注册、系统选图私有副本／实际预览渲染，以及真实Mac演示普通登录／小林单聊／单浮标退出。build-22的十项UI与UI11～19的失败原件保留其各自冻结范围。device-build-9已构建并严格验签；本次安装因手机断连返回CoreDevice 4016，尚未装入新包。手机仍为已安装／普通启动且60.284秒同PID的device-build-7；完整手机业务、iPhone动态头像上传播放、视频背景、真实管理员MFA及未决操作重新验证UI仍待专项验证，243主验收项不因此改为通过。

## 一、<span id="engineering">工程入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 目录 | 内容 |
| --- | --- |
| [代码](./代码/项目代码/README.md) | 五端与后端独立工程、接口契约和各单元代码地图 |
| [测试](./测试/README.md) | 按端组织的外置测试源码与固定执行入口 |
| [项目相关报告](./项目相关报告/README.md) | 资产盘点、各端实际证据、实现进度、项目统计及迁移校验 |
| [五端资产盘点](./项目相关报告/资产盘点/README.md) | 功能对齐与每次 App 修改前必读，区分源码、默认行为、生命周期及实际已验 |

业务源码从 [项目代码](./代码/项目代码/README.md) 进入。每次改动先更新现行需求，并在同一任务同步影响基础版、标准版或进阶版功能方向的官网文案。三个页面通过 HTTPS 探测后，部署打印业务 Web、后台管理和官网地址，并在有图形会话时自动打开官网。[部署访问入口](./部署/README.md#web-entries) · [官网源码](./代码/项目官网/README.md)
| [需求](./需求/README.md) | 编码前的全部需求、架构、数据库、验收、原始xlsx和配图 |
| [部署](./部署/README.md) | 六系统成对部署／反部署快捷入口、Deployment／Undeployment、原生双模式及原点回退。[调试库归零](./部署/README.md#database-reset)由独立入口、部署前和反部署清理共用，使用 `fzf` 方向键选择 |
| [当前实现状态](./项目相关报告/实现进度/README.md) | 已实现范围、未完成项与后续接续位置 |
| [弱网收发合同](./需求/IM需求明细表.md/IM需求明细表.md#weak-network-message-contract) | 基础消息的提交、确认、掉线补齐、翻历史与端侧持久化规则 |

基础弱网收发由受鉴权的实时提示和原权威增量接口共同完成。Web 和 iOS 前台连接提示可用时立即补拉，失败时退回 HTTPS。Android 在系统停止显示页面时取消自动轮询，快速回到前台会在旧请求退出后立即补拉。本轮另修 iOS 旧库升级及旧认证家族隔离。五端实现差异、默认值与实际验证见[资产盘点](./项目相关报告/资产盘点/README.md#foreground-live-sync)。[专项验收](./需求/IM功能验收表.md/IM功能验收表.md#weak-network-cases)逐项取证。

iOS 的消息列表和聊天页采用 Jobs 自有 Objective-C Demo 的布局，正式会话连接原业务数据，头像支持静态图片和 GIF。源码和验证范围见[消息 UI 与头像资产盘点](./项目相关报告/资产盘点/README.md#ios-oc-jobsim-layout)。

iOS 已登录账号可在个人中心直接切换，向左滑账号行可打开带头像的本机移除确认。认证卡片在主操作下方显示连接提示或品牌文案。[账号与认证盘点](./项目相关报告/资产盘点/README.md#ios-profile-signature-video-upload-assets)

iOS 登录历史按安装与已验证实例隔离，入口复用 Swift UIKit Demo 的用户名下拉。聊天录音居中显示并可上滑取消，多选保留工具栏，转发按操作与取消分组，气泡时间只显示时分。添加朋友空态随当前主题更新。[本轮资产盘点](./项目相关报告/资产盘点/README.md#ios-login-and-composer-refinement-20261129)

iOS 冷启动使用包内朝阳山景，隐藏右上角倒计时按钮并自动结束。首次安装时，可信服务器连接验证成功后直接停在登录、注册和找回密码页面。服务器未配置或无法验证时，才打开登录设置，返回仍是认证页。后端管理页可发布或撤下开屏图，客户端仅使用已完整下载并校验的图片。调试设置可对明确启用的私有实例归零，并在服务器确认后清理本机该实例的登录后数据、回到登录页。[开屏与调试归零盘点](./项目相关报告/资产盘点/README.md#ios-splash-and-debug-reset)

iOS 聊天的「相册」支持三类视觉媒体并在消息内直接展示。空聊天只保留聊天背景和输入栏。举报用方形媒体网格、全屏分页预览与提交确认。[聊天媒体和举报盘点](./项目相关报告/资产盘点/README.md#ios-chat-media-report-assets)

iOS 好友申请在留言下显示三列附件，可点开全屏翻看。联系人和消息列表同步显示好友的在线状态，本人联系人行显示「当前用户」。切换已登录账号会交接当前设备的在线状态，成功后显示蓝绿色动画提示。联系人搜索随列表滚动，长按好友可星标、聊天、删除或发起建群。选中至少两位其他好友即可创建群聊，在「联系人 → 群聊」查看并按权限管理。[好友申请、在线状态与群聊盘点](./项目相关报告/资产盘点/README.md#ios-incoming-media-and-presence-assets)

联系人标题居中，列表搜索离场时才在紧凑添加按钮旁显示放大镜。好友申请上传时在「发送」右侧显示上升箭头，服务端确认后以绿勾提示「发送成功」。好友申请视频和下拉头像轮播先用首帧作封面，再在后台下载原件。[本次界面与媒体盘点](./项目相关报告/资产盘点/README.md#ios-startup-contact-video-feedback)

添加朋友搜索排除本人。好友申请可直接发送，也可拖动附件换位；待处理收件逐条折叠，接受后移入「最近添加」。创建群聊成功后立即打开新群，「我的档案」的三组标题各有图标。[好友申请与群聊盘点](./项目相关报告/资产盘点/README.md#ios-friend-request-sections-and-first-launch)

## 二、<span id="run">运行与验证</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

优先阅读[资产盘点](./项目相关报告/资产盘点/README.md)和对应工程README。可重建开发缓存与持久运行状态分开，工程只维护声明、锁和受控链接；业务数据、实例CA／密钥位于工程外的平台用户数据目录，备份另置独立持久目录；MacOS使用Application Support、Windows使用LocalApplicationData、Linux使用XDG目录，具体见各平台部署说明。正式前端使用同源HttpOnly会话，原生使用系统秘密存储。

iOS、Android 和 HarmonyOS 的「登录设置 → 服务器连接」优先使用已存地址，其次使用本次构建带入的部署地址。两者都没有时，空白输入聚焦提供可编辑的 `http://`。提交按严格 HTTPS 验证，近期成功地址可回填草稿。六系统同 Wi-Fi 模式就绪后自动提供本轮 `connection.json` 和公开 `ca.crt` 的下载与实际文件路径。MacOS 在唯一已配对 iPhone 和 JobsIM 文件容器均可用时另尝试直传 `部署地址.json` 和 `信任证书.crt`。两份新文件读回核对后，脚本可用已有工具精确清理已确认归属的旧件。同网会话运行期间可在 iPhone 重连或 App 重装后补送资料，也可从终端菜单重试或运行 `sync-iphone`。手机在「导入部署地址」选择取得的地址 JSON，也可手动填写本轮 HTTPS 地址。地址改变后可用同一安装包导入新文件。「清除」只清空地址草稿，已保存的连接及 CA 信任保留。使用自建 CA 时另行导入并核对指纹，随后验证和确认。iOS Debug 在支持的 MacOS 局域网地址上亦可输入终端六位调试校验码，信任记录沿用完整 SHA256。Web 使用页面实际 HTTPS origin，缺失时也提供空白聚焦模板，按网站保存通过验证的地址。显式提交可打开目标站点，API 和会话保持同源。 [实例连接合同](./需求/IM需求明细表.md/IM需求明细表.md#instance-connection-contract)

六系统本地调试、Web 开发与预览、CLI 连接均使用 HTTPS。首次用浏览器访问本地实例时，核对终端指纹并手动信任本实例公开 CA。 [部署及浏览器信任](./部署/README.md#local-browser-trust) · [Web 本地开发](./代码/项目代码/项目代码/Web/README.md#local-https)

AI查问题使用项目根实际`.codegraph/`，配置为`codegraph.json`；使用本机现有CodeGraph重建并核对真实符号／路径，见[机器索引说明](./项目相关报告/测试/工具/20261118-CodeGraph/README.md)。各目录原有“代码地图”README保留为人工源码导航，不能替代该索引。工程目录、终端二维码及iPhone签名交付的当前结果见[工程交付验证](./项目相关报告/测试/回归/20261118-工程交付修正/README.md)。

Web已提供可运行界面；后端采用真实PostgreSQL及按域HTTP角色，开发入口可组合启动。完整平台构建、集成、恢复和第一阶段验收仍按实际测试结果更新，不把源码存在视为全部完成。支付／钱包、SDK产品化、地图、RTC与E2EE专项按需求留在后续标段。

学术服务平台的宿主接入归 II-06。Web 聊天组件默认同页小窗，显式新页时由宿主导航。Flutter 通过同一接入语义使用 JobsIM 组件。服务独立部署，界面通过宿主中间件取得会话，订单协作保留在宿主。MacOS Debug 可从宿主启动独立回环 HTTPS 实例并生成合成聊天账号。正式接入由独立 JobsIM 实例配置专用账号。 [Web 接入](./代码/项目代码/项目代码/Web/README.md#web-host-chat) · [Flutter 组件](./代码/项目代码/项目代码/Flutter/Packages/JobsIMHostChat) · [Debug 部署](./部署/MacOS/README.md#host-chat-debug-deployment) · [服务契约](./代码/项目代码/后端/Go/接口契约/README.md#host-chat-implementation) · [专项验收](./需求/IM功能验收表.md/IM功能验收表.md#host-chat-acceptance)

当前源码与各端验证以[资产盘点](./项目相关报告/资产盘点/README.md)和[剩余能力闭环](./项目相关报告/实现进度/20261116-剩余能力闭环/README.md)为准。四图形端主动改密、注销、普通迁移及群治理已分别接线，实际范围按专项核对。服务端[稳定媒体上传](./项目相关报告/测试/后端/20261117-稳定媒体上传/README.md)有隔离PG与构建证据；[Web耐久队列](./项目相关报告/测试/前端/Web/20261117-附件耐久发送/README.md)保留原41项真实IDB证据，后续两文件收讫／查询清理增量有13收讫组、3实际IDB组及匹配当前源码的新类型／私有成品，[Android语音队列原145固定候选](./项目相关报告/实现进度/20261117-Android原生录音/README.md)通过46 JVM及双APK构建；随后迁移／收讫与真实模拟器发现的修复按当前专项封新源与新包。原生仪器、真实设备／麦克风／HTTPS与完整基础验收另列；Web旧09双tab认证失败仍未归因，固定5次绿不当修复。

2026-11-17的历史运行证据记录原MacOS入口从当日冻结源码重建：[默认实例](./项目相关报告/实现进度/20261116-剩余能力闭环/最终默认实例/实际原入口-严格HTTPS与产物.json)的双PG、loopback JetStream及九角色正常运行，严格原CA的健康／bootstrap／首页与新B3静态资源均200，原数据／部署身份／CA保留且加密备份解密验真。该轮地址为 `https://127.0.0.1:9443`；此处不代表今日仍在运行，当前状态以对应实例的status为准。临时运行终端须保持打开。iOS当前122原生方法及1演示UI通过，Android当前54 JVM／本地86原生通过＋16环境跳过／另3真实HTTPS通过，Harmony当前双HAP构建；CLI当前135本地通过／2环境跳过；[源码与可运行成品](./项目相关报告/实现进度/20261116-剩余能力闭环/iOS收讫证据/最终iOS源码与可运行成品.json)及其他端候选按专项登记，真机耐久和完整端到端保护另验。

各固定输入的S2／导出／改密证据分别保留：Android5774、旧Web D5和CLI15a4有各自真实服务记录，Harmony为host／双HAP编译边界；iOS固定30原生及新31原S2＋10导出共41本地通过，完整UI与真实交付另验。Web导出18组注入／类型／构建、CLI附件80组与导出88组／Mac构建、Android导出16 JVM及双APK、主动改密后端4纯／12真PG和CLI97本地／Mac构建均仅归对应报告。磁盘低于4GiB时继续源码、暂停新重型验证并保留数据。完整基础I、243项验收、跨端真实互通与端到端收讫／保留保护资格仍未整体验收；[中央证据](./项目相关报告/测试/README.md)不按历轮测试数量累计完成率。

## 三、<span id="ownership">维护边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

MacOS部署菜单使用备用屏全屏重绘，退出归还原终端屏幕，Ctrl+C明确转交本轮中断；[14组PTY缩放与按键证据](./项目相关报告/测试/部署/MacOS/20261118-终端菜单缩放/README.md)不等同Terminal图形拖拽验收。旧运行会话不热载入源码，修正从下次正常启动生效，现有服务未重启。

当前[部署需求对照](./项目相关报告/测试/部署/20261118-成对部署反部署/README.md)按李林哲工程组织六系统原生入口与真实反部署，保护独立 journal、实例身份与匹配恢复材料。JobsIM 本地调试需要同 Wi-Fi 可达的局域网，正式上线使用公信 HTTPS，临时穿透另确认。部署健康通过后，终端输出明确带端口的实际前端地址和公开构建收据；[手机H5验证](./项目相关报告/测试/前端/Web/20261118-H5适配/README.md)覆盖短视口、键盘、触控及桌面回归。原[源码回归](./项目相关报告/测试/回归/20261118-全项目回归/README.md)仅证明对应冻结输入的后端、五端与运维切片，其部署需求符合性已明确未通过，修复迁移容量探针、Web附件及身份切换异常、鸿蒙翻译键和CLI漏测；类型、构建、浏览器、原生及真实HTTPS按实际环境分别记录，最终修后独立部署／加密备份已复验。此前的[回归与补缺报告](./项目相关报告/测试/回归/20261116-全项目回归/README.md)保留对应输入的真实结果，已修复部署／证书、Xcode入口、鸿蒙编译、主题可读性及测试漏挂等问题。随后改密／注销／迁移／群治理源码与构建范围另列[当前进度](./项目相关报告/实现进度/README.md)，原报告不追认新增源码。完整收讫与保留清理、逐端真实场景及完整基础验收继续；原243项不凭局部测试标为通过。

保留全部既有需求内容、图片和原始表格；未改本人模板或第三方源码。当前不提交或推送。Apache-2.0为自有源码发行基线，第三方许可与资源出处由各工程说明维护。

## 四、<span id="toolchains">工具与运行条件</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

下表为2026-11-15本次源码声明／本机验证基线，不代表各平台已完成发布验收。锁文件均在工作树中，本轮未创建Git提交。

| 单元 | 语言／构建工具 | 最低支持与锁定依据 |
| --- | --- | --- |
| 后端／CLI | Go 1.27.4，PostgreSQL 18.7 | `go.mod`声明Go 1.27，`go.sum`锁模块；CLI真实SQLite实现见自身依赖清单 |
| Web | Node.js ≥22.12、React19.3.1、TypeScript7.0.2、Vite8.3.8 | `package-lock.json`；现代浏览器须支持IndexedDB、AbortSignal.any／timeout；旧浏览器未验 |
| iOS | Xcode27.2、Swift6、CocoaPods | iOS16+，`Podfile.lock`；真实模拟器测试与签名边界见iOS测试报告 |
| Android | Kotlin2.4.20、AGP9.3.1、Gradle9.5.0、Java17目标 | minSdk26、compile／target37；Gradle wrapper固定版本，依赖在构建声明中显式指定 |
| HarmonyOS | 镜像CLT6.1.1.280、Hvigor6.24.2、ArkTS／ArkUI | API24配套构建、兼容目标以当前build-profile为准；[libsdl镜像](https://libsdl.org/harmonyos-devtools/)实际取源与构建记录见鸿蒙README |

开发、集成测试、部署实例使用各自独立数据目录与配置。网页本地开发可运行 `npm run dev`，业务操作通过真实测试实例验证。登录后的离线操作沿用原账号缓存与待发队列；恢复连接后由原实例同步。正式部署采用 HTTPS、独立秘密文件及按域数据库权限。自建 CA 需要显式配置有效信任。

启动问题按端排查：Node缺失先检查准备脚本；HTTPS失败先核CA／SAN／端口；iOS模板缺失显式设置 `JOBS_SWIFT_TEMPLATE`；鸿蒙工具缺件按固定镜像补齐；数据库端口占用由部署入口停止并报告，不接管外部进程。

iOS 的头像历史、照片来源、联系人索引和语音播放引用 Swift UIKit 模板的本地 Pod。随库 `Stability` 用例由模板工程运行。2026-11-29 通过 CocoaPods 重新解析上述 Pod 并同步规格校验值。[iOS 依赖声明](./代码/项目代码/项目代码/iOS/Podfile.deps) · [依赖锁](./代码/项目代码/项目代码/iOS/Podfile.lock)

## 五、<span id="statistics">项目统计</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

源码规模由原[统计入口](./工具/统计项目.mjs/README.md)于2026-11-18 20:15（UTC+8）读取：843文件／195354物理行，逐文件分类与行数见[当前报告](./项目相关报告/项目统计/报告.json)、[实际执行输出](./项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/final-project-statistics-auth-final.log)及[统计说明](./项目相关报告/项目统计/README.md)。该清单不含逐源SHA，不把它称作全843输入冻结或功能验收；页面、HTTP和Git历史沿下表各自明确的读取日期解释。17日12:52的735输入快照及12:54发现10份后续源变化的[历史核对](./项目相关报告/项目统计/最终读取-20261117/05-交付核对.json)保留，不再充当最新规模。

当前代码规模已纳入新增iOS个人中心／资料、联系人／搜索、认证设置和材料预览等源文件；页面数并未由LOC工具重新枚举，下表iOS16页仍明确限2026-11-17冻结口径，[当前UI源码与实测](./项目相关报告/测试/前端/iOS/20261118-UI整改/README.md)另列。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">5.1、历史与页面</span><!-- jobs-toc:heading-end -->

| 指标 | 本次读取结果与口径 |
| --- | --- |
| 首次建库 | 远程平台建库时间未核实，不用首提交时间代替 |
| 首次提交 | `git log --reverse`：2026-10-08 22:59:18 +08:00，`cdf750d` |
| 最近提交 | 2026-11-17读取`git log -1`：2026-11-16 22:00:48 +08:00，`35dc028` |
| 提交／贡献者 | 2026-11-17读取当前HEAD历史6次提交；`git shortlog -sn --all`计1名，Jobs |

| 端 | 页面数 | 子页面数 | 路由数 | 源码口径 |
| --- | --- | --- | --- | --- |
| iOS（2026-11-17冻结） | 16 | 已含在16中 | 不使用URL路由 | `JobsIM/UI`中16个具体`final class …: IMBaseVC`；排除抽象基类、弹层、系统选择器；[类名与文件名单](./项目相关报告/项目统计/当前读取-20261117/06-读取结果.json)，不代表16个页面均已验收 |
| Android | 1 | 0 | 0 | Activity计数；Home／聊天／设置为单Activity状态，弹层不计；`MainActivity.kt` |
| HarmonyOS | 1 | 0 | 1 | `@Entry`页面及main_pages声明；Index内状态与弹层不另计 |
| Web | 1 | 0 | 1个文档入口 | `main.tsx→App`根页面组件；导航状态、对话框不计独立路由，无移动Web容器 |

页面采用各端真实工程单元口径，不能跨端直接比较功能覆盖率；小量页面承载较多IM状态，因此与接口数的比例不按普通表单业务判断。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">5.2、后端与运行规模</span><!-- jobs-toc:heading-end -->

| 指标 | 数量／边界 | 统计依据 |
| --- | --- | --- |
| 对外HTTP源码（2026-11-17冻结） | 普通134；管理11；实验5；health1 | 134份生产Go的静态注册清单共151条，默认实验关闭146条；按唯一`METHOD + /api路径模式`计数，普通主指标排除管理／实验／health，见[逐条源码快照](./项目相关报告/项目统计/HTTP路由源码快照.json)。没有启动Go或服务，不代表运行时枚举或HTTPS覆盖 |
| 实验接口 | 另5条HTTP，默认关闭 | 仅 `--experimental-exports`，不计正式聊天导出交付 |
| 对外RPC／MQ | 0／0 | 内部按域HTTP不计外部RPC |
| 域与部署角色 | 9个owner＋gateway，10个逻辑HTTP单元 | identity／directory／conversation／message／media／control／journal／governance／sync；identity数据域别名auth。开发all为一个OS进程的10个listener，不冒充10进程生产部署 |
| 核心业务／安全主表 | 历史主域核心11；实验另2；当前完整数量待专项核对 | 原11表清单见历史报告；后续sync、本人状态、收讫、注销与迁移不计入此旧口径，不能把历史11当作当前所有物理表数 |
| 状态流转对象 | 历史原业务15类；当前完整数量待专项核对 | 按业务生命周期计；同步／本人状态／正式导出／收讫／注销／迁移按各自合同记录，不按物理表累加 |
| 外部业务系统集成 | 0 | 邮件、支付、地图、推送、RTC均未接入 |
| 周期后台组件 | 不设固定进程数量 | 包含治理／转发清理及sync发布／消费；实际按角色和来源展开。备份／恢复手动执行，不把loop数当OS进程数 |
| 中间件／存储 | PostgreSQL业务与独立journal、NATS JetStream、受控文件卷 | 固定schema1已实测NATS停机HTTP补偿／重连；S2已有独立双PG／NATS／HTTPS限定验证。NATS自托管为I基础设施；无Redis／Elasticsearch运行依赖，完整目标系统部署恢复另验 |
| 峰值QPS／日增／容量 | 未测 | 当前接口与隔离恢复实测不作为容量达标证据 |

2026-11-17的独立静态读取覆盖134份生产[**Go**](https://go.dev/)源码（含两个cmd），从`App.Handler`静态追到注册函数，展开5处公开动态注册，并逐项核对其余6处动态注册均为`/internal`；公开注册表达式对账无遗漏。统计不含内部服务RPC、gateway代理、静态网页／404兜底及GET隐含的HEAD。管理口径包括`/api/admin/*`、`POST /api/auth/step-up`和`PUT /api/capabilities/{name}`；实验5条仅在`ExperimentalExports`开启时注册。旧普通99／管理10／实验5／health1的精确JSON已保存在[历史原件](./项目相关报告/项目统计/历史/20261117-2026-11-17T044805381Z-读取前-HTTP路由源码快照.json)，不用于追认当前源码的运行或测试覆盖。

历史状态对象口径涵盖账户、设备会话、恢复码批次／单码、账号恢复操作、MFA强验证资格、reset-grant、好友申请、入站请求门禁、群、成员资格代际、消息、头像处理／发布、举报、群公告引用／原操作、转发引用及失效清理。该历史分类不代表当前完整状态机数量；运维恢复操作和实验导出生命周期另列，不混入正式业务交付数。

### <span id="jobs-toc-heading-9" data-jobs-toc="v2">5.3、自有代码行数</span><!-- jobs-toc:heading-end -->

以下为物理行（含空白和注释），范围为代码／测试／部署／工具；排除第三方、符号链接、资源、锁文件、生成物和测试报告。业务与测试分别列示；包含当前未提交／尚未实测的源码，整个中央报告目录排除，不把旧导航备份计入代码。

| 类别 | 文件数 | 行数 | 行占比 |
| --- | --- | --- | --- |
| 业务代码 | 522 | 112636 | 57.66% |
| 测试代码 | 265 | 56810 | 29.08% |
| 配置与脚本 | 56 | 25908 | 13.26% |
| 第三方依赖 | 排除 | 排除 | 不进入分母 |

合计843文件／195354物理行；百分比独立四舍五入。[当前报告](./项目相关报告/项目统计/报告.json)保存本次路径、分类和行数，源统计工具未修改；[17日最终输入与结果](./项目相关报告/项目统计/最终读取-20261117/04-结果.json)保留当时名单／SHA，不能当作18日本次843文件的摘要。

```mermaid
pie showData
    title 自有工程物理行占比（2026-11-18）
    "业务代码" : 112636
    "测试代码" : 56810
    "配置与脚本" : 25908
```

## 六、<span id="flows">模块与核心流程</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

工程已具备项目根`.codegraph`机器索引；下图仍是依据各单元职责与入口源码维护的人工示意，不作为实时调用图或运行验收。

```mermaid
flowchart TD
    A["Web main.tsx / App.tsx"] -->|同源Cookie＋CSRF| G["网关 cmd/jobsimd/main.go"]
    B["iOS AppDelegate / SceneDelegate"] -->|HTTPS Bearer| G
    C["Android MainActivity.kt"] -->|HTTPS Bearer| G
    D["HarmonyOS EntryAbility.ets / Index.ets"] -->|HTTPS Bearer| G
    E["CLI cmd/jobsim/main.go"] -->|HTTPS Bearer| G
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
    X["外部支付／推送／地图等"] -.->|后续标段，未接入| G
```

```mermaid
flowchart TD
    A["前端发送入口 App.tsx / IMSession / ChatModel / local.go"] --> B[固定clientMsgId与restoreEpoch]
    B --> C["本地事务：Outbox＋草稿"]
    C -->|提交成功后HTTPS| D["message.go：鉴权、资格代际、幂等检查"]
    D --> E[业务消息事务与独立journal交接]
    E --> F[返回权威消息与游标]
    F --> G["本地消息／游标原子更新，移除已确认队列"]
    E -->|响应丢失| H[保留原ID和原载荷]
    H --> R["原完整body／会话路由只读message-results"]
    R -->|200且本地事务再核原意图| G
    R -->|未知／503／查无结果，保留队列| H
    H -->|仅用户显式重试并重验原资格| D
    A -->|服务器恢复代次变化| I[归档旧缓存、冻结旧队列、重新认证]
    I --> J[重新拉取权威历史；不可用正文保留占位]
```

转发引用另有以下生命周期；临时依赖未知只隐藏投影并重查，不冒充源已永久删除。

```mermaid
stateDiagram-v2
    [*] --> active: 原源版本与资格验证后入库
    active --> invalidating: 源内容变化、撤权或恢复代际失效
    invalidating --> unavailable: 排空派生持有者并提交占位／版本事件
    unavailable --> [*]: 不由重新入群或旧凭据恢复
```

## 七、<span id="feature-boundaries">功能与工程边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 类别 | 当前实现方式与验收边界 |
| --- | --- |
| 网络与安全 | HTTPS；Web HttpOnly会话／CSRF，原生Bearer；iOS Keychain／Android Keystore；管理员MFA。实例CA与绑定按各端实测。可切换加密协议／E2EE仍按后续专项实施 |
| 数据 | Web IndexedDB、iOS GRDB、Android Room／BundledSQLite、鸿蒙RDB、CLI modernc SQLite；空间、账号和恢复代次隔离；完整同步／收讫资格未全量验收 |
| 消息与治理 | 基础文本／附件、编辑撤回、回复、原引用转发、反应、置顶收藏、好友与群、结构化提及及群公告；头像、举报、账户封禁墓碑服务已实测；各端UI覆盖程度见实现进度 |
| 端能力 | 文件／图片选择及iOS原生录音已有实测；通知为本地能力，第三方推送未接入；蓝牙、定位、扫码、NFC、生物识别、支付、钱包暂未接入 |
| 工程 | 十语言、白天／黑夜／系统主题、字号和真实离线状态。前后端持续集成见[工作流说明](./项目相关报告/README.md#jobsim-ci)。诊断和测试日志在各自报告目录。 |
| 后端 | 原操作幂等、版本比较、资格围栏、限流、事务交接与能力开关；正式本人导出后端已验，端侧全链路未齐；强保护／after_receipt关闭，未宣称全局分布式锁或完整链路追踪 |
| 隐私与权限 | 真实秘密在项目外；报告不存Token；麦克风／文件／通知由用户动作申请。跨平台隐私清单及商店发布还需对应平台验收 |

## 八、<span id="dependencies">依赖与许可</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

2026-11-15按直接运行依赖列示；测试／编译工具和传递依赖不混入直接运行总数。无新增私有商业SDK；Jobs本人基础模板属于独立自有复用，按iOS来源清单定位。

| 直接依赖 | 版本 | 来源 | 许可 | 用途／仍使用 |
| --- | --- | --- | --- | --- |
| pgx/v5 | 5.13.0 | 公库Go模块 | MIT | 后端PostgreSQL／是 |
| Coder WebSocket | 1.8.15 | 公开 Go 模块 | ISC | 后端实时同步提示／是，保留[许可原文](./代码/项目代码/后端/Go/第三方依赖/许可证/coder-websocket.txt) |
| x/crypto、x/text、x/sys | 0.59.0／0.44.0／0.50.0 | Go官方公库 | BSD-3-Clause | 后端密码、文本、文件锁／是 |
| x/term | 0.48.0 | Go官方公库 | BSD-3-Clause | CLI秘密输入／是 |
| modernc.org/sqlite | 1.62.0 | 公库Go模块 | BSD-3-Clause及所含SQLite公共领域等，见原文 | CLI持久化／是；[含传递许可清单](./代码/项目代码/项目代码/CLI/第三方许可/清单.json) |
| 部署辅助 go-qrcode | v0.0.0-20200617195104-da1b6568686e | 固定Go模块与go.sum | MIT，保留[原许可](./部署/公共组件/地址二维码/LICENSE-go-qrcode.txt) | 离线二维码构建／是，不作为IM业务依赖 |
| React、ReactDOM | 均19.3.1 | npm官方公库 | MIT | Web／是 |
| lucide-react | 1.73.0 | npm官方公库 | ISC／部分Feather MIT | Web图标／是 |
| Activity Compose／Material3／Material Icons Core／Lifecycle Compose | 1.12.4／后两Material按BOM2026.09.00／2.10.0 | AndroidX公库 | Apache-2.0 | Android UI／是 |
| Room Runtime／Room KTX／SQLite Bundled | 2.8.5／2.8.5／2.7.1 | AndroidX公库 | Apache-2.0 | Android持久化／是 |
| kotlinx-coroutines-android | 1.10.2 | Kotlin公库 | Apache-2.0 | Android异步／是 |
| iOS直接第三方Pod | 锁定版本逐项见Podfile.lock及Dependencies来源清单 | 公开上游原文只读复用 | 以各原始podspec／LICENSE为准，不用自有Apache覆盖 | GRDB、Alamofire、SnapKit等；模板附带依赖与业务直接调用区分 |

完整来源／摘要与许可入口见[Web资源出处](./代码/项目代码/项目代码/Web/Public/资源出处.md)、[iOS逐项许可清单](./代码/项目代码/项目代码/iOS/Dependencies/ThirdPartyLicenses.json)、[Android构建声明](./代码/项目代码/项目代码/Android/app/build.gradle.kts)、[Go许可清单](./代码/项目代码/后端/Go/第三方依赖/README.md)。鸿蒙工具链及Hypium为构建／测试依赖，实际下载固定用户指定镜像；工具许可不随自有代码重新授权。

本次未进行完整漏洞数据库扫描，不能据此声称无已知漏洞。版本显式锁定不等同永久安全；模板附带旧依赖的维护状态与最终发行最小依赖集仍需单独复核。传递许可保留原文，发现GPL／AGPL等约束时须单列处理，不能直接套用项目LICENSE。

<a id="🔚" href="#前言">返回前言</a>
