# JobsIM 项目相关报告

<img src="../代码/项目代码/项目代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、统一入口](#jobs-toc-heading-2)
- [二、维护边界](#jobs-toc-heading-3)
- [三、前后端持续集成](#jobsim-ci)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

这里集中资产盘点、执行证据、实现进度与项目统计。原需求正文保留在[需求目录](../需求/README.md)，产品源码、接口契约和固定测试／工具入口保留原位；[工程总入口](../README.md)继续位于仓库根目录。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、统一入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 入口 | 内容与口径 |
| --- | --- |
| [跨端移动数据库](../JobsMobileDB/README.md) | [基线](./跨端移动数据库/基线/README.md) · [评审](./跨端移动数据库/架构评审/README.md) · [原型验证](../JobsMobileDB/项目相关报告/README.md) · [切换条件](../TODO/TODO.md) |
| [客户端资产盘点](./资产盘点/README.md) | 原五端与[两款原生桌面客户端](./资产盘点/README.md#native-desktop)的实现和验证范围；同步入口、行为、默认值、持久化、生命周期、源码、差异和证据 |
| [三维官网与品牌图标](./资产盘点/README.md#website-2) | 地球交互、静态回退、各端图标来源与验证范围 |
| [官网产品线](./资产盘点/README.md#website-products) · [后台注册用户](./资产盘点/README.md#admin-registrations) | 七端使用说明、十语导航、注册人数明细、服务端分页及权限联调 |
| [实现进度](./实现进度/README.md) | 第一阶段已实现／未交付／待验；不将原 243 项写成完成 |
| [测试证据](./测试/README.md) | 后端、五端与部署各轮原始输出；不同轮次不累加 |
| [前后端持续集成](#jobsim-ci) | 作业、触发范围和验证 |
| [工程交付验证](./测试/回归/20261118-工程交付修正/README.md) | 实际.codegraph、可见二维码、Xcode物理目录及iPhone签名／安装／启动分层证据 |
| [部署需求对照](./测试/部署/20261118-成对部署反部署/README.md) | 六系统原生入口／真实反部署；逐平台与保护边界分别取证 |
| [桌面与手机H5](./测试/前端/Web/20261118-H5适配/README.md) | 可见视口、触控、短视口阅读、十语三主题；真机与模拟分开 |
| [源码回归原记录](./测试/回归/20261118-全项目回归/README.md) | 原冻结输入的后端／五端／运维切片；部署需求符合性未通过 |
| [此前回归与补缺](./测试/回归/20261116-全项目回归/README.md) | 历史冻结输入的跨端修复、实际复测和完整I未完项 |
| [项目统计](./项目统计/README.md) | 当前自有代码规模与逐文件依据；统计不等于验收 |
| [迁移归档](./迁移归档/20261115-集中报告/README.md) | 原路径、原导航／旧 SHA 字节、迁移与新导航校验；历史聊天兼容链接 |

当前逐端切片：[Android S2](./测试/前端/Android/20261116-S2本人状态/README.md)5774有11 JVM／23原生／3真HTTPS与UI；[iOS S2](./测试/前端/iOS/20261116-S2原生界面/README.md)固定30原生、新sim真实接口／完整UI未过、六family精确撤销及末轮失败按原件保留；[Harmony S2](./测试/前端/HarmonyOS/20261116-S2本人状态/README.md)35host／41旧规则、双HAP／37方法仅编译。CLI旧15a4的55本地／真13、12ac正文67与395对象79不累计；新[对象eb42](./测试/CLI/20261116-附件收讫/README.md)80本地／0失败／2环境跳过和Mac构建通过，preparation／global与晚到围栏已执行；新[CLI正式导出13cd](./测试/CLI/20261116-正式本人导出/README.md)88本地／0失败／2环境跳过及Mac构建，无真实服务／PG。[Web旧D5](./测试/前端/Web/20261116-S2本人状态/README.md)真11／本地26／模拟16与[独立草稿恢复](./测试/前端/Web/20261116-独立草稿恢复/README.md)10注入／构建各自保留，不能跨包追认。

正式导出客户端：[Web](./测试/前端/Web/20261116-正式本人导出/README.md)18组实际Chrome注入、全工程TypeScript7和独立生产构建通过，JS a53afe46（index-D15iqubR）；HTTP／文件／保存端仍显式注入，真实HTTPS及最终用户保存未验。[CLI](./测试/CLI/20261116-正式本人导出/README.md)13cd有88本地／Mac构建；[iOS](./测试/前端/iOS/20261116-正式本人导出/README.md)App89e02736／test94a1cbb8完整编译通过、123输入核齐；31原S2＋10导出共41实际本地通过、0失败／跳过；自有sim已关闭，无API／Files保存；[Android](./测试/前端/Android/20261116-正式本人导出/README.md)主／测试APK和16 JVM通过，5原生方法仅编译、未安装／AVD／API；Harmony导出源已接，首15host通过、追加18目标未验，HAP／设备未验。后端[2b58正式导出](./测试/后端/20261116-正式本人导出/README.md)全媒体27 HTTP／13语义、[云草稿](./测试/后端/20261116-云草稿/README.md)独立真实恢复、[对象9f3b](./测试/后端/20261116-完整对象收讫/README.md)7纯／9真PG及构建是各自限定证据；对象owner为显式夹具，无收讫HTTPS／端落盘，不替代客户端。完整targets／累计ACK／保留worker、注销／迁移与其余I继续，after_receipt=false；旧固定S1及原失败不相加为243验收。

本人主动改密后端[最终4纯＋12真PG](./测试/后端/20261116-本人主动改密/执行记录/2026-11-16T12-41-43-795Z-ff2d05/结果.json)已通过：生产auth／journal同随机隔离PG库，message／governance显式进程内确认夹具；无HTTPS／独立恢复／原生证明，[62d3构建](./测试/后端/20261116-本人主动改密/生产构建.json)与[94项输入归档](./测试/后端/20261116-本人主动改密/最终输入SHA256.json)已过。当前源码默认`own_password_change=true`，原结果纯查、成功撤全families、不创建会话，五端客户端待接。详见[当前优先序](./资产盘点/README.md#phase-one-slices)，其它I缺口不延期。

[注销普通准入门禁](./测试/后端/20261116-注销普通准入门禁/README.md)七文件源补已有4纯／25PG通过事件及两个cmd构建；非none状态拒普通认证／恢复／导出授权，不把原改密包追认为含本次增量。公开注销、受限查询／取消和最终清理仍未实现。

客户端新检查点：[CLI本人主动改密](./测试/CLI/20261116-本人主动改密/README.md)7150有97本地／0失败／2环境跳过及Mac构建，99顶层名称与原raw集合核齐；原95计数器输出保留、未改旧96轮，无真实HTTPS／TTY／系统库。Harmony正式导出当前源已接；[首15host和后补18目标](./测试/前端/HarmonyOS/20261116-正式本人导出/README.md)分列，后者被4GiB门禁拦下，本轮HAP／设备／系统保存未验。其余四端主动改密仍待接，全部I未完成。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、维护边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

- 新执行报告默认写入本目录对应责任域 `执行记录/` 的唯一子目录（或显式指定新子项），禁止覆盖不同字节的同名历史输出；报告应注明源码／构建、环境、注入边界、失败和跳过。
- 原始 JSON、PNG、log、旧校验清单和冻结包字节保留；导航允许更新相对链接，原导航另存。JSON 内历史 sourceSHA／旧路径保留原意，不能按新路径重解释。
- 原 `测试/**/报告` 和 `需求/实现进度` 为相对兼容链接，只用于历史导航；各工具默认直接解析新中央目录，不依赖 Windows 能运行目录软链接。
- 私密环境、数据库、CA 私钥、凭据与唯一备份均在工程外，不收进报告。开发持久状态使用系统 Application Support，备份使用独立 Documents 目录。

## 三、<span id="jobsim-ci">前后端持续集成</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

后端与前端各自按源码、测试和 workflow 路径触发。相关变更提交至 `main` 或出现在 PR 时运行，也支持手动运行。CI 使用隔离配置，发布、部署和真机走各自入口。

| 工作流 | 作业 |
| --- | --- |
| [后端](../.github/workflows/jobsim-backend.yml) | Go vet、外置回归、两套独立 PostgreSQL 集群的空库迁移、编译服务端与运维程序 |
| [前端](../.github/workflows/jobsim-frontend.yml) | Web 类型检查与构建、CLI 编译与 SQLite 回归、Android Debug APK 与 JVM 测试、Flutter 宿主包静态分析、HarmonyOS 未签名 HAP、iOS Swift／Xcode 工程语法 |
| [iOS 原生](../.github/workflows/jobsim-ios-native.yml) | 仅 `main` 手动运行。在 `jobsim-ios` 标签的 macOS ARM64 runner 上，以 `JOBSIM_SWIFT_TEMPLATE` 指定已准备的 Swift 模板，以 `JOBSIM_IOS_TEST_FIXTURES` 指定现有 iOS 集成测试的公开证书目录。使用 Xcode 27 和 [iOS 脚本依赖](../代码/项目代码/前端/iOS/Scripts/README.md#examples)构建模拟器 App 和 XCTest target。 |

GitHub 托管 macOS 流水线使用官方 arm64 镜像，iOS 语法检查专用 `xcode-27` 镜像。[GitHub Runner 镜像清单](https://github.com/actions/runner-images#available-images)

2026-11-28 本地验证通过 actionlint 和所有 `run` 步骤的 Bash 语法检查。Go 1.27.4 挂载 59 份外置后端测试，两套隔离 PostgreSQL 18 的迁移回归、vet 和三个程序编译通过。CLI 137 项通过、2 项需要外部环境而跳过。Node 24 的 Web 构建、Android Debug APK 和 55 项 JVM 测试、HarmonyOS 未签名 HAP、Xcode 27.2 的 iOS 模拟器与 XCTest 构建通过。Flutter 分析有一条既有 API 弃用提示，保留诊断，warning 和 error 仍会失败。

iOS 本机从隔离源码副本准备 54 个 Pods，并从原集成夹具提取公开证书。此次核验只构建 XCTest target。GitHub 托管与专用 runner 尚未执行这些工作流。

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>
