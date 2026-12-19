# JobsIM 客户端资产盘点

<img src="../../代码/项目代码/项目代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
  - [原生桌面客户端 · 2026-12-19](#native-desktop)
  - [总控工作台与宿主探针 · 2026-12-18](#admin-workbench)
  - [群聊预览、通话消息、强退与近距离回授 · 2026-12-17](#group-and-call-messages-20261217)
  - [iOS 通话授权、音频、后台语音与小窗 · 2026-12-17](#ios-voice-background-20261217)
  - [iOS 模拟器的 Mac 麦克风与摄像头 · 2026-12-17](#ios-mac-capture-20261217)
  - [iOS 前台来电、在线状态与聊天背景 · 2026-12-17](#ios-foreground-calls-20261217)
  - [私聊消息同步与语音、视频通话 · 2026-12-17](#direct-calls-20261217)
  - [宿主代注册与老师首次登录 · 2026-12-17](#host-teacher)
  - [宿主单聊授权与限时语音 · 2026-12-17](#host-voice)
  - [移动端好友申请、消息角标与头像上传 · 2026-12-12](#mobile-requests-badges-avatar-cancel)
  - [2026-11-26 iOS 首页、设置与资料](#ios-home-settings-profile-20261126)
  - [2026-11-26 iOS 联系人、资料与聊天交互](#ios-contact-chat-refinement-20261126)
  - [2026-11-27 基础版 iOS 交互与调试入口](#ios-foundation-ux-20261127)
  - [2026-11-27 基础版 iOS 聊天时间线、恢复与导航](#ios-chat-timeline-20261127)
  - [2026-11-27 基础版 iOS 离线访问、档案和设置](#ios-offline-profile-settings-20261127)
  - [2026-11-27 基础版 iOS 联系人、头像和 Tab](#ios-contacts-avatar-tabs-20261127)
  - [2026-11-27 基础版 iOS 消息、档案与头像一致性](#ios-profile-contact-avatar-20261127)
  - [2026-11-27 基础版 iOS 聊天输入栏与面板](#ios-chat-composer-panels-20261127)
  - [2026-11-27 基础版 iOS 档案、消息与语音调整](#ios-polish-voice-20261127)
  - [2026-11-27 iOS 语音硬件与运行时诊断](#ios-audio-hardware-lifecycle-20261127)
  - [2026-11-27 iOS 档案、导航图标与隐藏会话](#ios-profile-tabs-hidden-assets-20261127)
  - [基础版移动端排版与 iOS 截图反馈](#mobile-visual-refinement-assets-20261127)
  - [2026-11-28 iOS 二级搜索、聊天反馈与设置](#ios-search-composer-settings-assets-20261128)
  - [2026-11-28 iOS 登录设置、诊断与个人二维码](#ios-auth-settings-qr-assets-20261128)
  - [2026-11-28 iOS 日志详情、相册扫码和好友申请附件](#ios-qr-contact-request-assets-20261128)
  - [2026-11-28 iOS 认证、联系人及聊天补充](#ios-auth-profile-contact-index-assets-20261128)
  - [2026-11-28 iOS 双文件导入与认证反馈](#ios-auth-import-history-feedback-assets-20261128)
  - [2026-11-28 iOS 导入、头像与会话编辑](#ios-import-avatar-edit-assets-20261128)
  - [2026-11-28 头像与认证组件跨端 Demo](#avatar-auth-demos-assets-20261128)
  - [2026-11-28 iOS 头像视频、会话分类与聊天分享](#ios-avatar-chat-sharing-assets-20261128)
  - [2026-11-29 iOS 转发、聊天记录与资料定位](#ios-forward-local-timeline-20261129)
  - [2026-11-29 iOS 登录历史、录音与聊天组件](#ios-login-and-composer-refinement-20261129)
  - [头像轮播与联系人索引组件同步](#avatar-index-package-parity-assets-20261128)
  - [iOS 联系人索引布局与头像点按](#ios-contact-index-layout-avatar-20261129)
  - [2026-11-29 移动端个人中心、好友与聊天](#mobile-profile-chat-polish-assets-20261129)
  - [项目源码布局迁移](#project-code-relocation-assets-20261129)
  - [移动端构建回归](#mobile-build-regression-assets-20261128)
  - [基础版在线状态](#basic-peer-presence-assets)
  - [iOS 好友申请收阅、在线状态、联系人和群聊](#ios-incoming-media-and-presence-assets)
  - [2026-12-04 iOS 好友申请媒体九宫格](#ios-friend-request-media-grid-20261204)
  - [三端好友申请媒体九宫格](#mobile-friend-request-grid-20261204)
  - [iOS 开屏返回、联系人导航和视频首帧](#ios-startup-contact-video-feedback)
  - [iOS 好友申请分区、建群跳转和首启导航](#ios-friend-request-sections-and-first-launch)
  - [iOS 群设置、本机搜索和提及](#ios-group-settings-search-assets)
  - [iOS 消息动作、联系方式与失败提示](#ios-pins-recall-contact-errors-assets)
  - [业务 Web 会话工作区与桌面设置](#web-desktop-settings-layout)
  - [官网和部署访问入口](#web-deployment-entry-assets)
  - [官网首屏、偏好与图表](#website-presentation-deployment)
    - [蓝色气泡纸飞机图标](#jobs-toc-heading-50)
    - [官网入口与先前验证](#jobs-toc-heading-51)
  - [官网通信协议与 Web 常见问题](#communication-faq-assets)
  - [演示入口退役](#retired-product-demo-assets)
  - [iOS 档案、头像上传与切换账号](#ios-profile-signature-video-upload-assets)
  - [iOS 聊天组件源码目录](#ios-chat-source-layout)
  - [2026-12-12 iOS 语音时长、聊天输入与联系人](#ios-voice-composer-and-contacts-20261212)
  - [2026-12-12 iOS 聊天面板、消息可视区与语音发送](#ios-chat-panel-lifecycle-20261212)
  - [2026-12-12 iOS 联系人计数、建群、星标与聊天媒体](#ios-contact-inbox-and-chat-media-20261212)
  - [2026-12-12 移动端反馈与跨端核对](#jobsim-mobile-daily-parity-20261212)
  - [2026-12-11 移动端账号、个人中心及联系人快捷入口](#mobile-account-return-contact-assets)
  - [2026-12-12 好友申请、添加账号与聊天](#contact-request-and-chat-20261212)
  - [iOS 开屏、调试归零及头像并行保存](#ios-splash-and-debug-reset)
  - [iOS 聊天相册与举报媒体](#ios-chat-media-report-assets)
- [一、五端当前基线](#jobs-toc-heading-64)
- [二、默认值、存储与生命周期](#jobs-toc-heading-65)
- [三、功能入口与跨端行为盘点](#jobs-toc-heading-66)
  - [3.1、前台实时同步与弱网恢复](#foreground-live-sync)
    - [2026-12-03 单机同步和基础版视频通话](#single-node-sync-webrtc-assets)
  - [3.2、学术服务平台接入基线](#host-chat-inventory)
  - [3.3、JobsIMKits 原生接入](#jobsim-kits-native-assets)
- [四、第一阶段最短补齐切片](#phase-one-slices)
- [五、平台验证缺口与维护规则](#jobs-toc-heading-72)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

原五端基线始于 2026-11-18。新增两端按各自日期记录。功能补齐先依据本表，每次修改 App 在同一任务更新入口、行为、默认值、持久化、生命周期、源码位置、差异及验证。这里记录当前实现和证据边界，不替代[现行需求](../../需求/README.md)及 243 项[功能验收](../../需求/IM功能验收表.md/IM功能验收表.md)，不将第一阶段未交付事项改排后期。

“已验”只覆盖对应报告列明的构建、环境和用例；历史构建、主机替身、模拟器、真机与目标系统验证分别列出。各轮测试不累加为需求完成数。报告集中于[项目报告入口](../README.md)，源码说明、接口契约和工具入口保留原位。

**跨端移动数据库 · 2026-12-15**　[JobsMobileDB 独立资产与验证](../../JobsMobileDB/项目相关报告/README.md)和[当前三端查询基线](../跨端移动数据库/基线/README.md)使用隔离数据。12 个子仓和独立工程 `JobsOCBaseConfigDemo@ByPods` 均已接入，11 个工程已从首页实测。[独立示例与宿主测试](../../JobsMobileDB/项目相关报告/独立示例/README.md)按平台分别登记。JobsIM 在苹果、安卓、鸿蒙和浏览器端通过工具引入本地依赖，仅显式验证时打开独立样例库。苹果端在[依赖清单](../../代码/项目代码/项目代码/iOS/Podfile.deps)声明 `JobsByPods/JobsMobileDB@Pods`。[**CocoaPods**](https://cocoapods.org/) 锁定安装通过，两种模拟器架构均编译。隔离测试 1 项、原存储测试 11 项通过，组件两种配置各 2 项通过。默认启动、聊天读写、后台任务和设置不变，[逐仓验收](../../TODO/01-跨端移动数据库/03-JobsBaseConfig演示与验证/README.md#subrepo-checks)完成前不迁移。

### <span id="native-desktop">原生桌面客户端 · 2026-12-19</span>

[多账号与隔离检查](./原生桌面/iOS功能对照.md#account-switch)　左上角打开「切换账号」，末项「添加其他账户」。每个账号有独立的内存会话、草稿和待发项。切换先核验身份，退出当前账号回登录页。两端已用临时 HTTPS 服务联调，MacOS 另有原生离屏预览。

[桌面需求](../../需求/IM需求明细表.md/IM需求明细表.md#native-desktop) · [专项验收](../../需求/IM功能验收表.md/IM功能验收表.md#native-desktop)。原 Web、CLI、iOS、Android 和 HarmonyOS 已有工程。2026-12-18 至 19 日新增独立的 MacOS 和 WindowsOS 聊天应用，同一网关协议，分别编译。原五端的验收记录保持原适用范围。

<span id="desktop-debug-deployment">**桌面调试连接 · 2026-12-19**</span>　[需求](../../需求/IM需求明细表.md/IM需求明细表.md#desktop-debug-deployment) · [MacOS 构建](../../代码/项目代码/项目代码/MacOS/README.md#configuration) · [WindowsOS 构建](../../代码/项目代码/项目代码/WindowsOS/Build.ps1/README.md#debug)。两端从健康部署的 `frontend-build.json` 取地址和部署 ID。局域网调试同时携带项目公开 CA，系统信任的公网连接无需此证书。打开 Debug 登录或注册页后可直接输入账号。调试连接标有「调试」，默认收起，展开后可编辑或导入。手改地址解除绑定，清除关联 CA 和密码。Release 不携带调试地址和证书，通过独立的连接设置页配置。

| 核验项 | MacOS | WindowsOS |
| --- | --- | --- |
| 注入与刷新 | [构建阶段](../../代码/项目代码/项目代码/MacOS/Scripts/EmbedDeployment.rb)写入应用资源。[启动及返回前台](../../代码/项目代码/项目代码/MacOS/Sources/Desktop/DebugDeployment.swift)核对同机同一实例公开资料。手动编辑后保持用户输入，调试版使用独立偏好 | [构建器](../../代码/项目代码/项目代码/WindowsOS/BuildSupport/Program.cs)把公开配置写入 Debug 程序集。[启动时](../../代码/项目代码/项目代码/WindowsOS/DebugDeployment.cs)可更新同一实例。迁移到其他电脑后使用内嵌资料，地址变化后需重新构建 |
| 连接验证 | [测试](../../测试/前端/MacOS/IMDeploymentTests.swift)通过地址、证书指纹、换址、身份不符、独立系统信任与发布包隔离检查。签名及异地解压检查通过，已在本机启动 Debug，与原 Release 并行 | [测试](../../测试/前端/WindowsOS/DeploymentTests.cs)与[登录检查](../../测试/前端/WindowsOS/LoginTests.cs)等离线检查 37 项和成品配置核对 13 项均通过，含账号在多个地址下的密码清理、编译后程序集、证书、实例身份和发布隔离。解压核对 EXE、DLL 通过 |

**MacOS 后端目录兼容**　[调试部署要求](../../需求/IM需求明细表.md/IM需求明细表.md#guided-installation)覆盖 [iOS 及 MacOS 共用构建脚本](../../代码/项目代码/项目代码/iOS/Scripts/EmbedDeployment.rb)、MacOS 的本机刷新和 WindowsOS 在 Mac 上的交叉构建。默认查找 `~/Library/Application Support/` 下的 `JobsSoftwareProjects/IMServer/Instances` 和旧址 `JobsIM/Instances`。显式配置优先，两处同 ID 冲突则停止自动选择。构建时打包公开资料，运行时不改写部署引用。Windows 本机路径沿用原规则。三端构建脚本或构建器分别验证新址、旧址、目录全缺、同 ID 冲突、显式目录、显式收据和身份不符，21 项隔离检查通过。MacOS 离线运行时目录切换、冲突与跨实例拒绝通过，WindowsOS 离线用例 10 项通过。未重打完整安装包，恢复后的服务联调待验。

原版两端均做过只读 HTTPS 启动检查，正确实例通过，错误部署 ID 在发送登录凭据前被拒绝。未登录或创建真实用户。

<span id="desktop-login-flight">**桌面登录动效 · 2026-12-19**</span>　[需求](../../需求/IM需求明细表.md/IM需求明细表.md#desktop-login-flight) · [MacOS 离屏录制](./原生桌面/JobsIM-Flight.mp4)。[SwiftUI](../../代码/项目代码/项目代码/MacOS/Sources/Desktop/FlightMark.swift) 和 [WPF](../../代码/项目代码/项目代码/WindowsOS/FlightMark.cs) 按品牌图标绘制气泡、折面和渐隐尾迹。登录页出现时播放一次，1.2 秒后停止。位移缩至原来的 55%，纸飞机停稳后才显示蓝底，切换登录与注册不重播。减少动态效果或高对比度时静止。无持久状态，离开登录页停止。MacOS 已验轨迹、落点和浅深色离屏布局，预览使用示例地址。WindowsOS 已核对轨迹、XAML 和程序集，目标机窗口及动画待验。

| 入口及代码 | 默认值、交互、持久化和生命周期 | 证据及待核 |
| --- | --- | --- |
| [MacOS](../../代码/项目代码/项目代码/MacOS/README.md) · [代码地图](../../代码/项目代码/项目代码/MacOS/代码地图/README.md) | SwiftUI 和 AppKit 双栏窗口。Debug 自动配置连接，支持手填 HTTPS 或导入文件、选择实例 CA。主题和语言默认跟随系统，偏好保留语言、外观和上次成功地址。⌘N 新建、⌘F 搜索已加载记录、⌘Return 发送。会话约每 3 秒刷新，列表失败后约 6 秒重试。按会话保存内存草稿和待发消息。可撤回自己的消息 | [用例](../../测试/前端/MacOS/README.md)验证三账号协议、103 条消息跨页、断点补齐、旧消息撤回、双账号会话切换、草稿与退出清理。MacOS 14+ 通用包含 arm64 和 x86_64，已校验临时签名及解压完整性。[本机实测](../../测试/前端/MacOS/README.md#manual)覆盖调试分组收展、注入地址及 CA、注册切换、找回密码页往返和正式版登录设置。聊天页为 AppKit 离屏渲染，[浅色](./原生桌面/MacOS-浅色.png) · [深色](./原生桌面/MacOS-深色.png)。Intel 真机和完整窗口点击流程仍待核 |
| [WindowsOS](../../代码/项目代码/项目代码/WindowsOS/README.md) · [代码地图](../../代码/项目代码/项目代码/WindowsOS/代码地图/README.md) | C# 与 WPF 双栏窗口。Debug 自动配置连接，支持手填 HTTPS 和选择实例 CA，改变地址清空密码、动态验证码及证书。主题与语言默认跟随系统，字号、星标和提醒按账号保存。Enter 发送，Shift+Enter 换行。每 4 秒尝试刷新。加载新旧消息使用独立位置，按会话暂存草稿和待核对项，退出或关闭前提示 | [用例](../../测试/前端/WindowsOS/README.md)原版通过 10 项离线、31 项隔离服务检查，包含账号、好友申请、建群原单去重、尾页与增量、文本、附件和重试。Windows x64 自包含压缩包已在 MacOS 交叉构建，核对 EXE 与 DLL。Windows 目标机启动、键盘、窗口和主题仍待实测 |
| [官网](../../代码/项目官网/README.md#databases) | 在十种语言中介绍原生桌面试用范围，保留已有本地数据库条目。官网不分发本机调试包 | 官网构建及浏览器回归已核对十种语言、四种外观、三档页面尺寸和十张架构图 |

两端已对接注册、登录、动态验证码输入、联系人申请、私聊、建群、搜索、历史、文字与附件、失败重试及退出。消息刷新依赖运行中的客户端。登录会话、已加载消息及普通输入草稿仅在内存中。成功登录后可点用户名查看历史，记住密码默认关闭，保存时由系统钥匙串或 Windows 当前用户加密保护。结束进程后须重新登录，本地业务库、跨重启待发队列、系统推送、设备耐久收讫和音视频通话尚未接入。两端均未完成面向公众的签名发布。独立 HTTPS 实例使用合成账号，用毕已清理。

[登录、设置和 iOS 功能对照](./原生桌面/iOS功能对照.md#desktop-status)汇总源码入口、默认值、持久化范围和差异。MacOS 左下角点设置或按 ⌘,，WindowsOS 在右上角点设置或按 Ctrl + ,。已用隔离实例核对找回密码、资料和隐私、登录设备、在线、拉黑与解除、改密和注销撤销、举报、个人导出和文字云草稿。WindowsOS 当前窗口交互、DPAPI、两端系统权限与文件保存对话框待验。MacOS [浅色](./原生桌面/MacOS-设置-浅色.png)与[深色](./原生桌面/MacOS-设置-深色.png)为离屏预览。

| 2026-12-19 本机构建 | SHA-256 |
| --- | --- |
| `MacOS/Build/JobsIM-MacOS-Debug.zip` | `a58303321b9559162e5777eb059d2fcd0e882efea0caa16cde93e4f8a9fa2712` |
| `MacOS/Build/JobsIM-MacOS.zip` | `ce508053148786e7f9d33d1fce6826db6cefe093d1f420ed6592b5a3814d2fcb` |
| `WindowsOS/Dist/JobsIM-win-x64-Debug.zip` | `410c0b9d6ebcf7d84037a6ba7e645e0033ab0c742bf2ef8902e954e1c560bd3c` |
| `WindowsOS/Dist/JobsIM-win-x64.zip` | `d10d9bcbc7116e5920e4de4eab04b9103871a8ce4aaf26ccf1421dd33d36a8af` |

### <span id="admin-workbench">总控工作台与宿主探针 · 2026-12-18</span>

| 入口与源码 | 行为、默认值、存储与生命周期 | 验证与边界 |
| --- | --- | --- |
| [后台目录](../../代码/项目代码/项目代码/Web/Src/AdminWorkspace.tsx)与[工作台](../../代码/项目代码/项目代码/Web/Src/AdminWorkbench.tsx) | `/admin/` 默认工作台。菜单可收放，片段地址保留原栏目。按权限提供快捷入口，搜索栏目、角色和职责。环图按账号统计在线及离线。页面可见时每 5 秒取样，隐藏、离开、退出停止，重返立即取样。菜单和搜索仅在内存中。 | [真实隔离实例](../测试/前端/Web/20261218-总控工作台/隔离实测.png)登录后显示注册 2、在线 1、离线 1。十个角色均正常。核对深色、320 至 1440 像素宽度、菜单收放、搜索与浏览器后退。[夹具](../../测试/前端/Web/browser.cjs/admin-workbench.cjs)覆盖十语、[模拟告警](../测试/前端/Web/20261218-总控工作台/模拟告警.png)、过期、缺项、失联、统计不可用和自动恢复。 |
| <span id="admin-registrations">[注册用户表](../../代码/项目代码/项目代码/Web/Src/AdminRegistrations.tsx)</span> · [只读接口](../../代码/项目代码/后端/Go/admin_registrations.go) | 从[注册人数](../测试/前端/Web/20261219-注册用户/工作台.png)进入 `/admin/#admin-section-workbench/registered`。仅管理员可见。按注册时间倒序显示昵称、用户名、ID、时间与在线状态，每页 20 人。用户名可带 @，也可搜 ID。输入停顿 250 毫秒或回车发起查询，隐藏、切换或退出时取消旧请求，返回前台重读。查询仅在当前页面内存中，返回工作台保留原筛选。 | 隔离 HTTPS、真实服务及 PostgreSQL 19 使用 28 个测试账号。[明细](../测试/前端/Web/20261219-注册用户/注册用户.png)两页 20 与 8，无重复。3 个有效租约对应在线 2 人、离线 26 人。验证普通账号与匿名访问拒绝、[窄屏查找](../测试/前端/Web/20261219-注册用户/搜索.png)、清空、前进后退、刷新。[前端测试](../../测试/前端/Web/browser.cjs/admin-workbench.cjs)另覆盖 120 人跨页检索、迟到结果及十语。 |
| <span id="admin-service-cards">[服务卡片](../../代码/项目代码/项目代码/Web/Src/AdminWorkbench.css)与[侧栏布局](../../代码/项目代码/项目代码/Web/Src/AdminWorkspace.css)</span> | 桌面菜单按钮位于账号上方。卡片和字号加大，按宽度换列。精确指针悬停放大 5%，移出复原，无持久状态。减少动态效果时仅保留阴影。窄屏工作台恢复纵向滚动。 | 本轮以模拟数据验证。开发服务通过[浏览器回归](../../测试/前端/Web/browser.cjs/admin-workbench.cjs)，核对[悬停及侧栏](../测试/前端/Web/20261218-总控工作台/微服务卡片悬停.png)、复原和相邻卡片不移位。隔离构建（CSS `26ff620c971f`、JS `666320535954`，SHA-256 前缀）在 Chrome 验证 320 至 2114 像素、十语、明暗与跟随系统、[深色告警](../测试/前端/Web/20261218-总控工作台/深色告警悬停.png)和[触屏模拟滚至末卡](../测试/前端/Web/20261218-总控工作台/触屏末卡.png)。手机真机未验。 |
| [角色探针](../../代码/项目代码/后端/Go/monitor.go)与[授权接口](../../代码/项目代码/后端/Go/接口契约/README.md#service-monitor) | 网关和九个内部角色检查响应、连接池、数据库、消息流及最近 15 秒业务错误。仅保留内存中的最近错误时间。宿主凭据只在服务端，宿主响应排除人数。注册统计遵循现有在线租约。 | [后端回归](../../测试/后端/接口/monitor_test.go)及在线状态共 9 项在隔离数据库下通过竞态检测。双数据库和消息流实例验证账号增减状态、越权拒绝、停止消息流告警与恢复、两个宿主读取。调试设备截止时间按[同一时刻](../../代码/项目代码/后端/Go/sync_owner.go)传输，东八区同步分页由 500 恢复到 200。实际高负载阈值、正式宿主凭据与公网环境待验。 |
| [官网服务目录](../../代码/项目官网/index.html)和[共用翻译](../../代码/项目官网/translations.js) | `/website/#services` 展示名称和职责，不请求健康数据或展示端口。语言、主题沿用官网偏好。 | [官网实屏](../测试/前端/Web/20261218-总控工作台/官网微服务.png)与[浏览器回归](../../测试/前端/项目官网/browser.mjs)覆盖十语、四种外观选项和三档视口。 |
| <span id="website-products">[产品线](../../代码/项目官网/README.md#products)</span> · [正文](../../代码/项目官网/index.html) · [样式](../../代码/项目官网/space.css) | 页头、窄屏菜单和「多端接续」直达 `/website/#products`。四类七端附说明，原生桌面明确为试用版。下方为管理、部署和开发入口。复用官网语言与主题偏好，无新存储。 | [桌面](../测试/前端/项目官网/产品线-桌面.png)和[手机宽度](../测试/前端/项目官网/产品线-手机.png)使用 Chrome。核对十语、四种外观、320／390／1271／1440 像素视口、锚点刷新、静态中文及七个本地文档目标。未验证远端文档发布状态。 |
| [JobsMobileDB 板块](../../代码/项目官网/README.md#jobs-mobile-db) · [图示交互](../../代码/项目官网/website.js) | 进入板块即展示与「内部架构」同源的图。缩放与平移互相独立，切换语言或主题时重绘。「查看大图」保留原分享锚点。无新增偏好存储。 | Chrome 十语及 1440、390、320 像素视口通过。[桌面](../测试/前端/项目官网/JobsMobileDB板块-桌面.png) · [手机宽度](../测试/前端/项目官网/JobsMobileDB板块-手机.png)，未做手机真机验证。 |
| [两个组件官网](../../代码/项目官网/index.html) · [JobsIMKits 演示](../../JobsIMKits/Site/site.js) | 主站产品线和板块标题、子站互访共六处链接在新标签页打开，原页保留。单聊和聊天室按消息显示本地时间，切换语言和会话不改原时间，试发内容刷新即清空。语音接入步骤和可复制代码留在当前页。 | [浏览器回归](../../测试/前端/项目官网/pages.mjs)通过 Pages 与自托管两种构建，覆盖三个宽度、六处链接、时间和页内语音示例。未发起真实通话。[预览](../../测试/前端/项目官网/README.md#verified) |
| [自托管三站](../../代码/项目官网/README.md#self-hosted-sites) · [打包](../../代码/项目代码/项目代码/Web/vite.config.ts) · [网关](../../代码/项目代码/后端/Go/web.go) | 每次部署将两个子站打包到同一 Web 目录，在当前 HTTPS 域名下互访。固定文件缺失时阻止发布，验证五个页面及四个脚本后显示网址。 | 干净目录从锁文件构建通过。隔离 Go HTTPS 网关实测两站跳转、刷新、返回及 15 个文件字节一致。未在现有实例部署。 |
| <span id="website-pages">[静态官网发布](../../.github/workflows/jobsim-pages.yml)</span> · [构建](../../代码/项目官网/build.mjs) | `main` 每次推送及手动运行，路径 `/JobsIM/`，仅发布静态文件。版本栏两枚[技术徽标](../测试/前端/项目官网/桌面技术徽标.png)使用内嵌平台图形、可选文字及双色背景。自托管入口独立保留 | 主站[上次发布](https://github.com/JobsKits/JobsIM/actions/runs/50463892032)成功。本轮加入 [JobsIMKits](../测试/前端/项目官网/JobsIMKits-桌面.png) 和 [JobsMobileDB](../测试/前端/项目官网/JobsMobileDB-桌面.png) 两个子站。Node 24 独立安装、29 个文件比对、缺件与额外文件拦截及[三站跳转和刷新](../../测试/前端/项目官网/pages.mjs)均通过。[手机宽度预览及验证](../../测试/前端/项目官网/README.md#coverage)仅针对本地构建，待本轮推送后核对线上三站 |

Web 本地独立构建未绑定线上实例。入口脚本 `index-BgC8gyWM.js` 与样式 `index-CwRCq3P6.css` 的 SHA-256 前 16 位分别为 `889171e391091855`、`58185b528f2d17c9`，与注册用户隔离联调构建一致。独立官网预览脚本为 `adb0a7b62495b96a`。已更新本地构建目录。[工作台需求](../../需求/IM需求明细表.md/IM需求明细表.md#admin-workbench)

### <span id="group-and-call-messages-20261217">群聊预览、通话消息、强退与近距离回授 · 2026-12-17</span>

| 入口及代码 | 行为、默认值、持久化与生命周期 | 验证与边界 |
| --- | --- | --- |
| [联系人 → 群聊](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[消息筛选](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMConversationListState/IMConversationListState.swift)、[列表行](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMConversationCell/IMConversationCell.swift) | 群目录提供群名和成员资格。群名下取已接受的最新可见消息，右侧取同条消息创建时间并按聊天页时区显示。按账号、入群代次、本地清空线、删除及隐藏状态筛选。没有可见消息时两处留空，不复制到群目录或新增持久化。收到同步变更、重新进入时更新。 | JobsGo 本机只读核对显示群资料时间 22:12，消息时间 22:13。回环用例创建临时群并收「刚回家」，实测列表摘要和时间一致，检查空群、隐藏、入群代次变化及清空后消失。实际账号数据保留，未在该群发测试消息。 |
| 好友私聊发起语音或视频。[通话服务](../../代码/项目代码/后端/Go/rtc_calls.go)、[消息服务](../../代码/项目代码/后端/Go/rtc_messages.go)、[iOS 消息气泡](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift)、[Web 聊天](../../代码/项目代码/项目代码/Web/Src/App.tsx) | 受理时由发起人向对端发送一条记录，按呼叫编号去重。接听应答起计时，同条更新时长、已取消、已拒绝、未接听或中断。原始文本兼容旧端，iOS 用电话或摄像机图标和本地化状态。Web 隐藏编辑标记及操作。普通消息同步、撤回和留存边界继续适用。只保存记录，不保存音画或信令正文，不追补升级前的通话。 | [Go 用例](../../测试/后端/接口/rtc_calls_test.go) 7 项竞态检查通过。隔离双端实测首次响应丢失重试、正反向收发、取消、拒绝、两种通话时长与无轮询超时。iOS 双账号同步同一消息编号，群聊及通话等 14 项、后台语音 1 项、同步 34 项通过。 |
| [断连检测](../../代码/项目代码/项目代码/Web/Src/VideoCall.tsx)、[iOS 收尾](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMVideoCallVC.swift)、[Mac 麦克风](../../代码/项目代码/项目代码/iOS/Scripts/SimulatorCapture/JobsIMCapture.swift) | 已接通时从 ICE 或连接报告断连开始计 4.5 秒，恢复就撤销，确认失联后关闭并释放设备。有效终态优先于页面暂停。已接通的后台语音仍由原生心跳接管，服务器保留 40 秒单端心跳超时。Mac 上行针对持续或反复的窄带音跟踪频率并临时降低增益，结束即释放，无新增设置。 | [双浏览器测试](../../测试/前端/Web/video-call.cjs/README.md)模拟对端进程崩溃，约 10.3 秒后收起并可重拨。静音后对端能量降至量化底噪范围。模拟器切到「设置」约 43 秒后恢复。助手自检覆盖 160 毫秒回送、487.5 与 2417 Hz 合成共振。原实例健康和身份核对通过，iPhone 13 与 JobsGo 模拟器覆盖安装并启动，双方登录及在线租约有效。真实手机上划后的耗时和同室蜂鸣仍待现场复验。 |

### <span id="ios-voice-background-20261217">iOS 通话授权、音频、后台语音与小窗 · 2026-12-17</span>

| 入口与代码 | 行为、默认值、持久化与生命周期 | 本轮验证与边界 |
| --- | --- | --- |
| [原生通话页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMVideoCallVC.swift)和[音频会话](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMCallAudioSession.swift) | 聊天中拨号或明确接听，左上角无「取消」，加载卡住两秒后在底部显示「关闭」。真机仅向当前账号、实例和通话主页面开放相应权限。系统首次按设备询问，已允许或拒绝不重复询问，不在应用内另存决定。模拟器继续由 Mac 助手授权。 | [iOS 用例](../../测试/前端/iOS/README.md)核对首次、重复、拒绝与撤权的状态分支。iPhone 和 JobsGo 模拟器均已覆盖安装、启动，两个账号均有在线租约。实际连续拨号弹窗次数待用户设备复验。 |
| [后台能力](../../代码/项目代码/项目代码/iOS/JobsIM/Resource/Info.plist)、[通话状态](../../代码/项目代码/项目代码/Web/Src/NativeVideoCall.tsx)和[会话](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift) | 只保留已接通语音。切后台保留媒体与网页，网页心跳停止后由原生接管，回到前台恢复页面控制。系统允许时恢复被打断的音频。对端挂断、撤权、账户切换、通话过期或终止进程后结束。无新持久化，不向锁定的钥匙串写轮换凭据。视频及未接通的邀请仍在退后台时结束。 | 独立 iOS 27.3 模拟器切到「设置」43 秒后切回。合成语音经 WebRTC 传输，48 秒检查对端音频能量增加、连接仍在，远端挂断回收成功。共 8 项通话／界面与 34 项同步测试通过。真机锁屏长通话、系统打断待核。服务端单次最长 2 小时，锁屏时如凭据到期且不能安全续期会结束通话。 |
| [媒体](../../代码/项目代码/项目代码/Web/Src/VideoCall.tsx)、[Mac 采集](../../代码/项目代码/项目代码/iOS/Scripts/SimulatorCapture/JobsIMCapture.swift)和[小窗](../../代码/项目代码/项目代码/Web/Src/CallVideoGestures.tsx) | 只播放对方一路音频，本地预览不带声音。请求回声消除及降噪，关闭自动增益。Mac 对持续的窄带啸叫做自适应衰减。默认对方大画面、本地小窗，拖动限于安全区和通话按钮上方，轻点画面交换，再点恢复。不重建媒体轨道，不记忆位置。 | [双浏览器用例](../../测试/前端/Web/video-call.cjs/README.md)已验拖动、点按、旋转、媒体复用及播放恢复。助手 `--self-test` 的合成双音、漂移及类人声检查通过。用户录屏解码后静音，未测量实际尖声频率，近距离真机互听待核。 |

### <span id="ios-mac-capture-20261217">iOS 模拟器的 Mac 麦克风与摄像头 · 2026-12-17</span>

| 入口与实现 | 默认行为、生命周期与存储 | 验证范围 |
| --- | --- | --- |
| [模拟器构建](../../代码/项目代码/项目代码/iOS/Scripts/SimulatorCapture/Build.rb)、[Mac 助手](../../代码/项目代码/项目代码/iOS/Scripts/SimulatorCapture/SimulatorBroker.swift)和[本机部署](../../部署/MacOS/【MacOS】部署.command/README.md) | 有收据的模拟器构建安装并打开助手，优先使用工程团队的开发签名。Mac 本机部署只复用已安装的助手。待命只监听当前用户的本地套接字，检查模拟器进程路径与应用标识，不开放网络端口、不注册登录项。助手和构建摘要位于当前用户的 JobsIM 应用支持目录，权限由系统管理。 | 已核对签名、重复打开复用同一助手、部署脚本语法和缺失目录分支。本机局域网服务重新部署后收据与 CA 不变，通话页及脚本与构建逐字节一致。模拟器覆盖安装后数据库原文件保留，两个账号都续上了在线租约。iPhone 构建通过且不含助手。未实测 Mac 重启。 |
| [原生入口](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMVideoCallVC.swift)、[数据通道](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMSimulatorCapture.swift)、[采集](../../代码/项目代码/项目代码/iOS/Scripts/SimulatorCapture/JobsIMCapture.swift)和[媒体轨道](../../代码/项目代码/项目代码/Web/Src/SimulatorCapture.ts) | 模拟器私聊「＋」拨号或明确接听时采集。语音只开麦克风，视频另开摄像头，排除连续互通的手机。没有首批输入不拨号、不接通。模拟器拒绝网页默认模拟采集，真机、普通浏览器和 CLI 保持各自的设备路径。静音或关画面时阻断对应内容的发送。挂断、视频切后台、会话失效、网页进程退出、失去输入时关闭采集，音画不落盘。 | [iOS 隔离测试](../../测试/前端/iOS/README.md)已改为检查预览无本地音轨和指定画面颜色，临时对端收到邀请。浏览器隔离双端测试核对了接收音频能量、视频像素、拒权、断流与取消。设备所有者授权后，通过独立模拟器从本机 Mac 实采约 2.8 秒。收到 141 个音频包，逐包绝对峰值范围 0 至 1664，解码 43 帧 640 × 360 画面。采集子进程已退出。未呼叫用户账号，JobsMe 与 JobsGo 双向听感、回声及持续通话仍待核。 |

### <span id="ios-foreground-calls-20261217">iOS 前台来电、在线状态与聊天背景 · 2026-12-17</span>

| 入口与代码 | 行为、默认值和生命周期 | 本轮验证 |
| --- | --- | --- |
| [私聊工具栏](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)和[前台来电](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift) | 聊天页独立查询实例能力，限获权且可发消息的好友单聊。短时查询失败保留本页上次成功结果。主界面在前台每 2 秒检查来电，校验会话、账号、凭据族及邀请 ID。已有弹窗或正在转场时暂缓，离开前台停止检查。不保存来电记录。 | [独立 HTTPS 与模拟器联调](../../测试/前端/iOS/IMLifecycleTests.swift)依次覆盖联系人页收到视频、消息列表收到语音、暂停消息同步后的聊天页收到视频。核对接听前没有对方 SDP、拒接后回到原页，连续拨号在拒绝媒体权限后可退出。 |
| [全屏控制器](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMVideoCallVC.swift)和[通话视图](../../代码/项目代码/项目代码/Web/Src/NativeVideoCall.tsx) | 由底部全屏呈现，原导航栈保持不变。点入口即拨号，收到邀请后明确接听才申请设备。加载卡住时可从底部退出。显示对方身份、接听或拒绝、静音、挂断、视频小窗与通话时长。挂断或退出时释放采集与页面。已接通语音的[后台行为](#ios-voice-background-20261217)单列。旧桥接和 CLI 保持原流程。 | [双端浏览器测试](../../测试/前端/Web/video-call.cjs/README.md)使用合成音视频与实际 HTTPS 信令，检查双向媒体、计时、头像、小窗、拒接及释放。本轮 iOS 5 项选测通过。实机双向音视频、跨网中继仍待验。未实现锁屏或进程关闭后的系统来电。 |
| [同步协调器](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSyncCoordinator/IMSyncCoordinator.swift)、[会话](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift)和[在线租约](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMPresence/IMPresence.swift) | 场景和应用前台回调共用启停逻辑。当前会话完成有效同步即可结束连接等待，长连接状态单独判断。前台租约每 30 秒更新，失败按 2、4、8、16、30 秒重试。续期重绑，换号或后台撤租。私聊每 5 秒查在线状态，独立于位置刷新。[联系人](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)和[消息列表](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMListVC/IMListVC.swift)也在查询失败时隐藏指示。客户端状态只在内存中保留。 | [34 项注入回归](../../测试/前端/iOS/IMAuthoritativeSyncTests.swift)通过，含前台恢复、失效回包、凭据轮换、心跳失败重试及换号。已在本机现有服务更新通话资源，签名校验后覆盖安装 iPhone 和原模拟器，两个账号均观察到有效租约续期。截图当时的瞬时网络及权限事件无法从当前状态还原。 |
| [聊天背景](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatWallpaper/IMChatWallpaper.swift) | 16 种线稿按 42 × 38 点间距错行平铺，整体倾斜 18°，密度约为原来的 2.1 倍。微小偏移固定，主题变化清除内存缓存，不新增设置或持久化。 | 4 种视口的网格覆盖验证通过。下列预览来自独立模拟器，均为临时测试账号。 |

[浅色聊天](./20261217-iOS前台通话/Private-tools.png) · [深色聊天](./20261217-iOS前台通话/Private-tools-dark.png) · [语音来电](./20261217-iOS前台通话/Incoming-1-audio.png) · [视频来电](./20261217-iOS前台通话/Incoming-2-video.png)

### <span id="direct-calls-20261217">私聊消息同步与语音、视频通话 · 2026-12-17</span>

| 入口与实现 | 默认行为、存储与生命周期 | 本轮验证和限制 |
| --- | --- | --- |
| [归零脚本](../../部署/公共组件/数据库数据归零/reset.sql)、[调试归零](../../代码/项目代码/后端/Go/debug_data_reset_storage.go)、[同步导入](../../代码/项目代码/后端/Go/sync_service.go) | 原流程清空事件后留下不连续的同步进度。归零事务现将来源时钟记到 `reset_revision`，同时推进发布位置。旧库默认边界为 0，只允许越过已确认归零的前缀。保留事件中间缺号仍中止整页。 | [独立数据库回归](../../测试/部署/MacOS/数据库数据归零.py)覆盖有无备份、旧库缺列和空发布表，核对重建后的注册、快照与发布。[后端默认回归](../../测试/后端/接口/sync_snapshot_test.go)共加载 66 份外置测试文件，通过默认集，环境限定项目另计。本机升级前做加密备份，核对留存事件连续后只修复同步元数据，未执行归零。原接收端恢复了 4 条历史消息，随后收到 1 条新消息。 |
| iOS [聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[发送会话](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift)、[原单存储](../../代码/项目代码/项目代码/iOS/JobsByPods/JobsIMStorage/Core/IMLocalStore/IMLocalStore.swift)、[气泡](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift) | 首次同步待建立或来源进度不完整时，当前页仅补显本人刚提交的原单。待发原单持久化，临时文字确认保存在当前会话内存中，恢复同步、离开、换号或失权后清除。服务器确认与对方收讫分开，手动重试先查原单。 | 31 项注入测试通过。[独立模拟器](../../测试/前端/iOS/IMLifecycleTests.swift)用新账号交友，实际触发发送按钮，核对气泡、原单清空、双端消息 ID 一致，再次同步各一条。已覆盖安装本机连接的 iPhone 和原模拟器，保留账号与历史。未读取真机聊天正文。 |
| iOS [通话页面](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMVideoCallVC.swift)、[Web 私聊](../../代码/项目代码/项目代码/Web/Src/App.tsx)、[媒体](../../代码/项目代码/项目代码/Web/Src/VideoCall.tsx)、[原生桥接](../../代码/项目代码/项目代码/Web/Src/NativeVideoCall.tsx)、[服务端信令](../../代码/项目代码/后端/Go/rtc_calls.go) | 获权私聊按能力显示相邻的视频和语音入口。iOS 通过[前台统一入口](#ios-foreground-calls-20261217)查看来电，通话页面按实例、主机名和端口异步验证证书。语音只协商音频，视频含音频与视频。缺省模式沿用视频，旧端不接收语音邀请。挂断、离页、撤权时收回媒体，通话状态在服务内存中维护，不录制。Android 和 HarmonyOS 保留视频入口。 | iOS 8 项选测通过，含真实 WKWebView 加载、标题、信令、两按钮同排相邻与点击、证书反例。Web 类型检查、生产构建和[双浏览器联调](../../测试/前端/Web/video-call.cjs/README.md)通过，模拟设备核对双向媒体、拒绝授权、模式隔离、静音和释放。真机之间双向音视频、跨网 TURN 待验。 |
| [CLI 命令](../../代码/项目代码/项目代码/CLI/README.md#cli-calls)、[设备检测](../../代码/项目代码/项目代码/CLI/cmd/jobsim/call_devices.js)、[临时入口](../../代码/项目代码/项目代码/CLI/cmd/jobsim/call_bridge.go) | `audio-call`、`video-call`、`answer-call` 在单聊内加前缀 `/`。默认不监听来电。仅本机桌面按需打开临时回环检测页，登录凭据留在终端。麦克风及音频输出均须可用，视频另查摄像头。检测后释放测试轨道，通过并确认才拨号或接听。失败、超时或退出时关闭入口。 | [CLI 回归](../../测试/CLI/calls_test.go)通过 160 项，环境跳过 2 项。隔离浏览器模拟设备验证语音一路、视频音画各一路，缺音频输出时没有发起呼叫。真实音频设备、其他桌面系统待验。 |

### <span id="host-teacher">宿主代注册与老师首次登录 · 2026-12-17</span>

| 入口与源码 | 默认值、行为、持久化与生命周期 | 验证范围 |
| --- | --- | --- |
| [注册和验密](../../代码/项目代码/后端/Go/host_teacher.go)、[首次登录](../../代码/项目代码/后端/Go/identity.go)、[网页表单](../../代码/项目代码/项目代码/Web/Src/App.tsx) | 宿主服务默认关闭。代注册需受信服务端及已映射的管理员专用身份。初始密码首次交付，重试和查询无密码。数据库保存宿主账号绑定、注册请求、密码哈希与首次改密标志。替换密码与签发会话同时生效。离开表单清除登录凭据，未改密不能使用聊天或宿主验密。 | [配置网关回归](../../测试/后端/接口/host_teacher_test.go)及后端 65 份外置测试默认集通过，门禁项仍按环境跳过。[真实回环 HTTPS 测试](../../测试/前端/Web/browser.cjs/host-teacher.cjs)以 390 像素宽浏览器实测拒绝越权、一次交付和重试、强制改密、绑定用户名、旧密码失效、新密码登录、宿主验密、协调员及师生配对。生产部署和原生客户端首登界面未验。 |
| [Flutter 聊天面板](../../JobsIMKits/Flutter/JobsIMHostChat/lib/jobsim_host_chat.dart) | 气泡按消息归属和宿主主题取色，空列表居中区分加载中和暂无消息。输入框支持一至三行，发送按钮使用主题填充色。消息由 JobsIM 保存，界面沿用宿主提供的语言与面板生命周期。 | 源码已核对，宿主界面验证范围见[学术服务平台资产盘点](../../../学术服务平台/项目相关报告/桌面与Web资产盘点.md)。 |

### <span id="host-voice">宿主单聊授权与限时语音 · 2026-12-17</span>

| 入口与源码 | 默认值、行为、持久化与生命周期 | 验证范围 |
| --- | --- | --- |
| [宿主账号与消息](../../代码/项目代码/后端/Go/host_chat.go)、[隔离配对](../../代码/项目代码/后端/Go/host_chat_debug.go) | `lookup` 校验真实用户名与用户 ID。正式环境使用显式账号映射和已获准的联系人关系。隔离调试按宿主 ID 复用专用账号，非客服配对需受信宿主显式授权。文字消息按原发送意图去重并保存在 JobsIM。 | MacOS 独立回环 HTTPS 实例验证两个新注册身份双向开聊、接收离线留言、重复提交返回相同消息编号。 |
| [Web 单聊](../../JobsIMKits/Web/JobsIMHostChat.js)、[网关信令与计时](../../代码/项目代码/后端/Go/host_voice.go)、[宿主契约](../../代码/项目代码/后端/Go/接口契约/README.md#host-chat-implementation) | 默认关闭。宿主在每次请求中授权通话对象、范围和时长。只协商一路音频。首次应答时间写入实例私有 `HostVoice` 目录，重拨沿用截止时间。最后 5 秒提示三声，到期、撤权响应或离开页面时停止音轨和连接。 | [Go 回归](../../测试/后端/接口/host_voice_test.go)验证 900 秒及 960 秒额度、重启、重拨、跨授权和跨设备隔离、禁用视频。宿主语音、聊天、调试身份专项通过竞态检测。64 份后端外置测试的默认集通过，有环境门禁的测试按运行器跳过。[浏览器双端联调](../../测试/前端/Web/browser.cjs/host-voice.cjs)在 390 和 900 像素页面用模拟麦克风，分别运行 9 秒加速额度和完整 900 秒额度，实测双向 WebRTC 音轨播放、倒计时、每端三次提示音调度、断开与耗尽。模拟宿主撤权后两个已打开的页面均停止通话并释放音轨。 |

已核对 MacOS 部署构建的网关脚本与组件源码逐字节一致。公网跨网 TURN、真人扬声器听感、真机后台待核。该入口限 Web 前台单聊。客户端执行断开，网关拒绝逾期信令，点对点媒体未经过强制断流的中继。

### <span id="mobile-requests-badges-avatar-cancel">移动端好友申请、消息角标与头像上传 · 2026-12-12</span>

| 入口 | 默认行为、状态归属和生命周期 |
| --- | --- |
| 联系人 Tab → 新的朋友 → 好友申请 | 数字只统计当前账号收到且仍需处理的申请。成功处理后更新角标；最后一条处理完成自动返回联系人，零时隐藏角标。单纯进入空列表或处理失败时留在当前页。 |
| 第二个 Tab「消息」 | 右上角显示未处理的接收消息数。长按触发平台支持的触感和声音，从该 Tab 上方打开带箭头的「全部已读」菜单。清除动作按当前账号、本机记录，重复同步同批消息时继续生效。有新消息时重新显示数字。逐会话未读和服务端阅读回执按原有阅读动作更新。 |
| 聊天页 → 输入框／表情面板 | 单个表情、组合表情和带文字的表情可发送。同步或查询发送凭据的过程中省略周期性只读文案。发送仍受服务端会话权限约束，真正失权时保留草稿。 |
| 个人中心 → 用户名旁上传图标 | 准备或传输时可点开「是否取消上传？」。左侧「继续上传」关闭对话框，右侧「取消上传」中止本次任务。已开始的上传按原账号与请求 ID 对账；服务端已发布的结果以实际资料为准。 |

| 端 | 实现入口 | 本轮验证 |
| --- | --- | --- |
| iOS | [底部 Tab](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift)、[好友申请](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift)、[聊天输入](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[头像传输](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMAvatarService/IMAvatarService.swift) | iOS 27.2 模拟器 19 项个人状态回归通过，覆盖服务端已确认但尚未下载的未读消息。界面和宿主测试验证了拒绝倒数第二条后留页、接受最后一条后返回、双层角标状态及账号隔离。界面测试实际长按「消息」并点「全部已读」，在聊天中发送单个 😀 和「Hello😀」，核对气泡正文。模拟器从系统相册选择约 59 MiB、56 秒的有声视频，实测点击指示器、左侧继续、再次点开并从右侧取消；取消后 VoiceOver 同时移除该入口。另用限速的本机 HTTPS 服务验证 32 MiB 文件传输中取消，服务端实际收到约 752 KiB 即断流，恢复两次后原单总共只上传一次。[宿主测试](../../测试/前端/iOS/IMPersonalStateTests.swift) · [界面测试](../../测试/前端/iOS/UI/IMUITests.swift) |
| Android | [底栏菜单](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/MobileNavigationItems.kt)、[聊天状态](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatModel.kt)、[头像来源](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/AvatarSource.kt) | 55 项单元测试和 API 36 模拟器 6 项专项回归通过，含申请处理成败、角标持久化与账号隔离、纯表情及混排发送、MP4 去音轨、取消与断网后按原单重试。Android 头像视频时长最多 60 秒、长边最多 720 像素、封装后最多 64 MiB，超过时提示重新选择。 |
| 鸿蒙 | [ArkUI 页面](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/pages/Index.ets)、[头像传输](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/Data/AvatarTransfer.ets) | 未签名 HAP 构建和 37 项主机同步回归通过。两种带声 MP4 经过重封装，逐帧哈希一致，服务端可识别输出。高清素材走系统转码。设备选择器、硬件转码、气泡落点和声振待真机验收。 |
| 移动 Web | [消息 Tab](../../代码/项目代码/项目代码/Web/Src/MessageTab.tsx)、[申请与上传入口](../../代码/项目代码/项目代码/Web/Src/App.tsx)、[头像文件](../../代码/项目代码/项目代码/Web/Src/AvatarFile.ts) | TypeScript 与发布构建通过。Chromium 移动视口 66 项回归通过，含切换账号后补交取消、重复点击发送、缺少凭据时取得授权和权限拒绝时留稿。头像支持符合服务端尺寸与时长限制的静音 MP4，浏览器端已验证海报与视频封装。触感和音效取决于浏览器与设备设置。[交互回归](../../测试/前端/Web/h5-browser.cjs/mobile-interactions.cjs) |
| 服务端 | [头像操作](../../代码/项目代码/后端/Go/avatar.go)、[接口契约](../../代码/项目代码/后端/Go/接口契约/README.md) | 独立 HTTPS、PostgreSQL 和 NATS 环境验证了取消先于上传、准备中取消、已发布后取消、重复取消，以及两账号使用同一请求 ID 时的隔离。Go 包测试通过。头像与举报专项新增流式上传中取消用例，本轮 78 条 HTTP 断言通过。[接口回归](../../测试/后端/接口/avatar_reports.py) |

<span id="ios-swift-events-and-lazy-controls">2026-12-12 · iOS 聊天交互与 Swift 控件生命周期</span>

| 入口 | 行为与生命周期 | 源码与验证 |
| --- | --- | --- |
| 聊天页 → 长按标题，或 VoiceOver → 聊天设置 | 标题首次创建时挂到导航栏，绑定一个长按手势和一个本地化无障碍动作。会话资料、在线状态及多选变化时更新原视图的标题。消息单元格复用时按当前可见的昵称、气泡和撤回提示更新朗读顺序。 | 模拟器验证标题通知刷新、长按打开设置、定位收到的消息正文、头像与两条消息的置顶操作。[聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [消息单元格](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift) |
| 发送、附件、录音、表情与转发 | 按钮和面板首次创建时绑定手势与闭包，显隐、录音状态和发送权限跟随会话。恢复草稿后才启用输入框代理。 | JobsIM 的 Swift 业务和独立 Swift Kit 中 `#selector` 为零。Kit 在独立模拟器宿主中通过 10 项断言，实际触发了输入、发送、重试、选图和刷新。[输入面板](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatComposerPanels/IMChatComposerPanels.swift) · [Swift Kit](../../JobsIMKits/iOS/Swift/Core/JobsIMSwiftChatPanel.swift) |

本轮在 iOS 27.2 模拟器上通过 32 项不同的 App 回归，含 8 项界面操作。Swift Kit 的 10 项断言单独统计。另有 7 项依赖隔离 HTTPS 环境的用例未通过，6 项连接测试端口 20443 时被拒绝，1 项缺少前序界面用例生成的资料。现有联调证书已过期，本轮未完成真服务及真机验收。

<span id="ios-swift-compiler-warnings">2026-12-12 · iOS 编译警告与共享组件</span>

| 入口 | 行为与源码 | 验证 |
| --- | --- | --- |
| 头像 → 从相册选择 | 异步读取照片或视频时弱引用发起页面。界面释放后，视频失败分支仍清理暂存文件。图片解码和提示保留原有主线程回调。[头像选择器](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAvatarVC/IMAvatarSourceChooser.swift) | 模拟器通过静态头像和动态 GIF 解码。真实 HTTPS 隔离实例验证了本人头像加载、控件复用和切换账号后清图，陌生账号读取头像收到 HTTP 403 和 AVATAR_FORBIDDEN。[头像用例](../../测试/前端/iOS/IMCompletionTests.swift) |
| 聊天 → 录音播放，转发记录 → 语音 | 页面首次使用时创建播放器并绑定状态。播放条用同一条链设置主题、朗读标签、三个操作和最小高度。登录账号候选浮层复用原数据源、箭头方向和圆角。[聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [账号候选列表](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAuthVC/IMAuthUsernameSuggestions.swift) | 模拟器通过录音发出后播放、转发记录行内播放、旧播放取消和键盘上方候选选取。共享播放组件的 5 项原有 XCTest 及增补的回调解绑、弱引用释放验证均通过。 |
| App 与 Pod 资源打包 | CocoaPods 在 App 源目录发现宿主图集，并合并依赖显式声明的资源。后续安装依赖会恢复相同设置。[Pod 集成](../../代码/项目代码/项目代码/iOS/Podfile) | 最终目录包含 AppIcon、Logo、LaunchSunrise 和 12 个 BMPlayer 图像，图集重名与缺少 AccentColor 的提示已清除。 |

Debug 模拟器全量编译统计按源文件、行号与诊断去重。App 原有 11 处、自有传输 Pod 6 处、App 测试 7 处、Swift 基座共享 Pod 82 处，复编这四类均为 0。Release 模拟器和未签名 iPhone Debug 构建也通过，自有源码诊断均为 0。另对主工程以外的 8 个编译单元进行了严格编译和链接，覆盖 Swift 与 Objective-C 两套 Kit 及各自测试宿主、macOS 钥匙串助手和诊断程序的 arm64 与 x86_64 架构。最终模拟器回归共 16 项通过，其中 15 项使用本地测试数据，1 项连接新建的隔离 HTTPS 实例。Debug 冷构建仍有 151 处带源码位置的第三方警告，另有 Xcode 工具链搜索路径与 XCTest 最低系统版本等提示。

<span id="ios-theme-palette-and-notifications">2026-12-12 · iOS 主题色与通知</span>

| 入口 | 生效方式 | 验证 |
| --- | --- | --- |
| 设置 → 主题切换 | 沿用 `theme` 偏好，默认跟随系统。手动选择就地更新窗口，系统模式读取窗口场景外观；新窗口创建时应用当前选择。Swift 基座仅从 IMThemeModes.json 装载可用模式，自定义色值由 Swift 色表提供。页面继续使用 `IMUI` 或 `IMAuthAppearance` 的语义颜色，边框、位图等随有效外观刷新。 | iOS 27.2 模拟器通过设置循环、语言切换后返回、联系人搜索明暗、空态与输入对比度检查。真实窗口场景的系统外观切换同步更新已创建的共享 UILabel，并验证重复选择同一模式不会再次发送通知。[主题色表](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMUI/IMUI+ThemeColors.swift) · [窗口主题入口](../../代码/项目代码/项目代码/iOS/JobsIM/App/IMThemePreference/IMThemePreference.swift) |
| 进程内通知 | 使用 Swift 基座 JobsByUIKit 收发，保留原通知名、载荷和发送对象过滤。页面按原生命周期解绑，认证背景的闭包订阅由视图持有，随视图释放。 | App 自有 Swift 中直接使用 `NotificationCenter.default` 的调用为 0。主题与通知选测去重 19 项通过，含隔离内存宿主的 12 项记住账号测试。候选列表测试使用真实窗口场景验证键盘坐标与输入点击。[测试源码](../../测试/前端/iOS/IMRememberedLoginTests.swift) |

2026-12-12 核对 iOS 演示主机资源退役。JobsIM 同步目录剩余 6 条成员资格例外均能定位到磁盘文件。新建或迁移旧工程时，生成器清除已退役的路径引用。JobsIM 工作区 Debug 模拟器构建保留了部署地址与资源目录编译产物，App 内无旧描述文件。在保留旧文件的隔离工程中，Debug 和 Release 均排除了该文件，正常对照资源仍随包交付。[iOS 工程生成与排除规则](../../代码/项目代码/项目代码/iOS/Scripts/README.md#project-model)

当前iOS读取[UI整改盘点](../测试/前端/iOS/20261118-UI整改/README.md)：build-31冻结185输入0漂移，118隔离单元及同候选4模拟器UI均0失败；当前认证交互、退出注册、系统picker私有材料实际渲染，以及真实Mac普通认证／小林单聊／单浮标退出在该轮通过。build-22十项UI及UI11～19失败保留其冻结范围。device-build-9构建及严格验签已过，安装因手机断连报CoreDevice 4016，未标新包已装；手机device-build-7升级安装／普通启动及60.284秒同PID复核保留；下表分列源码、实测和待核，完整iPhone业务／GIF上传播放／视频后台生命周期、真实管理员MFA与未决重新验证UI及243主项不外推通过。

当前部署与 Web 视口优先读取[部署需求对照](../测试/部署/20261118-成对部署反部署/README.md)及[手机 H5 验证](../测试/前端/Web/20261118-H5适配/README.md)。此前源码与证据按各自冻结输入解释。

2026-11-30 的六系统部署／反部署入口接入 URL 绿下划线及禁色降级。当轮 MacOS 与 Windows 下载按阶段报告等待，Linux 保留 curl 实际输出。现行下载见下表。MacOS 和 Linux 在持有当前实例锁且停止旧资源后，先启动守护再进入服务准备。MacOS 宿主隔离夹具已核对主 Shell 遇 SIGKILL 时启动守护按归属回收，URL 样式、纯文本记录和准时反馈另行核对。各目标机真实部署、系统关窗及 Windows 原生控制台仍待验证。[部署说明](../../部署/README.md)

六系统的 Web 源码定位优先采用 `代码/项目代码/项目代码/Web`，整个目录缺失时兼容旧布局。MacOS 和 Windows 宿主调试用同一目录构建页面并核对网关的聊天组件。MacOS 已用当前工作树完成 TypeScript 和 Vite 临时构建，验证构建产物的聊天组件与源码逐字节一致。正式实例启动及 Windows、Linux 原生目标机部署另行验收。[Web 部署说明](../../部署/README.md#web-entries)

接入学术服务平台时，Web 与 Flutter 组件先暂存所选图片。点击发送后，`send_image` 将可选的 `text` 与附件写入同一条消息，重试复用客户端 ID。商城按授权会话显示客户名和「客服」，自动加载图片，切换会话清空本地草稿。隔离回环验证双方收发、图片字节、幂等和冲突，浏览器及 Flutter 组件回归通过。公网与实体设备待验。

学术服务平台联合调试中，受信宿主首次打开「联系客服」时按注册用户 ID 创建独立的 JobsIM 调试账号，并建立与预设协调员的关系。映射由当前调试实例派生，重试复用同一账号，消息和关系随该实例数据保存。入口为 Go `host_chat.go` 和 `host_chat_debug.go`，正式宿主继续使用显式映射。MacOS 实际双服务 HTTPS 验证两个新注册用户分别打开、重复打开、收发消息及越权访问拒绝，Windows 调试启动待实机验证。

<span id="ios-oc-jobsim-layout"></span>独立 iOS 工程的「消息」与聊天页采用 Jobs 自有 Objective-C Demo 的布局。消息列表使用紧凑会话行、单行摘要、右侧时间和从文字列起始的分割线，通过原生下拉控件重新同步。聊天页显示居中会话名、发送者、左右气泡、时间及底部输入区。三 Tab 的导航、搜索／过滤、附件和已保存草稿沿用产品入口。正式账号从会话投影和获权成员资料读取内容，Debug 自动化测试可通过启动参数使用隔离夹具。发行包使用真实实例通信。

iOS认证默认背景已随包放入[AuthBackground.jpg](../../代码/项目代码/前端/iOS/JobsIM/Resource/AuthMedia/AuthBackground.jpg)，James Wheeler的2017年[Pexels原片](https://www.pexels.com/photo/lake-and-mountain-417074/)，来源及CC0记录见[Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Pexels-james-wheeler-417074.jpg)。iconfont未找到适用整幅背景后采用该可追溯照片；JPEG 4226×2847、SHA1 `68404a772e167a8232dfa6489760206b9b3dfcf1`与原件一致，已查看主体。运行本地ImageIO最长边1600缩采样，不请求外链；源码支持打包视频但本次未交付或实播视频。

MacOS部署／反部署选择器与后台网页菜单使用备用屏全屏重绘；Esc收起、回车重开保留服务，Ctrl+C显式传中断标记并沿原控制器收尾。界面状态只属当前控制器进程，不持久化；旧运行会话不会热载入新函数。[菜单缩放专项](../测试/部署/MacOS/20261118-终端菜单缩放/README.md)已验两份入口14组真实PTY／resize与按键，终端图形拖拽仍待核；未重启用户服务，也未重跑数据库部署集成。

原[源码回归](../测试/回归/20261118-全项目回归/README.md)与[此前回归与补缺](../测试/回归/20261116-全项目回归/README.md)分别保留其冻结输入范围。下表是该轮源码及实际证据增量；后文历史固定包仍只证明各自范围，不追认最新源。完整 I、243 项、真机与五端真实互通未因此验收。

早期后端／部署证据：[独立双物理PG＋9生产角色＋JetStream的严格HTTPS](../测试/回归/20261116-全项目回归/后端-部署.md)通过55项核心HTTP与60个新增HTTP／语义断言，含草稿、S2页摘要／validate、普通文本与草稿正式ZIP、主动改密拒旧。117个顶层Go方法中108通过／9专域跳过／0失败，143通过事件包含子项不累加。四份Unix部署脚本关闭socket、六份TLS生成／严格验证与残缺材料保留同步，该历史回归未启停用户原实例，且其测试服务当时均已停。2026-11-17另由原入口成功启动用户默认实例，见[脱敏证据](../实现进度/20261116-剩余能力闭环/默认实例启动.json)，该实例未造测试账号／消息，该轮结束时保留运行。上述117项是原回归候选；新增[剩余能力闭环](../实现进度/20261116-剩余能力闭环/README.md)另记，包含四图形端改密、正文／媒体清理、群治理及恢复／注销实施，不能沿用旧摘要称新源全验。Linux／Windows目标机仍未验。

| 端／入口 | 当前行为、默认与生命周期 | 持久化／差异与源码 | 实际验证及待核 |
| --- | --- | --- | --- |
| Windows 宿主隔离调试 | 从 `host-run -State <独立绝对目录> -Yes` 进入；仅监听回环，复用已准备工具，默认自动分配专用端口。绕过普通部署菜单与归零入口，由配对 `stop` 定向回收会话。 | 专用目录保持业务 PostgreSQL、独立 journal、NATS、CA、合成调试账号及端口收据。发布前核对严格 HTTPS、实际网关组件与部署身份；退场撤回本轮私有就绪文件。 [Windows 入口](../../部署/Windows/README.md#host-chat-debug-deployment) · [共享 ACL 适配](../../代码/项目代码/后端/Go/host_chat_debug.go) | macOS PowerShell 生命周期隔离验证 50/50；macOS Go 回归通过，Windows x64／ARM64 后端以及 ACL 回归程序交叉编译通过。Windows 原生控制台、NTFS ACL、受管数据库及学术平台真实联调待验。 |
| 六系统调试访问与同网资料 | 默认「局域网 IP（同网真机，默认）」。第二项在独立公开确认后等待 Cloudflare 分配域名及注册连接，注册后在 60 秒内重试临时 DNS、连接或边缘网关错误。公网 API、部署身份及页面通过校验后显示临时域名。MacOS 在交互终端逐秒显示公网 HTTPS 探测已等待的时间，结束后记录总用时。临时穿透等待超时时用 fzf 继续等待当前进程、重建或回退。进程退出后提供重建和回退，域名申请限流时显示 HTTP 429。回退后可从运行菜单打开局域网页面或重试穿透。两项均在本机就绪后提供同网连接与 Debug 构建资料。ngrok 移至同网运行菜单，独立确认后限时仅分享公开 CA。 | `frontend-build.json` 和 `phone-connection.json` 保留局域网来源及本轮实例信息。Tunnel 启用后只切换面向公网的 `connection.json`、网页入口及对应二维码。公网请求受严格来源规则，同网下载只服务匹配的 HTTPS 私有直连。退出回收会话资料与隧道，实例数据和 CA 由部署实例持久化。[六系统部署入口](../../部署/README.md#systems) · [调试访问说明](../../部署/README.md#debug-access) · [网关下载](../../代码/项目代码/后端/Go/lan_connection.go) | Go 定向测试通过，涵盖 Tunnel 生效后的局域网连接、代理请求拒绝、CA 字节和本机审批。此前 MacOS 成对脚本隔离回归 108 项、Windows PowerShell 宿主回归 55 项、Linux 四平台宿主定向隔离 37 项通过。覆盖两项菜单、同网资料、ngrok 独立确认和穿透退场。本轮 MacOS 成对脚本隔离检查 116 项通过，其中 6 项穿透专项覆盖等待注册、DNS 及边缘错误后恢复、超时、证书和实例身份校验。 Windows PowerShell 宿主隔离 56 项通过。Linux 四平台宿主定向 15 项通过。Linux 整套宿主检查 101 通过、13 失败、6 跳过，13 个既有夹具失败已在修改前的实现上逐项复现。当前运行会话的局域网 HTTPS 与实体 iPhone 连接文件及证书的读回核对通过，App 内选址和连接待验。本轮 MacOS 两入口的真实 fzf 伪终端按键 8 项通过，MacOS、Linux、PowerShell 隔离夹具覆盖同域名等待、重建、回退或失败恢复。修后真实公网与 Windows／Linux 目标机部署待验。 |
| 运行菜单 → [命令行用户端](../../代码/项目代码/项目代码/CLI/README.md#use) | 编译、中文账号菜单与聊天默认在新窗口进行，原窗口保留部署结果和运行菜单。关闭客户端不停止服务。开窗失败只提示处理办法。 | 沿用本轮实例地址和适用的公开 CA，窗口选择不持久化。[**MacOS**](../../部署/MacOS/README.md#cli-window) 使用一次性启动文件，[**Windows**](../../部署/Windows/README.md#cli-window) 新开 CMD，[Linux](../../部署/Ubuntu/README.md#cli-window) 无桌面时提示另开会话执行一次性命令。 | [菜单回归](../../测试/部署/MacOS/菜单缩放.py/README.md)通过，系统终端实测新旧窗口的终端编号不同。原登录入口已验证独立窗口。新版入口传入 `interactive`，选择器可用时一并传入路径。新菜单的终端测试见下行。[Windows](../../测试/部署/Windows/生命周期.ps1/README.md) 和 [Linux](../../测试/部署/Linux/验证入口.mjs/README.md) 已用隔离替身验证，目标系统桌面开窗待验。 |
| [MacOS 快捷入口配色](../../部署/MacOS/README.md#terminal-colors) · [回归](../../测试/部署/MacOS/反部署安全.mjs/README.md) | 无参数双击时默认仅为本轮启用颜色和终端二维码，允许显式关闭。日志和重定向不着色，无系统设置写入。 | 隔离回归 260 项通过。继承空值及非空 NO_COLOR 的双击入口样例覆盖 18 张二维码，明暗背景均解码成功。 |
| 部署终端关键结果 | 项目官网、后端管理和用户端各显示一个醒目的单行标题及完整 HTTPS 地址，另列出两个组件官网。可扫码的会话集中生成一个本地图片扫码页，按需从运行菜单打开。部署机的交互调试会话在后台入口卡内醒目显示已核对的管理员账密，包含成功穿透和失败回退。 | 六平台脚本编排结果，共用二维码编码器。正式部署和重定向输出隐藏账密。扫码页仅含公开访问地址。[部署说明](../../部署/README.md#deployment-admin) · [二维码组件](../../部署/公共组件/地址二维码/README.md) | MacOS 两入口原生 PTY 验证终端凭据输出和重定向隔离，二维码定向回归 46 项。成对脚本综合回归 165／166，卷 UUID 迁移用例在综合运行中失败一次，单独用当前和仓库基线脚本重跑均通过。Linux 本轮 17 项定向通过，Windows PowerShell 宿主 67 项通过，验证临时公网成功、局域网回退、正式部署与重定向。Windows Transcript 未记录凭据。 |
| iPhone Debug 局域网 URL 与 CA 自动更新 | MacOS 同网部署、后台补送和 `sync-iphone` 向唯一符合条件的配对 iPhone 交付本轮资料。新版 JobsIM Debug 打开、切回前台及前台运行时检查新交付。当前未配置服务器或使用局域网调试地址时，严格验证 HTTPS、部署 ID 和恢复代际后同时更新生效 URL 与 CA。 服务器连接页空闲且显示旧生效地址时更新输入框，编辑中的草稿保留。 | 配对开发通道写入 App 私有 `Library/JobsIM-Debug-Deployment.json` 并核对读回。脚本尝试唤起 App 并限时读回生效确认。通过验证后 App 保存当前连接和实例信任，标记已处理的交付并写回生效确认。相同实例、CA 及恢复代际时沿用当前登录，身份变化按重新认证处理。手动导入继续使用现有文件入口。[部署与日志](../../部署/MacOS/README.md#wifi-device-debug) · [iOS 配置](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMDeploymentConfiguration.swift) · [iOS 会话](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift) | MacOS 成对脚本隔离回归 116 项通过。iOS 模拟器编译及定向 XCTest 2 项通过。签名 Debug 已在当前配对 iPhone 原位安装。实机复用原实例且未归零，终端读回 App 生效回执，确认交付时间、当前 URL、部署 ID 与 CA SHA256 均匹配。当前局域网健康以实例 CA 验证通过。最终 Debug 包含已编译的设置页地址刷新逻辑，实体屏幕显示待核。 |
| [命令行用户端帮助](../../代码/项目代码/项目代码/CLI/README.md#cli-help) | `jobsim>` 输入 `help` 打开中文 [**fzf**](https://formulae.brew.sh/formula/fzf) 菜单，缺失时按编号选择。未登录可注册、登录、使用恢复码或管理员重置凭据。已登录可添加好友、处理申请、查看好友和资料、修改资料、进入单聊和群聊。`/sync` 手动补收。 | [交互入口](../../代码/项目代码/项目代码/CLI/cmd/jobsim/interactive.go)按账号隔离本地状态。缺少系统凭据助手时，菜单标明仅本次登录；输入密码并回车确认，留空取消。调试实例归零同步清理默认目录内本实例的认证库和消息库。[注册](../../代码/项目代码/项目代码/CLI/cmd/jobsim/auth.go)允许保留单条未绑定的旧登录并用独立编号注册。取消或明确被拒恢复原状态，注册结果未知时按原注册编号重试。退出登录返回账号入口，退出程序不停止服务。[好友](../../代码/项目代码/项目代码/CLI/cmd/jobsim/social.go)复用原操作记录。[资料](../../代码/项目代码/项目代码/CLI/cmd/jobsim/social_profile.go)保存前复读，只提交单个字段，服务端暂不支持原子版本比较。 | [本地测试](../../测试/CLI/README.md#cli-interactive)已覆盖旧版登录失败退出后同名注册、明确拒绝与未知结果、两种恢复、好友和资料读写、选择及取消。本机真实终端选择器与独立后端已验证旧登录被拒、取消注册、同名注册成功、读取个人资料和重启后重新登录。未操作生产账号，跨端互发另验。 |
| Web／CLI 与运行入口的本地 HTTPS | 六系统本地部署继续发布实际局域网 HTTPS。宿主隔离调试、Web 开发与预览使用回环 HTTPS。CLI 使用 HTTPS 连接。 | 部署实例复用工程外公开 CA，浏览器信任由用户导入。Web 开发／预览重用实例服务证书或指定回环证书。 [信任及操作](../../部署/README.md#local-browser-trust) · [Web 配置](../../代码/项目代码/项目代码/Web/vite.config.ts) · [网关入口](../../代码/项目代码/后端/Go/cmd/jobsimd/main.go) · [CLI 入口](../../代码/项目代码/项目代码/CLI/cmd/jobsim/main.go) | MacOS 上以临时 CA 严格验证 Vite 开发／预览及 HTTPS 代理，请求普通 HTTP 和缺证书配置被拒。Go 网关及 CLI 编译并核对 HTTP 拒绝。MacOS／Linux Shell 和 Windows PowerShell 通过语法检查。各目标机手动导入浏览器信任及同网真机操作另验。 |
| iOS当前UI→认证／三Tab | 无有效会话进AppDoor，联系人／消息／当前账户三Tab；收藏／设置归中心。默认图片背景、18／14／12pt层级、居中标题、描边输入、双密码眼睛、毛玻璃中卡与实色侧栏；右上齿轮推独立登录设置 | [AuthVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/README.md)／[AuthSettingsVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/README.md)；记住默认关闭，仅真实登录且原profile／UID／username匹配后Keychain保存，取消即忘记、不自动提交；completed注销按UID清理历史用户名记录，旧无UID记录只兼容原注销单的已核用户名，其它账户保留；换连接清旧输入／OTP／请求签名。旧演示连接升级后恢复先前有效的服务器设置并等待重新登录。视频离页／后台／减少动态效果暂停 | [unit5](../测试/前端/iOS/20261118-UI整改/Shared/unit-tests-5.log)118／118 PASS；[UI20](../测试/前端/iOS/20261118-UI整改/Shared/ui-tests-20.log)同候选4／4 PASS，覆盖当时的卡片禁手滑／眼睛与记住按钮44pt／Next键盘、独立设置与旧浮标退出。旧UI16十方法独立保留；device-build-9已构建验签、手机断连安装未成；机上device-build-7安装启动与60.284秒同PID证据保留；视频实播／完整真机操作待核 |
| 注册校验与 iOS 全局设置 | 注册时显示并校验现行密码规则，输入过程中更新反馈。iOS 设置保留分组，独立进入主题及语言。当无可信实例或预检失败时提供登录设置和服务器连接，确认健康后隐藏登录设置区。产品演示入口已经退役。已登录基本设置的服务器地址仅 Debug 可见。 | 主题及语言沿用既有本地偏好和画面更新。注册反馈在受控认证流程内显示，iOS 使用移植自本人 Demo 的 [JobsDialogBox](../../代码/项目代码/前端/iOS/JobsIM/UI/Factories/JobsDialogBox/JobsDialogBox.swift)，相关入口见 [AuthVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/README.md)、[SettingsVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)及[语言页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMLanguageSettingsVC/IMLanguageSettingsVC.swift)。 | iOS App 构建及隔离 iPhone 17 Pro 模拟器的密码、HTTPS 规范化 XCTest 2/2 和界面测试 4/4。已核对独立主题与语言、英语返回标题及重启保持。实体设备另行验收。 |
| 前端先部署后构建、连接地址与历史 | 原生已存地址优先，未保存时取本轮构建公开收据。无有效初值时空白聚焦出现可编辑的 `http://`。验证使用严格 HTTPS，已成功验证和确认的实际地址去重最近优先，历史与导入只回填草稿。Web 保持 API、会话及历史按页面来源隔离。 | 正常构建校验含显式端口的公开 `frontend-build.json`，隔离入口可显式放行。公开 CA 仅用于支持的局域网调试包，原有 CA、指纹和实例检查继续生效。见 [iOS](../../代码/项目代码/前端/iOS/Scripts/EmbedDeployment.rb)、[Android](../../代码/项目代码/前端/Android/app/build.gradle.kts)、[HarmonyOS](../../测试/前端/HarmonyOS/运行测试.command/运行测试.command)、[Web](../../代码/项目代码/前端/Web/Scripts/FrontendBuildReceipt.mjs)。 | iOS 构建阶段复验缺收据、真实 HTTPS 显式端口、Debug 公开 CA、Release 拒绝 Debug 收据和夹带私钥拒绝。隔离 iOS 模拟器核对空草稿聚焦与清除、已配置地址恢复，以及旧候选使用本人 Demo 的 JobsDialogBox 回填历史地址。当前 iOS 历史触发见服务器连接表单布局。Android 构建 Debug APK，JVM 55/55，校验 Gradle 前置门禁、显式放行及 Release 无调试 CA。在独立 API 37 模拟器确认构建地址与公开 CA 指纹、空白聚焦、经临时 ADB 转发执行严格 HTTPS 实例检查、只保存实际 HTTPS 地址及点选回填。HarmonyOS 生成带公开 CA 的无签名 HAP，核验只含所需字段，线上收据快照未带入 CA。现有入口和直接 Hvigor 构建均核对无收据拒绝及显式放行。Web TypeScript、生产构建及实际 Chrome 夹具通过，覆盖空白聚焦、严格 HTTPS 目标、同源启动、失败不记入历史、回填及站点隔离。HarmonyOS 设备交互及各端实体设备仍待单独验证。 |
| CLI 消费健康部署收据 | 正常构建读取公开收据，可附局域网 Debug 公开 CA。运行时使用内置地址时比对严格 TLS 后的部署 ID，仍可显式指定服务器。 | [CLI 构建入口](../../代码/项目代码/项目代码/CLI/Scripts/Build.py/README.md)，独立开发可显式生成无预填地址的包。 | 本机隔离 HTTPS 验证内置地址、错误身份拒绝及 CA 范围，Go 回归通过 137 项，2 项专用环境用例跳过。 |
| 六系统先部署并输出端口，证书专用可选辅助 | 本地调试用可达的私有局域网，回环用于内部服务，正式上线采用公信 HTTPS。健康后明确输出目标 HTTPS 与公开前端构建收据。证书辅助穿透需独立确认，只发布当前公开 CA，Cloudflare 业务穿透在健康成功后另行确认。 | 前端配置来自本次部署结果，详见[部署入口](../../部署/README.md)。公开 CA 隔离入口与同源资源网关位于 [Go 后端](../../代码/项目代码/后端/Go)，关闭会话时回收当前辅助入口。 | Go 56 个测试文件通过，覆盖证书专用路由和后端同源边界。MacOS 配对安全夹具 94/94、四个 Linux 发行版脚本的宿主隔离夹具 110/110、Windows 的宿主 PowerShell 生命周期测试 47/47。配对源通过 12/12 检查。真实 Vite 构建核对 Debug 和上线两个公开收据及归档内容。 MacOS 实际同网隔离部署通过，验证严格 TLS、构建收据、两个静态资源、双账号注册及互通、停止保留。MacOS 正式路径的隔离域名、HTTPS 和双账号链路通过，完整反部署及断点续跑在夹具等待上限内未完成。iOS 真机架构 Debug 使用该收据完成签名构建，核对包内中文地址与公开 CA。终端大字及各降级分支通过 20 项 PTY／重定向检查，Windows 图形终端的实际字形待核对。实际 ngrok／Cloudflare 外部入口未开通，本轮外部端到端及各目标机部署按平台实际证据补记。 |
| 登录设置与离线入口 → 服务器连接 | 历史候选的原生连接页显示已存地址或空白。可手填，或通过「导入部署地址」取 `connection.json` 中合法的 HTTPS origin `url`。输入框后的「清除」清空当前草稿，保持到下一次编辑或导入。Web 旧候选在无可用 HTTPS origin 时采用固定回环初值。 | [iOS](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/IMAuthSettingsVC.swift)／[Android](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/MainActivity.kt)／[HarmonyOS](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/pages/Index.ets)／[Web](../../代码/项目代码/前端/Web/Src/App.tsx)。导入与清除只操作可编辑草稿，已绑定地址、实例身份和 CA 信任由原验证与确认步骤管理。Web 提交打开目标站点，网页 API 与会话使用当前页面同源。现行行为见前两行。 | Android APK 构建及 55 项 JVM 通过，隔离 API 37 模拟器在飞行模式用系统文件选择器核对有效导入、非法 HTTP／路径、超 64 KiB、取消保留草稿、清除及已存地址／部署 ID／CA 保留。HarmonyOS 应用及测试 HAP 已构建，18 项主机解析断言通过，URL 实现使用替身，签名与设备操作待验。iOS 工作区应用及 XCTest 已构建，隔离 iPhone 18 Pro／iOS 27.2 模拟器通过 [系统文件导入专项](../../测试/前端/iOS/README.md#deployment-address-import-fixture) 1/1，核对首份导入、HTTP 拒绝保留草稿、第二份导入更新主机和端口、重开恢复已存地址。另两项模拟器用例通过空白初值、手工编辑／清除及重开恢复。Web 既有 TypeScript／Vite 构建与 Chrome 夹具覆盖表单、同源 bootstrap 及整页跳转。 |
| iOS → 服务器连接表单布局 | 登录设置与基础设置共用表单。「导入部署地址」在输入框前。地址输入框点按时有历史才显示，独立下拉箭头已移除。右侧「清除」有前景图标及主题背景。「更多设置」默认收起，伸缩展开后上排等大并列两个证书导入操作，下排单独为移除实例信任。「验证并连接」在页面最后。点按输入区域外收起键盘，同时响应被点按的按钮。 | [连接控制器](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/IMAuthSettingsVC.swift)及[用法](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/README.md)。展开状态属于当前页面。清除、导入及选择历史只更新草稿。地址和历史在实例验证并确认后保存，证书按原实例信任流程管理。 | iPhone 13／iOS 27.2 隔离模拟器构建通过。原生 UI 通过中英及深浅外观的更多设置、两个等大证书入口、连接置底、空白／已存地址、输入框触发历史及选择回填。该轮日志未发现相关自动布局约束警告。系统文件选择器首次未定位 Files 元素。预热 Files 后，原生复验通过两个有效文件导入、非法文件保留草稿和重开保留实例绑定。合计 6 项定向 UI 均取得通过证据，另有 1 项注册下限单元测试通过。实体 iPhone 待验。 |
| 六系统部署发布本轮连接文件 | 严格健康检查通过后，终端显示实际 `connection.json` 路径。部署切换或回退后，文件的 `url` 随重新验真的地址更新。局域网提示可把公开文件传给手机，并单独处理实例 CA。 | [六系统入口](../../部署/README.md#systems)。文件在所选实例目录，保存公开地址与实例信息。连接信任及服务生命周期沿原部署和原生验证流程。 | [MacOS 配对夹具](../../测试/部署/MacOS/反部署安全.mjs/README.md) 78/78，[Windows PowerShell 宿主夹具](../../测试/部署/Windows/生命周期.ps1/README.md) 45/45。[Linux](../../测试/部署/Linux/验证入口.mjs/README.md)在 MacOS 宿主通过 101 项常规检查和另 6 项 Bash 5 伪终端用例。既有 Mac 局域网实例曾通过 CA、IP SAN 与健康接口的实际检查，本轮只读校对其 `connection.json` 地址。本轮脚本的实际部署与实体手机接入待验。 |
| 六系统同 Wi-Fi 交付连接文件与公开 CA | 显式选择同 Wi-Fi 模式并通过严格健康检查后，现有 HTTPS 网关发布本轮 `connection.json` 与公开 `ca.crt`。终端打印完整下载 URL、本机文件路径及 CA SHA256 指纹。MacOS 还可尝试向唯一符合条件的已配对 iPhone 直传 `部署地址.json` 与 `信任证书.crt`。 | [Go 网关](../../代码/项目代码/后端/Go/lan_connection.go)、[六系统部署入口](../../部署/README.md#systems)及[MacOS 同网操作](../../部署/MacOS/README.md#wifi-device-debug)。下载随该局域网实例运行。首次浏览器尚无信任时，从部署机按终端路径取两份公开文件。手机导入地址和专用 CA 后主动核对指纹并验证。 | 隔离 Go HTTPS 网关实测发布门禁、两条下载及公开 CA 内容，55 个 Go 测试文件通过。MacOS 两份脚本各通过 39 项安全夹具和 12 项直传分支检查。此前的直传辅助函数实测向已配对实体 iPhone 写入并读回两份公开文件。Linux Bash 108/108、Windows PowerShell 46/46 均为 MacOS 宿主隔离检查。Windows 与 Linux 的目标机部署，以及实体 iPhone 的浏览器下载、应用内导入及连接待验。 |
| MacOS iPhone 直传旧件清理 | 两份中文名的新文件复制并读回验真后，尝试用已装 `ios-deploy` 逐个移除本实例可核对的旧交付。 | [MacOS 同网说明](../../部署/MacOS/README.md#wifi-device-debug)。旧文件对须来自脚本生成目录并通过连接收据与 CA 核对，旧目录清空后才可移除。根目录旧 `connection.json` 须逐字节等于本轮实例描述才清理。工具、归属或内容核对失败时保留并报告。 | 两份中文名文件此前已在已配对实体 iPhone 上写入并读回核对。成对脚本的完整隔离检查 82/82，含最终清理定向检查 4/4，覆盖两个旧文件的精确路径读回与保留分支。实体设备清理、App 重装后的文件状态及完整再部署待验。 |
| MacOS 同网运行时补送 iPhone 资料 | App 晚安装／重装或设备晚连／重连时，当前同网会话后台核对并补送缺失资料。运行菜单和 `sync-iphone` 可主动请求补送。 | [MacOS 同网说明](../../部署/MacOS/README.md#wifi-device-debug)。补送任务由本轮控制器管理，保持后端运行。相同当前容器中内容已核对的资料直接复用。 | 修前实测旧会话有成功直传记录，App 重装后当前文件容器为空。MacOS 成对脚本全套隔离检查 88/88，源码输入一致，最终补送专项 16/16，覆盖容器替换、菜单及独立动作。独立动作实际检查进程归属，严格 HTTPS 探针使用替身。已有网关停止时，实体环境中的 `sync-iphone` 实际拒绝发送。实体 iPhone 重连或重装后收到补送仍待验。 |
| MacOS 同网 iOS 调试证书校验码 | Mac 终端同时显示完整 SHA256 和六位局域网调试校验码。iOS Debug 在用户选择 CA 文件且地址为带明确端口的私有 IPv4 HTTPS origin 时可用短码。 | [iOS 登录设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/README.md)及[MacOS 同网说明](../../部署/MacOS/README.md#wifi-device-debug)。确认页显示完整 SHA256，调试信任按 origin 单独保存完整指纹。Debug 采用该 origin 明确保存的调试记录，随后以完整指纹确认会改用正式记录并清除调试记录。Release 使用正式档案。TLS 与实例验证沿原流程。 | 宿主 Swift Debug 与优化 Release 的信任逻辑检查通过，覆盖错误码和旧调试档案隔离。iOS 27.2 独立模拟器定向 XCTest 在 Debug 和优化 Release 各通过 2/2。Release 仅通过本轮构建参数排除两个依赖 Debug 专用接口的既有测试源文件。iPhoneOS Debug 设备包构建及严格深度验签通过，已核对包内六位码提示及描述文件覆盖当前配对手机。实体设备安装和联调待验。 |
| iOS认证卡片／设置当前交互合同 | 卡片禁用户上下拖动／惯性回弹，保键盘程序避让；实色侧轨18pt、登录／注册副说明统一Jobs荣誉出品；记住圆／眼睛视觉18～20pt、触控至少44×44pt；客户端无OTP自选，验证码仅服务端挑战驱动；重新验证在登录设置，卡片不放技术恢复／帮助展开 | [AuthVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/README.md)／[AuthSettingsVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/README.md)；无新增密码落盘或自动提交；原证明可用时内部核对，缺失时由设置唯一重新验证按未决类型进入IMPasswordChangeVC／IMAccountDeletionVC的verificationOnly模式（默认false，正常账户操作不变），人话验证身份／继续、只check原结果，原绑定／nonce和身份围栏保持、404不自动新建，切连接清挑战 | 冻结build-31及118单元通过，含5项MFA契约反例；UI20同候选4／4中Auth方法覆盖禁手滑、图标44pt触控、用户名→密码→确认密码Next与键盘可见性、唯一设置入口。退出注册、材料真实画布及真实Mac登录亦通过；[附件](../测试/前端/iOS/20261118-UI整改/Shared/ui-tests-20-attachments/manifest.json)已导出。UI20深浅登录／注册、玻璃／输入边框／小图标／Jobs荣誉出品和唯一设置入口已目视核对；禁手滑／Next／44pt来自交互断言。真实管理员MFA及未决改密／注销验证链UI仍待核，不能以按钮存在替代；UI19触控高失败原件保留 |
| iOS → 登录输入显隐与收键盘 | 密码及确认密码默认掩码，闭眼表示掩码，睁眼表示明文。登录凭据由用户或其明确保存的账户提供。点按输入区域外收起键盘，与按钮响应同次完成。 | [认证控制器](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift)及[认证用法](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/README.md)。显隐与焦点为页面交互状态，密码保留方式沿用原凭据流程。 | iPhone 13／iOS 27.2 隔离模拟器中，[认证 UI](../../测试/前端/iOS/UI/IMUITests.swift)复验通过，覆盖标题区域收起键盘、密码显隐、记住密码触控及 Next／Done。首次断言把 44 pt 控件读成 43.99999999999994，复验按子像素容差比较。实体 iPhone 待验。 |
| 注册 → 受控本地与正式密码下限 | 注册默认至少 15 个 Unicode 标量，只有服务端显式允许的受控本地测试实例允许 4。iOS 只采用验真实例启动信息宣告的下限，缺声明时按 15。恢复、更换密码及公网注册、密码登录使用 15。 | [iOS 认证](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift)、[Go 服务端](../../代码/项目代码/后端/Go)及[密码合同](../../需求/IM需求明细表.md/IM需求明细表.md#local-account-contract)。在原密码规范和实例认证流程上校验，账号凭据仍按现行哈希、Keychain 与实例范围处理。 | 真实严格 HTTPS 和隔离 PostgreSQL 验证本地声明 4、3 被拒、4 可注册及登录。切回默认策略后声明 15，拒绝 4 的注册及登录，15 的注册成功。Go 全量测试命令通过，启动门禁覆盖回环、局域网和演示允许，公网或发布地址不匹配时维持 15。iOS 注册输入的 Unicode 和服务端长度下限测试在隔离模拟器通过。六系统成对脚本通过宿主语法检查，其它目标系统的真实部署及公网链路待验。 |
| iOS联系人→聊天／资料／草稿 | 固定搜索紧贴导航栏，添加朋友在导航栏右上。保留新的朋友、群聊、星标朋友与 🌟A～Z# 索引。点联系人进入独占聊天，点输入区域外收键盘，长按头像打开获权资料。消息按本人和类型提供编辑与撤回。 | IMContactsVC／IMChatVC／[消息服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMMessageEditingService/IMMessageEditingService.swift)。星标默认空，`contact-stars` 按命名空间保存。保存的是可恢复的原输入草稿，撤回原文只在内存回填，未知撤回固定原 ID 和版本。 | 历史 build-22 的 UI16 同候选 10/10，覆盖三 Tab、键盘、拉黑仍保留好友、删除取消、长按头像、撤回及恢复草稿、主题返回。历史隔离 Mac 实例通过联系人与昵称聊天恢复、聊天隐藏 Tab 及浮标退出。旧 UI11～15 失败保留各自范围。新导航、搜索和焦点以[本轮盘点](#ios-contact-chat-refinement-20261126)为准。 |
| iOS 消息→会话列表／聊天→用户头像 | 既有消息 Tab 打开会话列表，默认显示全部会话。下拉触发原同步。点会话进入聊天独占页，录入区随键盘避让。头像默认显示随包 Logo，获权后读取静态图或多帧 GIF，原图失败时尝试静态缩略图 | [会话列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)／[会话行](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationCell/IMConversationCell.swift)／[聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)／[消息行](../../代码/项目代码/前端/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift)／[头像视图](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAvatarView/IMAvatarView.swift)。界面调整沿用现有主题、业务存储和鉴权。GIF 随窗口及应用活动状态启停，减少动态效果时显示首帧，复用或账号切换隔离旧图 | 2026-11-25 使用 Xcode 27.2 构建并在 iPhone 17／iOS 27.2 模拟器安装。`OCJobsIMLayout-Acceptance.xcresult` 中四项通过，覆盖[浅深色消息列表及下拉、聊天标题和输入区、键盘收起、长按头像](../../测试/前端/iOS/UI/IMUITests.swift)以及[静态 PNG 和 GIF 帧时长解码](../../测试/前端/iOS/IMCompletionTests.swift)。真机和正式环境的 GIF 上传到播放链路待验。 |
| iOS联系人同步→权威快照／刷新 | 同步通知合并刷新，不取消正在执行的自身请求；snapshot不可安装仍严格拒绝，以新请求ID正常重试并兼容旧磁盘不可安装状态，不把redacted数据当完整联系人 | [IMContactsRefresh](../../代码/项目代码/前端/iOS/JobsIM/Services/IMContactsRefresh/IMContactsRefresh.swift)／[IMSession](../../代码/项目代码/前端/iOS/JobsIM/Services/IMSession/IMSession.swift)与IMAuthoritativeSync；刷新任务随页面生命周期取消，迟到结果仍按namespace／家族围栏；持久原快照状态只在权威安装条件满足后推进 | 后端snapshot最小SQL已过有效修前红→绿及真实schema2 9请求/page17 installable与两好友核验；客户端6同步／2标题方法随当前118单元通过，UI20真实Mac联系人、消息和昵称单聊再次通过；旧113／UI16按原冻结范围保留。严格不可安装门禁保留，既有30方法不冒称SQL后全部重跑；全部历史规模／断电场景未外推 |
| iOS账户／举报材料 | 切换保原账号凭据／数据，目标当前GET me核验后发布；只上传显式选择，10文件／50消息、图片20MiB／视频64MiB，未知沿原单 | IMAccountUIService／IMReportCompositionService；选择悬置标志、非秘密绑定及Keychain整对分管；ReportDrafts／ReportOutbox按namespace私有，固定8字段上传，注销按登记空间精确清理拒晚写 | 后端资料／GIF／控制面／HTTPS限[各冻结切片](../测试/前端/iOS/20261118-资料与原生演示/Backend/README.md)，snapshot增量另列。UI20系统选图私有副本、可见MIME／大小、实际预览渲染／完成、滑删／重选及本地演示提交通过；正式官方后台真实上传／未知结果恢复全链不以本地模拟成功替代。Web42浏览器组／16协议保持其原输入 |
| iOS举报材料→私有预览 | 系统选中后先在回调有效期内复制至私有目录；材料行按字体最小88pt避免文件名／MIME／大小裁剪，原生QuickLook置于IMBaseVC导航并提供明确完成按钮 | [Composer](../../代码/项目代码/前端/iOS/JobsIM/UI/IMReportComposerVC/IMReportComposerVC.swift)／[MediaPreviewVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMReportComposerVC/IMReportMediaPreviewVC.swift)；仅所选私有原件，完成返回不提交／不删除，namespace／floor围栏和原单责任保持 | [UI20](../测试/前端/iOS/20261118-UI整改/Shared/ui-tests-20.log)同候选4／4中材料方法PASS：实际PHPicker私有副本、文件名／MIME／大小、真实预览画布、横排完成、滑删／重选与本地演示提交，见[附件](../测试/前端/iOS/20261118-UI整改/Shared/ui-tests-20-attachments/manifest.json)。旧UI16保留原容器／操作证据，不充当真实官方受理或视频格式全覆盖 |
| iOS 档案与头像设置 | 档案显示实际注册时间、UID、邮箱及手机号绑定状态。可编辑用户名、昵称和签名，确认离页后自动提交。他人档案只显示获权的只读字段。头像与设置入口在个人中心首页。 | [ProfileVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)／IMProfileEditingService／IMAvatarService 与 IMAvatarLoader。UID 与创建时间由服务端决定，绑定四态按授权值显示，签名最多 200 个码点。静态图、GIF 主件与缩略图沿用帧预算及鉴权，命名空间或认证家族变化拒绝旧回包。 | 历史 UI16 核对了当时的资料头像入口、统一空态及底部保存按钮。现行离页自动保存见[上一轮盘点](#ios-contact-chat-refinement-20261126)，入口调整见[本轮盘点](#ios-personal-avatar-history-20261126)。[资料专项](../测试/前端/iOS/20261118-资料与原生演示/Backend/README.md) |
| iOS全动态列表→统一空态／三主题 | 共用UIButton，图片在上、主标题／副标题竖排，点原位重载；所有标准cell与选中态、导航四态／状态栏／返回更多按有效明暗主题 | [IMUI](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift)／IMEmptyStateCell／IMBaseVC及App-local导航工厂；无新持久设置，沿既有light／dark／system；页面最终显示及trait变化重施，防模板迟到浅色；14处provider同入口 | build-22的UI16同候选10／10覆盖白天／黑夜／跟随系统反复切换、返回个人中心、空态点击及档案边界；此前实际PNG复核确认导航和cell黑白混搭消失。全部新控件已统一公共入口，长翻译／系统辅助字号／其它运行时组合不由这一轮推定通过 |
| iOS 共用 GK 导航→默认返回 | IMBaseVC 和聊天、群页面使用共用导航入口。iOS 26 起，默认返回及共用主题按钮不显示系统共享玻璃背景，产品标题、语言与自定义动作仍沿用原配置。默认行为随导航项创建生效，无新增持久化 | [IMBaseVC](../../代码/项目代码/前端/iOS/JobsIM/UI/IMBaseVC/IMBaseVC.swift)／[依赖清单](../../代码/项目代码/前端/iOS/Podfile.deps) 直接指向 Swift 基础工程 JobsByUIKit | 已核源码与实际依赖路径，JobsByUIKit 模拟器目标构建通过，产品实际界面待验 |
| iOS登录设置→Mac独立演示／浮标退出 | 默认不开演示；开关确保启动当前Mac专用原生服务／Web与种子非管理员数据，验真后明文预填、用户点登录；界面仅一个可拖环境浮标，点回登录且不自动恢复正式账户 | [Demo服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMDemoEnvironmentService/IMDemoEnvironmentService.swift)／IMDemoEnvironmentOverlay及Mac有限控制面；公开描述仅地址／CA，密码只RAM候选、不落普通缓存；专属部署／CA／库与原队列隔离。启动等待核原userID／token／family、档案与操作代次，期间切正式登录则拒迟到启用；浮标位置本轮RAM，旋转／键盘时限可见区；退出悬置当前选择、只恢复连接信息，保正式Keychain与Outbox，不远程清库 | Mac独立双物理PG／NATS／Web、严格CA／同host／部署及普通seed见[后端专项](../测试/前端/iOS/20261118-资料与原生演示/Backend/README.md)；UI20真实Mac开关／明文预填／普通API登录／小林单聊／隐藏Tab／单浮标退出通过。为模拟器连接真实Mac，不冒称iPhone完整网络或GIF播放；UI14／15失败与UI16旧通过保留 |
| AI查询→项目根.codegraph | 用现有官方CodeGraph构建当前自有源码索引；原README代码地图只作人工职责导航。无常驻watch／daemon，重建为显式动作 | 根codegraph.json及被Git忽略的.codegraph；排除第三方、生成／构建、历史副本和秘密，保留本人测试。索引可重建不存业务状态 | [机器索引报告](../测试/工具/20261118-CodeGraph/README.md)：真实符号／路径／调用查询与最终源码新鲜度分列；Shell／PowerShell不支持，中文测试分类有工具限制，不据no tests found判工程无测试 |
| iOS工程→磁盘同步目录／iPhone运行 | JobsIM蓝色同步文件夹对应App／Resource／Services／UI；生成器保留既有Pods集成及用户设置。iphoneos启用签名，模拟器设置按SDK隔离 | project.pbxproj／GenerateProject.rb；保持Bundle ID／既有团队，复用有效证书和设备描述文件；正常升级安装，不卸载／不清App数据，无新增业务持久偏好 | [最新成品记录](../测试/前端/iOS/20261118-UI整改/Shared/device-build-9-product.json)对应build-31的185输入0漂移，成品/device-build-9为105文件／56367357字节，构建与strict验签通过；[安装尝试](../测试/前端/iOS/20261118-UI整改/Shared/device-build-9-install.json)因设备断连报CoreDevice 4016，未标安装／启动成功。机上仍为已安装／普通启动的device-build-7，[间隔60.284秒同PID](../测试/前端/iOS/20261118-UI整改/Shared/device-build-7-stability.json)证据保留；完整真机业务另验。旧78Swift／device-build-5保留，模型树不充当Xcode GUI目视 |
| Web桌面／手机H5入口 | 同一前端与API；触控单栏及返回、横竖屏／安全区、短视口紧凑输入，至少32px可滚动消息区；发送、附件、录音及演示标识保留。捏合保布局，读取按真实可见交集裁剪 | [viewport钩子](../../代码/项目代码/前端/Web/Src/useVisibleViewport.ts)／[App](../../代码/项目代码/前端/Web/Src/App.tsx)／[样式](../../代码/项目代码/前端/Web/Src/styles.css)：监听随挂载建立／卸载清理，仅临时CSS及DOM状态；十语／三主题／字号既有偏好和身份／消息持久协议不变 | [H5固定输入](../测试/前端/Web/20261118-H5适配/README.md)：52触控模拟、22self-state、桌面8及TS／构建通过；原5失败、阅读区2失败及置顶遮挡1失败保留；极短视口实际消息整行的可见范围／遮挡另有门禁。230px为显式夹具，不是物理键盘；真机／麦克风／安全区／真实API待验 |
| 部署终端→二维码／网页菜单 | 局域网与有效公网模式为官网、后台和用户端生成图片扫码页。每张网页二维码及其导出图片使用黑白码点，中央嵌入正式 JobsIM 标志。默认局域网调试、穿透回退和穿透成功时，支持颜色的交互终端在三个当前校验通过的 HTTPS 网址下按尺寸分别显示整方格或紧凑码。较矮而够宽时把整方格写入终端滚动区。窄终端、纯文本或重定向保留可复制网址及扫码页路径。运行菜单「打开网页二维码」按需调用默认浏览器。回环仍只给本机地址。 | [公共 Go 编码器](../../部署/公共组件/地址二维码/README.md) · [六平台入口](../../部署/README.md#systems)。每次生效地址变化新建一页并标记旧页失效，退出收回旧二维码。私有验证器二维码仍走本机交互通道。 | 真实 Chrome 在 320 和 1400 像素宽度打开本地页，六张截图中的二维码均解码到对应 HTTPS 地址。过期扫码页只显示失效提示。本轮 MacOS 成对入口通过 46 项回归。实际 Terminal 在 169×60 和 92×27 下各有三张码解码成功，120×12 下三张完整码写入滚动区。带标志的 PNG 与实际扫码页的 Chrome 实屏逐张解码，另通过 192 组长度与路径组合。当前部署生成的本地扫码页已更新，实际文件在 320 与 1440 像素视口的六张截图全部解码。MacOS 27.2.1 的原生 Terminal 2.15 验证 OSC 1337 与 Sixel 未渲染内嵌图片。2026-12-11 默认局域网与穿透回退通过 MacOS 成对入口 166 项及局域网专项伪终端 50 项。原生 Terminal 在 80 × 50 整方格和 80 × 24 紧凑布局各解码三张，逐张对应完整同网 HTTPS 地址。Linux 四发行版通过 16 项隔离回归，Windows PowerShell 通过 67 项主机隔离回归。Linux、Windows 原生系统及公开隧道重跑待验。 |
| 六系统部署／反部署 | MacOS、Windows、Ubuntu、Debian、RockyLinux、AlibabaCloudLinux各有按系统全名命名的部署与反部署同名脚本包、包内 Mermaid 流程图及成对快捷入口；默认本机，公网另确认。反部署默认仅停保留，确认清理范围后，本地调试实例可选归零或保留数据。按原点清单处理归属可验证、未发生变更的运行资源 | [部署](../../部署/README.md)：原生Go／PostgreSQL双物理集群／NATS，Node仅构建；origin记录created／reused、身份及文件快照，journal／Application/instance.json／Secrets／TLS及原恢复材料默认保留，保护触发时部分完成而非全机恢复 | 2026-12-13 已核对[六系统的 12 个脚本包](../../部署/README.md#systems)、图表渲染、同名脚本权限、入口转发和归零引用。MacOS 与 PowerShell 的只读检查、Linux 隔离测试及 [JobsIMKits 清单](../../JobsIMKits/jobsim-kits.json)与 Web 构建产物的摘要校验通过，未执行真实部署或反部署。[此前对照](../测试/部署/20261118-成对部署反部署/README.md)分别登记Mac实际受控实例、Linux隔离host及Windows主机函数；目标Linux／Windows、全机恢复、独立操作者与真机扫码未验。旧停服／备份测试不能替代反部署符合性 |
| Web首屏／身份切换、附件失败 | 等待认证锁期间取消由既有report处理；旧身份仍拒绝迟到请求。默认明确发送及原单恢复不变 | [App](../../代码/项目代码/前端/Web/Src/App.tsx)／[附件事务](../../代码/项目代码/前端/Web/Src/AttachmentSendStore.ts)：strict IDB失败保原拒绝，仅容忍已结束事务的二次abort；没有新增偏好或持久状态 | [当前回归](../测试/回归/20261118-全项目回归/README.md)：pageerror门禁修前3异常、修后41浏览器组通过，原QuotaExceededError完整保留；真实HTTPS／完整互通另验 |
| HarmonyOS群设置→成员列表 | 十语成员列表与未知用户占位按当前语言显示；既有语言／主题默认及生命周期保持 | [Strings](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/Strings.ets)增加成员列表十语键，[Index](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/pages/Index.ets)复用unavailableUser；没有新增持久状态 | [当前回归](../测试/回归/20261118-全项目回归/README.md)：认证原44过／1失败→45全过，八host及双HAP；未签名／无设备，不冒充原生显示已验 |
| 后端普通迁移准备／恢复容量预检 | 非Windows使用系统/bin/df，原4GiB及新增字节预算门禁保持；验证失败仍拒绝 | [deployment_disk.go](../../代码/项目代码/后端/Go/deployment_disk.go)：仅修系统探针定位，不改原单、数据库或保留策略；CLI回归入口另改自动发现当前15份／139方法 | [当前回归](../测试/回归/20261118-全项目回归/README.md)：伪df修前红／后绿、14迁移定向及完整隔离PG通过；CLI137过／2环境跳过，目标系统及完整收讫资格另验 |
| Android 设置→普通迁移／可靠存储 | 默认cloud_history、自动正文收讫关闭；原family／namespace／store内RAM同意，后台停任务，完整原件明确下载，unknown仅查原单 | [MigrationStore](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/MigrationStore.kt)／[ReceiptStore](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/ReceiptStore.kt)／[注销清理](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/OwnDeletionCleanup.kt)：Room FULL原字节和意图、AtomicFile＋文件／目录fsync，global持久floor与原件清理；可信OS根先canonicalize，子路径仍拒软链；空间按本次字节＋64MiB预留，probe重开同physical库，split APK拒资格 | [当前150输入／54 JVM](../实现进度/20261116-剩余能力闭环/普通迁移两端证据/最终移动端存储修复候选完整复核.json)及双APK全过，APK9660aa38／test7b3f14b4与设备读回一致；[最终105方法核对](../实现进度/20261116-剩余能力闭环/普通迁移两端证据/Android独立AVD-20261117-153544-d52437/最终105逐方法实际核对.json)：本地102为86 PASS／16真实Assume SKIP／0 FAIL，另3真实HTTPS全过，105唯一方法无遗漏／重复；此前16受影响定向也全过。原78过／4失败／16跳过原件保留，不借旧包。自有API37模拟器，非真机／断电证明，未批准a4资格 |
| HarmonyOS 设置→普通迁移／可靠存储 | 默认cloud_history、自动正文关闭，同意限原family／namespace／store的RAM，unknown只查；完整原件明确下载；后台／退出清任务及proof | [迁移](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/MigrationService.ets)／[收讫](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/ReceiptStore.ets)：RDB原单／raw同事务，私有文件fsync／清理任务，读完异步forward后重取持久事实并先清UI RAM；按待写bytes＋64MiB预算；唯一自有HAP实际可读且跨进程probe才可测本库资格 | [当前双HAP映射](../实现进度/20261116-剩余能力闭环/普通迁移两端证据/最终移动端存储修复候选完整复核.json)70输入、app5ecddaa4／test7f71c4d5、SHA／CRC一致；22迁移／23收讫／36同步host分别通过，63 Hypium仅编译。包未签名、无HDC目标，不将host等同RDB／NAPI／物理设备，不给默认实例批准资格 |
| iOS 设置→可靠存储／普通迁移 | 默认cloud_history／transport_only；本人明确开启才在原family／namespace／store内自动正文收讫，同意仅RAM，后台撤任务且前台重新核库；完整原件明确下载 | [Service与UI](../实现进度/20261116-剩余能力闭环/iOS逐存储收讫.md)、[Store](../../代码/项目代码/前端/iOS/JobsByPods/JobsIMStorage/Core/IMLocalStore/IMLocalStore.swift)：构建组件集合hash、真实SQLite/file probe、原六字段声明与原20字段意图、raw及意图同FULL；global先floor／原inode任务提交后精确文件排空，迁移独立archive不授ACK | [当前122方法](../实现进度/20261116-剩余能力闭环/iOS收讫证据/122项权限夹具修正实际结果.json)122 PASS／0 FAIL／0 SKIP，126输入+产物0漂移；含78基线／22迁移／8Storage／14Service。另1演示UI通过并实看截图，真实HTTPS改密复验；收讫HTTP为夹具，未生产批准、未断电／真机验证。首111/11与二112/10失败原件保留 |
| Web 收讫原结果／注销查询元数据 | 浏览器仍transport_only，查询不创建声明／ACK；历史新旧字段都不能授予当前资格；completed清理本人全部device／epoch／archive，其他账号／实例及注销收据保留 | [ReceiptContext](../../代码/项目代码/前端/Web/Src/ReceiptContext.ts)接旧7／新9字段，成对状态字段按真实后端合同核验；[Cleanup](../../代码/项目代码/前端/Web/Src/AccountDeletionCleanup.ts)新增精确receipt-queries前缀，永久门禁阻晚写 | [两文件增量核验](../测试/前端/Web/20261117-附件耐久发送/收讫合同与清理增量核验-1794897963320.json)：13收讫组、3真实IDB专项、14归属纯规则及新类型／私有build通过。新index-B3U1AnNU与当前82产品输入／7Public／11产物SHA核齐；下行旧41保其冻结输入，不重复或混计，真实API／完整I仍未验 |
| Web 附件／录音明确发送→本机原单恢复 | 原件耐久后才请求；默认不自动续发，提供纯查／明确同体继续／导出／确认本机停止，完整空态和重载；旧family／epoch冻结，十语三主题 | [Actions](../../代码/项目代码/前端/Web/Src/AttachmentSendActions.ts)／[Store](../../代码/项目代码/前端/Web/Src/AttachmentSendStore.ts)／[Panel](../../代码/项目代码/前端/Web/Src/AttachmentSendPanel.tsx)：strict IDB Blob＋固定八字段／原消息体，32项／64MiB；原Outbox同事务，server接受才释放原件；完整用户／会话／family／任务绑定，创建POST与取消共用精确锁 | [原冻结41项Chrome专项](../测试/前端/Web/20261117-附件耐久发送/README.md)及三有效修前红已实际执行；global6／Outbox10／auth16／音频19通过，27附件／22录音纯规则另记。完整Src／配置锁／Public与私有Production index-CCqfIXzK核齐，复用同输入类型／build。英白天与藏文黑夜390px新图已实看；原冻结41轮未真实API／麦克风／部署；当前B3规范HTTPS改密7链已过，原09双tab失败仍未归因，后续5轮及新增10轮定向诊断均仅未复现 |
| Web 权威global／账号completed本机清理 | 同scope含旧device／epoch／archive清理；不靠同名或任意client ID删原件，坏holder保Blob并显示清理不足；completed才全scope擦除，退出不作账号擦除 | [Global](../../代码/项目代码/前端/Web/Src/GlobalMessages.ts)先最小别名floor后清理；[AccountDeletionCleanup](../../代码/项目代码/前端/Web/Src/AccountDeletionCleanup.ts)与原completed收据同strict事务，永久account floor拒晚写。最小事实和repair不随任务GC或普通观察清除，收据及其他用户保留 | 13项[归属纯规则](../../测试/前端/Web/account-deletion-cleanup.cjs/README.md)及上述41项真实IDB专项通过，覆盖全epoch／device清理、7类晚写、跨key保原件与repair保全；三修前源／误删或复活诊断原件保留。普通IDB事务通过不等于系统断电或合格ACK |
| Android 语音明确发送→本机任务恢复／权威删除 | 首次发送固定upload／client ID、回复和准入；默认不自动续传，有原单纯查／明确恢复／导出／取消与空态重载；旧family／epoch冻结；后台或离开取消在途、保耐久原件 | [Queue](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/VoiceUploadQueue.kt)／[Coordinator](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/VoiceUploadCoordinator.kt)／[Screen](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/VoiceUploadScreen.kt)：NoBackup／AtomicFile＋file／dir fsync，32活跃／128记录／64MiB；账号及Room权威global独立floor，两种GC先后拒旧；object冲突保原件并阻断completeCleanup | [原145固定输入](../实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/结果.json)46 JVM全过／0失败跳过，app c035189d／test841c540c双APK实际构建，79任务执行、源前后齐，Root独立核成品SHA；98仪器含18新耐久方法只编译。未设备／麦克风／HTTPS，旧33 JVM与初始包分开保留 |
| Android 聊天编辑区→录音 | 默认不开录；显式授权／开始，停止先核最终音轨再试听，另行发送；5分钟／8MiB，十语三主题；离开／后台／原身份或会话及准入变化撤lease并停止 | 初始候选未发送原件在私有cache/VoiceRecordings，lease仅RAM；[面板](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/VoiceRecordingComposer.kt)／[引擎](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/VoiceRecordingEngine.kt)／[规则与文件](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/VoiceRecordingFiles.kt)；ChatModel挂起点及Room入队前后核原归属，入队后沿原Outbox | [初始候选131输入](../实现进度/20261117-Android原生录音/README.md)冻结后33 JVM全过／0失败跳过，App0401c3b2／test7cd8e53c双APK编译通过；3新仪器仅编译，无设备／真实麦克风。正在补的耐久附件队列另验，不能用本结果掩盖上传中进程死亡会丢责任的原缺口；已发音频续点／倍速与真实HTTPS仍分别待核 |
| Web 聊天录音／消息播放续点 | 默认不采集；显式开始、停止预览、另行发送；后台、设备中断及原身份／会话变化停止track。音视频倍速与本地已听／续点，不替代服务端已读；十语三主题 | [录音控制器](../../代码/项目代码/前端/Web/Src/AudioRecorderController.ts)／[面板](../../代码/项目代码/前端/Web/Src/AudioRecorderPanel.tsx)、[播放](../../代码/项目代码/前端/Web/Src/MessagePlayback.tsx)；续点仅白名单metadata，固定namespace／消息／CV／真实字节SHA，最多256；global同严格IDB事务清理所有同scope含archive，forward／演示不持久续点 | [初始16MiB固定候选](../测试/前端/Web/20261117-Web基础音频/README.md)：22纯规则／19 Chrome组、global6／原Outbox10／认证16与TS／私有build通过；合成音轨非真实麦克风，App上传接线为演示夹具，未部署。403撤权残留续点红原件保留，修后已验。当前8MiB的22规则另留证；耐久队列、新nonce与完整新包仍按前表待验，不借本行旧包 |
| Web API等待刷新／本人改密／注销／群治理 | 普通API在等待已有刷新及access过期续期后核对调用时原身份；同family只更新refreshGeneration可继续，换family拒绝旧body。现有设置、认证前注销及凭码入群入口、十语三主题默认保持 | 无新增持久化；[api.ts](../../代码/项目代码/前端/Web/Src/api.ts)两处原快照围栏，密码／OTP／proof继续仅RAM；离开页面和身份切换仍走既有取消与迟到拒绝 | [新输入回归](../测试/前端/Web/20261117-原身份等待围栏/README.md)：有效修前失败；群29、认证16、改密22、注销23、导出19浏览器组及TS／私有构建通过，窄屏截图已查看。HTTP是夹具，无真实API；冻结构建不覆盖随后并发的普通迁移源码，最新集成待另验 |
| 默认实例／工作树搬迁 | [原入口接续](../实现进度/20261116-剩余能力闭环/工作树搬迁/README.md)：本机私有公开ID引用随本地工作树移动，克隆独立；check／status只读，确认与锁后转owner，保旧凭据、原CA与数据 | 四Unix生命周期源与Git忽略已接；跨部署／原根仍在／不安全引用拒绝；Windows该项未接 | MacOS16临时目录检查＋四Unix语法通过；[最新原入口](../实现进度/20261116-剩余能力闭环/最终默认实例/实际原入口-严格HTTPS与产物.json)228当前输入0漂移，新Go与B3包已实际重建运行，严格CA健康／bootstrap／首页／JS／CSS200；双物理PG ID不同，原部署及CA保留、加密备份解密验真，运行资产在实例私有目录，未造生产测试账号 |
| MacOS／四 Linux 的本地范围与二维码 | 本地子菜单默认仅本机／模拟器，回环直接给 URL 和打开网页菜单。局域网及仍有效的临时公开地址支持扫码 | [MacOS](../../部署/MacOS/README.md) 与 [Linux 平台入口](../../部署/README.md#systems)。回环跳过编码器、扫码文件、提示和菜单，穿透晚退撤下旧码 | [MacOS 配对夹具](../../测试/部署/MacOS/反部署安全.mjs/README.md) 72/72，含真实子进程计时、原失败码 17 与扫码边界。[四 Linux 的 Bash 主机专项](../../测试/部署/Linux/验证入口.mjs/README.md) 64/64，涵盖只供本机无二维码、真实 Bash 计时与退出、LAN 私网 IP 选项及无隧道、Quick 回退、快捷入口。八脚本语法与成对同源核对通过。Linux 目标系统真实部署和手机实测待验。 |
| Windows 本地范围与二维码 | 本地默认仅本机／模拟器，直接提供回环 HTTPS 与网页菜单。Wi-Fi 真机显式选活动私有 IPv4，菜单无穿透；Quick 独立确认 | [自包含配对源码及操作](../../部署/Windows/README.md)。回环跳过二维码；局域网按实际 IP 签会话证书，沿用实例数据、CA 与基准 TLS。终端及纯文本日志提供 URL 和公开 CA 指纹，收尾回收本轮会话证书 | 双脚本语法及除默认动作外正文一致。MacOS 上运行的 [PowerShell 隔离检查](../../测试/部署/Windows/生命周期.ps1/README.md) 42/42。宿主低于原磁盘保留线，使用一次性夹具提供合成预算，磁盘门禁另测。实际 OpenSSL 签发后按 IP SAN 严格验真，来源 TLS 字节一致。真实 Windows 服务、终端与实体手机待验。 |
| 六系统部署阶段耗时 | 每轮启动前只提示一次关窗影响。依赖准备与构建显示阶段名称，在同一行更新耗时和实际进度，行尾持续旋转，实际业务输出按原路径保留。重定向、纯文本终端和日志保留阶段起止与实际结果 | [MacOS](../../部署/MacOS/代码地图/README.md)、[Windows](../../部署/Windows/代码地图/README.md)、[Linux](../../部署/README.md#systems)的部署和反部署成对入口。进度状态限本轮，阶段结束及中断走原退出与清理逻辑 | 本轮 [MacOS 配对夹具](../../测试/部署/MacOS/反部署安全.mjs/README.md) 166 项通过，真实伪终端核对编译、Tunnel 等待、分段输出、失败码 17 和纯文本日志。另在两份入口用 21 列伪终端确认 `Ctrl+C` 退出 130 并清除旋转行。既有测试通过两种纯文本选项。[隔离原生部署](../../测试/部署/MacOS/成对原生集成.py/README.md)确认依赖检查在同一行从 1 秒刷新到 5 秒，严格 HTTPS、双账号互通及停止数据保留均通过，使用独立实例。本轮 [Linux 主机夹具](../../测试/部署/Linux/验证入口.mjs/README.md) 在 MacOS Bash 3.2 通过 137 项，含模拟轮询超时、排除旧下载字节及保留告警。6 项伪终端测试需要 Bash 4+，本机跳过。[Windows 主机夹具](../../测试/部署/Windows/生命周期.ps1/README.md)在 MacOS PowerShell 通过 70 项，使用控制台缓冲区替身核对时钟和行尾四帧旋转，覆盖后台日志保留、终端缩放降级、连续 HTTPS 试探和纯文本输出。目标 Linux 与原生 Windows 的真实部署和终端待验。 |
| 六系统工具归档下载 | 已有健康工具优先复用。缺工具时，在交互终端同一行显示实际传输进度。MacOS 按 HTTP 总长与 `.part` 累计字节计算，Windows 按实际写入字节计算。总长未知时，MacOS 显示连接状态或累计字节，Windows 显示 `--%`。四个 Linux 入口按响应总长度与 `.part` 字节数显示百分比。 | [成对入口](../../部署/README.md#tool-download-progress)。MacOS 续传沿用本轮临时下载文件，curl 连续 45 秒低于 1 KiB/s 时按原有策略重试。Linux 使用相同的 curl 停滞条件，重试重新获取。Windows 保留系统代理与原下载入口，单次响应读取停滞 45 秒触发原有重试。MacOS Node.js 优先采用官网有摘要的 `tar.xz`。归档在原临时下载目录校验，验真后才安装。本地日志保留结果与错误。 | [MacOS 成对隔离回归](../../测试/部署/MacOS/反部署安全.mjs/README.md) 核对停滞时行尾旋转、续传 20%、50%、100% 单行更新及重定向静默。PowerShell 在 MacOS 伪终端核对宽窄窗口、进度暂时不变和纯文本降级。以下下载与网络实测为既有记录。真实伪终端夹具核对续传累计 20%、50%、100% 在同一行，重定向安静，写错误停止。[Go 版本解析测试](../../测试/部署/依赖版本/README.md)通过。MacOS 独立下载官方 Node.js v26.14.0 ARM64 `tar.xz` 实际达到 100.00%，约 236 秒取得 30,650,584 字节，SHA-256、解包及 `node --version` 均通过。MacOS 宿主真实伪终端配合回环 HTTP 验证 PowerShell 7.7 的单行数字进度、重定向和 HTTP 503 失败。Linux 代表入口用原生 curl 对回环 HTTPS 验证同一行进度、重定向和 HTTP 403 失败，八份 Bash 脚本语法及两份 PowerShell 脚本解析均通过。Linux 宿主生命周期 110 项通过，六个既有构建计时用例因宿主 Bash 版本跳过。目标机完整部署及用户现有实例重跑待验。 |
| MacOS Go 跨会话复用 | 完成摘要、原生架构、版本和健康校验后，Go 安装到 JobsIM 用户级固定工具目录。部署和反部署下次发现并复用，临时下载及错误诊断继续归本轮。 | [MacOS 工具环境](../../部署/MacOS/README.md#environment) · [现行需求](../../需求/IM需求明细表.md/IM需求明细表.md#macos-go-toolchain-reuse) | 隔离验证部署后续失败、再次启动、并发准备、篡改校验与错误架构。本机已从已有归档复用安装 Go 1.27.5（arm64），与官方 SHA-256 一致。两个独立会话复检均选中同一固定路径，无需再次下载归档。 |
| MacOS 同一 Wi-Fi 真机调试 | 此前的实测候选由双击部署 → 本地部署 → 局域网启动。该轮预设与现行本地调试要求见上表。网关只绑定实际 Wi-Fi 私有 IPv4，双 PG、NATS 和九个 Go 角色仍在回环。健康后日志显示同一 HTTPS 根地址、实例公开 CA 证书及指纹，菜单和离线二维码使用当前地址 | [入口与配置](../../部署/MacOS/README.md#wifi-device-debug)。原实例数据、部署 ID、CA 和基准 TLS 持久保留，原证书缺所选 IP 时签发本轮会话证书。终端停止时回收会话服务并使离线二维码失效 | 两份入口的[隔离夹具](../../测试/部署/MacOS/反部署安全.mjs/README.md)全套 68/68，含 LAN 菜单、纯文本日志与原 CA 会话签发。实际 Wi-Fi 隔离部署通过严格 HTTPS、Web 静态资源、双账号消息及重试。PTY 标题红色加粗、地址绿色加下划线，日志保持纯文本。仅网关监听 LAN，无隧道，配对停止退出 0 后释放监听且保留数据。输入无漂移。默认实例本轮未切换，实体 iPhone 实测待验。 |
| MacOS Node 工具发现与下载门禁 | 按 `JOBS_IM_NODE`、PATH、受管工具与 Homebrew 稳定入口核对 Node/npm，符合官方目标的候选只注入本轮进程。下载仍核摘要，传输失败后重查目标卷 4 GiB 余量，明确写失败停止重试 | [平台说明](../../部署/MacOS/README.md#environment)及两份自包含脚本。构建工具和诊断归现有用户级目录或本轮私有会话 | [配对隔离夹具](../../测试/部署/MacOS/反部署安全.mjs/README.md) 76/76，覆盖磁盘不足与 curl 56 报写失败时的停止。实际隔离 LAN 的初始 PATH 无 Node，成功复用 Homebrew 稳定入口，无需下载 Node 归档，严格 HTTPS、Web、双账号消息及停机数据保留均通过。 |
| 部署工具版本表 | 六系统部署和成对入口显示工具版本与所用可执行文件。菜单所用 `fzf` 继续核验，表格省略该行。 | 路径列最多 32 个显示格。长路径按完整目录或文件名省略，完整值另列在表格下方。布局独立于终端宽度。支持颜色的终端使用蓝色，重定向输出为纯文本。 | MacOS 和 Linux 共用[表格渲染](../../部署/公共组件/依赖版本/tool-table.sh)，Windows 用控制台字符宽度对齐。MacOS 成对入口的 183 列伪终端核对完整 `go1.27.5` 目录及 `/opt/homebrew/bin/cloudflared`。Bash 与 PowerShell 主机夹具也核对了边框、路径与 `fzf` 继续启用。Windows／Linux 原生终端待验。 |
| 部署 PostgreSQL 主版本 | 六系统新实例使用 19.x，为业务库和独立恢复日志库分别建集群。 | 既有 18.x 数据使用同主版本配套工具。备份、停止和归零沿用原实例，归零保留物理集群。业务库和独立日志库主版本不一致时停止，存量升级须独立迁移两库。 | [Unix 配套工具发现](../../部署/公共组件/依赖版本/postgres.sh)和 Windows 依据各自的 `PG_VERSION` 检查版本。MacOS 用真实双 19.0 从空实例部署、验证严格 HTTPS 和双账户链路后仅停保留。真实双 19.0 和双 18.7 均通过九角色迁移、备份、归零、TLS 与 JetStream 重启。MacOS 上的 Linux 版本表和 Windows PowerShell 夹具验证新实例采用 19、旧实例复用 18 和拒绝不匹配版本。Linux／Windows 目标系统的原生部署待验。[隔离测试入口](../../测试/部署/MacOS/README.md) |
| [**MacOS**](https://www.apple.com/macos/) 部署与反部署工具 | 查询官方目标后复用本机健康工具。缺失、过旧或损坏时先核对已有归档，仅在缺少合格包时下载。同版本安装串行，旧目录与在运行的程序留在原位。 | [用户工具目录](../../部署/MacOS/README.md#tool-cache)跨会话持久保留。两入口共用[安装和复查逻辑](../../部署/公共组件/依赖版本/tool-cache-macos.sh)。 | [隔离用例](../../测试/部署/MacOS/反部署安全.mjs/README.md)覆盖升级、损坏、并发和历史归档复用。复用本机旧会话安装包准备 [**NATS**](https://nats.io/) 2.15.4，回放版本记录，两入口均选中同一文件且未下载。未重启在用服务。 |
| 部署工具版本来源 | 六系统从后端 `go.mod` 读取 Go 最低版本。MacOS 和 Windows 从 Web `package.json` 读取相应入口的 Node 最低版本。MacOS 原生演示和 Web 环境入口也按清单发现可用工具。Linux 传输失败后重查磁盘空间，明确的本地写失败停止重试 | [部署入口](../../部署/README.md)与[MacOS 环境](../../部署/MacOS/README.md#environment)。依赖锁、受管工具缓存和数据目录沿用各入口的现有位置 | MacOS 当前源码隔离环境以无 Node 的初始 PATH 完成严格 HTTPS、双用户聊天和停止保留。Go、Node 下限读自替换后的清单已通过夹具验证。Windows PowerShell 与 Linux 脚本通过 MacOS 宿主隔离检查，目标系统原生部署待验。 |
| PostgreSQL 19 双库升级 | 新实例默认 19.x。MacOS 部署与反部署均提供 `upgrade-postgresql`，迁移已停机的 18.x 业务库及独立恢复日志库。 | 独立兼容检查和复制，私有 Unix socket 验证应用域数据库。切换断点可接续，原 18 目录与迁移日志保留。已封印的恢复交接实例走对应流程。 [MacOS 维护入口](../../部署/MacOS/【MacOS】部署.command/README.md#postgresql-upgrade) | 隔离 PostgreSQL 18.7→19.0 通过两库切换断点、收据重跑、Go 九角色启动及登录、消息与日志保留。实际 MacOS 实例两库已切至 19.0，源和目标 216 张应用表或物化视图的内容摘要及日志库序列相同，均保持停机。其他平台原生存量迁移待验。 |
| 业务 Go 依赖只读检查 | 后端和二维码模块分别生成版本报告，部署使用原 `go.mod` 和 `go.sum`。 | 后端 45 秒、二维码 30 秒。默认 Go 模块代理超时后用剩余时间直接查询上游，显式配置的来源按原设置使用。 | [依赖版本解析器](../../部署/公共组件/依赖版本/README.md)。隔离测试验证超时回退和显式来源；本机实际两模块查询完成，依赖锁摘要一致。 |
| MacOS 部署的 Go 构建 | 双击部署默认按现有依赖锁构建。确认更新后，MacOS 终端显示目标模块 ZIP 缓存数量、当前写入字节数及耗时。依赖解析器、后端和离线二维码工具显式使用 `-buildvcs=false`，跳过为嵌入版本信息而查询 Git 工作区状态 | [MacOS 平台说明](../../部署/MacOS/README.md)。参数随部署和反部署脚本的构建调用生效，范围限于这三个 Go 产物 | 2026-11-25，修前解析器复现 Git 状态检查退出 128，修后通过构建与版本比较，离线二维码生成成功。按 `go.sum` 核验后端依赖后，隔离[原生部署及停止](../../测试/部署/MacOS/成对原生集成.py/README.md)通过严格 HTTPS、Web 资源、双用户消息和停止后数据保留检查。本机默认实例启动待验。2026-12-07 两份 MacOS 入口隔离回归 152 项通过。慢速本地 Go 模块代理验证了实际 ZIP 字节增长、缓存复用、失败回退及源码锁保留。 |
| MacOS 部署／反部署实例归属 | 原双击入口及实例路径沿用默认值。用户确认后持实例锁核对原实例。旧设备编号变化时核对已绑定的部署 ID 和登记的全部顶层资源。卷 UUID 和 inode 一致时，设备编号变化不阻断新版原点及新版反部署快照。`check`、`plan`、`status` 保持只读 | `.Deployment/origin` 持久化新版卷 UUID 和 inode。旧原点核对通过后迁移并保留旧资源登记。旧版反部署断点沿用原设备校验。见[平台说明](../../部署/MacOS/README.md)、[部署脚本](../../部署/MacOS/【MacOS】部署.command/【MacOS】部署.command)和[反部署脚本](../../部署/MacOS/【MacOS】反部署.command/【MacOS】反部署.command) | 2026-11-25，两入口语法通过。[隔离安全回归](../../测试/部署/MacOS/反部署安全.mjs/反部署安全.mjs)含原有用例共 62/62，通过旧原点迁移、资源身份差异拒绝及旧断点保留等检查。[工作树搬迁回归](../../测试/部署/MacOS/工作树搬迁.py/工作树搬迁.py) 16/16 通过。默认实例的 18 项资源、部署 ID 与卷 UUID 仅通过只读资格核对，实例仍用旧收据，实际迁移与启动待验。 |
| iOS 页面强调色／实心徽标与按钮 | 主题默认仍跟随系统，手动主题仍由现有设置控制；动态强调色随有效 trait 解析，白字实心底保持深绿 | 无新增持久化；[IMUI](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift)、[会话徽标](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationCell/IMConversationCell.swift)、[消息气泡](../../代码/项目代码/前端/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift)。修黑夜3.66／3.16:1低对比，文字与底色分工，保复用行为 | 最终65本地原生＋1演示UI同轮0失败／跳过、十语各209键、源SHA稳定；新建本端sim已Shutdown。[原件](../测试/回归/20261116-全项目回归/iOS/README.md)。本轮无API／正式系统保存／真机 |
| Android 正式导出本机任务页 | 两条十语说明使用设备／应用数据语境，明确本机任务记录边界 | 无新持久化／请求／默认值；原Room任务及页面生命周期保持。[文案源](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/PersonalExportStrings.kt) | 最终应用3e72d039／测试76826edf编译，16 JVM通过；原生方法未设备执行。原119cd中间包与旧Dist保留，[原件](../测试/回归/20261116-全项目回归/Android-HarmonyOS.md) |
| Harmony 正式导出／状态文案 | 保存异常明确throw，状态switch符合ArkTS约束；德语本机任务用设备语境，默认操作与页面取消行为保持 | 不增加RDB字段或凭据；[ExportFiles](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/ExportFiles.ets)、[Index](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/pages/Index.ets)、[ExportText](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/ExportText.ets)；修主机测试无法发现的两处真实编译阻断 | 最终应用ceb9df45／含42方法的测试9c5eec59均编译；当前导出18主机、认证41及S2同步35按各自输入分列通过。未签名／安装／Hypium／HDC／真实HTTPS，[原件](../测试/回归/20261116-全项目回归/Android-HarmonyOS.md) |
| Web 正式导出日期 | 所选Intl语言缺失时用本地时区数字日期；支持时仍用所选语言，页面重绘时生效 | 无持久化或请求变更；[DataExportPanel](../../代码/项目代码/前端/Web/Src/DataExportPanel.tsx)，修藏文日期静默借宿主中文 | 同字节反例旧源失败→19 Chrome组通过，TS／独立生产构建通过，JS a78e21b9；其它专项按其源范围分列。未部署新包／真实API／用户保存，[原件](../测试/回归/20261116-全项目回归/Web-CLI.md) |
| CLI 当前完整本地集 | 版本化群治理、同实例普通迁移和逐store收讫协商已接；默认cloud_history／transport_only，原nonce／family／物理库围栏和真实原生probe保持 | 当前52项Go源码／外置测试及锁文件输入冻结；群治理5专项、迁移10方法、逐store协商12方法均纳同一完整候选；源码导航见[CLI](../../代码/项目代码/项目代码/CLI/README.md) | [当前完整结果](../实现进度/20261116-剩余能力闭环/逐store收讫证据/CLI-升级门禁最终-20261117-142600/完整本地结果.json)：135 PASS／0 FAIL／2环境SKIP，跑前后52输入SHA一致；实际Mach-O arm64产品已构建且--help退出0，产品与.test分别记SHA。真实HTTPS协调器及系统秘密库诊断未启；[报告](../实现进度/20261116-剩余能力闭环/逐store合格收讫.md) |

开发入口补充：[iOS ScriptsByPods](../../代码/项目代码/项目代码/iOS/Scripts/ScriptsByPods/README.md)提供当前工程 Pod Install／Update 两个手动 Behavior，两个自包含包位于 iOS 工作区的 `Scripts/ScriptsByPods/`，与 Xcode 用户级菜单的相对路径一致。默认空回车基础操作，大写 YES 完整流程，其它输入／EOF／Ctrl+C取消；确认后仅本次子进程环境生效，可能更新 Pods／锁文件／工作区，日志在系统临时目录，结束不回滚 CocoaPods 修改。2026-12-11 修复两个菜单找不到脚本。脚本内容及执行位与移前一致。两个工具经 JobsIM 工作区与工程、含中文空格的迁移副本共 8 项只读定位。真实 Xcode 在隔离工作区分别点击两个菜单，确认相对启动路径和当前工作区环境。验收范围为启动及定位，未执行 CocoaPods。

[官方 CDN 下载重试](../../代码/项目代码/项目代码/iOS/Scripts/ScriptsByPods/README.md#trunk-retry)由 [Podfile](../../代码/项目代码/项目代码/iOS/Podfile) 在安装、更新时通过已有 Swift 模板启用。基础和完整模式均保留固定 CDN。官方 trunk 的 HTTP/2 帧或流错误仅使同一地址剩余的原生重试改用 HTTP/1.1，不增加次数，不写全局配置。提示随原命令记录，进程结束即失效。2026-12-15 核对两个脚本的工作区和工程定位，隔离终端使用替身命令和本机 CocoaPods 解析器，覆盖两种模式、取消、单地址回退及其他地址保持 HTTP/2。模板缺模块、旧接口和异常均已验证告警后继续。未执行真实安装或更新。

<span id="ios-pod-groups">**iOS 依赖分组与组件测试 · 2026-12-17**</span>　[准备脚本](../../代码/项目代码/项目代码/iOS/Scripts/PrepareDependencies.rb)和日常安装共用[依赖清单](../../代码/项目代码/项目代码/iOS/Podfile.deps)。`Development Pods` 仅含 37 个 Jobs 自研或封装组件（含 `BRPickerViewSwift`）。`Pods` 有 22 个直接外部库和 1 个传递依赖 `NSObject+Rx`，其中 20 个由原先的本地路径改为外部来源，包括 Moya。GRDB.swift 7.11.1 从官方标签归档安装并核对 SHA-256。每次安装重新生成分组和测试目标，版本与来源由[锁文件](../../代码/项目代码/项目代码/iOS/Podfile.lock)记录，旧 `Vendor` 目录不参与构建。无新增应用设置或持久化数据。

- **工程验证**　GitHub 克隆超时，本次用核对过公开规格与版本的本机源码准备临时缓存，GRDB 归档实际下载通过。隔离副本在没有 `Vendor`、模板没有 `Pods` 的情况下完成首次准备和锁定重装。当前工作区重复安装及取消临时缓存后的 `pod install --deployment --no-repo-update` 通过。原有 78 项 Pod 及子规格版本和依赖关系保持，新增 3 个测试规格。清单与 `Pods/Manifest.lock` 一致，全部 60 个 Pod 的目标、Scheme、来源分组和[第三方许可文件](../../代码/项目代码/项目代码/iOS/Dependencies/ThirdPartyLicenses.json)均已核对。Xcode 中确认 Moya 位于 `Pods`，两个红钻引用相邻、可打开，未进入编译阶段。
- **模拟器实测**　Xcode 27.3、iPhone 18 Pro 模拟器、iOS 27.3。主应用和测试目标 Debug 构建通过。[三组 Stability](../../测试/前端/iOS/README.md#pod-stability)分别通过核心 2 项、存储 1 项、传输 2 项，测试文件未编入生产目标。宿主的存储与隔离数据库测试共 12 项通过，[存储探针](../../测试/跨端移动数据库/基线/README.md)的 9 条记录全部通过。iOS 原生工作流已移除创建 `Vendor` 的步骤，`actionlint` 和 Bash 语法检查通过。未验证完全空缓存联网安装、远端 CI 或真机。

2026-12-12 核对 iOS 源清单与实际安装。普通 API 经 JobsIMTransport／JobsNetworking 使用 Alamofire 5.12.2，实例 CA 按已确认来源校验。共享 `JobsSwiftDSL` 和 `JobsSwiftBlock` 的 Podspec 和 SwiftPM 清单移除 AFNetworking、YTKNetwork 与旧兼容规格，保留 `Core`，历史 YTK 示例直接管理自身依赖和 Swift 扩展。JobsIM 真实工作区重装通过，61 项依赖声明、59 个 Pod，`Podfile.lock` 与 `Pods/Manifest.lock` 字节一致。已解析的两个本地 Podspec、工作区依赖锁和 Pod target 均没有旧网络库或 Objective-C 版 `JobsContactIndex`。[安装入口](../../代码/项目代码/项目代码/iOS/Podfile) · [依赖锁](../../代码/项目代码/项目代码/iOS/Podfile.lock)

| iOS 本轮变更 | 行为与默认值 | 持久化与生命周期 | 代码及验证状态 |
| --- | --- | --- | --- |
| 联系人／选人建群 → 字母索引 | Swift 索引保留点击、拖动、按住字母提示和空分组跳过。默认根据可用分组及滚动位置更新选中项，VoiceOver 调节仅遍历有数据的分组。头像占位字和颜色由 `JobsAvatarInitials` 提供 | 索引随页面创建和回收，松手或取消时隐藏字母提示，无新增持久化 | iPhone 17e／iOS 27.2 工作区构建和四项定向回归通过，覆盖点击与拖动、空分组、建群选人、无障碍调节和头像占位配色。未在物理设备上复核触感及声音。[Swift 索引](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactIndexView/IMContactIndexView.swift) · [联系人索引入口](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactSectionIndex.swift) · [头像](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAvatarView/IMAvatarView.swift) |

2026-12-11 网络回归以 Xcode 27.2 构建并启动隔离的 iOS 27.2 模拟器。三项定向测试通过，覆盖主机名及过期证书拒绝、局域网证书码限制和固定 WSS 地址。主机名测试采用样本证书有效窗口内的日期，应用运行时的证书校验使用实际时间。[定向用例](../../测试/前端/iOS/IMLifecycleTests.swift)

### <span id="ios-home-settings-profile-20261126">2026-11-26 iOS 首页、设置与资料</span>

> 本表记录较早一轮的首页、设置与资料基线。联系人、档案与聊天的新交互及当前验证见[本轮盘点](#ios-contact-chat-refinement-20261126)。

| 入口 | 行为及默认值 | 生命周期与代码 | 当前验证 |
| --- | --- | --- | --- |
| 联系人、添加朋友、消息 | 联系人与消息显示固定标题，搜索在标题下。搜索区域无额外深色底板。新的朋友、群聊、星标朋友显示实际数量，零条禁用入口。联系人常驻本人，进入可发文字和文件的本人会话。添加朋友的匹配结果显示昵称与保留大小写的用户名。 | 数量按有权进入二级页面的数据计算。本人会话由账户的唯一后端会话标识确定，同账号多设备共用。入口见 [联系人](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[添加朋友](../../代码/项目代码/前端/iOS/JobsIM/UI/IMFriendSearchVC/IMFriendSearchVC.swift)与[消息](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationsVC/IMConversationsVC.swift)。 | iPhone 13／iOS 27.2 模拟器通过标题、搜索位置、计数、零入口和本人文本会话。深色添加朋友的 UIKit 回归验证自绘用户名保持可见。隔离真实 HTTPS 验证两设备共享唯一会话、收取文字和原始文件，独立账号不能读取。 |
| 动态列表空态与刷新 | 空态用 JobsIM Logo，点击触发同一列表的真实刷新。有下拉的入口与空态使用同一个 JobsByPods 刷新动作。分页的消息搜索／收藏也可向上加载。主联系人列表始终显示本人。 | [空态 UI](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift)复用 JobsEmptyAuto，刷新手势复用 JobsByUIKit 并继续使用原有请求、游标及错误处理。 | 模拟器通过 Logo 与空态触发真实下拉回调的原生测试，以及浅色／深色消息列表下拉。上拉分页已接现有游标，完整网络分页手势待核。 |
| 设置及通知 | 已登录设置只在 Debug 显示服务器地址与本机收讫资格。首次登录前的服务器连接入口供配置实例。字号从底部列表选择，选中后保持当前页，完成后返回同一设置。通知或消息预览切到实际状态后，从应用头部向下显示结果。 | [设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)与[字号面板](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMFontSizeSheetVC.swift)。沿用本地和实例同步的字号偏好、账号隔离的通知偏好，横幅自动收起。 | 模拟器通过字号选择、选中留在同一面板、关闭回到原设置，以及通知预览状态横幅。Debug 专属入口核对编译分支，Release 真机菜单待核。 |
| 登录设备、注册与切换账号 | 每台设备一组，点击设备标题可伸缩并读取登录时间、设备标识等实际字段。本机通过主动退出，其他设备可撤销。重复注册展示明确原因。只有一份本地账号时直接去登录／注册，有多个时保留账号选择。 | [设备页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMDevicesVC/IMDevicesVC.swift)和[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)。撤销由服务端作废目标凭据，切换继续保存已绑定账密和隔离历史。 | 独立 PostgreSQL 验证旧库迁移、用户名大小写变体、重名、登录匹配与受保护名字。真实撤销后目标远端访问与刷新凭据均返回 401，当前设备凭据继续可用。签名模拟器的 Keychain 回归验证大小写变体独立，撤销只清除对应账号的记住密码。设备视图与单／多账号路由已构建，真实公开实例与实体设备的 UI 待核。 |
| 个人资料与头像 | 更换头像从底部显示相册、相机、取消。选择来源以后才申请对应系统权限。编辑签名点输入区外收键盘，长按 UID 写入剪贴板并显示提示。 | [资料页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)与[头像来源](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAvatarVC/IMAvatarSourceChooser.swift)。权限复用本人 JobsByPods。符合既有上限的 GIF 保留原始字节。头像持久化及重试沿用原操作，键盘、面板和提示是当前页面状态。 | iPhone 13／iOS 27.2 模拟器实测来源面板顺序、取消、首次系统相册授权及选中真实测试图返回。签名点外收键盘、长按 UID 及应用内复制提示通过。真机相机与正式账号选图上传待核。 |

### <span id="ios-contact-chat-refinement-20261126">2026-11-26 iOS 联系人、资料与聊天交互</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 对应[现行需求 3.3.2](../../需求/IM需求明细表.md/IM需求明细表.md#ios-contacts-chat-refinement)，按新版源码与[本轮验证](../测试/前端/iOS/20261126-联系人与聊天/README.md)记录。

| 入口 | 行为及默认值 | 生命周期与代码 | 当前验证 |
| --- | --- | --- | --- |
| 联系人导航、搜索和本人 | 「添加朋友」在右上导航栏内，搜索固定在导航栏下面。点搜索框外、列表入口或者索引收起键盘，原交互继续执行。三个入口使用等大有底色的图标方块，标题同列对齐，数量为零时禁用。本人常驻，标题只显示名字，点击仍进入本人会话。 | 点按与键盘焦点随当前页面释放，入口数量读现有联系人、入站申请及群聊投影。个人身份与本人会话沿用现有账户数据。见[联系人](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)。 | iPhone 17／iOS 27.2 模拟器的联系人导航与焦点回归通过，覆盖导航按钮位置、点外收键盘、零数量、本人名称和自聊。真机及放大字号仍待核。 |
| 添加朋友与好友申请 | 新 iOS 申请填写文字或选择图片／视频，选定材料可预览、移除后再送出。收件卡显示用户名、服务端申请时间、状态与获权材料，失权时显示通用提示。已有无材料申请可读取，旧客户端仍可发无材料申请。 | 原请求 ID 和载荷绑定，服务端保存申请及材料引用，下载按双方当前资格限制。图片／视频由收件人主动打开。见[申请编辑](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactRequestComposerVC/IMContactRequestComposerVC.swift)、[好友申请列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift)及[后端材料](../../代码/项目代码/后端/Go/contact_verification.go)。 | 隔离 HTTPS 材料专项通过 36 项断言。iOS 选择、预览、接收及系统授权待本轮运行验收。 |
| 本人档案自动提交 | 本人档案直接编辑用户名、昵称及签名，移除编辑说明和保存按钮。确认返回且有修改才提交。取消手势、进入头像子流程和只读档案均不提交。错误在返回后的页面反馈，重进可修正或重试。 | 离页草稿按账户命名空间及认证家族隔离，仅将编辑字段发给服务器。授权复读确认后删除当前版本，未确认保留草稿，旧原单可续。见[档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)和[资料提交](../../代码/项目代码/前端/iOS/JobsIM/Services/IMProfileEditingService/IMProfileEditingService.swift)。 | iPhone 17／iOS 27.2 模拟器验证点返回后个人中心昵称更新、重新进入后签名保留。注入回执的四个用例覆盖迟到改名、保留无关服务端改动、确认不符及旧原单续办。十语语法通过。手势取消及实际网络失败恢复待核。 |
| 账号切换 | 头像在姓名之前，未取得本机缩略图使用 JobsIM Logo。单账号和多账号统一走[当前底部窗体规则](#ios-personal-avatar-history-20261126)。 | 只在账号活动且头像获权时存本机缩略图，读取匹配保存登录绑定、实例恢复代际与头像路径，同账户擦除时走原本地命名空间清理。见[账号面板](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)和[本机账号绑定](../../代码/项目代码/前端/iOS/JobsIM/Services/IMAccountUIService/IMAccountUIService.swift)。 | 多账号与实际头像切换待验。 |
| 消息列表、搜索与归档 | 移除「本地历史（只读）」和「会话显示」入口及专用页面。保留的消息与联系人搜索与当前主题衔接。有归档时，归档入口只在「全部」列表首位，空归档不显示。进入后可打开会话或解除归档。 | 消息 Tab 默认「全部」，归档从当前账号已提交的本人会话视图读取。原有历史与同步服务继续由其实际入口使用。见[消息列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)和[本人会话视图](../../代码/项目代码/前端/iOS/JobsIM/Services/IMPersonalStateService/IMPersonalStateService.swift)。 | iPhone 17／iOS 27.2 模拟器通过浅色及深色消息列表、搜索框可见、下拉刷新与进入聊天布局。归档首项及分组有源码，页面全链待验。 |
| 会话置顶及聊天内置顶 | 单聊和群聊可置顶会话，用服务器确认的本人设置排序。消息置顶和取消可分别作用于本人或双方／群成员。单条和多条共用一个可水平滑动的栏，双重作用域合并显示。仍在记录中时点按定位，清除本地记录后仍可查看服务端有权读取的置顶内容。 | 会话顺序经本人视图持久化，消息共享与本人置顶分别存于 [**PostgreSQL**](https://www.postgresql.org/)。旧共享置顶沿用，群共享操作验证权限，读取过滤撤回、过期及失权，弱网失败不显示已提交。见[消息列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[置顶栏](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/View/IMChatPinBar/IMChatPinBar.swift)及[消息置顶接口](../../代码/项目代码/后端/Go/message_pins.go)。 | 隔离严格 HTTPS 验证通过 100 项核心断言，服务重启后另用 17 项调用核对置顶持久化和活动过期。56 份外置回归通过，涵盖实际双数据库的迁移。iOS 本机清除分界单测通过，覆盖编辑版本晚到、原消息客户端 ID 及恢复代际。iPhone 17／iOS 27.2 模拟器实测单条、多条横滑、点按定位、清除后继续查看及分别取消置顶通过。正式账号多设备实测待验。 |
| 聊天气泡背景及即时状态 | 记录区按主题绘制原生淡色线描。移除「真实会话」和常驻「我的同步状态」，正常连接时仅显示会话标题。连接异常或对方输入、上传时才显示状态。 | 背景随有效主题重绘，客户端离开会话结束活动，服务端限定当前有权会话并将活动保存在内存，八秒过期。见[聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[背景](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/View/IMChatWallpaper/IMChatWallpaper.swift)与[即时活动接口](../../代码/项目代码/后端/Go/conversation_activity.go)。 | 浅色、深色聊天布局模拟器用例通过，覆盖会话标题、消息、输入区及发送按钮。即时活动接口纳入上述严格 HTTPS 断言。前后台转场与双客户端实时状态待验。 |

<span id="ios-personal-avatar-history-20261126"></span>

> 对应[现行需求 3.3.3](../../需求/IM需求明细表.md/IM需求明细表.md#ios-personal-center-avatar-history)。

| 入口 | 行为与生命周期 | 实现与验证 |
| --- | --- | --- |
| 切换／退出账号 | 底部窗体只有本机已挂载账号和末行「登录其他账号」。个人中心列表下面的退出按钮需再次确认，账号凭据和会话隔离沿用原流程。 | [个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)底部窗体、登录其他账号和退出取消／确认已在模拟器通过。实际多账号切换待验。 |
| 签名与档案 | 按 UIKit 键盘通知抬升到活跃输入区可见，回收时恢复原位；档案移除头像，离页仍自动保存。 | [用户档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)本人和对方档案、竖屏键盘避让及复位、离页保存已在模拟器通过。 |
| 收藏、添加朋友与申请 | 收藏去掉常驻会话文案。添加朋友点框外即失焦。好友申请左滑后点删除才提交，成功移除本人记录，其他账号不受影响。 | [收藏](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)和[添加朋友](../../代码/项目代码/前端/iOS/JobsIM/UI/IMFriendSearchVC/IMFriendSearchVC.swift)已在模拟器通过。[申请页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift)已接入，[删除接口与同步](../../代码/项目代码/后端/Go/contact_request_delete.go)通过隔离 HTTPS 和旧投影拒绝回归。 |
| 当前头像与头像历史 | 个人中心点当前头像进入设置。顶部继续下拉进入本人历史头像轮播，长按后确认删除指定项。删除当前头像恢复默认图。有效历史来自服务端已发布记录，删除后撤销历史下载权限，独立日志保留恢复防回退事实。轮播只在展开且可见时计时，折叠和进入后台停止。 | [个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)已通过默认头像展开、收起、设置入口和首次相册授权选图。三个 Demo 已通过各自手势回归，[历史接口](../../代码/项目代码/后端/Go/avatar_history.go)通过 60 项隔离 HTTPS 断言。 |

[本轮原生与接口验证](../测试/前端/iOS/20261126-个人中心与头像历史/README.md)记录各工程运行边界与待验项。

### <span id="ios-foundation-ux-20261127">2026-11-27 基础版 iOS 交互与调试入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认与生命周期 | 源码与验证 |
| --- | --- | --- |
| 个人中心、档案、头像 | 折叠头像直接打开系统来源单；头像上滑收起提交当时可见的历史项。展开媒体可显示静态、GIF、静音视频，折叠、换号与离页停播。本人由聊天进档案时可换头像，签名占位及分组图标跟随主题。 | [个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)、[档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)、[服务端历史](../../代码/项目代码/后端/Go/avatar_history.go)。隔离 HTTPS 80 项通过，JobsIM 头像入口及 UIKit、SwiftUI Demo 手势回归通过。 |
| 联系人与消息列表 | 可拨动字母索引，浮标／振动／短音跟随；签名与头像读取当前获权资料。会话草稿红字，已发预览灰字；行头像显示未读数量，消息 Tab 用数字标记待提醒的接收消息；滑动和长按动作遵循既有会话权限。 | [联系人](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[会话列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)。联系人布局、本人会话、搜索失焦及主题消息布局通过模拟器回归。物理反馈留待真机。 |
| 聊天、草稿及语音 | 聊天头像点按打开档案。草稿每次输入变化写入账户与会话的本机存储。语音气泡播放选择的音频，导航下播放条支持暂停、关闭和 1／2／3／5 倍速。离页、失权和后台清理播放器。 | [聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、`JobsVoicePlayback` 本地 Pod。四套 Demo 完整工作区通过构建后，Swift UIKit 组件接入 JobsIM。JobsIM 模拟器验证授权、录音、发送、播放、暂停、2／3／5 倍速及关闭。 |
| 位置共享 | 设置开关默认关闭，授权后请求一次系统位置和区划，存市县标签及粗化坐标。关闭清除存值。私聊仅返回标签，弱网、离场、切账号和失权按当前请求重验。 | [iOS 位置服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMLocationService/IMLocationService.swift)、[目录位置服务](../../代码/项目代码/后端/Go/profile_location.go)。隔离 HTTPS 28 项通过。 |
| 调试设置与崩溃日志 | 设置的 Debug 专属入口集中，退出由个人中心承接。MetricKit 诊断在本机保存，支持左滑、编辑多选、全选、删除及手动导出。iOS 提供精确时间时按秒显示，只有诊断时段时标明时段。 | [设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)、[崩溃诊断](../../代码/项目代码/前端/iOS/JobsIM/Services/IMCrashDiagnostics/IMCrashDiagnostics.swift)、[崩溃列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMCrashDiagnosticsVC/IMCrashDiagnosticsVC.swift)。模拟器以测试记录验证时间、编辑、多选、滑动删除和导出入口。系统实际崩溃诊断投递留待真机。 |

[基础版合同与三阶段范围校核](../实现进度/20261127-基础版范围校核.md)记录主数据、权限和各阶段的交付范围。

### <span id="ios-chat-timeline-20261127">2026-11-27 基础版 iOS 聊天时间线、恢复与导航</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认、持久化与生命周期 | 源码与验收 |
| --- | --- | --- |
| 消息日期与已读 | 本地有效时间按设备时区分日，日期头带年，发送时间只显示时分，和正文末尾或语音时长排在同一行。普通私聊默认关闭对外已读，仅明确开启后返回自己消息对应的真实阅读 ID。取消授权或会话失权清除对外投影。 | [聊天](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)。见本节运行证据。 |
| 语音与置顶 | 语音气泡用授权音频生成主题波形，播放进度跟随实际时钟。整条消息行长按，点击语音仍播放。置顶标记与条数对应，历史语音置顶使用本地化摘要。 | [聊天](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[置顶条](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/View/IMChatPinBar/IMChatPinBar.swift)。见本节运行证据。 |
| 历史恢复 | 临时失焦和传输失败保留同一授权下已提交的 SQLite 正文与游标，前台先读本机再同步。撤权及恢复代际变化仍走原隔离。 | [iOS 会话](../../代码/项目代码/前端/iOS/JobsIM/Services/IMSession/IMSession.swift)、[缓存回归](../../测试/前端/iOS/IMAuthoritativeSyncTests.swift)。见本节运行证据。 |
| 消息 Tab 与返回计数 | 只累计尚未处理的接收内容，草稿、自发、自聊及手动未读状态不并入。消息分支聊天的返回按钮显示实际未处理数；用户消除外层角标后的差异见[移动端角标规则](#mobile-requests-badges-avatar-cancel)。其他二级页采用一级 Tab 标题，沿原栈返回。 | [Tab 容器](../../代码/项目代码/前端/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift)、[返回按钮](../../代码/项目代码/前端/iOS/JobsIM/UI/IMBaseVC/IMBaseVC.swift)。见本节运行证据。 |
| 头像收起 | 上推沿展开几何反向收起。中断或短拖回到展开态。收起完成时使用已选历史头像，播放及切换按原生命周期。 | [个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)、Swift UIKit `JobsAvatarHistory` 本地 Pod。见本节运行证据。 |

[现行需求 3.3.5](../../需求/IM需求明细表.md/IM需求明细表.md#ios-chat-timeline-20261127)

- 正常 iOS 模拟器构建通过。浅色及深色聊天页面检查了日分隔、气泡时间和真实阅读投影的演示样例。两条置顶的分段、滑动、定位、清除本地历史及取消置顶通过回归。
- 模拟器通过三 Tab 返回标题、草稿预览与红点互不影响的场景。语音回归通过原生录制与发送、播放键及波形区域长按、语音置顶摘要与取消置顶、播放菜单倍速和关闭。
- SQLite 回归通过两项，覆盖暂停时保留提交、打开磁盘库、恢复代际隔离、拒绝迟到增量，以及断网、超时、限流和临时网关错误与明确失权的差异。模拟器从快速和完整后台回前台，保留原聊天记录和垂直位置。
- Go 常规测试通过。严格校验 CA 的隔离 HTTPS 场景执行 38 次请求及 11 项权限断言，覆盖默认关闭、稀疏与连续的真实阅读、发件人 ID 范围、关闭共享、外人拒绝和拉黑导致授权失效。
- Swift UIKit Demo 的头像短拖复位、完整上推与历史头像选用通过模拟器测试。真实设备应用切换器手势、减少动态效果和实机联网续接仍待验证。

### <span id="ios-offline-profile-settings-20261127">2026-11-27 基础版 iOS 离线访问、档案和设置</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认、持久化与生命周期 | 源码与验证 |
| --- | --- | --- |
| 冷启动、消息列表、聊天 | 当前已保存账号在已核验的刷新凭据有效期内先呈现获权的本机 SQLite 会话与历史。连续重连失败或首次等待满 12 秒后显示连接失败。支持手动重试和后台恢复。已知撤权、会话过期和恢复代际隔离继续收束本地投影。 | [消息列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[凭据](../../代码/项目代码/前端/iOS/JobsIM/Services/IMAuthCredentials/IMCredentialPair.swift)、[重连](../../代码/项目代码/前端/iOS/JobsIM/Services/IMSyncCoordinator/IMSyncCoordinator.swift)。真实隔离 HTTPS 服务停机后的模拟器冷启动、读历史、手动重试和服务恢复实测通过。 |
| 个人中心、切换账号、登录设备 | 本人页显示「我的档案」「我的收藏」，iOS 设备标题显示平台名。账号窗体由底部进入，按挂载行数加登录行自适应，最高半屏。内容溢出时可滚到顶部后下拉关闭。继续使用本机账号清单及原账号隔离。 | [个人中心和账号窗体](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)、[登录设备](../../代码/项目代码/前端/iOS/JobsIM/UI/IMDevicesVC/IMDevicesVC.swift)。模拟器通过窗体小于半屏、列表内下拖关闭、重新打开和进入登录页。大量真实挂载账号的溢出列表另待验。 |
| 档案、二维码、用户名 | 本人可维护生日、地址，用户名显示固定 `@` 并可复制。邮箱、电话、生日、地址按字段值和当前可见权限呈现。两个可折叠区分开生成短期联系人和面对面接收文件码。用户名查找默认沿既有可发现性，关闭后仍匹配此人，查找入口和从该路径新建交互受限。旧账号没有新增记录时使用默认值。 | [档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)、[二维码](../../代码/项目代码/前端/iOS/JobsIM/UI/IMProfileQRCodeVC/IMProfileQRCodeVC.swift)、[服务端权限](../../代码/项目代码/后端/Go/profile_discovery.go)。模拟器实测双二维码分区。隔离 HTTPS 通过 45 次请求及 16 项语义、权限断言。实体双机扫码待验。 |
| 设置、通知、恢复材料 | 设置组可折叠，数据和账号安全各有子页，注销入口红色。「我的同步状态」改由相关业务直接呈现。通知行直接切换并在顶部反馈。恢复材料先说明再进入一个可复制文本页，真实生成继续要求系统设备身份验证和本机此前选择记住的同账号密码。旧服务端哈希无法还原成恢复码。 | [设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)、[恢复材料](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMRecoveryMaterialsVC/IMRecoveryMaterialsVC.swift)。模拟器通过设置折叠、二级页、恢复说明与通知。系统身份验证后的实际取码待真机验证。 |
| 群聊邀请 | 确认默认关闭。创建群或加成员时按目标目前设置决定直接加入或发送限目标账号的 24 小时邀请。本人点按并确认后加入，群内显示待确认状态。数据库保存偏好和邀请进度，撤权、过期和重复点击走服务端校验。 | [iOS 收件与确认](../../代码/项目代码/前端/iOS/JobsIM/UI/IMGroupInvitationInboxVC/IMGroupInvitationInboxVC.swift)、[服务端群邀请](../../代码/项目代码/后端/Go/targeted_group_invites.go)。隔离严格 HTTPS 通过直接加入、建群／加人发邀、目标接受、他人拒绝、重复幂等和拉黑撤权。原生双账号收件流程待真机验证。 |

[现行需求 3.3.6](../../需求/IM需求明细表.md/IM需求明细表.md#ios-offline-profile-settings-20261127)

### <span id="ios-contacts-avatar-tabs-20261127">2026-11-27 基础版 iOS 联系人、头像和 Tab</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认、持久化与生命周期 | 源码 |
| --- | --- | --- |
| 联系人 | 字母字号减半，拖动区域保持原大小。首字母分组与选中态联动，无对应分组时只给手势反馈。快捷入口图标放大并与搜索和联系人行的左侧对齐。选中态属于当前列表，底层联系人数据沿用原账号投影。 | [联系人页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[字母索引](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactSectionIndex.swift) |
| 消息页未读筛选 | 手动标为未读时计入筛选红字，标为已读移除此贡献。零隐藏。统计跟随当前账号会话状态，底部消息 Tab 数字角标统计尚未消除提醒的实际入站消息。 | [消息列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift) |
| 普通头像与个人中心轮播 | 普通头像统一小圆角正方形。展开轮播从当前获权真实头像与历史媒体取值，排除占位并去重。真实媒体加载期间保留加载态，只有无头像数据时回退 Logo。选图和收起沿既有同步与提交。 | [头像容器](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAvatarView/IMAvatarView.swift)、[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift) |
| 底部三个 Tab | 选中时对当前图标或个人头像播放包内 Lottie。原生标题、数字角标和导航保留，减少动态效果时直接使用静态图标。动效临时存在于当前页面，完成后恢复原生图标。 | [Lottie 动效](../../代码/项目代码/前端/iOS/JobsIM/UI/IMRootVC/IMTabSelectionAnimation/IMTabSelectionAnimation.swift)、[资源](../../代码/项目代码/前端/iOS/JobsIM/Resource/TabSelection.json) |

[现行需求 3.3.7](../../需求/IM需求明细表.md/IM需求明细表.md#ios-contacts-avatar-tabs-20261127)

- iPhone 17 模拟器通过联系人索引的点按、拖动、有分组字母高亮及无分组时保留选中。会话长按「标为未读」后红字从隐藏到 1，「标为已读」后回到隐藏。Lottie 渲染可见像素并恢复原生选中图标。Go 常规测试通过。
- 已认证 iPhone 17 模拟器在隔离 HTTPS 上通过系统相册授权、选图及真实上传。下拉可看到刚上传的头像，轮播中无默认 Logo，上推后收起。无头像时的默认项也经独立演示回归。

### <span id="ios-profile-contact-avatar-20261127">2026-11-27 基础版 iOS 消息、档案与头像一致性</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 现行行为、默认与存储 | 源码与验收 |
| --- | --- | --- |
| 消息根页与个人中心返回 | 消息右侧保持空白。存在有效群邀请时，在搜索区下方显示群邀请入口。未读筛选和会话角标共用左上红底白字样式，筛选计数归零时隐藏。个人中心导航栈的返回按钮固定「个人中心」，Tab 仍显示帐号用户名。 | [消息根页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationsVC/IMConversationsVC.swift)、[筛选](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[返回](../../代码/项目代码/前端/iOS/JobsIM/UI/IMBaseVC/IMBaseVC.swift)。iPhone 17 模拟器完成标记来回、标题区、搜索顺序和个人中心两层返回；存在待处理邀请的原生 UI 未在本轮复验。 |
| 我的档案 | UITableView 显示紧凑用户名、原生昵称对话框、随后的二维码行和生日滚轮。签名、UID 与详情授权沿用原合同。本人邮箱／电话空行只显示圆形加号，邮箱编辑的 `@` 固定居中，多个目标分别验证和落库。 | [档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)、[验证接口](../../代码/项目代码/后端/Go/接口契约/README.md#verified-contact-bindings)。原生档案 4 项通过；iPhone 模拟器经隔离 HTTPS 和投递适配器回填真实挑战，保留两邮箱和一电话。生产投递使用实例配置的适配器。 |
| 本人头像 | 登录态资料沿当前账号、部署、恢复代际与凭据家族读取。本人头像和历史媒体采用同一作用域的本机文件。收起轮播立即通知各页面，确认后更新资料，传输异常后继续同步，明确冲突或拒绝清除待确认选择。其它用户头像沿用在线权限检查。 | [本人资料投影](../../代码/项目代码/前端/iOS/JobsIM/Services/IMOwnProfilePresentation/IMOwnProfilePresentation.swift)、[头像读取](../../代码/项目代码/前端/iOS/JobsIM/Services/IMAvatarLoader/IMAvatarLoader.swift)、[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)。 |

[现行需求 3.3.8](../../需求/IM需求明细表.md/IM需求明细表.md#ios-profile-contact-avatar-20261127)

- iPhone 17 模拟器通过系统相册上传两张有效照片。收起轮播切回历史图后，以截图像素核对个人中心、底栏、本人联系人、本人会话和消息气泡，五处显示同一张图。隔离后端核实当前头像已指向该历史条目。

### <span id="ios-chat-composer-panels-20261127">2026-11-27 基础版 iOS 聊天输入栏与面板</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 现行行为、默认与存储 | 源码 |
| --- | --- | --- |
| 文字和长按录音 | 默认文本编辑，语音切换保留文字草稿。长按时在屏幕中央显示波形和计时，正常松手走原语音发送与播放。按住上滑越过按钮顶边后立即取消当前录音，滑回也不会发送。权限回调、启动和录音停止各自核验同一次手势，中断或离开会撤销尚未发送的录音并清理临时样本。 | [聊天输入栏](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[手势状态](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatRecordingHold/IMChatRecordingHold.swift)。手势状态验证通过 6 个正常与竞态场景。iPhone 17 Pro／iOS 27.2 模拟器的[上滑取消 UI 测试](../../测试/前端/iOS/UI/IMUITests.swift)通过，取消后按钮恢复、计时隐藏、无新增语音，实测产生的 1 个临时 M4A 已清理。同一成品复验正常松手会新增一条语音，并可打开播放器。实体设备待验。 |
| 表情 | 系统字体渲染包内 Unicode 表情。仅最近使用和所有表情，插入编辑位置，最近项按当前账号和实例的作用域保留。 | [聊天面板](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/View/IMChatComposerPanels/IMChatComposerPanels.swift) |
| 附件面板 | 四列两行横向分页。照片、拍摄、文件及相册视频走原生选择和权限；位置经确认后按单条消息分享，名片使用本人显示资料，收藏仍按原消息授权转发。转账弹开发中提示，私聊通话见[当前入口与验证](#direct-calls-20261217)。点聊天内容关面板，交互结束收回底栏。 | [聊天输入栏](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[面板](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/View/IMChatComposerPanels/IMChatComposerPanels.swift) |

[现行需求 3.3.9](../../需求/IM需求明细表.md/IM需求明细表.md#ios-chat-composer-panels-20261127)

- iPhone 17 模拟器验证轻点语音键不产生消息，首次系统权限放开后长按采样、松手产生可播放语音。语音条长按、置顶、取消置顶、播放、暂停和倍速通过。
- iPhone 17 模拟器验证首屏工具四列两行、左右滚动与页码、转账轻提示、表情插入、最近表情由账号范围内 SQLite 在重启后恢复、点聊天收起面板及演示浮标避让。
- 位置用服务端普通消息协议发送经确认的单次地图链接，点按按坐标打开。拍摄和真机定位仍应在有系统权限的实体设备作硬件验收。[Apple Maps URL 合同](https://developer.apple.com/documentation/mapkit/unified-map-urls)

### <span id="ios-polish-voice-20261127">2026-11-27 基础版 iOS 档案、消息与语音调整</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认与持久化 | 源码与验证状态 |
| --- | --- | --- |
| 个人中心与我的档案 | 头像收起同一张不写服务器，旧本机缺少版本时先从同账号服务器资料补齐。昵称显示现值，签名多行可编辑并在导航栏保存，UID、注册时间和生日显示实际内容。邮箱和电话在同组填写，电话使用原生旗帜与区号选择。 | [个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)、[档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)。档案模拟器 2 项、真实 HTTPS 本人填写 1 项及历史头像切换 1 项通过。后者核个人中心、Tab、联系人、会话列表和聊天头像。缺失版本处理已接入，真实旧版本账号缺字段场景待独立复现。 |
| 联系方式服务 | 本人可读写，按账号与字段加密持久化。同值重复追加幂等，保留同账号不同设备的并发追加。用户名登录、原绑定及找回继续使用原认证来源。 | [Go 接口契约](../../代码/项目代码/后端/Go/接口契约/README.md)。通过 Go 测试、真实 HTTPS、注销清理和隔离备份导入。 |
| 消息页与底部面板 | 搜索与筛选等宽并靠近标题，列表空白区及内容行左侧支持横向手势，留出行左滑菜单。Emoji 与附件面板在切换器短暂失焦后保留。附件标签按列宽缩小并保持单行。 | [消息列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[聊天面板](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/View/IMChatComposerPanels/IMChatComposerPanels.swift)。iOS 27.2 模拟器通过布局、切换和面板返回等 2 项原生回归。 |
| 聊天消息删除 | 长按菜单显示删除，二次确认。本机按当前账号和会话持久化删除标记，刷新保持删除状态，消息预览和置顶显示使用该可见性。撤回为单独操作。 | [聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[本机历史](../../代码/项目代码/前端/iOS/JobsIM/Services/IMChatHistoryCutoff/IMChatHistoryCutoff.swift)。通过 iOS 27.2 模拟器语音波形菜单、取消删除、确认删除、重进会话。 |
| 语音播放与录音 | 顶部倍速按 1×、2×、3×、5×循环，波形横拖预览落点、松手定位，暂停时保留暂停。音频会话与采样后台串行执行。四种 Demo 保留示例并支持录音回放、左滑删除、离页清除临时文件。JobsIM 通过 Swift UIKit 本地 Pod 播放并沿聊天发送流程录音。 | [语音展示](../../代码/项目代码/前端/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift)、[需求 3.3.11](../../需求/IM需求明细表.md/IM需求明细表.md#ios-voice-seek-demos-20261127)。iOS 27.2 模拟器通过长按录音、播放、倍速循环、暂停拖动和波形原生长按。Xcode 同类型 `AVAudioSession Hang Risk` 从 5 条降至 0 条。 |

[现行需求 3.3.10](../../需求/IM需求明细表.md/IM需求明细表.md#ios-profile-messages-polish-20261127)

- 「语音消息与倍速播放」可从四套基础工程的功能列表搜索「语音消息」进入。OC 新工程由 `JobsOCVoicePlayback` 本地 Pod 提供，OC 老工程的组件编入主 target。Swift UIKit 的 `JobsVoicePlayback` 同时提供给 JobsIM，SwiftUI 使用 `JobsSwiftUIVoicePlayback` 本地 Pod。
- 四个 Demo 的 iOS 模拟器工作区均已编译并运行，实测倍速循环、波形定位、录音成条、回放和左滑删除。两套 OC Demo 也通过签名设备目标构建。本轮语音交互验收使用模拟器。

### <span id="ios-audio-hardware-lifecycle-20261127">2026-11-27 iOS 语音硬件与运行时诊断</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为与生命周期 | 源码与验证状态 |
| --- | --- | --- |
| 聊天语音与 Swift UIKit Demo | 共享 Pod 的文件读取、建图、启动、暂停、恢复、定位、速率调整、进度取样及释放都走音频队列。iOS 27 及以上启停使用系统异步接口，旧系统走后台兼容路径。取消或替换语音时仅回收对应操作。 | [聊天整合](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[诊断相关需求](../../需求/IM需求明细表.md/IM需求明细表.md#ios-chat-composer-panels-20261127)。iOS 27.2 模拟器回归覆盖录制、播放、取消与替换以及联系人索引音效，运行时无同类告警。签名设备构建通过。 |
| 录音上传与下载验证 | 原生媒体测试从录音到回放复用产品同一语音组件。测试添加取消启动后立即播放替代语音的用例。 | [原生媒体测试](../../测试/前端/iOS/IMMediaTests.swift)。快速取消后替换播放，以及隔离 HTTPS 的真实录音上传、消息绑定、下载校验和回放均已通过。 |

本次截图运行进程已退出，Xcode 清理后未保留当时三条告警的原始调用栈。连接的 iPhone 保留当前调试会话，本轮新包未在其上运行。

### <span id="ios-profile-tabs-hidden-assets-20261127">2026-11-27 iOS 档案、导航图标与隐藏会话</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、保存与生命周期 | 源码与验证状态 |
| --- | --- | --- |
| 我的档案与我的二维码 | 扫描入口在二维码页右上，按原摄像头权限处理。我的地址可手填或一次定位，编辑期显示保存。本人档案首组常开，其余按组名展开或收起。 | [档案页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)。模拟器通过分组收展、手填保存、扫码入口及双码分组。已实测系统定位弹窗和允许后的失败提示，反查服务没有返回地址，手填值保持。 |
| 添加邮箱和电话 | 邮箱后缀贴近 `@`。两类表单都提供取消、保存和按项删除。电话使用专用键盘，区号列表跟随 JobsIM 的当前主题。私有填写值经现有接口新增或删除。 | [联系方式编辑](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMProfileContactEditorVC.swift)。模拟器通过布局、取消、保存、两类删除及电话键盘，截图核对区号列表为深绿主题。隔离 HTTPS 从两邮箱、两电话删至一邮箱、两电话。 |
| 联系人和消息 | 顶部图标与各自底部 Tab 一致。联系人索引提示有箭头，保留手势反馈。两个 Lottie 分别表现人物交换和对话框分化，停在原图。 | [联系人](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[消息](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationsVC/IMConversationsVC.swift)。模拟器通过唯一标题、联系人索引、消息筛选及返回标题，两个动画曾渲染真实帧并恢复 UIKit 静态原图的测试通过。 |
| 消息 → 全部 → 已隐藏的会话 | 隐藏前弹出确认并提示恢复路径，取消保持可见。恢复入口在「全部」，有归档时列在其后。恢复只解除对应账号的隐藏状态，保留归档、置顶和聊天，恢复最后一条后返回消息页。正式会话写现有个人状态，演示与旧接口兼容路径使用账号分区本地记录。 | [消息列表与恢复](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[状态筛选](../../代码/项目代码/前端/iOS/JobsIM/Services/IMPersonalStateService/IMPersonalStateService.swift)。模拟器原生通过取消、确认、进入隐藏会话、恢复并回到普通列表，归档与隐藏状态组合筛选通过。 |

[现行需求 3.3.12](../../需求/IM需求明细表.md/IM需求明细表.md#ios-profile-tabs-hidden-20261127)

### <span id="mobile-visual-refinement-assets-20261127">基础版移动端排版与 iOS 截图反馈</span>

| 端与入口 | 当前外观及边界 | 源码与验证 |
| --- | --- | --- |
| iOS · 联系人、消息、聊天、个人中心和设置 | 使用系统字库和统一语义字号，现有小、标准、大档位继续作用于基础字号。导航和列表标题半粗，聊天正文常规，时间与说明分层。弱化来信气泡、调整输入与分组间距，亮暗主题保持同一文字角色。 | [字号与颜色](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift)、[聊天单元格](../../代码/项目代码/前端/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift)。原生 App 及测试包已构建。iPhone 模拟器实际检查浅暗主题、消息分段、设置主题循环和聊天排版，iPad (A16) 实屏检查暗色联系人及系统放大字号。 |
| Android · 登录、联系人、消息、聊天和设置 | Material 字号角色沿用系统和本机偏好，收紧按钮图文关系，清楚区分气泡、表单、分组和元数据。设置、手势、主题及字号持久化沿原入口。 | [源码](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/JobsIMTypography.kt)。Debug 构建及 55 项单元测试通过。API 37 模拟器验证登录、联系人、发送、浅暗及字号切换。324dp 德语双重放大时，顶部个别长标题会截断。 |
| HarmonyOS · 联系人、消息、聊天和设置 | ArkUI 共享系统字号、表面与分隔角色，调整文本框、按钮和信息层级。现有事件、启用条件及数据处理沿用。 | [源码](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/pages/Index.ets)。当前未签名 HAP 已构建并通过包完整性检查，无可用运行设备。 |
| iOS · 消息预览与转场 | 消息摘要使用最后可见消息的类型渲染语音标签，保留草稿优先。聊天可见期间抑制底栏绘制，结束离屏时恢复本来的 Tab 布局。 | [会话单元格](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationCell/IMConversationCell.swift)、[底栏](../../代码/项目代码/前端/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift)。iPhone 模拟器通过真实录音后的列表摘要、聊天从后台回来及导航返回。录像逐帧检查显示聊天滑出后才恢复底栏，当前实测系统为 iOS 27.2。 |
| iOS · 联系人、消息和添加朋友 | 搜索字段输入后显示匹配列表和命中位置，消息页还可搜索已授权的消息片段。手动发现使用子串匹配，已知名片跳转保留精确用户名。隐藏会话、撤回和本机删除沿用原授权及可见边界。添加朋友右侧为二维码图标。 | [消息搜索](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[联系人查找](../../代码/项目代码/前端/iOS/JobsIM/UI/IMFriendSearchVC/IMFriendSearchVC.swift)、[服务端查询](../../代码/项目代码/后端/Go/identity.go)。iPhone 模拟器通过联系人中段匹配、消息用户名和正文命中、点击定位、添加朋友退出键盘。隔离 HTTPS 与数据库通过子串、原始大小写、精确匹配、通配符字面量和发现权限验证。 |
| iOS · 我的档案、联系方式与头像 | 展开箭头靠尾，空签名屏蔽回车，邮箱各有边框和独立提示，电话优先留足号码编辑宽度。头像视频可选择 60 秒内原片，静音转换和封面继续由现有流程处理。 | [表单](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMProfileContactEditorVC.swift)。iPhone 模拟器通过档案分组、地址保存、邮件专用错误和电话键盘。隔离 HTTPS 验证约 14.4 MB 的 60 秒头像、授权原件下载、封面、61 秒拒绝；保留服务端的通用 64 MiB 媒体传输上限及静态图原上限。 |

[基础版 iOS 行为](../../需求/IM需求明细表.md/IM需求明细表.md#ios-previews-search-profile-20261127) · [基础版移动端外观](../../需求/IM需求明细表.md/IM需求明细表.md#mobile-visual-refinement-20261127)

### <span id="ios-search-composer-settings-assets-20261128">2026-11-28 iOS 二级搜索、聊天反馈与设置</span>

| 入口 | 行为、默认、持久化与生命周期 | 源码 |
| --- | --- | --- |
| 登录设置、个人中心 → 设置 | 每个可折叠分组由一个按钮覆盖整行，箭头在行尾，展开状态随当前页面更新。保留原有初始分组状态及连接进行中的禁用规则。 | [分组标题](../../代码/项目代码/前端/iOS/JobsIM/UI/IMCollapsibleHeader/IMCollapsibleHeader.swift)、[设置页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)、[登录设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/IMAuthSettingsVC.swift) |
| 联系人、消息 → 搜索 | 首页按钮的图文居中，可见区高 32pt，点按区高 44pt，两首页隐藏导航栏下划线。二级页用 `JobsSwiftSearcher` 输入，保留模糊匹配、命中高亮、权限与消息定位。搜索词限当前二级页使用，返回保留首页筛选。 | [共用控件](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift)、[联系人](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[联系人搜索](../../代码/项目代码/前端/iOS/JobsIM/UI/IMFriendSearchVC/IMFriendSearchVC.swift)、[消息搜索](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[本地 Pod](../../代码/项目代码/前端/iOS/Podfile.deps) |
| 消息 → 连接副标题 | 已连接时收起。连接中显示状态，失败显示「连接失败，点我重试」，点按沿用原同步协调器。显示随连接状态更新。 | [消息首页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationsVC/IMConversationsVC.swift) |
| 聊天 → 文字与语音输入 | 默认在右侧显示表情与加号。可发送文本出现时，仅将加号换为框外「发送」，表情继续可点，文本纳入发送队列后播放约 0.17 秒提示音。草稿沿原会话规则保存。实际开始长按录音时触发一次轻震动，录音结束后恢复原音频会话设置。 | [聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[发送音效](../../代码/项目代码/前端/iOS/JobsIM/Resource/chat-send-whoosh.wav)、Swift UIKit `JobsVoicePlayback` 本地 Pod |

[现行需求 3.3.15](../../需求/IM需求明细表.md/IM需求明细表.md#ios-search-composer-settings-20261128)

- iPhone 17e／iOS 27.2 模拟器构建通过。原生 UI 回归覆盖联系人与消息二级搜索、用户名与正文片段高亮、命中后定位原消息、返回后恢复原筛选、发送键与表情及加号的切换，以及录音、波形、播放与删除。已查看深色搜索输入和独立发送按钮的实际截图。
- 登录前设置已用简中和英文实测行尾收起及整行展开，服务器连接的「更多设置」能正常展开和收起。个人中心设置通过基本分组收展及数据、恢复入口回归。
- 原生单测验证失败、连接中、已连接三态及重试按钮在导航标题下的布局。实际断网恢复、听感和震动手感待验。

### <span id="ios-auth-settings-qr-assets-20261128">2026-11-28 iOS 登录设置、诊断与个人二维码</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、存储与生命周期 | 源码 |
| --- | --- | --- |
| 登录、注册、忘记密码 → 设置 → 文字大小 | 「完成」位于弹层标题栏尾端并使用绿底白字。原有三档及本机保存沿用。 | [设置页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift) |
| 登录前设置 → 调试 → 服务器 | 显示「服务器：由部署脚本动态注入」。连接草稿优先当前保存地址，再读部署收据，保存仍经过原实例验证。 | [设置页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)、[连接表单](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/IMAuthSettingsVC.swift) |
| 登录前设置 → 崩溃日志 | 有记录时弹出面板，无记录显示 Tips。编辑态才显示勾和「全部删除」，删除先确认。Debug 首次初始化加入明确标记的三条非崩溃样例，删除后重开和重启不重造。真实 MetricKit 仍由系统投递。 | [诊断服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMCrashDiagnostics/IMCrashDiagnostics.swift)、[崩溃日志](../../代码/项目代码/前端/iOS/JobsIM/UI/IMCrashDiagnosticsVC/IMCrashDiagnosticsVC.swift) |
| 我的档案 → 我的二维码 | 两组标题左对齐，点码复制相应用途链接。服务器签发 5 分钟权限，账户就绪后后台线程生成 QR 位图并在本机保护缓存中保存。前台预取与续期，失效后隐藏，换号不复用。界面用当前头像加白边叠加，并用 `JobsSwiftTimer` 按实际截止时间刷新余量。 | [缓存](../../代码/项目代码/前端/iOS/JobsIM/Services/IMProfileQRCodeCache/IMProfileQRCodeCache.swift)、[二维码页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMProfileQRCodeVC/IMProfileQRCodeVC.swift)、[服务器签发](../../代码/项目代码/后端/Go/profile_code.go) |

[现行需求 3.3.16](../../需求/IM需求明细表.md/IM需求明细表.md#ios-auth-settings-qr-20261128)

- iPhone 17e／iOS 27.2 构建和五项原生 UI 回归通过，覆盖字号按钮、服务器连接入口、崩溃日志编辑和删空后重启、双码倒计时和点按复制、原扫码菜单。缓存单测核对重新读取、换号隔离和旧任务迟到写入。两张带头像的模拟器截图分别由 Vision 识别出联系人码和文件码。
- 二维码 UI 使用隔离测试签发数据。正式账号双机扫码、文件收发与系统实际崩溃诊断投递待真机核验。

### <span id="ios-qr-contact-request-assets-20261128">2026-11-28 iOS 日志详情、相册扫码和好友申请附件</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 当前行为、默认、持久化与生命周期 | 源码 |
| --- | --- | --- |
| 崩溃日志 → 日志详情 | 导航使用独立原生「编辑」和勾图标，编辑时右侧为「全部删除」。点一条记录显示「日志详情」，用导出图标打开本机分享系统。 | [列表及详情](../../代码/项目代码/前端/iOS/JobsIM/UI/IMCrashDiagnosticsVC/IMCrashDiagnosticsVC.swift) |
| 我的二维码 → 两种个人码及扫码 | 联系人码默认展开，隐藏倒计时，后台仍按五分钟有效期续期。文件码显示倒计时，到期换码，未收到新码时隐藏过期码。本轮历史证据中的二维码手势已由[当前规则](#mobile-profile-chat-polish-assets-20261129)更新。相机扫码从右上直接打开，底部相册选图在本机识别，识别后继续走原用途和授权验证。 | [二维码页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMProfileQRCodeVC/IMProfileQRCodeVC.swift)、[扫码](../../代码/项目代码/前端/iOS/JobsIM/UI/IMProfileQRCodeVC/IMProfileQRScannerVC.swift)、[缓存续期](../../代码/项目代码/前端/iOS/JobsIM/Services/IMProfileQRCodeCache/IMProfileQRCodeCache.swift) |
| 联系人 → 添加朋友 → 好友申请 | 添加朋友使用图文标题、固定「返回」和头像圆角的紧凑输入。申请提示进入输入框占位。照片或视频用九宫格暂存，拍摄／相册／取消从底部弹出。预览横向翻页带圆点，可点删除或从九宫格拖入删除区。仅在提交时上传，删除清理本机草稿副本。服务端按顺序把最多九项绑定至同一请求，继续读取旧单附件申请。 | [添加朋友](../../代码/项目代码/前端/iOS/JobsIM/UI/IMFriendSearchVC/IMFriendSearchVC.swift)、[申请表单](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactRequestComposerVC/IMContactRequestComposerVC.swift)、[媒体预览接入](#ios-friend-request-media-grid-20261204)、[申请服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMContactService/IMContactService.swift)、[接收端](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift)、[接口](../../代码/项目代码/后端/Go/接口契约/README.md) |

[现行需求 3.3.17](../../需求/IM需求明细表.md/IM需求明细表.md#ios-qr-contact-request-20261128)

- Go 常规回归完整通过。隔离 PostgreSQL 通过六项定向用例，覆盖顺序、重试、整笔回滚、逐项权限、旧单附件迁移及账户删除。
- iPhone 17e／iOS 27.2 工程构建通过，六项界面回归和一项缓存／相册解码测试通过。验证了日志详情、添加朋友返回和搜索、二维码默认收展与短按／长按、相册入口，以及一段视频和两张照片的选取、翻页和两种删除。文件码用缩短周期的演示夹具验收，前后两张截图成功解码为不同的文件码。
- 真机相机采集与正式账号跨机扫码，以及正式 iOS 客户端到后端的多附件提交待实机联调。

### <span id="ios-auth-profile-contact-index-assets-20261128">2026-11-28 iOS 认证、联系人及聊天补充</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认状态与生命周期 | 源码 |
| --- | --- | --- |
| 登录前设置 → 调试 → 后端地址 | 右上导入带图标。地址为空、未验证或连接失败时，地址框上方显示红字；验证成功后隐藏。两个导入入口直接列出 JobsIM 的 Documents 文件，并提供系统「文件」入口。本地 CA 和网址 CA 用有底色的按钮，网址 CA 箭头仅在选项可见并允许动效时循环。沿用部署收据、地址和实例信任持久化。 | [连接表单](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/IMAuthSettingsVC.swift)、[本地文件](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthLocalFilesVC/IMAuthLocalFilesVC.swift)、[登录设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift) |
| 移动端可折叠分组、崩溃日志 | 共享标题字号、主题强调色与收起色，保留各页默认展开状态。诊断单条左滑删除需确认，删空时关闭图标消失，保留系统手势和无障碍退出。 | [共享标题](../../代码/项目代码/前端/iOS/JobsIM/UI/IMCollapsibleHeader/IMCollapsibleHeader.swift)、[诊断面板](../../代码/项目代码/前端/iOS/JobsIM/UI/IMCrashDiagnosticsVC/IMCrashDiagnosticsVC.swift) |
| 登录、注册、找回密码 | 短文案同字号，竖向入口加圆形图标。有内容时显示清除键，密码可见性图标位于右侧。登录和注册署名在主按钮下居中。沿用初始表单、认证来源及记住密码持久化。 | [认证页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift)、[认证输入](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthTextField.swift) |
| 登录、恢复会话 → 联系人及消息首页 | 会话生效后请求本人资料，缓存按账户及凭据代际隔离，接收更新后重绘可见的本人行。换号和退出取消旧请求。搜索点按区域维持 44pt，视觉靠近标题。 | [本人资料](../../代码/项目代码/前端/iOS/JobsIM/Services/IMOwnProfilePresentation/IMOwnProfilePresentation.swift)、[联系人](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[消息列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift) |
| 聊天 → 长按撤回、个人名片 | 五分钟从原发送时间计算，可撤回时每秒刷新，超时或无权限时置灰。后端在操作准入时验证，已准入的重试按既有操作恢复。名片显示已有头像、用户名和昵称，点按打开可关闭的详情。私有字段仅随本人明确选择发送的数据展示。 | [聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[名片界面](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMContactCard/IMContactCard.swift)、[服务端消息](../../代码/项目代码/后端/Go/message.go) |
| 个人中心及联系人字母索引 | 选中个人中心时 Tab 只显示「我」，切换离开恢复当前账号头像和名称；四个菜单项有独立图标。联系人浮层使用有尖头的透明画布，手指离开时隐藏。JobsIM 使用本地 JobsContactIndex，三套基础工程接入同名 Pod，旧 Objective-C 工程编译进主 target。 | [Tab](../../代码/项目代码/前端/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift)、[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)、[索引适配](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactSectionIndex.swift)、[Pods](../../代码/项目代码/前端/iOS/Podfile.deps) |

[现行需求 3.3.18](../../需求/IM需求明细表.md/IM需求明细表.md#mobile-auth-section-states-20261128) · [现行需求 3.3.19](../../需求/IM需求明细表.md/IM需求明细表.md#ios-initial-profile-recall-contact-card-20261128) · [现行需求 3.3.20](../../需求/IM需求明细表.md/IM需求明细表.md#ios-me-tab-and-contact-index-20261128)

- iPhone 17e／iOS 27.2 实际构建，17 项定向回归通过，其中 15 项界面回归覆盖认证输入、连接提示、两种导入直达 JobsIM 文件、本地收据校验、设置分组、日志删除确认与删空、联系人索引和二级搜索、文字及语音撤回、名片弹窗和个人中心 Tab 切换。核对了选中态居中、四个个人中心图标和搜索入口位置的截图。
- Swift UIKit、SwiftUI 和 Objective-C 新旧工程的模拟器工作区均构建通过。Swift 两个 Demo 已打开查看分组和索引。Swift UIKit 额外通过一项原生界面回归，验证拖动定位、松手关闭气泡和末尾分组选中状态。Objective-C 两个 App 已在模拟器安装并启动，共用索引的交互证据为 JobsIM 和 Swift UIKit 的原生界面回归。
- Go 全部常规包回归通过。两个隔离 PostgreSQL 用例验证五分钟撤回边界和幂等继续，以及名片本人授权、会话外拒绝、转发仅包含公开摘要和撤回后拒绝详情。
- 首次登录的本人签名、头像和版本通知链路已核对接口与源码。正式账号新装首登、双机新名片和真实 CA 信任仍需实机联调。新版名片依赖此次服务端接口。

### <span id="ios-auth-import-history-feedback-assets-20261128">2026-11-28 iOS 双文件导入与认证反馈</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认状态与老数据兼容 | 源码 |
| --- | --- | --- |
| 服务器连接 | 右上导入只显示图标。更多设置图标与地址框左缘对齐，CA 动效只移动圈内箭头。清除使用大字，移除实例信任使用红底白字并确认。 | [连接表单](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthSettingsVC/IMAuthSettingsVC.swift) |
| 服务器连接 → 导入 | 次级页有返回键及两条只读路径，预填已选资源或部署默认项。点选默认进入 `JobsIM-LAN-…` 部署目录，支持子文件夹和系统文件，可分别更换。返回应用当前选择，公开收据与证书配对检查，新 CA 在独立核验及匹配连接确认后建立信任。 | [导入页和本机浏览器](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthLocalFilesVC/IMAuthLocalFilesVC.swift)、[部署默认项](../../代码/项目代码/前端/iOS/JobsIM/Services/IMSession/IMDeploymentConfiguration.swift) |
| 登录用户名与记住密码 | 成功登录历史按当前安装、已验证实例和恢复代次隔离。用户名框下拉列表显示并高亮模糊匹配，点选后只填入该账户所记住的密码。密码保存在 Keychain，旧记录只在能确认原安装及实例范围时迁移。取消记住时留下账号历史。 | [登录页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift)、[列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthUsernameSuggestions.swift)、[安全存储](../../代码/项目代码/前端/iOS/JobsIM/Services/IMRememberedLoginStore/IMRememberedLoginStore.swift) |
| 登录、注册、找回密码 | 密码的编辑、明文及遮罩复用统一文本区域。行内反馈在目标框上方，标红并轻晃，系统减少动态效果时保留标红和反馈。注册字段满足格式、长度并确认一致时启用提交。切换注册或返回登录给触感和咻声。 | [共享输入框](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthTextField.swift)、[认证页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift)、[登录接口](../../代码/项目代码/后端/Go/identity.go) |

[现行需求 3.3.21](../../需求/IM需求明细表.md/IM需求明细表.md#ios-auth-import-history-feedback-20261128)

- Go 常规回归及隔离 PostgreSQL 实例通过，验证新旧客户端返回、登录限速、受限账号和原请求重放。
- iPhone 17e／iOS 27.2 模拟器已验证连接布局、导入默认回填、子目录切换、合法和无效收据、独立证书证明提示、密码清除及明文切换、两次密码不一致和注册按钮状态。隔离 iOS 测试覆盖用户名匹配高亮、精确选择、历史和 Keychain 的实例隔离、旧记录迁移及删除账户状态。
- 登录错误分类要求服务端更新。正式设备触感、咻声听感和新 CA 的真实服务器握手待实机联调。

### <span id="ios-import-avatar-edit-assets-20261128">2026-11-28 iOS 导入、头像与会话编辑</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、持久化与生命周期 | 源码 |
| --- | --- | --- |
| 登录设置 → 服务器连接 → 导入 | 两条路径进入部署文件夹。空目录仍可进入系统文件。选取后应用读取可持久访问的本地副本，重复点按及转场期间采用同一浏览栈。 | [导入页与文件选择](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthLocalFilesVC/IMAuthLocalFilesVC.swift) |
| 调试 → 崩溃日志 | 保留 MetricKit 系统诊断。Debug 及时记录受支持的致命信号，下次启动导入应用内本地记录。正常退出、系统回收及强制终止不生成崩溃记录。旧记录继续可读。 | [调试诊断](../../代码/项目代码/前端/iOS/JobsIM/Services/IMCrashDiagnostics/IMCrashDiagnostics.swift)、[致命信号记录](../../代码/项目代码/前端/iOS/JobsIM/Services/IMCrashDiagnostics/IMFatalCrashCapture.c) |
| 认证表单、设置 | 清除键只在输入框有值且获得焦点时出现。设置列表延伸到底边，保留最后一项所需的安全间距。 | [认证输入框](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthTextField.swift)、[设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift) |
| 个人中心 | 选中底栏以大字显示「我」，其他状态恢复头像和账号名。退出登录按钮随内容高度布局。来源面板的相册、相机都有图标。带视频的头像默认用静音 GIF 缩略图，轮播只播放当前页。保留手机原始音轨的资源可开启声音，沿用无声上传。下拉限制最大高度，展开时触感和短声各一次。轮播的数据源含视频时停止自动翻页，数据更新后重算。 | [底栏](../../代码/项目代码/前端/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift)、[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)、[视频及 GIF](../../代码/项目代码/前端/iOS/JobsIM/Services/IMAvatarLoader/IMAvatarLocalMedia.swift) |
| 消息、全局刷新 | 批量选择在本次编辑内有效，选中才出现删除，删除沿用确认与原会话语义。完成、摇动或离页恢复浏览。下拉刷新、上拉加载用白色菊花及随主题切换的文字。 | [会话列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift)、[共用刷新样式](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift) |

[现行需求 3.3.22](../../需求/IM需求明细表.md/IM需求明细表.md#ios-import-crash-avatar-message-edit-20261128) · [现行需求 3.3.23](../../需求/IM需求明细表.md/IM需求明细表.md#avatar-auth-reusable-demos-20261128)

- iPhone 17e 模拟器 11 项去重验收通过，包括空目录、系统文件选择、部署子目录与地址／证书绑定、调试日志列表、认证清除按钮、注册门禁、会话批量编辑、摆动事件还原、个人中心底栏及头像展开／收起。已核验退出确认、底栏位置，并用照片夹具执行系统相册选取。模拟器验证了 SIGABRT 后重启持久化及正常终止的排除。本机用含音轨的样片验证了 18 帧循环 GIF。
- 用户设备的原始闪退事件未取得诊断原件。原闪退的准确触发条件、系统 MetricKit 实机投递、手机实体摇动、触感和听感待实机验证。

### <span id="avatar-auth-demos-assets-20261128">2026-11-28 头像与认证组件跨端 Demo</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 工程 | 头像与认证可复用入口 | 验证范围 |
| --- | --- | --- |
| Objective-C 新／旧工程 | 新工程用头像 Pod 与 JobsAppDoor 内认证卡片，旧工程将源码放入主 target。Demo 使用真实内置 GIF、视频和短声资源。 | 两套 Debug 模拟器构建、四项跨两版原生 UI 专项通过。新版内建测试 target 的 JobsBlock.h 搜索路径问题由独立 XCTest 运行器绕过。 |
| Swift UIKit／SwiftUI | UIKit 复用 JobsAvatarHistory 和 JobsAppDoor。SwiftUI 复用 JobsSwiftUIAvatarHistory 和 JobsSwiftUIAppDoor。 | 两套工作区均构建成功。Swift UIKit 的两个本地 Pod 与消费方独立类型检查通过。两套模拟器均验证实际认证入口、密码编辑及切换模式。 |
| Flutter | 本地 `jobs_profile_interactions` 暴露头像和认证 Widget。宿主提供媒体与认证回调。头像支持增删和手动滑动，认证 Demo 保留验证码场景。 | Flutter 80 项专项通过，覆盖下拉限位及随媒体增删重新判定自动翻页。 |
| React Native | `@jobs-rn/social` 暴露 `JobsAvatarHistory`，`@jobs-rn/components` 暴露 `JobsAuthDoor`。 | TypeScript 检查、目录测试 3 项及双端 Metro Hermes Bundle 通过。Android 模拟器核验认证、手动翻到视频、喇叭开关、删除视频后恢复自动翻页及收起。iOS 模拟器核验入口启动。 |
| Android Java／Kotlin | 两套工程均用 `:jobsui`，公开 Java 接口，宿主分别以 Java 和 Kotlin 调用。 | 两套 APK 构建、模块 Lint 和 Android API 37 模拟器交互。 |
| HarmonyOS | `jobs_demo` HAR 导出两个 ArkUI 组件。目录复用已有路由，宿主管理媒体资源、表单回调和应用生命周期。 | 构建未签名 HAP，设备交互待验。 |

Demo 认证只处理演示数据，成功账号记录与密码由各宿主决定保存策略。包使用宿主当前的颜色和翻译，交互可调用各端的本地反馈。

### <span id="ios-avatar-chat-sharing-assets-20261128">2026-11-28 iOS 头像视频、会话分类与聊天分享</span>

[现行需求 3.3.24](../../需求/IM需求明细表.md/IM需求明细表.md#ios-avatar-chat-sharing-20261128)

| 入口 | 当前行为、状态和源码 |
| --- | --- |
| 个人中心下拉、我的档案 | 未缓存的视频显示实际下载进度，完整文件自动播放，喇叭默认关闭。共享头像使用静音版本，有声版本只向本人提供。播放、下载及缓存关联当前账号和获权历史项，切页或离开停止当前工作。签名计数移到卡片分组标题。[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift) · [我的档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift) |
| 联系人、消息 | 索引当前字母放大 1.15 倍。消息搜索与分类之间留 4 点间距，`JXSegmentedView` 控制全部、未读、群组，保留行内滑动，筛选状态留在当前页面。名片预览为「[名片]用户名」，自聊无消息摘要时取个性签名。[索引](../../代码/项目代码/前端/iOS/JobsIM/UI/IMContactsVC/IMContactSectionIndex.swift) · [会话列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift) |
| 具体聊天 | 摇动后只对最近一条可撤回的本人消息确认，确认时重新校验。附件栏直接发送详细名片，现有长按菜单得到同样入口。选择聊天记录进入时间线多选，独立底部弹层选接收人。逐条转发以现有单条链路提交。合并消息的外层保存引用与数量，详情动态重验源消息和目标资格，任一来源失效时整包不可用。[聊天入口](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [转发服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMForwardService/IMForwardService.swift) |

Go 常规 59 份外置回归及 vet 通过。实际九角色、隔离双 PostgreSQL 18、JetStream 和 TLS 验证合并转发的次序、幂等、独立收件人权限、附件哈希与部分下载以及原消息失效。视频解析用实际 H.264／AAC 和静音样片比对。合并单次最多 20 条，嵌套合并暂未开放。

iPhone 17e／iOS 27.2 定向验证通过消息分类与搜索返回、联系人索引、头像展开及重开设置。名片验证直接发送、详情头像、外层摘要与长按入口。合并转发验证多选、方式选择、底部接收人列表、确认、生成合并卡片和独立详情中的两条正文顺序。档案验证输入区尺寸、编辑时标题计数及重新进入后的签名值。设备实体摇动和带附件的原生 Quick Look 联调待验。

### <span id="ios-forward-local-timeline-20261129">2026-11-29 iOS 转发、聊天记录与资料定位</span>

| 入口 | 当前行为、持久化、验证 |
| --- | --- |
| 聊天 → 长按多选 → 转发 | 底部面板列出逐条转发、合并转发和取消。取消保留本次选择。发送意图、原引用与服务端确认结果写入现有本地存储。自聊发送确认后立即按本地列表更新，再同步。显示使用同版本、同投影代际、同账号校验过的内存数据。撤回、资格失效和账号切换撤销显示。已从录屏和源码核对占位切换原因。 [聊天入口](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [转发服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMForwardService/IMForwardService.swift) |
| 聊天 → 合并聊天记录 | 底部详情用原聊天气泡，主动发送者在右，被动发送者在左。标题优先使用获权来源会话的名称。语音在页内显示波形并播放，关闭或授权失效时停播并释放临时文件。水平右拖下移，反向拖动恢复。服务器按当前资格提供详情及媒体，转发明文不进入持久存储。 [详情](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMForwardHistoryVC/IMForwardHistoryVC.swift) · [接口](../../代码/项目代码/后端/Go/forward_bundle.go) |
| 个人中心 → 详细资料 → 我的地址 | 每次开始定位先清空输入。成功填入本次解析值，仍由用户保存。取消后丢弃旧请求回调。解析失败保留空值并显示错误。 [档案页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift) |

iOS 27.2 工作区和测试目标构建通过。三个原生用例覆盖本地占位匹配与失效代际、迟到投影隔离、转发详情左右气泡与页内波形控件。Go 包测试通过。完整 UI 流程因模拟器缺失 testmanagerd 套接字未能执行，真机的自聊转发、实播、拖拽以及定位回填待复验。

### <span id="ios-login-and-composer-refinement-20261129">2026-11-29 iOS 登录历史、录音与聊天组件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 位置 | 行为、持久化与生命周期 |
| --- | --- |
| 登录 → 用户名 | 历史登录名来自 iOS 安全存储。按 App 安装、已验证实例和恢复代次绑定范围，输入框下方复用 Swift UIKit Demo 的 FSPopoverView。开始编辑时显示命中项，点选后才填入该账户及其已记住的凭据。[登录页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift) · [账号存储](../../代码/项目代码/前端/iOS/JobsIM/Services/IMRememberedLoginStore/IMRememberedLoginStore.swift) |
| 具体聊天 → 长按说话 | 波形和计时在屏幕中央。按住上滑越过说话键上沿时取消当次操作，滑回或松手都不能继续发送。取消的临时文件释放，授权或写入较迟返回时只接受原手势和会话仍有效的结果。[聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [录音手势状态](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatRecordingHold/IMChatRecordingHold.swift) |
| 具体聊天 → 多选、转发、时间 | 多选期间聊天工具栏固定可见。转发面板的逐条和合并为同组两行，取消单独成行，返回后保留选择。发送时间只显示时分，随正文末尾或语音时长显示。[转发面板](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMForwardModeSheetVC/IMForwardModeSheetVC.swift) · [消息气泡](../../代码/项目代码/前端/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift) |
| 添加朋友 → 空列表 | 空态按窗口实际生效的主题配色。黑夜用白色托盘图标与主标题，副标题保有可读对比。[添加朋友](../../代码/项目代码/前端/iOS/JobsIM/UI/IMFriendSearchVC/IMFriendSearchVC.swift) · [界面配色](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift) |

iOS 27.2 工作区和测试目标构建通过。iPhone 17 Pro 模拟器通过用户名下拉锚点、键盘避让、清除键和筛选／点选，转发选项分组、窄屏和辅助字号下时间与语音时长同行、转发语音条、名片及空态明暗配色。端到端 UI 验证多选保留底栏、取消转发保留选择、合并转发和详情拖动关闭，以及录音上滑取消、正常松手发送和播放。取消录音后没有新增语音消息，且此次录音生成的临时文件已删除。以替身安全存储执行登录历史代码，验证全新安装忽略残留旧账号、同安装迁移、恢复代次隔离及未验证实例拦截。具备完整 Keychain 权限的 iOS 测试宿主由于模拟器启动失败，原生 Keychain 与实体 iPhone 重装流程待验。

### <span id="avatar-index-package-parity-assets-20261128">头像轮播与联系人索引组件同步</span>

[现行需求 3.3.25](../../需求/IM需求明细表.md/IM需求明细表.md#avatar-contact-index-component-parity-20261128)

- OC 新工程的两个本地 Pod 和 OC 旧工程主 target 中的对应组件同步。Swift UIKit 和 SwiftUI 的头像组件接入宿主视频下载回调，联系人索引沿用各自的 `JobsContactIndex`。头像样片提供有声播放，Demo 示例传输不依赖业务服务器。Flutter 复用 `jobs_profile_interactions`，索引由新增 `jobs_contact_index` 提供，两个 Demo 都在「原生能力对齐」中。
- Flutter 三个组件交互用例、81 个目录及紧凑大字体主题回归通过。OC 新旧 arm64 模拟器 App 完整构建通过，两套 Demo 已验证头像下载进度、缓存复用、默认静音及喇叭往返，以及索引点按、拖动和提示收起。Swift UIKit／SwiftUI 模拟器 App 完整构建通过。UIKit 专项覆盖下拉、翻页、音量开关、删除和收起。SwiftUI 专项验证双向翻页、默认静音、喇叭往返及离开视频页隐藏喇叭，短样片的下载过渡只核对源码。

### <span id="ios-contact-index-layout-avatar-20261129">iOS 联系人索引布局与头像点按</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

从联系人 Tab 进入，搜索随列表滚动。右侧索引在列表可用高度内居中，包含 🌟、A–Z 和 #。按住或拖动保留轻触音、震动和浮标，松手收起。联系人圆形头像沿用已获权素材。缺图时按用户名生成稳定的十色背景，用户名缺失时取显示名称。文字仍用姓名首个完整字符，显示白色。点头像显示姓名 Tips，通过行 Cell 的回调留出接入口，点行其余区域继续打开会话。iPhone 17 Pro／iOS 27.2 历史验证覆盖用户名跨全角和大小写归一、缺图白字／色板、复用清理、索引与头像点按。索引选中和提示属于页面状态。单元格复用时解绑头像回调，触发前核对当前账号。[联系人页面](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) · [头像](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAvatarView/IMAvatarView.swift) · [索引需求](../../需求/IM需求明细表.md/IM需求明细表.md#ios-me-tab-and-contact-index-20261128) · [现行搜索和长按交互](#ios-incoming-media-and-presence-assets)

个人中心和个人档案的换头像入口统一使用 Swift 模板的 `JobsPhotoSourceSheet`。相册、照相各有图标，取消独立一组。保留相册图片、GIF、视频选择与原有授权、编码及账户隔离。iPhone 17 Pro／iOS 27.2 模拟器实际通过联系人居中与避让、头像提示、C／L 跳转与空项保持，以及个人中心下拉、头像来源面板打开和取消。不含实体拍照、听感和触觉验收。 [头像来源](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAvatarVC/IMAvatarSourceChooser.swift) · [本地依赖](../../代码/项目代码/前端/iOS/Podfile.deps)

### <span id="mobile-profile-chat-polish-assets-20261129">2026-11-29 移动端个人中心、好友与聊天</span>

[现行需求 3.3.26](../../需求/IM需求明细表.md/IM需求明细表.md#mobile-profile-chat-polish-20261129)

| 端与入口 | 当前行为、默认值与生命周期 | 持久化、实现位置与端间差异 |
| --- | --- | --- |
| iOS 个人中心 → 头像轮播 | 方形默认 Logo 只在折叠控件裁圆角。无真实头像时也可下拉至矩形轮播。收起和离页沿原有媒体生命周期。 | 默认图随 App 分发。真实当前头像和历史继续按账户读取、缓存和同步。[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift) · [头像](../../代码/项目代码/前端/iOS/JobsIM/UI/IMAvatarView/IMAvatarView.swift) |
| iOS 一般次级页、消息首页 | 进入及返回用 Swift 模板封装，限制由当前栈顶发起并避免转场冲突。消息首页按实际可编辑会话显示编辑，归档和隐藏文件夹不计。滤空或删完最后一条时结束编辑。 | 路由和编辑选择只存在于当前界面。消息移除沿原本人视图和本机历史规则。[导航入口](../../代码/项目代码/前端/iOS/JobsIM/UI/Factories/UIViewController/UIViewController+IMNavigationAppearance.swift) · [消息首页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMConversationsVC/IMConversationsVC.swift) · [会话列表](../../代码/项目代码/前端/iOS/JobsIM/UI/IMListVC/IMListVC.swift) |
| iOS 添加朋友、我的档案、我的二维码 | 添加朋友去掉底线和空态图，右上直接打开二维码页使用的扫码器。二维码短按复制有效链接，长按把带头像和用户名的二维码写入系统相册。地址框在定位和解析中显示转圈，退出、失败或完成时移除。签名占位与分组标题左对齐。 | 联系人和文件用途各自签发，旧位图缓存按当前图文标识失效。系统相册只在长按后申请添加权限；保持原资料保存和手填地址入口。[添加朋友](../../代码/项目代码/前端/iOS/JobsIM/UI/IMFriendSearchVC/IMFriendSearchVC.swift) · [档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift) · [二维码与共用扫码](../../代码/项目代码/前端/iOS/JobsIM/UI/IMProfileQRCodeVC/IMProfileQRCodeVC.swift) |
| iOS 具体聊天 | 空聊天只保留底图和输入栏。花纹间距为 58 点。气泡按正文、媒体、时间和回执测量。表情收起清理临时状态，重开按最近记录选择默认标签。录音实际采样时显示计时与波形。撤回确认显示对应提示和原时限倒计时。 | 表情最近项仍按账户与实例持久化。录音波形只留在当前会话内存。双勾取经过权限校验的私聊已读回执。撤回仍走原服务端版本和时限。[现行空聊天规则](#ios-incoming-media-and-presence-assets) · [聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [消息气泡](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift) · [表情面板](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatComposerPanels/IMChatComposerPanels.swift) · [撤回确认](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatRecallConfirmationVC/IMChatRecallConfirmationVC.swift) |
| Android 消息、具体聊天、联系人和本人档案 | 正式会话有可编辑行时显示入口，复用隐藏与恢复。空聊天和好友搜索无占位，聊天按内容收缩气泡，录音期间显示时长和波形。头像可展开矩形历史，档案可编辑签名并用定位填地址。添加朋友和本人联系人码共用相机／相册扫描，当前码可复制或保存。 | 会话编辑沿本人视图。最近表情按本机账号与实例保存，公开已读沿直聊授权。本人联系人码使用服务器签发与系统相册接口。[页面入口](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/MainActivity.kt) · [聊天](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/MobileChatUi.kt) · [录音](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/VoiceRecordingComposer.kt) · [档案](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/AccountDetailsEditors.kt) · [二维码](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/ProfileQR.kt) |
| HarmonyOS 消息、具体聊天、添加朋友和设置 | 有正式可编辑会话时可批量隐藏。空时间线保留花纹和输入。表情重开按最近项初始化，按住录音显示实际采样波形，撤回提示随剩余时间更新。设置页头像可拖出矩形历史，档案编辑地址及签名，添加朋友和本人联系人码共用系统扫码器。 | 最近表情存入隔离 RDB。头像历史临时文件随收起或离开清理，地址与签名沿本人资料接口。联系人码由服务器签发，平台扫描支持相册入口。已读双勾只显示服务端返回的消息 ID。[页面入口](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/pages/Index.ets) · [底图](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/components/ChatPattern.ets) · [录音](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/VoiceHold.ets) |

- iOS App 与测试目标已构建。模拟器已验证重复 push 防护、返回路径、空列表编辑隐藏、短文本气泡、消息布局、表情连续收起重开及重启恢复、录音计时波形、撤回确认、默认头像轮播、进入扫码后返回、二维码续期及中心图文可识读。长按经过系统添加权限并写入相册，所保存 PNG 经 Vision 识别。定位复验覆盖开始转圈、解析失败结束与保留手填地址，自动回填成功仍待合适的地理编码环境复验。
- 历史证据中，iOS 27.0 模拟器验证了当时的占位按钮和发送首条演示消息后的切换。移除最后一条后的回归已编译，当时模拟器测试服务无法连接。2026-11-30 起空聊天按新版要求保留背景和输入栏。[新版盘点](#ios-incoming-media-and-presence-assets)
- Android 应用 APK 和测试 APK 构建通过，55 项 JVM 测试通过。API 37 模拟器已验空聊天、表情复位、一字符气泡及撤回倒计时和取消。中心覆图通过 108 次本地 ZXing 解码。实际麦克风、定位、扫码存图及双账号已读待验。
- HarmonyOS 应用与测试 HAP 构建通过。当前无 HDC 目标，尚未验证鸿蒙设备上的 ArkUI、录音、定位、扫码和相册保存。
- 三端的已读表现仅基于对方公开回执。相机及位置相关的实体设备完整流程、正式双账号已读互验仍待核。

### <span id="project-code-relocation-assets-20261129">项目源码布局迁移</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

原前端、后端和代码导航统一迁入 [项目代码](../../代码/项目代码/README.md)，官网同级独立维护。同步六系统部署与反部署入口、持续集成路径、外置测试对接、文档链接和生成配置。历史归档保留当时原始路径。

- 从新路径重新生成 iOS CocoaPods，安装 57 个依赖，构建 arm64 Debug 模拟器 App 及 XCTest targets 通过。Android Debug App、仪器测试 APK 和 JVM 单测从新路径通过。
- HarmonyOS 应用和仪器测试 HAP 从新路径构建通过，产物未签名。Go 外置回归共载入 60 个测试文件，后端与 CLI 本机回归通过。六系统部署与反部署通过各自脚本的语法检查。现有 CodeGraph 已检索到迁入新目录的实现。

### <span id="mobile-build-regression-assets-20261128">移动端构建回归</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[现行需求 9.2.2](../../需求/IM需求明细表.md/IM需求明细表.md#mobile-build-regression)

实际 iOS 工作区的 CocoaPods 生成清单曾漏挂 `JobsIMTransport/IMAvatarDownload.swift`，依赖锁文件也不一致。已在原工作区更新 55 个依赖的集成，核对锁文件、下载源码、头像音频源码和会话分类目标。依赖准备与 Podfile 共用同一 Swift 模板路径查找，已独立从空 `Vendor/` 的工程验证依赖安装。[iOS 工作区](../../代码/项目代码/前端/iOS/README.md) · [依赖准备](../../代码/项目代码/前端/iOS/Scripts/README.md)

| 工程 | 本轮构建验证 |
| --- | --- |
| JobsIM iOS | 原 `JobsIM.xcworkspace` 的 Debug App 和测试目标通过模拟器构建，含 arm64 与 x86_64。iPhoneOS Debug arm64 App 完成构建并通过签名验证。 |
| JobsIM Android | Debug、仪器测试及未签名 Release APK 构建通过，55 项 JVM 单测通过。 |
| JobsIM HarmonyOS | 应用和测试 HAP 由 Hvigor 构建通过，产物未签名。 |
| JobsIM Flutter 聊天宿主包 | 分析及嵌入测试通过。使用实际包的临时宿主生成 iOS 模拟器 App 和 Android Debug APK。 |
| OC 新旧、Swift UIKit 与 SwiftUI 基础 Demo | 四套实际工作区的 Debug arm64 模拟器 App 构建通过。Swift UIKit 和 SwiftUI 已刷新 CocoaPods 编译清单，新增音频源码进入各自 Pod；OC 旧工程的对应组件进入 App 主 target。 |
| Flutter 基础 Demo | Android 补齐 CameraX 编译依赖，编译 SDK 至少为 37。恢复头像历史及联系人索引的独立 Dart 入口，两个独立 bundle、完整 iOS 模拟器 App 和 Android Debug APK 均构建通过。全量 Flutter 测试 754 项通过，2 项按环境条件跳过。 |
| Android Java、Android Kotlin 与 ArkTS 基础 Demo | 两套 Android Demo 的 Debug APK 构建与 Lint 通过。ArkTS Demo 生成未签名应用 HAP。 |
| React Native 基础 Demo | Android arm64-v8a Debug APK、iOS arm64 模拟器 Release App 构建通过。类型检查、三项目录测试及 iOS／Android Metro 打包通过。 |

一次 Pods 刷新后的 iPhoneOS 增量构建保留了旧资源签名。重新生成试验目录内的 App 后，构建与紧接的增量构建均通过 `codesign --verify --deep --strict`。本轮验证覆盖构建产物，设备安装与设备运行沿各专项报告记录。

### <span id="basic-peer-presence-assets">基础版在线状态</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[基础版需求](../../需求/IM需求明细表.md/IM需求明细表.md#basic-peer-presence)

| 层 | 入口、状态与生命周期 | 本轮验证 |
| --- | --- | --- |
| 后端 | 前台会话每次续约 90 秒；已验证退出、会话撤销、后台主动撤回和过期移除状态。仅返回本人或双方接受且未拉黑的联系人，省略无权对象和时间戳。租约使用现有 PostgreSQL，恢复与重启后由前台重新提交。[状态接口](../../代码/项目代码/后端/Go/presence.go) | 双方关系及反向拉黑、两台设备、显式离线、撤销、过期、Web CSRF 由隔离 PostgreSQL 回归验证。 |
| iOS／Android／HarmonyOS | 授权单聊标题下显示绿／灰副标题。联系人圆形头像右下角显示同色文字，离线调暗头像。前台续约，后台尽力撤回并清理当前结果，网络中断由租约过期收敛。iOS 同步到消息列表并支持换号交接，本人联系人标记「当前用户」。[iOS](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMPresence/IMPresence.swift) · [Android](../../代码/项目代码/项目代码/Android/README.md) · [HarmonyOS](../../代码/项目代码/项目代码/HarmonyOS/README.md) | 原 iOS 模拟器 App／测试目标、Android 调试 APK 和 55 项单测、HarmonyOS 应用及测试 HAP 构建通过。iOS 新增范围见[本轮盘点](#ios-incoming-media-and-presence-assets)，双账号真机展示待验。 |
| Web | 当前有效会话进入前台开始续约。授权单聊副标题、联系人头像、在线／离线颜色沿用同一语义，退出和切换身份清除旧投影。[Web](../../代码/项目代码/前端/Web/README.md) | TypeScript、Vite 和 Chrome 隔离测试通过，覆盖前台续约、失焦撤回、联系人头像样式、单聊状态以及群聊和未获权对象隐藏状态。 |

### <span id="ios-incoming-media-and-presence-assets">iOS 好友申请收阅、在线状态、联系人和群聊</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[基础版需求 3.3.30](../../需求/IM需求明细表.md/IM需求明细表.md#ios-incoming-media-and-presence) · [基础版需求 3.3.31](../../需求/IM需求明细表.md/IM需求明细表.md#ios-contact-actions-and-groups)

| 入口 | 行为与默认值 | 状态、生命周期和代码 |
| --- | --- | --- |
| 联系人 → 新的朋友 → 好友申请 | 留言下按发送顺序显示三列方形媒体缩略图。点选附件从对应页进入共享全屏浏览器，底部圆点指示当前位置。接受和拒绝保留，旧单附件也可收阅。 | 附件复用好友申请授权接口。缩略图随列表展示按需加载，原件随预览页获取，临时文件随加载或播放结束清理。[好友申请](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift) · [收阅媒体处理](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMIncomingContactRequestMedia/IMIncomingContactRequestMedia.swift) · [共享预览接入](#ios-friend-request-media-grid-20261204) |
| 具体聊天 → 空时间线 | 保留背景、导航和输入栏。网络错误仍走原重试入口。 | 时间线沿原会话数据刷新，空态没有单独的界面状态或存储。[聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) |
| 联系人或消息 → 好友行 | 好友单聊头像右下显示在线或离线，在线用亮色，离线用灰色并调暗头像。本人联系人头像角标为「当前用户」；群聊和无权查询的对象不显示在线标识。没有可预览消息时，单聊副标题留空。消息正文或草稿按实际内容显示，本人会话沿用个性签名。 | `direct` 原为单聊内部类型，过去在缺少消息预览时被用作副标题。状态按当前实例及账号请求，前台及换号成功后刷新，单元格复用时清理。[联系人](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) · [消息](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMListVC/IMListVC.swift) · [共用行](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMConversationCell/IMConversationCell.swift) |
| 个人中心 → 切换账号 | 已保存账号切换成功后在个人中心显示「切换账户成功」和蓝绿色动画勾。点当前账号、取消或失败均不出现成功提示。 | 切换成功时先按旧凭据撤下此端的在线租约，再用新账号续约，联系人与消息按新账号刷新。其他设备持有有效租约时，旧账号仍显示在线。提示随交互结束消失，在线状态由服务端租约维护。[个人中心](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift) · [身份交接](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMAccountUIService/IMAccountUIService.swift) · [前台续约](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMPresence/IMPresence.swift) |
| 联系人 → 列表和长按菜单 | 本人和其他联系人行的分割线从实际姓名起点绘制，向阅读方向的尾侧延伸。长按好友可从系统菜单点选带图标的星标／取消星标、聊天、删除和建群。列表内的长条搜索滑出视区时，添加好友按钮左侧淡入同一搜索的放大镜。 | 菜单选项使用当前好友，删除仍需确认。分割线、搜索图标可见性及手势只属于当前列表，不额外持久化。[联系人列表](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) · [行布局](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMConversationCell/IMConversationCell.swift) |
| 好友菜单 → 建群 → 联系人 → 群聊 | 从底部打开带字母索引和选择圆圈的多选列表。默认选中打开菜单的好友，可再次点选取消。选满两位其他好友后可点带底色的「完成」。发起者计入总人数，建成的群可在联系人群聊页查看。 | 选择在当前页面维护，失败时保留。建群原请求按账户写入本地原意图，服务端核对两位不同的好友及权限，同一请求重试返回原群。继续按受邀者的入群确认设置处理。[建群页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMCreateGroupContactsVC/IMCreateGroupContactsVC.swift) · [服务端会话接口](../../代码/项目代码/后端/Go/conversation.go) |
| 群聊 → 群设置 | 按权限改名、加人、移除成员和解散群。移除成员后可只剩群主。成员退出时二次确认，左侧红底白字「退出」，右侧「取消」。群主可先交接或解散。 | 修改以服务端确认结果为准；退出按本人成员资格代际提交。已解散的群从联系人群聊页及计数移除。群的合法本地历史、权限及成员关系沿原治理合同处理。[群设置](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMGroupVC/IMGroupVC.swift) · [群治理](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMGroupGovernanceVC/IMGroupGovernanceVC.swift) · [退出确认](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMGroupVC/IMGroupExitConfirmationVC/IMGroupExitConfirmationVC.swift) |

- iOS 模拟器构建及应用签名校验通过。专项回归覆盖空聊天、消息摘要与在线角标复用、联系人分隔线、长按菜单、建群多选门槛、滚动搜索和退出确认。独立 HTTPS 实例验证已登录账号页内切换、成功提示和实际在线租约交接，并覆盖建群资格校验、并发重试防重、群改名、成员增删、退群及解散。Go 包测试通过。好友申请的真实 HTTPS 接口验证了三种附件的顺序、原件和读取权限。真实收件账号在模拟器验证了三列直角缩略图、从点选页开启预览、圆点翻页和关闭回列表，截图确认 GIF 和视频均解码渲染；持续播放与真机效果待验。
- 其他移动端执行构建复核。Android Debug APK 和单元测试通过，HarmonyOS 未签名 HAP 构建通过并校验压缩包，Flutter 宿主聊天包在临时宿主中生成 Flutter bundle。当前 Flutter SDK 对原 Material 导入报告弃用提示。鸿蒙验证使用项目现有构建入口的临时副本以适配实际目录。

### <span id="ios-friend-request-media-grid-20261204">2026-12-04 iOS 好友申请媒体九宫格</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为与默认值 | 状态、生命周期和代码 |
| --- | --- | --- |
| 联系人 → 添加朋友 → 好友申请 | 使用 `JobsMediaGrid` 编辑最多九个附件。添加格打开图文草稿编辑样式的 `JobsPhotoSourceSheet`，显示「📷 拍摄」和副标题「照片或视频」，相册项下方独立显示取消。长按资源有一次强触感反馈与格子晃动，可换位或拖到底部带垃圾桶的红区删除。删除后附件带动画向前补齐，添加格始终在末尾。点按附件或原格长按抬手可进入全屏浏览。 | 来源面板关闭后才调用相机或相册。面板状态仅在当前展示期间存在。维持原草稿校验、临时文件保护、发送时机和上传顺序。删选后清理草稿文件，发送中、申请已待处理时关闭编辑。[发送页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestComposerVC/IMContactRequestComposerVC.swift) |
| 联系人 → 新的朋友 → 待处理申请／最近添加 | 使用同一组件的只读网格，按申请顺序显示缩略图。点按资源进入黑底浏览器，长按则先触发一次强触感反馈再进入。浏览器支持横向翻页、图片缩放、默认静音视频和上下拖退出。接受及拒绝沿用原入口。 | 现有授权校验和缩略图调度负责载入内容。浏览期间暂停列表缩略图请求，关闭后恢复。浏览只请求当前页面的原件，取消或释放后清理下载文件。组件来自 Swift 基础工程共享 Pods 路径。[确认列表](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift) · [授权附件](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMIncomingContactRequestMedia/IMIncomingContactRequestMedia.swift) |

iPhone 17 Pro／iOS 27.2 重新编译当前共享网格并通过发送页界面回归，覆盖相册导入、拖动换位、拖到加号不误换位、原格长按阅览、横滑和下拉退出、拖删后附件前补与末尾添加格。共享 UIKit Pod 的 4 项 Stability 及三个媒体宿主用例沿用已有实测证据，独立 HTTPS 界面回归需要专用隔离账号夹具。触感强度待真机核验。

共享来源面板在 iOS 27.2 模拟器通过两项界面回归。好友申请核对全宽布局、选项顺序、取消和重新打开后的相册导入，并继续验证拖动编辑。个人中心验证头像展开收起和重新打开来源面板。实际相机拍摄待设备验证。

### <span id="mobile-friend-request-grid-20261204">三端好友申请媒体九宫格</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 平台与入口 | 行为、默认值和生命周期 | 验证 |
| --- | --- | --- |
| iOS 联系人添加朋友与申请列表 | Swift 基础工程的 `JobsMediaGrid` 本地 Pod 承接编辑与只读，保留原有上传、资源授权和临时文件清理。 [iOS 功能与路径](#ios-friend-request-media-grid-20261204) | 本轮 iPhone 模拟器重新运行发送页界面用例及三项宿主用例，四项通过。完整 HTTPS 收阅界面和真机触感待验。 |
| Android 联系人搜索添加与待处理申请卡片 | 添加打开带留言的编辑九宫格，可从相机／相册选择最多九个附件，初始为空。提交时按草稿顺序上传，重试保留请求 ID。接收的只读列表按序显示旧单附件或新多附件，按页鉴权加载当前大图／视频，关闭后清理临时文件。 [Android 接入](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ContactRequestMedia.kt) | Debug APK、55 项 JVM 单测和仪器测试 APK 构建通过。仪器用例覆盖有序多附件与旧单附件，待设备执行。 |
| HarmonyOS 联系人搜索添加与待确认申请 | 发送表单编辑最多九项，草稿仅在提交时按顺序上传。待确认面板只读，只有当前页加载原件，离页清理临时文件。两端都可长按，浏览器视频默认静音。 [HarmonyOS 入口](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/pages/Index.ets) · [独立网格模块](../../代码/项目代码/项目代码/HarmonyOS/JobsByHarmonyPackages/jobs_media_grid/src/main/ets/MediaGrid.ets) | 未签名 HAP 构建通过。真机相册、相机和双账号收发待验。 |

三端沿用现有好友申请、鉴权读件和上传接口。只在有效登录会话读取申请的附件，申请顺序随服务端记录，选择和浏览状态随各自界面生命周期结束。 [接口契约](../../代码/项目代码/后端/Go/接口契约/README.md)

### <span id="ios-startup-contact-video-feedback">iOS 开屏返回、联系人导航和视频首帧</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认值与生命周期 |
| --- | --- |
| 冷启动 → 登录设置 | 开屏退出后，从当前认证页打开自动登录设置。连接检查可在开屏期间执行，导航在遮罩移除后才继续，返回显示登录、注册和找回密码。[启动入口](../../代码/项目代码/项目代码/iOS/JobsIM/App/SceneDelegate/SceneDelegate.swift) |
| 联系人导航 | 图标和标题居中。列表搜索可见时，右侧只有紧凑的添加按钮，隐藏放大镜不占位。列表搜索移出后，放大镜在添加按钮左侧淡入。[联系人](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) |
| 发送好友申请 | 附件传输时「发送」右侧显示环形上升箭头并禁用重复提交。服务端确认后显示绿勾「发送成功」；失败保留草稿并恢复发送。[申请表单](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestComposerVC/IMContactRequestComposerVC.swift) |
| 收阅好友申请 | 单独保存并获权读取最多 360 像素的首帧 JPEG。图片、首帧请求和旧视频回退各有独立队列。查看视频原件时流式写入临时文件，离开页面取消并清理；旧记录无首帧时从原件取帧。[首帧接口](../../代码/项目代码/后端/Go/接口契约/README.md) · [申请列表](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift) |
| 个人中心 → 下拉头像 | 优先加载已有的获权首帧，视频原件走独立下载会话，仍显示下载进度。播放层首帧就绪后替换首帧图，保留静音与账号隔离规则。[头像视图](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAvatarView/IMAvatarView.swift) |

- iOS 模拟器和带局域网部署收据的 iPhoneOS Debug 构建通过。模拟器验证开屏返回、联系人标题与添加按钮、发送成功提示、上传指示器状态、头像轮播展开及首帧解析。隔离 HTTPS 验证首帧的写入、读取权限、旧附件与视频原件读取。接收端用四附件回归和截图确认分离的 JPEG 首帧直接进入九宫格，旧视频仍可预览。真机运行和大视频实际下载耗时待验。

### <span id="ios-friend-request-sections-and-first-launch">iOS 好友申请分区、建群跳转和首启导航</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为与状态 |
| --- | --- |
| 首次启动 | 开屏结束后，使用获信的部署地址校验服务端连接。有效连接停在认证页，未配置或失败才进入登录设置。返回始终落在认证页。[应用入口](../../代码/项目代码/项目代码/iOS/JobsIM/App/AppDelegate/AppDelegate.swift) |
| 添加朋友 → 申请表单 | 按当前 UID 排除本人并拦截发送给本人。留言、附件可省略，点编辑区外收起键盘。拖到另一格交换两项，拖到红区删除，预览和发送按调整后的顺序。[申请表单](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestComposerVC/IMContactRequestComposerVC.swift) · [请求契约](../../代码/项目代码/后端/Go/接口契约/README.md) |
| 联系人 → 好友申请 | 待处理申请独立折叠，首条默认展开并缩短上边距。待处理卡片在附件下提供「拒绝」和「接受」。接受的申请从当前列表移除并进入独立的「最近添加」，由导航右侧图标打开；拒绝项移出列表。[入站申请](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift) |
| 联系人 → 建群 | 服务端确认建群后关闭联系人选择，直接打开返回的群会话。切换账户或离开起始流程时根据当前会话归属检查。[建群](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMCreateGroupContactsVC/IMCreateGroupContactsVC.swift) |
| 联系人 → 好友名单和字母分组 | 按账号 ID 去重。显示可用昵称，缺昵称使用用户名。关系可先同步，按当前账号和好友关系代际缓存已授权姓名。资料暂缺时等补齐，所以空白关系不会生成孤立的「#」头像。头像行维持本身高度。[资料同步](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift) · [联系人单元格](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMConversationCell/IMConversationCell.swift) |
| 个人中心 → 我的档案 | 签名、详细资料和联系方式的分区标题分别使用编辑、名片与电话图标。图标随展开状态着色，仍可切换折叠。[我的档案](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift) |

iOS 27.2 模拟器已验证首次安装带受信服务时进入认证、未连接时设置返回认证、档案分区、添加朋友不出现本人、创建群后立即打开群聊天、附件换位和留空发送。两份从独立真实 HTTPS 账号发出的申请验证了待处理分区、接受后保留附件并移入最近添加、拒绝移出，以及无待处理时仍可访问历史。完整 iPhone 真机关联在最终构建证据中另记。

### <span id="ios-group-settings-search-assets">iOS 群设置、本机搜索和提及</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认值与数据 |
| --- | --- |
| 群聊右上角 → 聊天设置 | 独立页顶部显示群头像网格。点击头像进入个人资料。加号从当前账号联系人选人。群主通过减号选择其他成员，管理员通过减号选择普通成员。群主可授予、解除管理员并发起群主交接。白底红字「退出群聊」需二次确认。[群设置](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMGroupVC/IMGroupVC.swift) |
| 权限设置与群名称 | 新建及旧版默认名称用当前有效人数显示「群聊（n）」。人数以服务端活跃成员数为准，离线时兼容已缓存的实际成员 ID。旧库经正常部署迁移，联系人群聊列表、消息列表、聊天标题与设置读取同一名称。自定义名称由服务端持久化。群成员默认允许改名，群主或管理员可调整改名范围，群主可调整邀请范围。授予管理员和转让群主由群主执行。[客户端名称解析](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMMessageListService/IMMessageListService.swift) · [服务端契约](../../代码/项目代码/后端/Go/接口契约/README.md) |
| 群设置 → 查找聊天记录 | 按关键词、结构化提及对象和日历查询本账号本群的受权本机消息。日期跳转到该日第一条本机消息，关键词与匹配的 `@昵称` 使用黄色底。账号或权限改变后按当前本机可用记录重新检查目标。[搜索与日历](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMGroupChatSearchVC/IMGroupChatSearchVC.swift) |
| 群聊天与消息列表 | 输入 `@` 时显示当前群成员并排除本人。发送使用服务端的结构化提及；未读群消息有发给本人的提及时，群行显示红色提示及最新消息预览。[聊天入口](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) |

Go 在隔离 HTTPS 实例验证改名、邀请、人数、名字保留、角色移除边界和群主交接。iPhone 17 Pro 模拟器连隔离 HTTPS 实例，已验证群主设置、成员资料及候选范围、权限保存、关键词和结构化提及筛选、日历标记与跳到当天首条消息。跳转后输入栏仍可点击，实际输入 `@` 并选择成员、发送，消息可按所提及的成员在本机查到。Unicode 输入、重复昵称位置追踪和消息行颜色另有定向测试。管理员界面和真机触控待验。其余目标端沿用既有群聊入口。

当前 iPhoneOS Debug 构建与签名校验通过，Release 模拟器构建通过。旧单聊测试的样例气泡 `isHittable` 断言在本轮和独立改动前基线均失败，屏幕截图可见该气泡。返回标签与草稿隔离测试通过。未安装到实体手机。

2026-12-01 保留旧库回归。隔离真实数据库验证历史标题迁移和同步、新群人数、接受邀请及主动退出后的计数、默认成员改名及管理员收紧权限，自定义名称在后续重启后保留。另验证多账号互加、删除后互换发起方重加及重复读取均返回唯一且有名的联系人。iOS 模拟器 10 项定向用例通过，覆盖旧群名、联系人资料合并及迟到响应、账号隔离、行高和分割线、退群确认布局和群消息提及。当前 iPhoneOS Debug 无签名构建通过，用户真机与原部署数据未用于测试。

### <span id="ios-pins-recall-contact-errors-assets">iOS 消息动作、联系方式与失败提示</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为与状态 |
| --- | --- |
| 聊天 → 长按消息、顶部置顶 | 本人会话直接置顶。多条置顶在顶部上下滑动切换。点按定位当前条目，叉号沿用取消置顶。举报使用警察头像。[聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) |
| 聊天 → 撤回 | 底部确认后，按服务端原时限执行。原位置显示系统提示。作者在当前聊天可用时从提示旁编辑被撤回的纯文字。原文只留在当前页面内存。已有草稿按确认选择保存后再替换。[消息行](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift) |
| 联系人左滑、我的档案 | 联系人左滑露出透明背景红色垃圾桶。点击后确认。添加邮箱和电话用白底取消按钮，邮箱前缀左对齐，区号紧凑且与标题左对齐。[联系人](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) · [联系方式](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMUserProfileVC/IMProfileContactEditorVC.swift) |
| 建群、切换账号和通用告警 | 建群失败保留选择，显式重试继续用原请求标识，提交关联当前凭据家族。传输错误区分证书、连接、超时及响应。切换账号续期结果不明时保留当前账号及目标凭据，保留原续期围栏，提示重新登录以恢复。[建群](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMCreateGroupService/IMCreateGroupService.swift) · [续期](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMAuthCredentials/IMAuthCoordinator.swift) |

本轮 iOS 模拟器 9 项定向测试通过，覆盖置顶切换、撤回提示和时限、红色垃圾桶、两种联系方式布局、失败原因区分、已保存账号续期及未知结果围栏。iPhoneOS Debug 无签名构建通过，真机待复测。原局域网实例停机后的只读副本证实，截图当天建群与既有访问凭据到期发生在同一分钟。建群无提交，原续期凭据在重新验证登录前未再次消费。手机未留足够诊断证据，触发位置无法确定。

### <span id="web-desktop-settings-layout">业务 Web 会话工作区与桌面设置</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为与状态 | 验证 |
| --- | --- | --- |
| 会话侧栏 → 顶部及底部连接状态 | 初次等待实例确认。JobsIM 响应证明网关可达，响应不明时核对同源健康状态。网关可达时顶部显示已连接，底部显示安全连接。真实离线时出现「连接服务器」，恢复后收起。主动换服从设置进入。连接状态按当前会话更新，无持久化。[Web 页面](../../代码/项目代码/项目代码/Web/Src/App.tsx) | 当前调试网关健康及引导接口已只读核对。隔离 Chrome 复现旧版误报。新构建通过 6 项专项、桌面 15 项及 H5 54 项，覆盖真实失达、恢复及离线后收到会话失效响应。当前运行实例只读核对，仍在使用此前构建。 |
| 会话侧栏 → 同步期间的会话列表 | 初次等待或权限受限时不显示技术提示，也不将待校验数据展示为无会话。刷新按钮可用。有效投影、游标、后台重试及权限门禁由现有同步链路维护。[同步引擎](../../代码/项目代码/项目代码/Web/Src/SyncEngine.ts) | 隔离 Chrome 注入同步源游标缺口的 503，确认页面保留连接状态，隐藏受限历史，恢复后显示已验证会话。 |
| 会话侧栏 → 我的同步状态 | 实例启用本人同步状态时显示，默认收件箱。原生选择器支持键盘和触控，选项在当前页面生效。箭头垂直居中，离右边界 12px。 | Chrome 在 1440、390、320px 量测箭头、溢出并切换收件箱与归档。 |
| 左下角头像 → 个人中心 | 桌面及窄屏共用布局。头像、当前名称及用户名同组，更换头像紧邻身份。名称保存使用原账号接口，连续性由当前会话维持。设置、切换账号及退出为整行按钮，退出沿用确认。打开焦点在关闭按钮，录入和保存由用户发起。短窗口保留滚动，滚动位置和弹窗状态不持久化。[弹窗](../../代码/项目代码/项目代码/Web/Src/App.tsx) · [样式](../../代码/项目代码/项目代码/Web/Src/styles.css) | 2026-12-11，Vite 成品通过 6 组隔离 Chrome 测试，包含深浅色、320 像素、放大字号、220 像素可见高度、头像选择、名称保存和账号动作。两处入口的 Esc 及子弹窗返回后的焦点复位通过。桌面浏览器套件 16 项通过。两次全量 H5 在进入个人中心用例之前的截图步骤未完成。四组移动个人中心专项单独通过。成品入口 `index-ynSs__kw.js` 的 SHA-256 前 16 位是 `0ce34c439d16ec70`，样式 `index-DztWhETx.css` 对应 `378db6e417ed6bbe`。实体手机与现有部署待验。 |
| 桌面消息工作区和设置 | 空工作区把「发起聊天」作为主操作。齿轮打开独立双栏设置，左侧显示当前账号与五类导航，右侧展示当前分类，长详情在工作区内滚动。刷新和浏览器历史使用设置 URL。 | 隔离 Chrome 验证 1440px 两栏、700／701px 断点、键盘操作、深浅配色、返回和前进、语言和字号持久化。 |
| 手机或触控平板 → 设置 | 齿轮或个人资料进入。根据 iOS 设置排列基础、隐私、账号管理、存储与数据；分组默认展开，点组头折叠，离页复位。语言选中后返回，三档字号在底部面板即时生效。「账号与安全」及「数据工具」进入二级页。退出登录从个人资料进入。 | Chrome 触控模拟 60 项，含 320／390／430 竖屏、844 横屏、十种语言、三种主题与字号、下层页面返回和刷新。真机 Safari 待验。 |
| 外观、通知、隐私与数据入口 | 保留已有用户偏好。默认简中、跟随系统外观、标准字号、通知及通知预览关闭。语言增加跟随系统，主题与语言保存在浏览器，字号沿既有本机或本人同步策略。预览按实例和账号保存。用户名发现和入群确认从服务端读取，不以本机猜测状态；处理群邀请后刷新会话。账号改密、注销、恢复、导出、迁移及草稿入口继续走原业务能力。位置授权、原生诊断和本机记录导出没有网页对应操作。 | TypeScript、Vite 生产构建、隔离桌面及 H5 浏览器测试通过。夹具验证隐私写入丢响应后读回，以及邀请沿用原 ID 完成核对。[设置组件](../../代码/项目代码/项目代码/Web/Src/SettingsWorkspace.tsx) · [隐私入口](../../代码/项目代码/项目代码/Web/Src/SettingsPrivacy.tsx) |

2026-12-11 本轮界面成品在隔离环境构建并启动，首页 JavaScript `index-LrANxawR.js` 的 SHA-256 前 16 位为 `4ca7b3e409b8e29a`，样式 `index-D-6iksb-.css` 对应 `15526e0ffcd316b9`。现有部署和手机 Safari 待发布后实测。[界面入口](../../代码/项目代码/项目代码/Web/Src/App.tsx) · [设置样式](../../代码/项目代码/项目代码/Web/Src/SettingsWorkspace.css) · [桌面回归](../../测试/前端/Web/browser.cjs/README.md) · [H5 回归](../../测试/前端/Web/h5-browser.cjs/README.md)

### <span id="web-deployment-entry-assets">官网和部署访问入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

2026-12-11 修复业务数据库归零后的部署管理员初始化。隔离 PostgreSQL 19 实例运行共用 `reset.sql` 后复现旧日志键冲突。修复命令以只读方式核对旧日志与已移除的旧账号，用新账号标识完成原待处理操作。真实 MacOS 调试实例核对并激活原待处理管理员，保留私有回执、运行二进制和旧审计记录。隔离 HTTPS 核验同一旧网关可接收新审计并完成后台一次性回填。[部署管理员源码](../../代码/项目代码/后端/Go/deployment_admin.go)

未登录时，用鼠标或键盘激活管理后台的任一可见目录便会打开登录弹窗，当前已选中的项目也可打开。完成管理员登录后，目录按原规则切换，并在页面片段保留位置。[后台目录源码](../../代码/项目代码/项目代码/Web/Src/AdminWorkspace.tsx)

[后台入口](../../代码/项目代码/项目代码/Web/Src/App.tsx)初始化后确认未登录时自动打开一次登录框，关闭后可手动重开，迟到的预填响应不会重开弹窗。此状态仅在当前页面有效，登录仍由操作者提交。已有会话、正式环境首次设置、连接失败时不自动弹出。隔离 Chrome 和模拟接口已验，[查看登录框](../测试/前端/Web/后台默认登录.png)。

后台登录弹窗的标志和标题水平居中，用户名与密码框等宽等高。密码非空时显示两个无底色、无圆角的图标。眼睛切换遮盖，清空按钮只清除密码并把焦点交还密码框。经部署终端打开且携带单次票据时，首次 HTTPS 初始化等待上限为 12 秒，普通访问为 3 秒。浏览器只在当前可信调试实例兑换。部署机直连无代理的本机局域网 IP 或回环 HTTPS 时，调试弹窗也可从同源接口取得固定值。接口实时核对受管管理员归属，已登录和正式模式不请求预填。当前页面内存保留已核验的账密，未登录时关闭再打开会回填原值，当前打开期间尊重手动输入。刷新、关闭页面或成功登录释放预填数据。同机直连的页面刷新后重新核验。2026-12-11 通过 Vite 生产构建与隔离 Chrome 的 320 和 1440 像素布局。使用独立双 PostgreSQL 19、NATS、实际 HTTPS 网关和本地签发命令验证 4.3 秒初始化延迟、成功回填、手动编辑保护、票据重放拒绝、裸网址无凭据和调试登录。原 MacOS 实例完成初始化修复后停止运行。此后用 Vite 成品和 Chrome 的隔离 HTTPS 夹具通过 9 项交互和 13 个样式状态，核对同页关闭重开、单次兑换、手动修改、清空、迟到响应、刷新、登录与退出，及双主题的透明图标和可见键盘焦点。真实公网新版弹窗仍待现场验收。[登录源码](../../代码/项目代码/项目代码/Web/Src/App.tsx) · [登录样式](../../代码/项目代码/项目代码/Web/Src/styles.css)

Web 管理页地址为 `/admin/`，沿用 `AdminPanel` 业务功能、管理员角色与审计。桌面左侧目录从[工作台](#admin-workbench)开始，包含账号、举报、官网咨询、功能开关及启动图，右侧显示当前模块。窄屏将目录放到内容上方。栏目可通过页面地址恢复。正式上线需要验证器，调试后台使用管理员账号和密码。顶部 JobsIM 字标在默认字号下为 24px，和 36px 图标垂直居中，字号随 Web 字体缩放设置变化。业务 Web 使用 `/`，官网 `/website/` 与主视觉随 Web 构建。官网正文介绍项目特色及基础版、标准版与进阶版，页头右侧为主题和语言，部署二维码入口在 Banner。六系统通过 HTTPS 探测后输出一份部署结果。回车先打开默认浏览器的官网及后台，再进入 `fzf`。短时单次预填仅适用于已通过信任检查的调试实例。已核对的六字符管理员账密在所有调试模式的本机交互结果卡内显示，包括穿透成功。未登录时入口卡仅展示「登录」，栏目选中态保留背景和右侧箭头。Chrome 隔离 HTTPS 验证了登录弹窗、栏目图标和选中状态。手动输入优先，密码可显示或清空，点击遮罩保留表单。正式环境通过部署终端的初始化入口创建首位管理员，要求长密码、经验证码确认的邮箱和 TOTP，助记提示只保存在当前浏览器。初始化票据在浏览器内存中使用，有效期 30 分钟，初始化完成后作废。扫码和手动密钥由本地终端交付。首次创建成功后走原认证及会话确认登录。既有已受管管理员可继续按当前模式的认证策略登录。[现行需求](../../需求/IM需求明细表.md/IM需求明细表.md#project-web-and-deployment) · [部署说明](../../部署/README.md#deployment-admin)

2026-12-06 管理员部署回归在 MacOS 隔离双 PostgreSQL、NATS 和严格 HTTPS 网关通过。真实 Chrome 核对新六字符管理员与旧凭据均能预填并通过 TOTP 登录。PostgreSQL 生产策略夹具验证普通用户短密码注册及登录拒绝、管理员缺少 TOTP 和重复验证码拒绝。原有 Chrome 预填、遮盖、清空与关闭后释放检查保留。本轮 MacOS 122 项隔离脚本检查及 PowerShell 宿主 58 项通过，Linux 的八入口语法和定向夹具合计 15 项通过。Chrome 生产构建的两个登录入口各通过鼠标及触控检查，确认保留草稿与焦点、支持显式关闭。旧管理员密码迁移经 PostgreSQL 定向回归 15 项及实际隔离双 PostgreSQL、NATS 和严格 HTTPS 验证，覆盖旧会话失效、旧密码拒绝、新密码加原 TOTP 登录、旧文件重试修复和一次性预填。绑定扫码经 Apple Vision 解码验证，MacOS 成对伪终端、Linux 17 项及 PowerShell 宿主 58 项检查通过，确认运行菜单的只读校验与重定向保护。后续使用实际终端矩阵验证默认 `admin` 的 80 列 × 24 行与长账号的 80 列 × 30 行，Apple Vision 解码通过。后台字标经 Web 生产构建和 Chrome 桌面深浅色、320px 窄屏及字体放大检查，验证与图标对齐并保留键盘导航。Web 生产构建及隔离 Chrome 验证只保留「登录」按钮，原输入重试沿用原请求，更新验证码可在同一次提交完成登录。隔离 HTTPS Chrome 验证空白面板预填及保留手动输入。部署管理员 Go 定向测试通过。上述为上一轮范围。[后台表单](../../代码/项目代码/项目代码/Web/Src/App.tsx) · [一次性兑换](../../代码/项目代码/后端/Go/deployment_admin_prefill.go)

2026-12-07 的部署流程已核对 MacOS 成对隔离脚本 152 项、PowerShell 宿主 62 项及 Linux 四发行版的成对入口语法和 16 项定向夹具。隔离模块代理验证通过时永久写入 `go.mod`、`go.sum`，后端回归失败时两份源码锁不变。Apple Vision 读取三张带中心用途标记的二维码 PNG。正式首位管理员在实际 HTTPS 网关、双 PostgreSQL 18、NATS JetStream 和 320px Chrome 完成创建、自动登录、退出与已用链接拒绝，邮箱由本机 HTTPS 测试投递器接收。调试预填、遮盖及免 TOTP 在隔离 Chrome 验过。实际 Tunnel、真实邮件服务、目标平台原生部署和实体设备补送待现场复测。[首次创建](../../代码/项目代码/项目代码/Web/Src/ProductionAdminSetup.tsx) · [部署说明](../../部署/README.md)

2026-12-07 Web 生产构建和隔离 Chrome 验证桌面双栏、320px 触控布局、深链接与浏览器前进后退、主题和语言切换、调试登录及后台写操作。真实隔离 HTTPS、独立双 PostgreSQL 的 9 项回归覆盖调试登录、收到绑定操作授权、正式上线的验证码及切换模式后的调试会话失效。MacOS 部署隔离 142 项、Windows PowerShell 宿主 58 项及 Linux 定向 19 项通过。Linux 宿主全套的 13 项生命周期失败在改动前基线复现，Linux 和 Windows 原生部署以及当前公网实例更新待实测。


2026-12-07 补验调试后台预填。部署回车首开和运行菜单再打开共用默认浏览器入口。受信 LAN／Tunnel 每次使用新的一次性短时票据。页面同步填入两栏，密码默认遮盖，手动改动优先，关闭登录窗口时清理凭据，网页不持久化凭据。未信任的 HTTPS 仍打开后台，浏览器和终端提示信任后从运行菜单重新进入。源码见 [Web 登录表单](../../代码/项目代码/项目代码/Web/Src/App.tsx)和[部署入口](../../部署/README.md#local-browser-trust)。隔离 Chrome 和模拟接口验证 LAN 延迟 6 秒、域名再次打开、保留手动输入、直接访问、失效票据及生产拒绝预填。Go 票据回归、MacOS 成对脚本定向夹具、Linux 定向夹具和 PowerShell 宿主回归通过。现有 LAN 实例只读核对显示系统信任失败、实例 CA 的 HTTPS 检查成功。

2026-12-11 当前运行的 LAN 调试实例经公开 CA 核对后，在独立 Chrome 手动登录，确认登录、会话确认、后台列表及退出返回成功。同轮日志确认默认浏览器的证书信任检查失败，原启动入口因此只打开裸地址。新生产构建的隔离 Chrome 覆盖裸地址填两栏、票据交付、拒绝时保留手动登录、正式模式及缺少安全上下文时提示。MacOS 成对脚本 166 项、Windows PowerShell 宿主 67 项、Linux 隔离 19 项及 MacOS／Linux 的 30 项参数传递验证均通过。独立 PostgreSQL 联调使用真实 HTTPS 网关和身份服务，验证无票据预填、固定值登录与确认、转发及正式模式拒绝、重合的旧实例凭据轮换。当前实例保持运行。

2026-12-11 实测局域网调试后台的旧会话恢复。Chrome 持久化的两个认证请求指向当前实例已无对应记录的会话。修复前，独立 Chrome 复现返回 `PREVIOUS_FAMILY_INVALID` 后停留在登录弹窗。修复后，调试后台收到该拒绝时去掉被拒的会话标识，保留原认证请求链，用新请求补试一次。用产品构建更新当前实例入口后，带两条旧记录的独立 Chrome 成功登录、确认会话、加载账号状态并退出。部署进程和业务数据继续正常运行。[表单入口](../../代码/项目代码/项目代码/Web/Src/App.tsx) · [浏览器认证记录](../../代码/项目代码/项目代码/Web/Src/AuthSession.ts)

2026-12-11 只读核对截图所用的 Tunnel 实例，功能开关对应的七项能力均开启。旧后台把目标值用作详情状态，容易误读为当前值。官网冷缓存 Chrome 在约 9 秒和 13 秒时均观察到空图框，约 17 秒内收到本地发布的 Mermaid 并生成两张图。另一轮弱链路取样约 33 秒后收到渲染器。

2026-12-11 新构建在隔离 Chrome 验证了功能开关的当前值、提交目标、服务端确认和丢响应后同单重试。真实 Go 网关与 PostgreSQL 验证正反向切换和重复请求只生效一次。隔离 HTTPS 和 PostgreSQL 验证调试管理员跨过旧会话期限后仍可访问，以及显式退出、切换正式模式和正式会话期限。官网生产构建验证了冷缓存滚动、锚点直达、失败后重试、主题切换和禁用 JavaScript 时打开 README。仍在运行的 Tunnel 实例待更新。[Web 入口](../../代码/项目代码/项目代码/Web/README.md) · [官网图表](../../代码/项目官网/README.md)

部署入口优先从 `代码/项目代码/项目代码/Web/` 解析源码，并在可选归零和服务启动前检查 Web、官网与 Go 构建入口。旧目录仅在新版目录不存在时使用。网关联调交付与页面发布分别输出，前端、后台、三个官网和四份脚本均通过 HTTPS 校验后才公布地址。

既有隔离 Go HTTPS 网关验证三页和官网资源、官网目录重定向和非公开路径拒绝。Chrome 窄屏加载官网，隔离浏览器验证管理入口的匿名登录和普通账号拒绝访问。

2026-11-30 使用 MacOS 原生脚本完成独立同 Wi-Fi 实例部署，从实际目录重新编译 Go、Web 和官网。前端、后台、官网和官网样式均通过严格 HTTPS 校验，并与本轮构建产物逐字节一致。双账号聊天通过，配对入口停机后保留测试实例数据。Linux 隔离脚本测试 109 项通过，6 项原生平台检查跳过。Windows PowerShell 隔离测试 53 项通过。当前工程的三个 GitHub Actions 工作流通过本地语法及规则检查。Linux／Windows 原生部署和正式公网回归待验。

2026-12-01 的官网成品已通过 Vite 构建以及 390／1280 像素 Chrome 页面检查。JobsIM 和啄木鸟维修平台的 10 条 MacOS／Linux 自动打开分支通过隔离模拟，两个 Windows 入口通过 PowerShell 语法检查；JobsIM 部署补跑 Linux 隔离矩阵 109 项通过、6 项原生条件跳过，Windows 函数回归 53 项通过。学术服务平台保持无官网，所有部署脚本没有官网打开调用。尚未在用户现有运行实例重跑部署。

本轮官网通过 Vite 生产构建与隔离 Go HTTPS 网关验证。Chrome 在 1440、390、320 像素宽度验证菜单键盘和点击操作、跳转和图片加载。后端拒绝官网及主图的明文请求。MacOS 原生同 Wi-Fi 独立部署验证三个入口、官网样式和主图均返回严格 HTTPS 200，双账户收发通过，停止后保留隔离数据。MacOS 102 项、Linux 110 项、Windows 54 项隔离脚本通过，Linux 另有 6 项原生环境检查跳过。隔离脚本覆盖官网信任检查、跳过及继续部署。现有用户实例与浏览器信任库未修改。

### <span id="website-presentation-deployment">官网首屏、偏好与图表</span>

<span id="website-2">[三维交互官网](../../代码/项目官网/README.md)</span> 在 `代码/项目官网/` 维护，沿用 `/website/`。按[官网与图标需求](../../需求/IM需求明细表.md/IM需求明细表.md#website-2)移除左下整排轮播控件与地球下方提示，保留文案切换及地球操作。场景和当前文案只在本页生效。

| 入口 | 行为、默认值与生命周期 | 来源 |
| --- | --- | --- |
| 首屏地球 | 拖动或用方向键旋转 [**Three.js**](https://threejs.org/) 地球，Home 恢复当前场景视角。鼠标移入时，纸飞机沿轨迹飞一圈，约 2.2 秒后停回起点。停留不循环，移出再进入可重播，暂停或减少动态效果时不自动起飞。点击或按回车仍可放飞。飞行状态仅在本页有效。[三维回归](../../测试/前端/项目官网/scene.mjs)已验证单圈归位和重播。减少动态效果时改为转动视角。无 WebGL 2 或上下文丢失时展示[静态地球](../../代码/项目官网/Globe.svg)，文案可独立切换，恢复上下文后重新展示地球。 | [操作及渲染](../../代码/项目官网/Src/earth.js) · [场景](../../代码/项目官网/Src/globe.js) |
| 主视觉与导航 | 三组文案每 6.5 秒自动切换，也可在文案区横拖，键盘聚焦后用左右键切换、空格暂停或恢复。离屏、页面隐藏、旋转地球或键盘聚焦文案时暂停自动切换。系统减少动态效果时手动切换。 | [首屏与菜单](../../代码/项目官网/website.js) · [页面样式](../../代码/项目官网/space.css) |
| 页头 | 首次默认深色，也可选浅色、跟随系统或液态玻璃。液态玻璃跟随系统明暗。十种语言默认匹配浏览器，未匹配时用简体中文。沿用主题和语言偏好键，在浏览器允许存储且来源相同的情况下恢复选择。 | [偏好与轮播逻辑](../../代码/项目官网/website.js) · [翻译](../../代码/项目官网/translations.js) |
| 正文及图表 | 保留四项特色、三版功能、通信协议、各端数据库与版本、JobsMobileDB、JobsIMKits、常见问题和页脚。六个系统的部署流程与四张架构图取自同一组文档。源文档更新后重新构建。 | [网页正文](../../代码/项目官网/index.html) · [各系统部署说明](../../部署/README.md#systems) · [架构原图](../../README.md#flows) |
| 官网组件介绍 | 页头与窄屏菜单进入 [JobsMobileDB](../../代码/项目官网/README.md#jobs-mobile-db) 和 [JobsIMKits](../../代码/项目官网/README.md#jobsim-kits)。前者介绍离线写入、回执核对、五端示例和明文测试边界。后者介绍宿主按业务授权限时，用网页单聊语音咨询说明首次接听后连续计时、重拨与到期挂断。15 分钟仅为示例。两处均为静态介绍，沿用主题和语言偏好，无需登录，不读写业务数据。 | [正文](../../代码/项目官网/index.html#jobs-mobile-db) · [十语文案](../../代码/项目官网/translations.js) · [需求](../../需求/IM需求明细表.md/IM需求明细表.md#website-components)。2026-12-18 在 [**Chrome**](https://www.google.com/chrome/) 离线包和本机隔离 HTTPS 生产构建核对简中静态正文、十语切换、入口及原图链接。公开站点和手机真机待验。 |
| 扫码与咨询 | 本地文件预览隐藏未验证的部署二维码，咨询提示暂不可用。同源 HTTPS 环境使用部署入口校验与访客咨询接口。 | [入口与咨询条件](../../代码/项目官网/README.md#deployment) |

[构建脚本](../../代码/项目官网/build.mjs)按[锁定依赖](../../代码/项目官网/package-lock.json)打包 Three.js 0.180.0，生成 `earth.js` 与可整体移动的 `Dist/`。Web 生产构建收录三维场景、静态地球与页面资源。[浏览器回归](../../测试/前端/项目官网/README.md)

**JobsMobileDB 架构图** · [桌面 1440 × 960](../测试/前端/项目官网/JobsMobileDB架构图-桌面.png) · [手机视口 390 × 844](../测试/前端/项目官网/JobsMobileDB架构图-手机.png)

2026-12-18 在本机隔离 HTTPS 上核对生产构建。10 个节点与[图源](../../README.md#jobs-mobile-db-architecture)一致。选择 JobsMobileDB 后，页头高亮对应产品，地址可直接打开这张图。在 320、390、1440 像素宽度下核对图表与咨询按钮不重叠，切换主题和语言后刷新仍可查看。离线包通过 103 项翻译键、六张部署图和四张架构图的[浏览器回归](../../测试/前端/项目官网/README.md#verified)。

**此前官网验证** · [桌面 1440 × 900](../测试/前端/项目官网/桌面.png) · [手机视口 390 × 844](../测试/前端/项目官网/手机.png)

- Node.js 26.15.0 构建。Chrome 159.0.8154.59 通过[正文](../../测试/前端/项目官网/browser.mjs)与[三维](../../测试/前端/项目官网/scene.mjs)回归。保留 92 个既有正文翻译键及其十语词条、19 个不同的链接目标。
- 核验 1440、390、320 像素宽度、十语、四主题与偏好恢复、五条 FAQ、六张部署图、三张架构图、窄屏菜单，以及首屏两处控件和提示的移除。文案区 1 像素双向横拖、键盘切换、空格暂停与恢复、定时切换均通过。
- 核验地球拖动、方向键、Home 复位与点击放飞。无 WebGL 和上下文丢失时显示静态地球，恢复后保留当前文案。官网源码、离线预览及网关和 Web 的资源清单已清除旧版配图引用。
- Go 官网定向测试通过。Web 正式包的 15 项官网资源中，12 项与源码逐字节一致，其余为两份图表 JSON 和 Mermaid。按网关内容安全策略在本地模拟 HTTPS，核验启用和禁用 WebGL、九张图表及无旧图请求。模拟接口下三入口预览和咨询通过，9 个附件可发送，10 个被拒绝。实际部署扫码、访客咨询联调与真机触控待核。
- [部署与反部署](../../部署/README.md#web-entries)六个系统共 12 个入口核对 12 项官网资源、两份图表 JSON 和 Mermaid。HTTPS 探测核对 `/website/earth.js` 直接返回 200 及 JavaScript 类型。macOS 主机上通过 16 个脚本语法检查、Mac 两入口 8 项、Linux 八入口各 3 项、PowerShell 两入口 4 项隔离测试。未重部署实际实例。

#### <span id="jobs-toc-heading-50" data-jobs-toc="v2">蓝色气泡纸飞机图标</span><!-- jobs-toc:heading-end -->

| 范围 | 来源与使用方式 | 验证范围 |
| --- | --- | --- |
| 官网、网页客户端与后台 | 使用 [Logo.svg](../../代码/项目代码/项目代码/Web/Public/Logo.svg) 作为站点图标、品牌标志及默认头像。用户头像仍优先显示。 | Web 与 iOS 的矢量文件逐字节一致。 |
| iOS | [资源目录](../../代码/项目代码/项目代码/iOS/JobsIM/Resource/Assets.xcassets/)内的 `Logo.imageset` 与 `AppIcon.appiconset` 使用同款标志。[头像](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAvatarView/IMAvatarView.swift)回退底色改为白色。 | actool 资源编译和 Swift 解析通过。 |
| Android | [品牌图标](../../代码/项目代码/项目代码/Android/app/src/main/res/drawable/jobsim_logo.xml)和[默认头像](../../代码/项目代码/项目代码/Android/app/src/main/res/drawable/jobsim_default_avatar.xml)沿用原资源名。 | aapt2 资源编译与链接通过。 |
| HarmonyOS | [应用](../../代码/项目代码/项目代码/HarmonyOS/AppScope/resources/base/media/app_icon.png)与[入口模块](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/resources/base/media/app_icon.png)保留原 200 像素尺寸及同名资源。 | restool 编译通过。与旧资源对照，重复和尺寸警告仍在。 |
| 项目与部署 | [项目图标](../../icon.png)、[部署二维码中心图](../../部署/公共组件/地址二维码/Logo.png)和[网关入口码](../../代码/项目代码/后端/Go/website_entry_qr.go)同步使用同一标志。 | Go 的 `TestWebsiteEntryQR` 通过。6 组部署 PNG、3 个入口 SVG 转 PNG 后在 macOS 解码，地址均正确。 |

标志随各端资源发布，沿用原头像回退条件及权限，未新增偏好或存储。移动端整包构建、真机安装与相机扫码待核。

#### <span id="jobs-toc-heading-51" data-jobs-toc="v2">官网入口与先前验证</span><!-- jobs-toc:heading-end -->

以下验收记录限于各自标注的构建版本。

| 入口 | 行为、默认值与生命周期 | 源码与构建 |
| --- | --- | --- |
| 官网「自己部署」→ `/website/#databases` | 按 Web／H5、iOS、Android、HarmonyOS、命令行和服务端列出[数据库及版本依据](../../代码/项目官网/README.md#databases)，区分系统版本、内嵌引擎、访问库及库结构。随官网构建发布，沿用主题和语言偏好，无新增存储和数据库连接。无脚本时展示中文。 | [正文](../../代码/项目官网/index.html#databases) · [翻译](../../代码/项目官网/translations.js) · [样式](../../代码/项目官网/style.css) · [回归](../../测试/前端/Web/browser.cjs/website-databases.cjs)。2026-12-13 核对源码、依赖锁及 Android 四架构引擎标识。Vite 8.3.8 隔离生产构建与源码逐字节比对通过。HTTPS Chrome 验证十语、320／390／768／1440 像素、深浅主题、直达入口、无脚本正文及既有图表。未测真机，未更新运行实例。 |
| `/website/` 首屏 | 首张为「让沟通回归最原始的纯粹」。三组横排标题与说明每 6.5 秒循环切换。桌面文案横排，二维码固定在 Banner 右下角。窄屏二维码排到文案下方并靠右。文案区可用鼠标或触屏左右拖拽。松手时有非零横向主导位移便切换一张，点击、纵向滚动、取消及回到起点保留当前页。拖拽时暂停，结束后重计完整间隔。离屏、页面不可见及键盘操作时暂停，减少动态效果模式由用户手动切换。 | 隔离 HTTPS Chrome 核对 320 至 1440 像素七档宽度。1440 像素简体中文标题和说明均为两行，二维码显示前后无横向溢出。[首页](../../代码/项目官网/index.html) · [轮播与偏好](../../代码/项目官网/website.js) |
| 官网右上主题与语言 | 首次访问默认深色，另可选浅色、跟随系统或液态玻璃。语言默认匹配浏览器偏好，未匹配时使用简体中文，亦可手动选十种语言。选择写入本站浏览器存储，刷新恢复。两项控件对齐页头右侧安全边距，部署入口留在 Banner。 | [官网翻译](../../代码/项目官网/translations.js) · [官网样式](../../代码/项目官网/style.css)。2026-12-11 用隔离 HTTPS Chrome 在 1440、393、320 像素检查页头仅有两项控件、同排靠右和键盘焦点；主题和语言刷新恢复，Banner 三条链接及桌面二维码预览可用。 |
| 官网「版本与功能」 | 三个版本名称右上角带小角标。基础版为金字火焰 `HOT`，标准版与进阶版为白底蓝字「规划中...」，随官网语言更新。窄屏上标题与能力列表分两行展示。 | Vite 生产构建通过。Chrome 已核对十种语言、320 至 1440 像素四档宽度和深浅主题。[首页](../../代码/项目官网/index.html) · [官网样式](../../代码/项目官网/style.css) |
| `/website/#deployment` | 「后端部署流程一览」可切换六种后端操作系统，默认 MacOS。下拉框随选中名称调整宽度，箭头内缩。图表上方右侧的「查看部署 README」指向当前系统的部署 README 的 `deployment-flow` 小节。图表进入视窗时按需加载，切换主题或语言时保留选中的系统。每次 Web 构建读取系统 README 的 Mermaid 源码，图表标签随官网语言更新。 | Chrome 已核对 MacOS 初始地址、六个系统的链接及窄屏与桌面的位置。[部署文档索引](../../部署/README.md#systems) · [构建与打包](../../代码/项目代码/项目代码/Web/vite.config.ts) · [共用缩放视图](../../代码/项目官网/diagram-viewport.js) |
| `/website/#architecture` | 默认模块拓扑，可选消息发送与恢复、转发引用生命周期和 [JobsMobileDB 跨端架构](../../README.md#jobs-mobile-db-architecture)。选择框靠左，「查看 README 原图」与部署区链接右对齐，换行后仍靠右。从数据库介绍或 `/website/#jobs-mobile-db-architecture` 直达并在刷新时选中该图，原图链接指向根 README 同名锚点。在菜单中选择 JobsMobileDB 时同步更新地址，切换到其他图时返回通用架构锚点及 `#flows` 原图链接，无新增存储。进入视窗按需加载，换图时恢复全图。架构与部署图独立缩放，操作说明仅供辅助技术朗读。两种主题用绿、琥珀、蓝分别表示步骤、判断和存储。通过滚轮、中键上下拖动、双指捏合或键盘缩放，放大后可在图内平移。 | 2026-12-18 [离线回归](../../测试/前端/项目官网/README.md#verified)核对十张图、JobsMobileDB 直达、刷新、十语节点与连线、键盘缩放和复位。本机 HTTPS 生产构建核对切图、原图、加载失败重试及无观察器回退。2026-12-13 隔离构建的 Chrome 已核对四种宽度（320、390、768、1440 像素）与十种语言的对齐和原图地址，[页面](../../代码/项目官网/index.html)与[浏览器测试](../../测试/前端/Web/browser.cjs/website-diagrams.cjs)已同步，未重新发布。此前 Chrome 已核对深浅主题下 18 个图表状态及键盘、滚轮、中键、拖动平移和双指捏合。[根 README 模块与核心流程](../../README.md#flows) · [官网图表](../../代码/项目官网/website.js) |
| 官网 Banner 动态入口二维码 | 网关以当前部署生效的 HTTPS 来源生成官网、后台、用户端专属二维码。码中央使用 JobsIM 标志，名称在下方。三条地址及三张码均验证成功才整组显示。悬停或键盘聚焦时仅当前码[放大 8%](../测试/前端/项目官网/二维码悬停.png)，移开恢复原尺寸。按 Esc 关闭大图预览。隔离 Chrome 已验证三张码分别放大和复原，文字和相邻码均未移动。轮播或切到后台时保持三张已验证的图片。回到可见状态时复检，地址失效时隐藏整组及预览。 | Chrome 隔离 HTTPS 验证桌面、窄屏、模拟公网域名、局域网回退、缺失和加载失败。既有检测核对品牌图和三个放大预览。本轮用隔离 HTTPS Chrome 核对七档宽度、切换可见状态无闪烁以及收到 410 后收起。[官网入口](../../代码/项目官网/index.html) · [网关二维码](../../代码/项目代码/后端/Go/website_entry_qr.go) |
| 官网「联系我们」｜后台「官网咨询」 | HTTPS 官网右下角默认显示蓝底白色耳麦圆形按钮。悬停时右缘固定，耳麦向左滑并露出右侧本地化文案。键盘聚焦也展开，触屏可直接点圆形，减少动态效果时即时切换。展开只由当前指针或焦点驱动，无持久化。耳麦与文字共用同一个 JobsIMKits 咨询面板，面板标题显示 JobsIM 标志。访客可提交文字、文件或两者并接收回复。点击或聚焦面板外、按 Esc 可收起，重开恢复未发送草稿。刷新清除草稿并通过访客 Cookie 恢复已发送记录。后台独立列出访客咨询，管理员可以读取、回复及翻页。列表和当前会话分别有「刷新」，桌面回复区靠近面板底边，消息区可独立滚动，窄屏可滚动操作回复。咨询 Cookie 按实例和浏览器隔离。访客与管理员每条最多提交 9 个附件，同一来源累计 1 GB，含暂存和待清理文件。访客按首块上传时的网关来源计入额度。最后一方成功发送后满 7 天自动清理会话、记录与附件，读取和下载到期即失效。回复使用现有管理员认证，提交重试沿用同一请求 ID。 | [官网回归](../../测试/前端/项目官网/browser.mjs)与隔离构建通过。合成接口下的浏览器在 1440、390、320 像素验证同款耳麦、键盘及模拟触摸打开与退出，未重测真实收发。2026-12-11，Vite 成品通过隔离 HTTPS Chrome 9 项交互检查，覆盖圆形起始、动效中间帧、移开收起、图标和文字打开同一小窗、键盘、英文名称、触屏和减少动态效果。[按钮样式](../../代码/项目官网/style.css) · [官网适配](../../代码/项目官网/website.js) · [Control 接口](../../代码/项目代码/后端/Go/website_contact.go) · [后台收件箱](../../代码/项目代码/项目代码/Web/Src/AdminWebsiteContact.tsx)。Chrome 使用九个实际后端角色、TLS 网关与两套独立的 PostgreSQL 19.0 集群，在 390 像素打开官网咨询、在 1440 像素完成真实调试管理员登录、后台收件和回复。隔离 HTTPS Chrome 与 PostgreSQL 核对深浅主题对比度、触屏和键盘收起、关闭时在途消息只提交一次、草稿及已发历史恢复。Go 隔离回归核对普通账户拒绝、密文存储、写入重试及恢复代际。2026-12-11 隔离 PostgreSQL 和真实 HTTPS 回归通过 9／10 个文件边界、同来源跨 Cookie 配额、切换网络后按上传来源计入、续传、加密、下载授权、到期拒绝访问、后台级联删除与释放配额。Chrome 通过生产构建的本地 HTTPS 访客夹具及后台收件夹具，覆盖桌面、320／360 像素、文件独立发送、同请求重试、过期重开保留草稿及实际下载。2026-12-11 生产构建的隔离 HTTPS Chrome 核对两处简中「刷新」及英文 Refresh、请求范围、长历史滚动和 360 像素附件发送。1440 × 900 下回复框高 126 像素、回复区底边距离面板底边 1 像素。现有正式实例和公网隧道待验。 |
| 官网正文与长页导航 | 正文含四项特色，第四项介绍 JobsIMKits 和宿主按业务限制使用时长的能力。三个版本以缩进列表逐项列出能力。页首、页尾链接固定在右上角页头下方。可跳转的方向各显示一个白色描边圆形按钮，内侧仅为箭头，读屏名称跟随语言。页面无可滚动区时隐藏。页头、内容或视口大小变化后重算。 | Chrome 核对 320 至 1920 像素七档宽度下的锚点状态和键盘跳转。原临时公网官网仍在线时，另用 1440 × 900 与 390 × 844 视口核对页首、页中和页尾以及往返跳转。圆形箭头在这两档成品视口上验证了浅色／深色、简中／英文、白描边及键盘焦点转移。[首页正文](../../代码/项目官网/index.html) · [页首页尾导航](../../代码/项目官网/page-jump.js) · [官网说明](../../代码/项目官网/README.md) |

2026-12-08 通过 TypeScript 与 Vite 发布构建，以及隔离 Go HTTPS 网关访问。Chrome 验证 1440、390、320 像素布局、首屏自动与手动切换、主题与语言刷新恢复、系统减少动态效果、六个系统的图表及十种图表语言。当前运行实例尚未重新部署。

2026-12-10 的生产构建及 Chrome 通过桌面、820／320 像素宽度及十种语言的内容同步检查。核对了版本列表、通信和 JobsIMKits 链接，并验证跳页入口在长页显示、短页隐藏。JobsIMKits 的 GitHub README 地址当前返回 404，组件目录仍在本地。现有运行实例尚未重新发布。

2026-12-11 的 Vite 生产构建和隔离 HTTPS Chrome 已验证鼠标及触屏横向移动 1 个 CSS 像素即可前后切换。点击、同距离垂直移动与取消手势保留当前文案。

2026-12-10 使用 Vite 发布构建与隔离 HTTPS Chrome，验证 1460 与 320 像素布局、右侧菜单位置、下拉最长选项、六个部署图和三个架构图。两处图表经真实滚轮、中键拖动、键盘及模拟器的双指触控校验，缩放相互独立。确认深色与英文切换刷新图表。31 处部署 README 的 Logo 源路径和 72 × 72 像素尺寸已核对。现有运行实例尚未重新发布。

### <span id="communication-faq-assets">官网通信协议与 Web 常见问题</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为及状态 | 源码与验证 |
| --- | --- | --- |
| 官网 `/website/#communication` 和 `/website/#faq` | 无需登录，从项目特色进入协议说明，再打开 FAQ。列出 HTTPS、WSS、NATS JetStream 的分工、弱网收益及 SIP 的适用场景。术语标题链接到词条或技术文档，FAQ 标题的三个字母分别着色。问答默认折叠，展开状态仅存在于当前页面。官网随 Web 生产构建和实例发布。 | [官网首页](../../代码/项目官网/index.html) · [样式](../../代码/项目官网/style.css)。2026-12-02 通过 TypeScript／Vite 生产构建。隔离 Go 网关确认 HTTPS 返回的 HTML、样式和首图与构建产物逐字节一致，明文官网请求返回 404。Chrome 实测 1440、390、320 像素宽度、锚点跳转、问答键盘／触控展开和实例菜单。 |
| Web「设置 → 连接与帮助 → 常见问题」 | 十种现有 Web 语言显示入口，在新标签页打开当前实例的公开 FAQ。保留当前聊天标签页，页面不保存 FAQ 偏好。原生客户端与 CLI 通过官网地址或仓库导航阅读。 | [Web 设置](../../代码/项目代码/项目代码/Web/Src/App.tsx) · [入口翻译](../../代码/项目代码/项目代码/Web/Src/i18n.ts) · [仓库 FAQ](../../FAQ.md)。Chrome 使用隔离认证夹具从设置用键盘打开新标签页，验证同源 FAQ 和标签页隔离。 |

本轮验证范围为 Web 成品和隔离 HTTPS 路由。运行中的实例尚未重新部署，弱网故障注入以原专项为准。[现行需求](../../需求/IM需求明细表.md/IM需求明细表.md#project-web-and-deployment)

### <span id="retired-product-demo-assets">演示入口退役</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

Web、Android、HarmonyOS 撤下产品演示入口及本地伪造数据。iOS 撤下专用演示开关、自动填充和浮标，应用构建排除旧演示主机描述。本机旧配置恢复到先前验证过的真实连接，测试夹具与真实账号隔离。MacOS 部署与反部署入口撤下原生演示动作，后端移除专用控制器。正式登录后的本机缓存和恢复逻辑沿用真实实例记录。[数据来源需求](../../需求/IM需求明细表.md/IM需求明细表.md#data-source-contract)

iOS 首次认证和旧连接迁移通过隔离模拟器界面测试与单元测试。Release 模拟器包和已签名设备包均已检查旧演示主机文件，Release 可执行文件已检查旧演示入口与样例种子。


本轮 Android Debug 与测试 APK、55 项 JVM 测试和 Android 模拟器登录／数据库隔离通过。鸿蒙应用 HAP 和测试 HAP 已构建，设备运行待验。Web 生产构建及桌面 8 项、H5 52 项、音频 19 项浏览器验证通过。Go 外置回归、后端及运维产物编译通过。Flutter 宿主包静态分析只有现有 Material 导入的弃用提示。MacOS 两条旧演示动作均拒绝且保持测试实例目录未创建。

### <span id="ios-profile-signature-video-upload-assets">iOS 档案、头像上传与切换账号</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[本轮需求](../../需求/IM需求明细表.md/IM需求明细表.md#ios-profile-signature-video-upload)

| 入口 | 行为与状态 | 本轮验证 |
| --- | --- | --- |
| 我的档案 | 签名失焦提交变更。只更新签名时不重新装载根界面，防止旧响应中断已开始的新编辑。账号边界、失败草稿和其他字段离页提交沿既有规则。[档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift) | 失焦后留在当前页并重启的 UI 回归已编译。 |
| 个人中心与联系人本人行 | 相册视频准备时显示不定进度，实际传送后用户名称旁以中空圆环显示字节进度，向上箭头循环，操作结束收起。已确认照片、GIF 或视频封面写入对应实例、账号与凭据家族的现有本机缓存。本人行刷新后优先读缓存，缺少头像继续使用首字符。[个人中心](../../代码/项目代码/前端/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift) · [头像缓存](../../代码/项目代码/前端/iOS/JobsIM/Services/IMAvatarLoader/IMAvatarLoader.swift) | iOS App 与测试目标已编译。隔离 iPhone 17e 模拟器对慢速 TLS 接收端传 12,848,077 字节，记录 20 个真实进度样本至 100%。Go 解码器验收视频和缩略图格式。真实相册上传与本机联系人连贯交互待验。 |
| 切换账号 | 账号行从右往左跟随拖动。非当前行达到阈值后显示该账号头像和「是否删除 XXX？」，确认只移除本机条目，取消保留。当前行达到阈值后共用退出确认。已保存账号切换经验证或续期后发布目标。网络或目标凭据失败时保留有效来源账号。[账号窗体](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMPersonalCenterVC/IMAccountSwitchSheetVC.swift) · [会话切换](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMAccountUIService/IMAccountUIService.swift) | 历史 iOS 27.0 模拟器真实双账号记录覆盖双向切换、撤销目标时保持来源、右滑复位及非当前账号移除。当前行和认证返回的验证见下方四端记录。 |
| 登录、注册与找回密码 | 有效会话从个人中心添加账号时，仅登录卡片主操作下方显示带图标的「返回应用」。注册和找回密码可导航回登录。首次登录和退出后的认证页不显示返回应用。连接提示按实际地址、实例和证书指纹更新，表单只消费本次认证操作的反馈。[认证页面](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift) · [实例状态](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift) | 当前版本验证见 2026-12-12 记录。 |
| 从相册添加好友 | 独立联系人码七天且隐藏倒计时。收文件码、名片附码仍为五分钟。旧码仍按签发时的有效期判断；提示重新生成。保留账号、签名、用途、关系和实例校验。 | 隔离 PostgreSQL 不同账号解析和提交好友申请、受限关系、过期旧码及名片回归通过；Go 全量 61 份外置回归通过。Android APK、测试 APK 与 55 项 JVM 测试通过。iOS 相册扫码实机待验。 |

最新 iOS Debug 模拟器 App 已验签、安装并成功启动。头像视频封面读取另以 Swift 实测两种包格式及截断包。已编译的原生 UI 和账号 XCTest 在隔离 iOS 27.2 模拟器上未能与系统测试运行器建立通信，执行尚未开始。

### <span id="ios-chat-source-layout">iOS 聊天组件源码目录</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

聊天入口仍在 `IMChatVC`。输入、录音、名片、撤回和转发等配套类型归到 `IMChatVC/View/类型名/类型名.swift`。Xcode 同步组按磁盘目录发现源码。语音波形来自 JobsVoicePlayback 的共享组件，聊天页和消息气泡使用这一实现。清理聊天波形、旧演示页、旧演示服务及 UIButton 工厂的四个空目录。[聊天源码入口](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/README.md)

iOS 模拟器 Debug 构建通过。arm64 和 x86_64 的 App 编译清单均包含迁移后的 12 个 Swift 文件。迁移时逐个校验源码 SHA-256。复扫自维护源码和工作区后，无空目录。

自维护 App、本地 Pods 和原生测试的导入区按系统、第三方及 Jobs 模块整理，共修改 195 个 Swift 文件。导入属性和条件分支按原定义保留。Swift 语法解析与整理后的 arm64 模拟器 Debug 构建通过。

### <span id="ios-voice-composer-and-contacts-20261212">2026-12-12 iOS 语音时长、聊天输入与联系人</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 源码行为与生命周期 |
| --- | --- |
| 聊天 → 语音气泡 | 新录制语音使用结束录音时取得的时长，首次显示即提供总时长。历史语音优先从本机缓存读取，在线时只为可见且仍获权的普通语音补取。离开页面、进入后台或切换身份时取消展示任务。已经开始的传输可能在后台完成，取消后清理临时文件。冷缓存且离线时继续显示占位。[聊天](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [消息气泡](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift) |
| 聊天 → 文字输入 | 默认表情与加号同排，有有效文本时加号切换为发送。保留原有账号及会话草稿存储。输入、选字和录音结束重新计算按钮状态。允许在当前草稿里编辑表情，发送与附件继续核对会话权限。[聊天输入](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) |
| 联系人 → 新的朋友／群聊／星标朋友 | 默认按当前账号数据设置数量和样式。接受与拒绝都清除对应待处理项。总数清零后图标暗淡，近期记录仍可查看。群聊和星标朋友按实际列表亮灭。在线联系人读取当前账号的获权目录，离线使用按账号隔离的同步投影。接受后返回列表可见好友，切换账号不会应用旧账号的响应。[联系人](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) · [申请处理](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift) · [会话](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift) |

Xcode 27.2 的 iPhone 17e 模拟器通过 6 项原生单测和 4 项界面测试，覆盖首次播放前的时长、拖拽取消录音、多行文字发送及表情与发送并存。最终构建再次通过 6 项单测以及含发送按钮 88pt 宽度校验的输入栏测试。隔离目录数据检验覆盖本地投影尚未更新、切换账号后旧响应、删除边界和目录失败回退。最终模拟器调试实现 SHA-256 前 16 位为 `6b2c6b00475ee4f5`。真实 HTTPS 申请界面测试已增加返回联系人名单的断言，待取得隔离账号和媒体夹具后运行。用户的三个账号及 iPhone 拼音选字待真机验证。

### <span id="ios-chat-panel-lifecycle-20261212">2026-12-12 iOS 聊天面板、消息可视区与语音发送</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认值、持久化及生命周期 |
| --- | --- |
| 聊天 → 加号 | 页面进入时创建并预布局工具面板和按钮，默认收在可视区下方。本页复用面板实例，页面退出时释放。展开状态随页面生命周期结束，草稿继续按账号和会话保存。[输入栏](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [面板](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatComposerPanels/IMChatComposerPanels.swift) |
| 聊天 → 展开／收起面板，滚动消息 | 列表可视区随输入栏调整。最新位置保留末条消息可见，阅读历史时保留已有位置。无提示时列表接在导航栏底边，有实际提示时列表从提示下方开始。[聊天页布局](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) |
| 聊天 → 按住说话 → 松手 | 有效录音沿会话当前授权进入附件上传和持久化发送。已写入发送队列的任务继续由原始客户端消息 ID 对账。取消录音清理暂存文件。[录音手势](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/View/IMChatRecordingHold/IMChatRecordingHold.swift) · [发送入口](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) |

[现行需求 3.3.9](../../需求/IM需求明细表.md/IM需求明细表.md#ios-chat-composer-panels-20261127) · [iOS 界面验收](../../测试/前端/iOS/UI/IMUITests.swift)

在 iPhone 17e（iOS 27.2）完成 7 项定向回归，0 失败、0 跳过。`PanelAndHeader.xcresult` 的 3 项覆盖面板首次打开、反复收放、输入栏和消息区同步位移、工具点按、明暗主题下日期标签可见及多行发送。`VoiceAndHttps.xcresult` 的 4 项覆盖按住录音松手发出、上滑取消、发送准入恢复及原单核对，以及独立真实 HTTPS 上的 M4A 上传、绑定、下载和播放。实体 iPhone 待复验。[界面用例](../../测试/前端/iOS/UI/IMUITests.swift) · [语音传输用例](../../测试/前端/iOS/IMMediaTests.swift) · [发送准入用例](../../测试/前端/iOS/IMSendAdmissionTests.swift)

### <span id="ios-contact-inbox-and-chat-media-20261212">2026-12-12 iOS 联系人计数、建群、星标与聊天媒体</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 行为、默认值、持久化及生命周期 | 本轮验证 |
| --- | --- | --- |
| 联系人 → 新的朋友／底部 Tab | 按当前账号待处理的不同发起人计数。同一人的申请仍可逐条查看和处理。接受或拒绝后更新角标，待办归零时隐藏 Tab 角标并淡化入口。近期已接受的记录仍可查看。[申请收件](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestsVC/IMContactRequestsVC.swift) · [底部导航](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift) | 模拟器单测覆盖同人多条、部分处理、归零与保留原条目。隔离真实 HTTPS 上，两名发起者的三条申请均可独立读取，拒绝及接受后按服务端结果更新。 |
| 好友长按 → 建群 | 多选页使用联系人首页的获权目录。本人默认选中且不可取消，菜单来源好友可取消。达到两位其他好友后可提交，已完成进入新群。空态使用表格现有机制。服务端按原请求核对，群主自动加入，受邀者继续遵守各自的入群确认设置，群聊数按实际成员资格统计。[多选页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMCreateGroupContactsVC/IMCreateGroupContactsVC.swift) · [建群服务](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMCreateGroupService/IMCreateGroupService.swift) · [成员资格](../../代码/项目代码/后端/Go/conversation.go) | 模拟器通过本人锁定选中、两位好友的选择、空态、成功进群和入口计数。独立 HTTPS 三个账号从各自的群聊接口查询到同一个三人群，群聊数均由 0 增至 1，同一个建群请求的重试返回原群。 |
| 好友长按 → 设为星标朋友 | 星标好友默认显示在本人上方的主列表分区，点标题展开或收起。普通 A～Z 分组排除星标，取消星标时归回普通分组。星标沿用当前账号的本机持久化，展开状态随联系人页存续。[联系人页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) · [本机星标](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactLocalStars/IMContactLocalStars.swift) | 模拟器验证单条显示、顺序、折叠及展开留在原页，取消星标归位。上述联系人 3 项合跑结果为 `ContactsRegression.xcresult`。[用例](../../测试/前端/iOS/UI/IMUITests.swift) |
| 聊天 → 加号 → 位置 | 请求一次系统定位，用户确认后发送地图链接，保持原草稿。缺少当前会话准入时回源核验，按原消息 ID 提交和核对，已失权时停止发送。[聊天入口](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) | `LocationHTTPS.xcresult` 在模拟器以两个隔离真实账号验证回源准入，服务端确认收件方只收到对应原消息，失权后没有提交。实体设备的定位授权和坐标采集待验。[发送准入测试](../../测试/前端/iOS/IMSendAdmissionTests.swift) |
| 聊天 → 相册／相册视频 | 选择后在消息区显示首帧。上传圆圈以白色弧显示已收讫部分、灰色弧显示剩余部分，中央显示百分比，可点按暂停或继续。每片至多 2 MiB，按服务端确认的字节位置续传，校验权限、格式和存储。暂存按实例、账号和会话隔离。重试耗尽或重启后的未完成项保留首帧，左下角显示红底白色感叹号。上传提交确认后沿原消息 ID 发送，送达后为可播放视频。[iOS 上传](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMChatVideoUploads/IMChatVideoUploads.swift) · [Go 分片入口](../../代码/项目代码/后端/Go/media_video_upload.go) | `AlbumVideoControls.xcresult` 的 2 项覆盖 72 MiB 本地相册暂存，以及上传进度、暂停、中断红标和控件复用。独立 HTTPS 的 Go 回归通过 66 MiB、75 秒视频的断点续传、原会话绑定、首帧权限、范围读取和原件校验。模拟器 `NativeVideoHTTPSMime.xcresult` 通过 65 MiB 的 Swift 生产上传流程，暂停后服务器保留偏移，继续后收件人只收到同一客户端 ID 的视频，首帧和原件字节一致且 AVFoundation 可读取视频轨。另验证中断后重开仍有首帧和红标状态，暂存原件已清理。高级对象回执、个人导出及跨实例迁移仍按各自的 64 MiB 边界。实体设备的相册操作及公网弱网待验。[媒体测试](../../测试/前端/iOS/IMMediaTests.swift) |

[联系人需求](../../需求/IM需求明细表.md/IM需求明细表.md#ios-contact-actions-and-groups) · [iOS 聊天媒体需求](../../需求/IM需求明细表.md/IM需求明细表.md#ios-chat-composer-panels-20261127)

### <span id="jobsim-mobile-daily-parity-20261212">2026-12-12 移动端反馈与跨端核对</span>

当日产品反馈来自两条 JobsIM 主对话，另核对续接副本并去重。Swift 的网络依赖、通知封装、导入排版、文件组织和 Xcode 警告按各语言和工程规范处理。共用产品行为以实际移动客户端及宿主能力验收。

| 当日反馈 | 验收范围 |
| --- | --- |
| 11:38–11:45 账号和联系人 | 添加账号时仅登录卡有图文「返回应用」。账号切换后刷新收件，两条不同目标不能漏。重复好友申请允许，错误当前语言且具体。联系人搜索入口和占位文字随主题。给本人发消息及多行键盘可用。连接失败提示整条可点重试。 |
| 12:35–12:39、17:45 输入与角标 | 语音气泡播放前显时长，表情与文字能发。输入后加号变发送且保留表情。好友申请最后一条处理后回联系人，三类入口图标按实际数据亮灭。底部消息 Tab 未读总数与会话内角标独立，长按 Tab 清除外层提示。只读草稿提示不反复弹出。头像上传有继续和取消操作。 |
| 20:01 聊天布局和语音 | 进入即预备工具面板，输入栏与消息可视区一起调整。空闲导航标题下无占位，长按录音松手发送，取消手势不提交。 |
| 20:18 联系人和媒体 | 好友申请按不同发起人计角标且逐条处理。建群可选择已获权联系人、完成就进群，星标留在主列表本人上方并可收起。获定位后确认发送。相册视频先显首帧，分片续传、单笔失败保留缩略图。 |
| 21:15–21:28 实机回报 | 刚建群立即可发、群目录和数量通过已获权当前投影更新。顶部移除独立提及按钮，输入 @ 保留候选。位置实时出泡、红色原单重发，上传后持续显示视频首帧。撤回计时在确认按钮内。头像拉到轮播上限后继续下拉无额外位移，联系人导航搜索出现时完整标题左移、收起复位。 |

| 实际入口 | 本轮源码和回归 |
| --- | --- |
| iOS 独立客户端 | 当前页接入本地提交和已获权回执，照片视频封面随原 ID 交接；群目录、导航标题避让、头像限位和撤回按钮更新。独立 HTTPS 已跑新群、实时位置与原单重试、65 MiB 视频首帧。iOS 模拟器定向 6 项通过，视频封面另 2 项通过。实体 iPhone 待验。[iOS 聊天](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [联系人](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) |
| Android 独立客户端 | 当前账号通过独立群目录读取有效成员资格，建群回执立即更新计数。待办角标按发起人去重，申请逐条处理。联系人长按星标按账号保存，默认展开在本人上方，普通字母索引排除星标。群内 @ 候选保留在输入栏。表情按钮独立保留，空白时显示的加号随有效草稿变为同位的发送按钮。工具行提前测量，展开时输入栏与时间线一起移动，群聊文件入口依照当前发送及媒体权限提供。语音消息在播放之前就会显示总时长。发送端沿用已录制时长，接收端只在当前已获权的聊天读取静态音频元数据，两者按账号、会话和附件共用内存缓存。位置确认即进入本地待发，失败按原编号重发。撤回的倒计时在确认按钮内部。相册视频按 2 MiB 上送，暂停后按服务器确认偏移继续，退出中断后保留首帧与红标。API 36 模拟器经独立 HTTPS 验证 66 MiB、75 秒相册视频的暂停、续传、原编号送达、收件人读首帧及中断恢复。同一隔离环境用 3 秒 AAC 验证接收方播放前读到时长、缓存复用与无权账号拒绝。API 36 原生界面验证长按设星标、本人上方单行显示、折叠、展开、账号隔离与取消。另通过 Android 群聊工具面板的收起、展开、时间线可视区联动和系统文件选取入口测试。Debug、仪器 APK 和 55 项 JVM 测试已通过。实体机相册和定位待验。[联系人](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ManagementScreens.kt) · [语音时长](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatVoiceDurations.kt) · [聊天](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatModel.kt) · [相册](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatAlbumVideoUploads.kt) · [视频原生回归](../../测试/前端/Android/Instrumentation/NativeChatAlbumHttpsTest.kt) · [星标原生回归](../../测试/前端/Android/Instrumentation/NativeContactStarsTest.kt) |
| HarmonyOS 独立客户端 | 群目录从当前权限读取，好友待办按申请人计数，星标以本机账号为范围内联折叠。位置确认后先显示本机出站气泡，撤回时限在按钮内。已有头像轮播在展开态只接收上收手势。工具面板预建，输入与时间线同步；语音通过获权元数据提前显示时长。视频分片沿同一上传编号重续，成功与中断保留获权首帧。DevEco 最终 HAP 构建及宿主 54 项通过，同步回归另 37 项通过。未连接 HDC 设备，实际定位、选片和手势待验。[HarmonyOS 源码](../../代码/项目代码/项目代码/HarmonyOS/README.md) |
| Web／H5 | 浏览器共用 React／TypeScript 入口。联系人群目录、去重角标、内联星标和位置原单进入现有页面。移动视口新增头像历史，下拉展开、再次下拉停在同一位置，每次打开走本人媒体权限。工具面板随消息区分配高度，输入框有内容时保留表情并用发送换下加号。长按录音松手发送，浏览器播放前读取语音总时长。Chromium 移动测试 78 项通过，覆盖 65 MiB 相册视频续传、首帧、刷新中断和移动触摸录音；独立音频回归另 19 项通过。真机 Safari 及现有部署待验。[Web 源码](../../代码/项目代码/项目代码/Web/README.md) |
| Flutter 宿主包 | 选图后预览，附文与图片一次发送。发送期间立即显示本人气泡，失败在气泡右下角提供同 ID 的重试。返回历史时合并同一消息，旧会话回调不跨作用域。隔离 Flutter Widget 2 项通过。完整的账号、联系人、个人中心与系统相册权限由各宿主提供。[Flutter 组件](../../JobsIMKits/Flutter/JobsIMHostChat/README.md) |
| JavaScript 宿主包 | 文本和附件先显示本人气泡，失败在原气泡内保留红色「重新发送」，重发保留原消息及附件编号和分片进度。正式历史按消息 ID 或本人原请求 ID 合并。官网访客只在本人发送过的记录上收到原请求 ID。Chromium 宿主专项和隔离 PostgreSQL HTTPS 校验通过。[宿主入口](../../JobsIMKits/README.md) |
| RN／Vue | 本仓没有独立 RN 或 Vue 客户端。两者的基座头像组件已核对，展开后使用固定轮播高度，滑动状态由各基座宿主管理。 |

### <span id="mobile-account-return-contact-assets">2026-12-11 移动端账号、个人中心及联系人快捷入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

首次登录默认为认证页，认证返回入口不持久化。添加账号由用户主动开始，返回沿同一会话回到原个人中心，认证成功才交接新会话。滑删确认前没有持久化修改。确认退出使用当前设备原有凭据撤销与本机清理，普通移除只影响已有本机切换条目。账号缓存与同步游标继续按身份隔离。详见[账号需求](../../需求/IM需求明细表.md/IM需求明细表.md#mobile-account-removal-and-return)及[联系人需求](../../需求/IM需求明细表.md/IM需求明细表.md#contact-entry-icon-data-state)。

| 端与入口 | 当前源码与差异 | 本轮验证 |
| --- | --- | --- |
| Web 窄屏 → 个人中心 → 切换账号 | 单浏览器会话。当前账号行左滑共用退出确认。认证三模式返回原个人中心，后台同步提示留在应用内。个人中心面板可滚动，指示条隐藏。[页面](../../代码/项目代码/项目代码/Web/Src/App.tsx) · [样式](../../代码/项目代码/项目代码/Web/Src/styles.css) | TypeScript 与 Vite 构建通过。移动视口浏览器夹具通过 54 项，桌面浏览器夹具通过 15 项。真实 HTTPS 账号和实体手机待验。 |
| iOS → 个人中心 → 切换账号；联系人 | 单／多账号共用底部弹层。认证三模式从原会话上打开。个人中心列表可滚动且不显示竖条。联系人三入口各自按数量实时使用中性色线框或蓝／紫／琥珀实心。「新的朋友」按待处理数切换样式，清零后仍可查看最近已添加。[个人中心](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift) · [认证卡](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift) · [联系人页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift) | iOS 27.0 模拟器对独立 Go HTTPS 服务通过真实双账号回归，覆盖三模式原路返回、新账号交接、切换、取消删除和单／多账号退出确认。两项账号状态测试和演示直接退出通过。十种语言资源语法、六个系统图标名称及浅／深配色对比度已核对。联系人三种数据状态的上屏和实体 iPhone 交互待验。 |
| Android → 设置／个人中心 → 切换账号 | 本机凭据按账号隔离，保留来源会话及设置入口。个人中心的 Compose 列表本身不显示滚动条。[界面](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/MainActivity.kt) · [会话](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatModel.kt) | Debug 应用和仪器测试 APK 构建通过，55 项 JVM 测试通过。未连接设备，账号流程仪器测试待运行。 |
| 鸿蒙 → 设置／个人中心 → 切换账号 | 本机按实例保存切换条目，凭据继续由安全存储持有。设置页滚动容器隐藏指示条。[ArkUI](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/pages/Index.ets) · [认证协调器](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/Data/AuthCoordinator.ets) | 原生 HAP 构建通过，主机认证规则 48 项通过。HDC 无设备，界面交互待验证。 |

iOS 的注册表单布局用例通过品牌及返回入口断言，模拟器在注册用户名按 Next 后未发现软键盘，转焦与键盘避让用例仍待验。联系人三项顶部快捷入口目前由 iOS 提供。

### <span id="contact-request-and-chat-20261212">2026-12-12 好友申请、添加账号与聊天</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 行为、默认值、持久化及生命周期 | 验证范围 |
| --- | --- | --- |
| 添加朋友 → 好友申请／联系人 → 新的朋友 | 上一条已确认提交后可主动发新申请。服务端按每次意图分配申请，原提交失响应时按同 ID 续查或重试。保留频控及拉黑约束。拒绝只结束选中的申请，接受建立好友并结束其余待处理申请。收件和计数切换账号后按当前凭据刷新。反馈随所选语言。[服务端](../../代码/项目代码/后端/Go/directory.go) · [iOS 申请页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestComposerVC/IMContactRequestComposerVC.swift) · [Android 状态](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatModel.kt) · [鸿蒙页面](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/pages/Index.ets) · [Web 页面](../../代码/项目代码/项目代码/Web/Src/App.tsx) | 隔离 PostgreSQL 19 六项回归通过，覆盖同一收件人并列申请、两名收件人隔离、重放、单条拒绝及接受收口。Web 移动视口模拟网络回归通过。未在用户的现有实例和账号上执行。 |
| 添加账号 → 认证卡片 | 仅追加账号的登录卡片显示带前景图标的「返回应用」。入口随当前有效会话生效，离开认证时释放，无新持久化。四端均保留注册和找回密码返回登录的导航。[iOS 认证卡](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift) | iOS 模拟器组件断言、Web 移动视口交互通过。Android 应用和测试 APK、55 项 JVM 测试及鸿蒙 HAP 构建通过。Android 和鸿蒙设备交互待验。 |
| iOS 联系人搜索与本人会话 | 搜索占位灰色和首屏搜索前景随有效主题。本人会话通过当前账号和凭据组读取，关联的授权会话存入本账号，受限同步期间独立读取的消息仅在页面会话内展示。软键盘换行，仍以显式按钮发送。无新草稿格式。[搜索样式](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMUI/IMUI.swift) · [聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) | iPhone 17e／iOS 27.2 通过本人会话换行收发、搜索、输入面板、登录入口和错误本地化。浅色及深色搜索占位经模拟器截图目视核对。真实实例自聊待验证。 |
| 聊天顶部 → 连接失败 | 整条提示触发既有重试，按实际连接状态出现。各端保留草稿及原有待发记录，常规业务错误独立反馈。[iOS 聊天页](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [Web 页面](../../代码/项目代码/项目代码/Web/Src/App.tsx) | 浏览器模拟失败、整条点按、恢复及保留草稿通过。合计 17 项隔离 Chrome 检查覆盖账号返回、请求重试、错误本地化和聊天提示。iOS、Android、鸿蒙构建验证，真机连接故障交互待核。 |

### <span id="ios-splash-and-debug-reset">iOS 开屏、调试归零及头像并行保存</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 默认值、持久化与生命周期 | 当前验证 |
| --- | --- | --- |
| iOS 冷启动 | 系统启动画面和 Swift 开屏组件共用包内朝阳图。组件隐藏右上角倒计时按钮，仍在两秒后自动显示应用。登录前可检查已验证实例的后台图。只接受完整匹配 SHA-256 且可解码的 JPEG／PNG，原子更新按实例、地址、信任隔离的缓存。后台撤下后重新采用包内图。进入前台可刷新缓存，切账号不重播。[启动入口](../../代码/项目代码/前端/iOS/JobsIM/App/SceneDelegate/SceneDelegate.swift) · [图片缓存](../../代码/项目代码/前端/iOS/JobsIM/Services/IMLaunchSplashCache/IMLaunchSplashCache.swift) | 构建、验签、安装和启动通过。iOS 27.0 模拟器已核实包内图显示时右上角无倒计时按钮，随后自动进入应用。既有回归覆盖完整下载并重启显示后台图、坏图保留有效缓存和撤下后显示默认图。arm64 网络探针另验证重定向、超限和截断 HTTP 响应均被拒绝。 |
| Web 后端管理 | 管理员可预览、确认发布或撤下 JPG／PNG，服务器上限 3 MiB。Go 保存当前实例图片，公开读取不需要登录，写入沿用管理员认证。坏图不会覆盖原图。[管理入口](../../代码/项目代码/前端/Web/Src/AdminSplashPanel.tsx) · [Go 接口](../../代码/项目代码/后端/Go/splash.go) | Web 生产构建及隔离 Chrome 交互通过。真实 HTTPS、九角色、双 PostgreSQL 18 和 NATS 下验证了管理员 MFA 登录后的发布与撤下、普通账号拒绝写入、摘要命中省略图片数据、截断文件保留原图。 |
| iOS 设置 → 调试 → 数据归零 | 默认关闭，私有 HTTPS 实例启用后显示。部署所有者授权并输入大写 YES。服务端确认后，本机清理该实例的会话、数据库和缓存，退回登录。已确认但未清完时下次启动继续。同实例保持可注册，独立终端入口仍须重新部署。[iOS 归零](../../代码/项目代码/前端/iOS/JobsIM/Services/IMDebugDataResetService/IMDebugDataResetService.swift) · [Go 归零](../../代码/项目代码/后端/Go/debug_data_reset.go) · [启用说明](../../部署/README.md#app-debug-data-reset) | 隔离真实服务检查错误授权、旧会话失效、新注册、相同请求重复领取、JetStream 和失败后重启续跑。arm64 模拟器独立探针验证本机按实例清除和固定 HTTPS 归零请求。 |
| 个人中心头像与档案 | 视频编码、打包和暂存转入后台执行，Go 收取并解码文件时释放资料写入所用的全局锁。昵称「完成」即提交，定位期间保留原地址，按服务器确认更新。[视频处理](../../代码/项目代码/前端/iOS/JobsIM/Services/IMAvatarVideoWorker/IMAvatarVideoWorker.swift) · [档案](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift) · [服务端头像](../../代码/项目代码/后端/Go/avatar.go) | 同一慢速上传夹具在旧后端让改昵称超时，新后端的 87 个 HTTPS 断言通过，包含上传结束前成功保存昵称和位置、重试头像后确认二者保留。iOS 模拟器 App 与测试目标编译通过，真机相册、定位和带音频头像待验。 |

### <span id="ios-chat-media-report-assets">iOS 聊天相册与举报媒体</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 行为、默认值和生命周期 | 当前验证 |
| --- | --- | --- |
| 聊天 → 功能面板 → 相册 | 选视频、静态图和动态 GIF。消息时间线按媒体显示图片、动图或视频预览，省略视觉媒体下方的文件名及类型标题。保留时刻、状态及普通文件名称。预览遵循会话授权和消息生命周期。[聊天页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift) · [消息气泡](../../代码/项目代码/前端/iOS/JobsIM/UI/IMMessageCell/IMMessageCell.swift) | iOS 27.0 模拟器已打开「相册」，系统选取界面列出三类样本。Swift 独立运行验证双帧 GIF 和 MP4 暂存字节一致。iOS 气泡回归用例已编译，选取后发送及气泡展示待设备复验。 |
| 举报 → 理由、证据网格与提交 | 理由内嵌占位，方形三列证据网格紧随输入框。加号从首格打开相册。拖到红区移除，点选全屏左右翻页，位置由底部圆点指示。警灯导航，提交按钮带警察图标，确认后走原私有提交。证据副本随编辑状态清理，既有原单从「我的举报」恢复。[举报页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMReportComposerVC/IMReportComposerVC.swift) · [本机媒体预览](../../代码/项目代码/前端/iOS/JobsIM/UI/IMLocalMediaGalleryVC/IMLocalMediaGalleryVC.swift) | iOS 27.0 模拟器已验证导航图标、输入占位、直角加号和提交按钮图标。真实私有 HTTPS 混合 GIF、PNG、MP4 的举报回归通过 126 个 HTTP 检查，涵盖原始字节、损坏 GIF、账号隔离和管理员授权。拖动删除、滑动预览及提交确认的界面回归已编译，系统测试服务无法连接，待设备复验。 |

## <span id="jobs-toc-heading-64" data-jobs-toc="v2">一、五端当前基线 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 端 | 原生入口与实现 | 当前证据 | 当前差异／未验 |
| --- | --- | --- | --- |
| [Android](../../代码/项目代码/前端/Android/README.md) | Kotlin／Compose；Room9／BundledSQLite／Keystore | [当前150输入候选](../实现进度/20261116-剩余能力闭环/普通迁移两端证据/最终移动端存储修复候选完整复核.json)54 JVM全过，app9660aa38／test7b3f14b4双APK；本地102实际86过／16环境跳过、另3真实HTTPS过，105方法唯一登记。旧5774 S2／正式导出包和原失败各留原件，不累计 | 自有API37 arm64模拟器真实Room／文件fsync／回滚／global／目录别名和3条规范HTTPS／UI已验；6自建账号会话退出。物理真机、麦克风、管理员MFA、收讫资格端到端／断电仍未验，16环境跳过不当通过 |
| [iOS](../../代码/项目代码/前端/iOS/README.md) | Swift／UIKit、Jobs自有Pod；GRDB／Keychain | [S2原生界面](../测试/前端/iOS/20261116-S2原生界面/README.md)：App／测试包构建及21原同步＋9新状态／UIKit反例共30/30原生通过；此前S2基础21＋认证本地12是各自固定输入，旧S1与首次失败保留 | clean删除原专用sim后，新sim真实接口已跑，完整UI因跨XCTest档案交接失败及磁盘门禁未通过；六个自有family已实际退出并有[精确撤销补证](../测试/前端/iOS/20261116-S2原生界面/Cleanup-20261116-185804/后端精确只读撤销补证.json)。新增DEBUG公开档案原子交接已随导出同包编译；31原S2目标＋10导出共41本地实际通过，0失败／跳过；仅启动本端既有sim并已正常关闭；[旧末轮限定补证](../测试/前端/iOS/20261116-S2原生界面/Real-20261116-174109-419860/后端限定只读补证-账户零.json)仅说明精确时窗匹配账户0，不是logout证明，原两次authenticate失败保留。旧4条认证HTTPS不追认新产品；真机／完整I／qualified ACK未验；[正式本人导出](../测试/前端/iOS/20261116-正式本人导出/README.md)新App89e02736／test94a1cbb8完整build-for-testing通过，123输入／包归档同SHA；首轮Swift6隔离失败保留，41本地通过（含原生GRDB／文件与注入请求），无该切片完整UI／真实HTTPS／系统保存证明 |
| [CLI](../../代码/项目代码/项目代码/CLI/README.md) | Go终端；pure-Go SQLite；系统秘密库助手 | [当前候选](../实现进度/20261116-剩余能力闭环/逐store合格收讫.md)完整135 PASS／0 FAIL／2环境SKIP，含10迁移／5群治理／12逐store专项；实际[Mach-O arm64产品](../实现进度/20261116-剩余能力闭环/逐store收讫证据/CLI-升级门禁最终-20261117-142600/jobsim-darwin-arm64)SHA e17f5340cfabe6b5b3e4ced7ab3100107f594a8c155bc9131066af1c5e7e2c25，产品Go与锁集合SHA e3f70ca8aca35763dbee116e7b1154a08d718aa14f4a11603b13f7300193e114 | 真实SQLite／私有文件fsync，HTTP为显式注入；未自动批准生产profile。真实客户端收讫／迁移HTTPS双设备、断电证明、系统秘密库正向和Windows／Linux本机运行未验；历史55＋13、67、79、80、88等原件均不累计 |
| [Web](../../代码/项目代码/前端/Web/README.md) | 标准Web／React；同源BFF；IndexedDB | [旧D5 S2](../测试/前端/Web/20261116-S2本人状态/README.md)真11／浏览器26／模拟认证16分别封存；[独立草稿恢复](../测试/前端/Web/20261116-独立草稿恢复/README.md)10注入／构建；[正式本人导出](../测试/前端/Web/20261116-正式本人导出/README.md)全工程TypeScript7检查、18组实际Chrome注入及独立生产构建通过，JS a53afe46（index-D15iqubR） | 正式导出HTTP／文件／保存端为显式注入，真实HTTPS及最终用户保存未验；30语言／主题组合与390px截图属本轮限定证据。独立恢复未真实Settings联调；旧D5、旧DXdl或后端矩阵不追认新候选，native fsync／断电／完整I未验 |
| [HarmonyOS](../../代码/项目代码/前端/HarmonyOS/README.md) | ArkTS／ArkUI，`Index`；RDB；Asset Store | [当前70输入](../实现进度/20261116-剩余能力闭环/普通迁移两端证据/最终移动端存储修复候选完整复核.json)双HAP编译、源码／staged与SHA／CRC核齐，app5ecddaa4／test7f71c4d5，63方法只编译；迁移22、收讫23、同步36与注销16 host按各自输入分列，旧S2／导出包留历史 | 当前unsigned HAP；HDC无目标，签名／安装／RDB及文件NAPI／真实HTTPS仍未设备验证。Host SQLite／crypto桥接不冒充原生耐久；本机必须实际可读唯一自有HAP、跨进程probe及精确部署批准才可显式声明 |

Android 旧认证固定包 SHA256：`e295688485e0caa73932670e48da227eae804108416625b62fba5b0e01cee8b3`。旧转发基线及其报告单独保留，不能合并计数。运行库、实例 CA、密钥和私密测试种子位于工程外持久目录；旧 Cache 清空后重建的新实例采用新身份，旧报告不证明新环境恢复旧数据。

当前已实现模块在开发与回归交替推进，不代表代码全部写完。正式导出Web已18注入／类型／构建，CLI已88本地／Mac构建；iOS已App／测试包编译及41本地通过，Android已16 JVM及主／测试包构建但5原生方法仅编译，Harmony导出源已接，首15host通过、追加18目标未验，HAP／设备未验，五端真实交付仍需继续。iOS新候选与鸿蒙真实同步／UI、S2 coverage外数据域与系统生命周期、完整合格ACK、改密其余三图形端HTTPS、账号注销和普通迁移仍属I，不以旧证据或本地通过替代。

本次续写以五端表为准，各轮不累计。D5云草稿采纳清提及与编辑／回复，视图／草稿CAS核所见版本，阅读排遮挡／绑定原成员代际等原证据保留。后端[云草稿](../测试/后端/20261116-云草稿/README.md)含独立真实恢复；[正式本人导出2b58](../测试/后端/20261116-正式本人导出/README.md)最终全媒体独立轮27 HTTP／13语义，当前客户端证据见上表。[完整对象9f3b](../测试/后端/20261116-完整对象收讫/README.md)7纯／9真PG（6新对象＋3旧正文）、全cmd类型／构建及media SH排空有独立证据，owner依赖显式进程夹具，无HTTPS／端落盘。CLI对象eb42的80及导出13cd的88仅本地；targets／累计ACK／保留worker尚缺，after_receipt=false。本人主动改密另有[最终4纯＋12真PG](../测试/后端/20261116-本人主动改密/执行记录/2026-11-16T12-41-43-795Z-ff2d05/结果.json)：auth／journal生产处理器同随机隔离PG库，message／governance为显式进程内确认夹具，无HTTPS／独立恢复／原生客户端，[62d3构建](../测试/后端/20261116-本人主动改密/生产构建.json)与[94项输入归档](../测试/后端/20261116-本人主动改密/最终输入SHA256.json)已过。

注销原[普通准入门禁](../测试/后端/20261116-注销普通准入门禁/README.md)仅证明当时普通拒旧；2026-11-17新增[完整后端](../实现进度/20261116-剩余能力闭环/注销后端.md)申请／受限证明／等待期／取消／worker／恢复擦除，processing阶段未进入分页的消息及媒体也立即拒读，追加轮12真实PG通过。端侧见下表；该限定证据不等于全部原生设备／真实HTTPS验收。

同日追加[注销公平续跑／完成回执](../测试/后端/20261117-注销续跑公平性/README.md)：Identity／Governance持久last_attempt_at，使持续失败的原责任不再阻塞后续批次，原deadline／安全围栏不变；completed只允许独立正常管理员经MFA／审计补签5分钟query证明，旧密码／恢复码、普通会话及取消仍拒绝。修前3反例均失败，冻结修后19项通过／0跳过，真实独立PG、角色RPC进程内，无真实HTTPS或端侧证明，私有测试PG已停。

基础附件新增[稳定上传原责任](../测试/后端/20261117-稳定媒体上传/README.md)：可选固定nonce／原user-device-family-epoch及实际字节SHA，纯查原结果，prepared不发布、明确同体重试不换对象；staging/final精确清理与journal恢复拒旧已接。182输入冻结后8纯规则／27真实隔离PG顶层方法（含受影响注销19）及双cmd构建通过，真实Chrome合成容器也在实际分类／上传处理器验证；没有把其中注销19另行累计。独立PG已停止，无真实HTTPS或用户实例升级证明。两端耐久任务及本机清理的新源码继续另验，不能借该服务端结果证明终端文件系统或UI。

当前耐久客户端已有对应限定证据：[Web验证汇总](../测试/前端/Web/20261117-附件耐久发送/当前验证汇总-1794894919672.json)记录41实际IDB组、三修前反例、同源类型与私有成品，以及原09认证未归因和固定5次复测；[Android成品独立核验](../实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/Root-成品独立核验.json)绑定完整145输入、46 JVM及双APK。后续目标系统／真实HTTPS／跨端交付与98原生仪器实际执行另验，不把本地结果写成完整I或243项通过。

CLI当前新[主动改密7150](../测试/CLI/20261116-本人主动改密/README.md)产品源注册99顶层方法，原raw唯一97PASS／2SKIP与源码名单相同，Go退出0、Mac构建通过；37项typed输入逐SHA核齐，旧计数器提示粘连少报的95原JSON保留，独立复核不改旧96／88轮。原责任仅非秘密nonce／身份／状态，密码和OTP只RAM，原family显式retry与后继family隔离已本地验证，真实HTTPS／TTY／系统库仍未验。Harmony[正式导出](../测试/前端/HarmonyOS/20261116-正式本人导出/README.md)已新增设置页／原单RDB／RCP流／私有ZIP／原生保存源及十语41标签：原15host限定通过；最新12变更输入与18目标被4GiB门禁拦下、5 Hypium仅源／42方法，本轮HAP／RDB NAPI／选择器／设备未验，不能追认旧15为最新全通过。

## <span id="jobs-toc-heading-65" data-jobs-toc="v2">二、默认值、存储与生命周期 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 端 | 默认值与设置入口 | 持久化及秘密边界 | 生命周期及隔离 | 源码位置 |
| --- | --- | --- | --- | --- |
| Android | 设置：简中 `zh-Hans`、跟随系统、字号 1；通知默认关闭，正文默认隐藏；十语言及白天／黑夜／系统可切换 | Room9／BundledSQLite以同协程IMMEDIATE writer保存历史、原 Outbox、草稿、游标和非秘密认证意图；Keystore 加密 AtomicFile 原子保存完整 AT/RT 对，秘密不入 Room；正式导出原create／cancel body与SHA复用同Room物理UUID，短票仅RAM | 前台约 5 秒轮询；按 profile／来源／部署／用户／personal／epoch／device 分空间；同 family 刷新不换空间，reauth 新 device 冻结旧队列；旧响应有代际围栏；导出私有ZIP先完整验证再进系统保存，取消选择不报已保存（本轮原生待验） | [入口](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/MainActivity.kt)、[存储](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/Store.kt)、[认证协调](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/SessionCoordinator.kt)、[传输／安全库](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/Transport.kt)、[导出](../../代码/项目代码/前端/Android/app/src/main/java/com/jobs/im/PersonalExportModel.kt) |
| iOS | 设置：简中 `zh-Hans`、跟随系统、字号偏移 0；通知及预览默认关闭；十语言、三主题、三档字号 | GRDB 历史／原意图；UserDefaults 非秘密设置；Keychain 整对 `WhenUnlockedThisDeviceOnly`；正式导出原create／cancel body、nonce与SHA在同GRDB独立records，短票仅RAM | 前台会话约 5 秒／消息约 3 秒，后台停止轮询；原 family/device 刷新稳定空间，新认证不搬旧 Outbox；迟到响应按原身份检查；导出页离开取消自有任务，ZIP utility校验后交Files；10导出逻辑已原生本地通过，Files与真HTTPS未验 | [会话](../../代码/项目代码/前端/iOS/JobsIM/Services/IMSession/IMSession.swift)、[设置](../../代码/项目代码/前端/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)、[字体／主题](../../代码/项目代码/前端/iOS/JobsIM/UI/IMUI/IMUI.swift)、[传输](../../代码/项目代码/前端/iOS/JobsByPods/JobsIMTransport/Core/IMAPIClient/IMAPIClient.swift)、[导出服务](../../代码/项目代码/前端/iOS/JobsIM/Services/IMDataExportService/IMDataExportService.swift)、[导出页](../../代码/项目代码/前端/iOS/JobsIM/UI/IMDataExportVC/IMDataExportVC.swift) |
| CLI | 终端命令／TTY；sync、sync-status、local-history；无GUI主题／语言。安全库失败默认拒无人值守，显式yes才限程 | 旧Auth整对系统库／nonce链不变；新SQLite schema4同库存快照stage、refs／origin、guard／cursor、global及cleanup intent；每SQLite另有UUID，原32hex安装身份与文件名不改，正文／对象receipt原意图、preparation与精确文件清理、data_exports创建／取消原body和family增量同库；票据仅RAM，AT／RT不入库 | 启动及显式命令串行同步；无责任先核cap才登记，责任存在后能力消失不退旧历史。迟到身份／guard拒提交；startup／每轮排空已验证清理intent；跨SQLite不宣称原子事务；只读本地历史须资格／正文hash，旧未知隔离。15a4真实专项属历史；eb42对象80与13cd导出88为本地／Mac构建，无新切片真实API，Windows／Linux运行未验 | [认证](../../代码/项目代码/项目代码/CLI/cmd/jobsim/auth.go)、[协议](../../代码/项目代码/项目代码/CLI/cmd/jobsim/sync_protocol.go)、[存储](../../代码/项目代码/项目代码/CLI/cmd/jobsim/sync_store.go)、[编排](../../代码/项目代码/项目代码/CLI/cmd/jobsim/sync_engine.go)、[检查点](../测试/CLI/20261116-权威同步/README.md)、[对象收讫](../../代码/项目代码/项目代码/CLI/cmd/jobsim/receipt_objects.go)、[正式导出](../../代码/项目代码/项目代码/CLI/cmd/jobsim/data_export.go) |
| Web | 设置：简中 `zh-CN`、跟随系统、正常字号、通知关闭；首屏独立演示数据有可见标识；十语言／三主题 | IndexedDB事务保存原队列／历史及正式导出原创建／取消body，短票仅RAM；localStorage仅非秘密设置和原nonce链；密码／OTP proof仅RAM；AT/RT只留BFF服务端密封存储，浏览器仅持HttpOnly不透明会话Cookie | 外层 auth lifecycle WebLock→内层 refresh 锁；同部署现有认证责任禁止降旧协议；切表单／关闭取消旧排队意图；旧 namespace 即使无 key 也持久 fence | [App](../../代码/项目代码/前端/Web/Src/App.tsx)、[认证](../../代码/项目代码/前端/Web/Src/AuthSession.ts)、[传输](../../代码/项目代码/前端/Web/Src/api.ts)、[存储](../../代码/项目代码/前端/Web/Src/storage.ts)、[导出动作](../../代码/项目代码/前端/Web/Src/DataExportActions.ts) |
| HarmonyOS | 设置：简中 `zh-Hans`、跟随系统、字号 1、通知关闭；十语言／三主题 | RDB串行事务、单Asset小于1KiB设备解锁且不同步；S2归档／物理UUID／原Outbox／global责任及本人状态原意图已接源码 | 页面可见约5秒轮询，隐藏停止；restore晚回context围栏有41旧规则，S2另35host通过；最终双HAP与37方法test-HAP仅编译，RDB／AssetStore／家族隔离未设备验证 | [页面](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/pages/Index.ets)、[协调器](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/AuthCoordinator.ets)、[存储](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/Store.ets)、[原生服务](../../代码/项目代码/前端/HarmonyOS/entry/src/main/ets/Data/NativeServices.ets) |

## <span id="jobs-toc-heading-66" data-jobs-toc="v2">三、功能入口与跨端行为盘点 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

下表的“已接”表示相应源入口存在；实际通过范围仍以第一节报告为准。所有普通发送原意图先入本地库再 HTTP，保持原 ID／原 body／原 sendAdmission；明确资格失效永久冻结，网络未知不换 ID。界面演示数据与生产意图隔离，不借演示回退绕过鉴权或制造发送成功。

### 3.1、<span id="foreground-live-sync">前台实时同步与弱网恢复</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 端／接口 | 入口与默认行为 | 状态、生命周期与跨端差异 |
| --- | --- | --- |
| Go | [实时提示](../../代码/项目代码/后端/Go/sync_live.go)在正常鉴权和设备登记通过后升级。每个连接只保留一项待发提示，作用域和身份在提示前重验 | 只发送固定有更新通知。消息内容、游标、发送结果和设备收讫沿原接口持久化。允许降级至 HTTPS，实时连接内存状态随断线回收 |
| Web | [实时协调器](../../代码/项目代码/前端/Web/Src/LiveSync.ts)在已认证同源 HTTPS 页面打开，原会话 Cookie 和当前家族共同约束升级。升级不通使用 3 秒补拉，已连接时 30 秒保底核对 | 页面隐藏或身份切换时关闭连接、取消计时任务。合并唤醒，继续使用当前 IndexedDB 与连续游标。历史视口保留锚点，用户可点击新消息提示回到最新 |
| iOS | [同步协调器](../../代码/项目代码/前端/iOS/JobsIM/Services/IMSyncCoordinator/IMSyncCoordinator.swift)复用原实例信任和前台生命周期。实时通道不可用时按 3 秒通过 HTTPS 补拉，正常连接时按 30 秒保底核对 | 已持久的消息和游标沿原 GRDB 合同。后台、认证家族更替或存储代际变化使旧任务失效。同设备重新认证后，旧请求的响应不得使用后继家族刷新凭据或写入当前会话。翻历史保留阅读位置并提供新消息入口 |
| Android | [聊天模型](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatModel.kt)和[实时通道](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/LiveSync.kt)使用前台 WSS。不可用时按 3 秒通过 HTTPS 补拉，已连接时按 30 秒保底核对 | 前台自动拉取串行。退到后台、切账号或授权变化关旧连接，恢复时按 Room 的耐久游标补拉。API 37 模拟器已验证真实 TLS/WSS、旧页退出及原单重试 |
| HarmonyOS | [实时通道](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/Data/LiveSync.ets)随当前获权页面连接，断开后走 3 秒 HTTPS 补拉 | 退到后台、切身份或令牌变化释放旧连接。以 RDB 已落盘游标恢复。未签名 HAP 已构建，设备实际 WSS 待验 |
| CLI | 由命令发起同步。登录后的交互会话可用缓存准入离线入队 | 本机 SQLite 保存原消息 ID 和准入。`reconcile` 查单，`retry` 同 ID 重试。CLI 启动登录需要联网。[入队与重试](../../代码/项目代码/项目代码/CLI/cmd/jobsim/local.go) |

#### <span id="single-node-sync-webrtc-assets">2026-12-03 单机同步和基础版视频通话</span>

| 入口 | 默认行为、持久化与生命周期 | 验证 |
| --- | --- | --- |
| [单机同步发布](../../代码/项目代码/后端/Go/sync_nats.go) | 工作进程每批最多 32 枚事件引用，关闭数据库查询后等待 ACK。有条件提交确认的连续前缀与当前恢复代际。失败后复用同一事件 ID，消息和待发布事件仍耐久保存在 PostgreSQL | 独立 PostgreSQL 并发回归验证等待 ACK 时连接池空闲、发布行可用及失败续跑。四轮真实 HTTPS／WSS／JetStream 对照，记录热群、重连、异步媒体、锁等待和积压。[压测结果](../测试/后端/2026-12-03-单机同步压测/README.md#results) |
| [Web](../../代码/项目代码/项目代码/Web/Src/App.tsx)、[iOS](../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMSession/IMSession.swift)、[Android](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/ChatModel.kt)、[HarmonyOS](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/pages/Index.ets)、[CLI](../../代码/项目代码/项目代码/CLI/cmd/jobsim/local.go) 的原消息队列 | 已记录当前会话发送准入时保存原 ID、原体及原准入后尝试 HTTPS，缺少资格时保留草稿。手动查询只核对原结果，明确查无才由显式重试提交原请求。旧身份、恢复代际或权限失效时保留／冻结旧单 | Chromium 和 Android API 37 验证离线落盘、只查无写、原 ID 重试及对账。CLI 本地回归 136 通过，2 项隔离 HTTPS／系统秘密存储条件跳过。iOS 模拟器版构建通过，HarmonyOS 完成 HAP 构建。五端组合弱网及真机仍按专项取证 |
| 私聊底部工具面板的「视频通话」 | [Web](../../代码/项目代码/项目代码/Web/Src/VideoCall.tsx)、[iOS](../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMVideoCallVC.swift)、[Android](../../代码/项目代码/项目代码/Android/app/src/main/java/com/jobs/im/VideoCallScreen.kt)和[HarmonyOS](../../代码/项目代码/项目代码/HarmonyOS/entry/src/main/ets/components/VideoCall.ets) 复用标准 WebRTC 引擎。默认前台私聊获权时可进入，授权通过后开启摄像头和麦克风，离页、挂断和失权时释放。信令按实例、账号、设备及会话限定，短期内存保存。实时媒体与附件链路各自工作。默认无公共 STUN，实例可配置 STUN／TURN | 两个隔离 Chromium 会话使用测试音视频源，通过真实 HTTPS 核对来电、接听、拒绝、挂断、设备隔离、撤权、轨道释放及双向 RTP。共享桥接页面与 Web 互通通过。原生三端构建通过。摄像头和麦克风真机、跨端和跨网 TURN 待验。[通话专项](../../测试/前端/Web/video-call.cjs/README.md) |
| [官网](../../代码/项目官网/index.html)与[常见问题](../../FAQ.md) | 基础版列出一对一通话，标准版列多人场景。官网解释 HTTPS 信令、WebRTC 加密媒体、带宽适应及 TURN 条件，`/website/#jobsim-kits` 介绍单聊与聊天室 | TypeScript 和 Vite 生产构建成功。隔离 HTTPS 网关通过 Chrome 1440、390、320 像素三档宽度、版本文案和 WebRTC 问答验证 |

Android API 37 的 [VideoCallPageTest](../../测试/前端/Android/Instrumentation/VideoCallPageTest.kt) 用独立私有 CA 验证实际构建的通话页、隔离主帧桥接与通话信令请求。HarmonyOS 的对应资源通道已编译，ArkWeb 设备运行待验。Web 定向弱网已用真实网关和 IndexedDB 通过。既有 Web 全量脚本本轮在注册后直接请求 `/api/me` 的账户断言处中止。
| [终端聊天](../../代码/项目代码/项目代码/CLI/cmd/jobsim/chat.go) | 登录后 `chat` 选择单聊或群聊，`chat 会话ID` 直达，逐行发送。`help` 提供补收、查单、重试及返回，`/say help` 发送原文。复用原认证及本地待发队列。 | 原入口曾在隔离实例验证对端仅收到一条消息。新版[会话菜单](../../代码/项目代码/项目代码/CLI/cmd/jobsim/chat_menu.go)已通过本机伪终端和模拟接口测试。跨平台编译与待验范围见[交互测试](../../测试/CLI/README.md#cli-interactive)。 |

本次完整后端运行器挂载 62 份外置测试并退出 0。真实 PostgreSQL 定向另证实缺序时不会推进发布水位。并发阶梯中，8 写者、11 端重连、4 路附件并发的一轮 352 条已提交消息完整可见且无重复，发送到同步可见 p95／p99 为 1.96／4.98 秒，待发布峰值 52 条，总线重启后 2.93 秒清空。12／24 写者及追加一轮 8 写者出现 20 秒请求超时，各轮条件和失败阶段按原始样本记账。[并发阶梯与原始样本](../测试/后端/2026-12-03-单机同步压测/并发阶梯与原始样本.json)

最终 Android 回归 55 项 JVM、9 项模拟器同步／生命周期，以及独立单机真实 TLS／WSS 的双账号 1 项定向均通过。定向项覆盖拒绝未信任证书、唤醒、同 ID 防重、模拟客户端断网下持久入队与恢复后查单重试。Chrome 的弱网界面专项使用显式接口夹具。最新 iOS 模拟器 App 与鸿蒙未签名 App 构建通过，鸿蒙另有 36 项主机同步测试和独立测试 HAP 构建。

2026-11-24 专项回归记录。

- Go 通过 87 个顶层用例，137 个按隔离环境条件跳过，`go vet` 通过。四组实时专项全部实际运行，使用隔离 PostgreSQL、测试 TLS 网关和真实 WebSocket，验证合法事件唤醒、连接隔离、撤权和迟到通知。身份和对象投影使用显式夹具。测试入口已将 demo 控制器用例归到对应命令包。
- Web 通过 75 项自动测试、类型检查和生产构建。真实 Chrome 通过 6 条 TLS／WSS 场景，以合成消息验证断线后走 HTTPS 补拉、历史行与偏移保持、计数及点击返回。硬断线夹具中，浏览器底层用相同请求体重试，应用层只有一次写入调用，恢复后按原发送 ID 查单，界面最终只有一条消息。
- iOS 首轮独立模拟器 34 项中 32 项通过。旧库升级提前查询同步表已修复，迁移 SQL 验证保住原始待发字节和顺序。同时补齐同设备认证家族与存储代际围栏。首轮另一失败为 Keychain 授权，次轮模拟器包已构建并验证签名授权。最后新增的迟到 bootstrap 与认证预检围栏通过 Swift 语法检查，磁盘空间不足中止了最后一版构建，最终 35 项仍待模拟器复跑。
- Android 54 项 JVM 测试通过。旧前后台交接在 Kotlin 主机复现为等待超时，修复后补拉在旧任务退出时立即接续。应用及测试 APK 均已构建。新原生用例覆盖连续两次前后台切换，模拟器因用户数据分区空间不足未启动。

[弱网验收专项](../../需求/IM功能验收表.md/IM功能验收表.md#weak-network-cases)继续登记端到端真机及故障注入。243 项主验收状态以原台账为准。

| 能力 | Android／iOS | Web／HarmonyOS | CLI | 默认、持久化及生命周期／差异 |
| --- | --- | --- | --- | --- |
| 登录、注册、OTP、刷新／重认证 | 原生认证表单、恢复入口；整对与未知链已接 | Web表单原证明受锁保护；Harmony协调器已接，41旧host与S2最终双HAP／37方法编译分列、设备待验 | 登录命令／TTY，原始 nonce 与完整退休链 | 仅 `ACCESS_EXPIRED` 刷新；实时 `auth_refresh`／`auth_retirement_chain` 门禁；旧 RT 未知绝不复用，改密码／OTP 走显式新证明关联退休旧链 |
| 本人主动改密 | [iOS](../实现进度/20261116-剩余能力闭环/iOS改密.md)改密／原责任及真实HTTPS随当前122全过，旧71轮保历史；[Android](../实现进度/20261116-剩余能力闭环/Android-HarmonyOS改密.md)当前6 OwnPassword原生方法已实际通过，密码与OTP只RAM、旧family不得重基；改密真实HTTPS仍待核 | [Web设置／独立原单恢复](../实现进度/20261116-剩余能力闭环/Web改密.md)原21／后22浏览器夹具分别封存；当前B3包另有7条真实HTTPS链路通过，严格CA及精确leaf SPKI，不借夹具冒认真实网络；[Harmony](../实现进度/20261116-剩余能力闭环/Android-HarmonyOS改密.md)15协议／SQLite适配host、43认证规则与双HAP通过，46仪器方法仅编译，未设备／HTTPS | [CLI主动改密](../测试/CLI/20261116-本人主动改密/README.md)7150：97本地／0失败／2环境跳过及Mac构建；匿名原单核对、原family显式重试、发前cap／身份复核已接，无真实API | 四图形端均十语、三主题；密码对／OTP仅RAM，原责任分别存GRDB／Room／IDB／RDB，未知及成功原family阻断业务，迟到原单不清后继family；cap撤回／epoch变化只查不写。后端[服务](../../代码/项目代码/后端/Go/password_change.go)／[worker](../../代码/项目代码/后端/Go/password_change_worker.go)成功撤全families／旧恢复组／reset grants，不新建登录；iOS与Web改密已在隔离规范入口实测真实HTTPS；Android当前3项HTTPS是S2／草稿／UI，不冒称改密网络已验；Android／HarmonyOS改密网络、管理员TOTP／独立恢复矩阵仍另验 |
| 会话／历史／草稿／未读 | 会话／聊天页；本地草稿与未读，以及S2本人状态／云草稿入口 | Web本人状态与Harmony Index／SelfState已源码接线；Web新独立恢复仅10注入／构建 | conversations／messages／sync及本人状态命令 | 权威快照／增量与覆盖清单已实现，S2加入read／view／字号／文本draft；只覆盖声明数据域，本人读点不是公开已读或可靠收讫。未覆盖流与完整I继续，不能再笼统标为无同步底座 |
| 快照／增量消费（尚未全端验收） | Android5774：11 JVM／23原生／3真实HTTPS与UI；iOS：固定30原生，真接口已跑／UI未过；新31原S2＋10导出共41本地通过；完整UI／真HTTPS仍未复验 | 旧Web D5：11真／26本地；新D_uZ6muW恢复组件10注入／构建未真。Harmony35host／41旧，双HAP／37方法仅编译 | 历史15a4：55本地／13真TTY与HTTPS；eb42对象80和13cd导出88为各自本地／Mac构建，不增加同步真实服务范围 | 同DB存物理UUID、原请求、完整refs、guard、正文及连续cursor；完整页＋finalvalidate＋首次权限changes后发布。原Outbox须完整body／route只读200且事务再核；unknown／retained与global分别处理；逐端真实范围以第一节为准，qualified ACK／after_receipt未闭环 |
| 业务global／迟到媒体围栏 | Android Room9同协程IMMEDIATE writer及原生global／retained用例；iOS GRDB同类规则纳30原生，新HTTP另验 | Web D5有RAM／耐久清理／共享ledger媒体围栏；Harmony源码已接retained／跨holder global／cleanup，35host含对应反例，未设备 | 15a4真验覆盖global、peer同CID不误确认、退群保留普通历史及可信旧device清理；新收讫源不借此追认 | 原体未获查单证明继续保留，不猜clientID删正文；物理断电和各端未覆盖媒体／UI场景仍未验，外部显式下载不远程擦除。Web [GlobalMessages](../../代码/项目代码/前端/Web/Src/GlobalMessages.ts)、[MessageFacts](../../代码/项目代码/前端/Web/Src/MessageFacts.ts)、[PrivateMedia](../../代码/项目代码/前端/Web/Src/PrivateMedia.tsx)各轮证据独立 |
| 正文／对象可靠收讫 | Android完整pipeline已接，新候选按上表另验；iOS [FULL原字节／原件存储](../实现进度/20261116-剩余能力闭环/iOS收讫.md)8Storage／14Service随当前122原生方法全过，含global事务失败保原件与旧inode清理拒删后继 | Web逐store只读展示仍transport_only，不自报原生资格；Harmony完整pipeline与HAP候选按当前专项登记，NAPI真机仍待核 | receipt-context／profiles／target／storage-results与保留策略命令已接；原bodyEnvelope同FULL保存、历史qualifiedAtCommit纯查、新ACK核当前build＋probe。12专项包含在当前135 PASS／0 FAIL／2环境SKIP中，实际arm64产品已构建；[报告](../实现进度/20261116-剩余能力闭环/逐store合格收讫.md) | 默认cloud_history，旧bootstrap after_receipt=false；新逐store资格和正文／原件能力分别协商，本build／本物理库probe与部署精确批准后才可显式声明。后端真实独立双PG／JetStream正反3顶层通过、相关PG59顶层通过（含65通过事件，不跨轮累加）；全端真实资格实链仍待验，不自动批准a4 |
| 好友申请与关系治理 | iOS新联系人／聊天设置、仅本人待处理入站；block保friend，删除确认／侧滑 | 其他端既有视图／管理入口仍需按新关系合同实测 | request／accept／reject／relationship／delete／block／unblock；旧reopen仅兼容 | 新后端及iOS源不再要求重新开放，未拉黑可新申请轮次并保频控／一个pending；block／unblock退休旧direct准入，合法历史保留。原ID持久，新源码尚未PG／真机验证 |
| 群管理 | [Android／Harmony群控](../实现进度/20261116-剩余能力闭环/Android-HarmonyOS群控.md)策略／成员／邀请审批／独立恢复已接；Android当前7 Group原生方法通过，Harmony20 host／当前双HAP分别封存。[iOS](../实现进度/20261116-剩余能力闭环/iOS群治理.md)治理及跨device／typed回执随当前122通过 | [Web群治理](../实现进度/20261116-剩余能力闭环/Web群治理.md)26浏览器／TS／包已过；三列表空态／重载／分页，邀请码、OTP和step-up仅RAM；Harmony同左 | [CLI群治理](../../代码/项目代码/项目代码/CLI/README.md#governance)已接版本化转让、策略、邀请／审批、分页、独立运营授权＋本次MFA恢复；group_intents保原nonce／route／body／family，group-check纯查，group-retry显式续原单。5顶层专项包含在当前135 PASS／0 FAIL／2环境SKIP，HTTP为注入；旧102轮保历史，真实治理HTTPS／MFA另验 | 后端原观察version／本人及目标MG+RG＋nonce固定，禁言／慢速／容量／角色／转让／解散／独立授予恢复；issuer四代际失效，实名公开申请。原结果查询不自动POST，旧family／缺family记录不借新资格；真实多端HTTPS及管理员治理矩阵仍待验 |
| 文本与附件 | 原生输入、系统选择／保存／打开 | 浏览器文件、Harmony 文件与系统预览 | 文件路径上传／下载 | text/image/audio/video/file 已接；鉴权媒体 URL 同源固定路径；Android 单附件上限 64MiB，Harmony 当前 UI 25MiB 与后端 64MiB 有差异；不把系统预览写成内置音视频录制／播放器 |
| 回复、编辑、撤回、反应、置顶／收藏 | iOS新长按菜单及先撤回再编辑／可恢复草稿；Android原消息动作 | Web／HarmonyOS既有消息动作／菜单，编辑方式差异另验 | 相应命令 | iOS编辑只在原消息ID／所见version撤回成功后回填；左覆盖／右保存保护旧输入。其他端现PATCH编辑不冒充此iOS行为；contentUnavailable占位，作者擦除与当前源权限继续核验 |
| 搜索／收藏分页与原文定位 | 独立查找／收藏页，可重载和空态 | Web 查找页、Harmony 查找入口 | search／favorites／精确 message 读取 | 独立签名游标绑定本人／epoch／条件，原样回传；选择结果重新精确 GET 和会话鉴权；不把临时 forward proof 展示／普通导出 |
| 结构化 @ 与群公告 | 编辑器成员选择、owner @all；公告入口 | 对应编辑器／公告面板 | 结构化 mentions／announcement 命令 | 原名单／all 和原准入先存，不回填；公告原 ID、CAS、member＋role＋contentVersion 无正文意图持久；未知先原操作 GET，旧结果不覆盖当前；缺 role_admission 不写 |
| 正式引用转发 | 原文重鉴权→选目标→确认；原 body 固定 | 同样引用式入口与投影围栏 | forward 原意图与只读对账 | forwarding 门禁；源 proof／内容版本／目标准入原样保存；临时占位后旧同 version history/ack 不解锁，新精确 GET 可恢复；永久源失效由 server 状态／version保证；普通导出只占位 |
| 静态／GIF头像及举报 | iOS长按头像资料及本人编辑；选择图片／视频与多条消息举报、未知原单恢复 | Web后台新detail／举报人与目标过滤正在接源；其他端原设置／举报 | avatar／report命令既有入口 | iOS静态／GIF头像与服务端新多帧管线待新候选验证，其它端不声称已交付动画；头像原nonce保持。新举报证据独立purpose、8字段上传责任及按内容版本引用，私有草稿按namespace隔离／注销清理。只选中材料，不传整会话；本轮真实服务及设备待验 |
| 本地通知 | 系统本地通知，默认无正文 | 浏览器／Harmony 本地通知入口 | 无 GUI 系统通知入口 | 默认关闭，仅客户端活跃同步后提醒；后台 APNs／FCM／厂商推送未交付，第三方推送后续排期 |
| 设备撤销／恢复码 | 设置页 | 设置／安全视图 | devices／revoke／recovery 命令 | family/device 撤销围栏已接；不代表完整 MFA 开通、轮转、全部账号安全流程已验收 |
| 本人账号注销 | iOS原注销及ReceiptObjects精确清理随当前122方法通过；Android当前9注销原生用例通过，含可信OS路径修复与全本人namespace清理，原cancelVersion不重基；两端持久account floor拒晚写 | Web23浏览器与本机receipt-queries清理3真实IDB增量通过；Harmony取消原版本与16 host通过、当前双HAP已编；Android9／iOS原注销方法实际通过，真实服务端销户截止及全端HTTPS／目标设备另验 | [原注销11专项](../实现进度/20261116-剩余能力闭环/CLI注销.md)均随当前135 PASS／0 FAIL／2环境SKIP再验；默认URL／迁移／协商当前源已编译执行，实际arm64产品已构建。原恢复码与全epoch本地擦除边界保持；真实HTTPS／系统秘密库仍另验 | 默认7天，服务端绝对截止。原申请／取消nonce耐久、未知先原结果纯查、不借后继family。completed只清本人所有登记空间与私有副本，持久floor拒晚写；外部文件保留。真实全端HTTPS／设备与完整UI待验 |
| 八域服务端备份恢复／普通迁移 | [八域恢复](../实现进度/20261116-剩余能力闭环/服务端恢复.md)真实原入口／双PG／原CA／epoch2拒旧通过；iOS普通迁移协议／Store12及Service10随当前122方法全部通过，原99失败保历史；Android当前迁移3有效global迟到反例真实Room通过，可信OS路径修复已复验，完整原件及生命周期见上表 | Web33真实Chrome／IDB／WebCrypto组通过；Harmony迁移／UI／SAF及新22 host通过，含global迟到有效红例→修后绿；原生HAP与目标系统边界见上表。跨标签注销floor增量不借旧33认定通过 | [普通迁移10方法](../实现进度/20261116-剩余能力闭环/CLI普通迁移.md)全部随当前52输入135 PASS／0 FAIL／2环境SKIP通过；原配对／nonce／密文stage／独立历史／完整原件、cloud_only原qualified精确来源、0字节及双连接global发布围栏已验。实际arm64产品与.test各封SHA；真实双设备HTTPS另验 | 默认保源且不授ACK，不迁Outbox。后端26顶层真实PG／0失败／跳过；restore159输入原件保留。新epoch不继承旧迁移钥／proof，global优先整批阻断；二次恢复／全部崩溃点／Linux与Windows原生未验 |
| 备份／正式导出／注销／迁移 | iOS导出App89e02736／test94a1cbb8完整编译通过，123输入核齐；10导出与31原S2共41本地通过，0失败／跳过，无真实导出／保存；Android导出App1588／test7682构建及16 JVM已过，5原生方法仅编译／未API，不借旧S2包通过 | Web导出18 Chrome注入＋TS类型＋a53生产包通过，真实HTTPS／最终保存未验；Harmony导出源已接，首15host通过、追加18目标未验，HAP／设备未验 | data-export七命令、原创建／取消body耐久与纯查、RAM票据／ZIP流及不覆盖发布已接；13cd完整88本地／Mac构建，无真实API | 后端2b58正式当前资料／状态／举报／消息及全媒体已限定完成，forward占位、无秘密或原发送恢复库。普通本地JSON及旧实验协议不替代正式入口；账号注销／同实例同账号普通迁移仍I |

功能源码导航：[Android 模块](../../代码/项目代码/前端/Android/README.md)、[iOS 代码地图](../../代码/项目代码/前端/iOS/代码地图.md)、[CLI 代码地图](../../代码/项目代码/项目代码/CLI/代码地图/README.md)、[Web 代码地图](../../代码/项目代码/前端/Web/代码地图/README.md)、[HarmonyOS 模块](../../代码/项目代码/前端/HarmonyOS/README.md)、[后端契约](../../代码/项目代码/后端/Go/接口契约/README.md)。表中未列出的录音录像、支付、地图、RTC、产品 SDK、E2EE 等不得由一个通用附件入口推断已实现。

### 3.2、<span id="host-chat-inventory">学术服务平台接入基线</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 资产 | 当前入口与可复用能力 | 接入行为、默认值与生命周期 | 实施与验证 |
| --- | --- | --- | --- |
| JobsIMKits Web | [Web 单聊与聊天室](../../JobsIMKits/README.md)发布自有脚本，保留原独立 JobsIM Web 发布地址。学术服务部署从校验过的所选目录复制组件，服务端同源提供。 | 单聊和聊天室浮钮默认在文字前显示[蓝底白色耳麦](../../JobsIMKits/Web/JobsIMHostChat.js)，自定义按钮复用 `createSupportIcon()`。`setLabel` 只更新当前浮钮文字，位置与文案均不落盘。单聊默认同页小窗，可由宿主决定新页及是否授予[限时语音](#host-voice)。聊天室绑定获权群会话。业务身份、命名插槽和导航由宿主管理。卸载取消请求并释放资源。 | [宿主回归](../../测试/前端/Web/browser.cjs/host-chat.cjs)通过两类浮钮、切换文案、失败重试保留图标和卸载验证。真实 Chrome 在单独复制和改名的目录下验证两类入口、错误会话类型拒绝、原发送 ID 及卸载。学术服务的接入证据查其资产盘点。 |
| JobsIMKits Flutter | [Flutter 单聊与聊天室](../../JobsIMKits/Flutter/JobsIMHostChat/README.md)使用宿主传输，可按包目录独立复制。 | [可拖动的蓝底白色耳麦](../../JobsIMKits/Flutter/JobsIMHostChat/lib/jobsim_host_chat.dart)使用本地绘制，沿用宿主无障碍名称。位置只在挂载期间保留。参数缺省同页，选择新页时由宿主导航。会话和业务状态由当前宿主上下文控制。 | 独立包静态分析无错误和警告，学术服务宿主测试覆盖拖动、打开与收起。移动端目标及安装证据按宿主工程记录。 |
| JobsIM 桥接服务 | [网关桥接实现](../../代码/项目代码/后端/Go/host_chat.go)通过现有登录、会话、消息和图片服务完成共享聊天。学术服务平台通过独立后端中间件接入。 | 默认关闭。配置专用非管理员账号及配对后，网关核验独立服务凭据、双方会话和图片归属。账号凭据在服务端私有文件，会话在网关进程内。订单状态和备注仍由宿主持久化。 | 隔离双 PostgreSQL 18 和 JobsIM 全角色回环 HTTP 验证 21 条断言，包括权限拒绝、文字与图片重试、图片字节与原发送者核验。正式域 HTTPS 部署及通用换票待专项。 [接口与配置](../../代码/项目代码/后端/Go/接口契约/README.md#host-chat-implementation) |
| MacOS 宿主调试部署 | [MacOS 原入口](../../部署/MacOS/README.md#host-chat-debug-deployment)提供 `host-run`，从已选 JobsIM 工作树构建后端和 Web，建立专用双 PostgreSQL、NATS 与回环 HTTPS。 | 独立调试实例自动分配并保存端口，合成并配对专用账号，严格 TLS 拿到当前组件后原子发布 `0600` 本轮交接。前台进程或父进程退出时回收本轮服务与交接文件，保留该实例的数据。 | 独立 MacOS 实例已验证首次自动端口、拒绝冲突改址、准备中断后复用原身份、严格 HTTPS 与 10 条真实接口断言，含凭据、双向会话、跨人隔离和文字重试。Chrome 验证 `crypto.getRandomValues` 回退产生合法 v4 客户端 ID。正式上线使用已有独立 JobsIM HTTPS 实例。 |
| [调试实例与 CLI 同步归零](../../部署/README.md#database-reset) | [公共脚本](../../部署/公共组件/数据库数据归零/reset.sh)及 [**PowerShell**](https://github.com/PowerShell/PowerShell) [脚本](../../部署/公共组件/数据库数据归零/reset.ps1) 在清理业务库前预检本地账号锁，成功后[按部署标识清理](../../代码/项目代码/项目代码/CLI/internal/localreset/reset.go)本机默认目录内所有匹配账号的 [**SQLite**](https://sqlite.org/) 及附属文件。 | 选择保留、取消或备份失败不删。两种归零均清空未决登录、草稿和发件箱，本地数据不随业务库备份。失败保留断点。[连接记录](../../代码/项目代码/项目代码/CLI/internal/localprofile/profile.go)用于换址后核对归属，无法确认归属的旧文件、其他实例及自定义目录保留。 | [客户端测试](../../测试/CLI/local_reset_test.go)已覆盖旧连接、占用保护、重试与实例隔离。[**MacOS**](https://www.apple.com/macos/) 隔离双库两种归零均已实测，旧登录消失、其他实例保留、同名重新注册通过。[**Windows**](https://www.microsoft.com/windows/) 与 [**Linux**](https://www.kernel.org/) 已做宿主夹具和交叉编译，目标系统原生联动待验。 |
| 调试数据库归零 | [六系统入口](../../部署/README.md#database-reset)独立、部署、反部署共用归零事务及原生锁，按域清空业务表。 | 归零选择单独显示。部署回车保留数据，反部署回车进入归零，其余以非空行反选。上一页排队的回车不会确认归零选择。成功按原锁继续。MacOS／Linux 先核验原点收据、锁身份和旧 PID，符合条件的遗留锁可在本轮操作中恢复。活锁或归属无法核验时停止。新反部署计划保留业务库物理目录与业务文件。归零方式第一项是「返回」，`fzf` 默认停在第二项「备份后归零（默认）」。按 Esc 或 Ctrl+C 取消。备份默认使用系统桌面，选自定义后可输入或拖入路径。无备份须精确输入红色标示的大写 `YES`。警告和手指图标与相邻文字间隔两个空格。左键回到归零方式，无效输入留在确认步骤。清理阶段显示预检与逐域进度。保留实例身份、配置、结构、附件文件和独立恢复日志。旧 JetStream 原样移至实例私有隔离目录，新目录从空状态开始。归零断点阻止启动，重新执行原入口可完成。 | MacOS 成对入口的伪终端已通过默认项、首项返回、分段颜色和严格 `YES` 检查，共 38 项菜单回归。MacOS 两个入口的伪终端和 PowerShell 提示夹具验证图标留白、分段颜色及大写确认。MacOS 伪终端也验证了方向键选择自定义备份目录。隔离原生双 PostgreSQL 18、真实 Go 九角色迁移、TLS 和 JetStream 验证加密备份、清理真实 FK、重启不回灌旧引用、保留删除地板及原名重新注册。Linux 隔离夹具验证同锁继续、业务数据保护及重试。MacOS 和 Windows PowerShell 隔离伪终端验证上一页排队的回车，并确认空回车和错误确认词直接重新提示。MacOS 双 PostgreSQL 19.0 与 JetStream 隔离实例验证加密备份及无备份两条归零路径，并核对清理进度和独立日志保留。MacOS 两份入口的隔离夹具覆盖并发、活锁、未知锁和旧 PID 退出后的归零接续。Linux 四系统八份成对实现及四个独立归零入口已核对，40 项定向夹具通过。Windows／Linux 目标系统原生运行待验。[隔离测试入口](../../测试/部署/MacOS/README.md#数据库数据归零专项) |

### 3.3、<span id="jobsim-kits-native-assets">JobsIMKits 原生接入</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

原生组件随宿主页面打开，宿主绑定已授权的账号、会话类型和传输。单聊与聊天室各有入口。历史和发送由宿主接口处理，群聊行显示可用的成员名。文本发送保留本次客户端消息 ID，未知结果可使用原 ID 重试。获授权的历史确认同会话、同发送者和同客户端 ID 时，清除待发并忽略迟到的失败。待发只在当前挂载期间保存在内存中，跨进程持久化由宿主负责。主题、文案、媒体扩展和适用 SDK 以各语言 README 为准。 [JobsIMKits 接入总览](../../JobsIMKits/README.md#native)

| 平台 | 语言和源代码入口 | 分发方式 | 验证记录 |
| --- | --- | --- | --- |
| iOS | [Objective-C](../../JobsIMKits/iOS/ObjectiveC/README.md) | `JobsIMKitsObjC` 本地 UIKit Pod | 复制至带空格的新路径后完成 Pod 安装及宿主编译。iOS 27.2 模拟器通过 9 项注入传输验收，含补拉对账、卸载后隔离回调和注入的图片发送。 |
| iOS | [Swift](../../JobsIMKits/iOS/Swift/README.md) | `JobsIMKitsSwift` 本地 UIKit Pod | 复制至带空格的新路径后完成 Pod 安装及宿主编译。iOS 27.2 模拟器通过 9 项注入传输验收，含补拉对账、卸载后隔离回调和注入的图片发送。 |
| Android | [Java](../../JobsIMKits/Android/Java/README.md) | Gradle 原生 Library，输出 AAR | 改名副本生成 Release AAR 和宿主 Debug APK，5 项会话状态测试通过。API 37 模拟器验证两个挂载入口、群成员名、失败后原 ID 重试只出现一条气泡、关闭返回。 |
| Android | [Kotlin](../../JobsIMKits/Android/Kotlin/README.md) | Gradle 原生 Library，输出 AAR | 改名副本生成 Release AAR 和宿主 Debug APK，5 项会话状态测试通过。API 37 模拟器验证两个挂载入口、群成员名、失败后原 ID 重试只出现一条气泡、关闭返回。 |
| HarmonyOS | [ArkTS](../../JobsIMKits/HarmonyOS/ArkTS/README.md) | DevEco 原生 HAR 模块 | 改名副本已用 DevEco API 26 生成 HAR 并编译隔离宿主未签名 HAP，5 项会话规则测试通过。设备运行待验。 |
| HarmonyOS | [仓颉](../../JobsIMKits/HarmonyOS/Cangjie/README.md) | 仓颉应用模块源码 | 会话核心用官方 `cjc` 1.2.1 在 MacOS 跑回归，改名副本交叉编译为 HarmonyOS ARM64 静态库。本机缺少配套 DevEco 仓颉插件及 ArkUI SDK，界面与完整 HAP 待验。 |

原生回归使用隔离宿主及注入传输，真机和原生组件接入真实 JobsIM 实例仍待验。

官网原生接入介绍已通过 Vite 发布构建。Chrome 在本机 HTTPS 下验证 1440、390、320 像素宽度的语言介绍和布局。学术服务平台 MacOS 校验函数及 Windows 校验函数（在本机 PowerShell 执行）均接受带空格与中文的改名副本，Web 入口和脚本 SHA-256 通过。学术服务平台现行部署仍消费 Web 与 Flutter，原生语言接入已登记为宿主按需选择的入口。 [官网源码](../../代码/项目官网/index.html#jobsim-kits)

## 四、<span id="phase-one-slices">第一阶段最短补齐切片</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 优先序 | 可执行合同切片 | 需要实际交付／验证 |
| --- | --- | --- |
| 1 | S2逐端真实与未覆盖同步域 | 后端快照／增量、本人read／view／字号／文本draft及真实恢复已接；Android5774真3、旧Web D5真11、旧CLI15a4真13分别成立。iOS新sim真接口已跑／完整UI未过，新档案交接修订的31本地通过、跨进程完整UI未过，Harmony已35host／双HAP编译但设备未验；Web新恢复候选仅10注入／构建。继续逐端系统／网络场景及coverage外数据域，保留固定57／7ef旧证据 |
| 2 | 合格ACK／对象／目标与保留策略 | 后端冻结目标／累计事实／保留worker及逐storereadiness正反已有真实独立双PG／JetStream证据，3专项与59相关PG分别封存；CLI12协商／原单专项随当前135本地通过，新ACK／after策略继续当前build＋probe＋部署批准。旧after_receipt全局false保兼容；继续五端实际合格库、原件交付和端到端保护实链验证，不能由HTTP替身或部署profile列表冒认本端合格。见[报告](../实现进度/20261116-剩余能力闭环/逐store合格收讫.md) |
| 3 | 正式导出五端接线与真实交付 | 后端2b58已限定完成；Web18注入＋TS／a53构建、CLI88本地／13cd Mac构建成立，无本轮真实HTTPS；iOS App／测试包编译与31＋10共41本地通过，真实导出／保存未验，Android已16 JVM／主与测试包构建、5原生仅编译，Harmony导出源已接，首15host通过、追加18目标未验，HAP／设备未验。继续原nonce查单／取消／失败／短票／鉴权ZIP的逐端真实交付，forward仅占位 |
| 4 | 主动改密客户端与真实闭环 | 后端4纯＋12真PG及62d3构建／94输入已封存；接当前本人验证、管理员OTP、公开nonce／context持久且密码对仅RAM、原结果纯查与未知续跑、成功全family撤销／新登录；补HTTPS／独立恢复／五端验证，不用恢复码或恢复入口冒充 |
| 5 | 账号注销 | 本人验证、等待期／撤销、受限查询、worker／journal、设备与凭据撤销、对象清理及恢复拒旧真实闭环 |
| 6 | 普通端迁移 | 同实例／同账号／同来源迁移认证、可恢复传输及端本地事务；原 ID 和空间交接、ACK／撤权；与后期 E2EE 密钥迁移分开验收 |

这些是交付排序，不是减少需求范围。完整群治理、陌生人／隐私、举报申诉、MFA 管理等既有 I 项仍须逐项对照[实现进度](../实现进度/README.md)和验收表继续补齐。

## <span id="jobs-toc-heading-72" data-jobs-toc="v2">五、平台验证缺口与维护规则 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

- 平台验证单独排期：Android／iOS物理真机、后台与系统生命周期；Harmony双HAP已构建，但签名／HDC安装／Asset Store／RDB／真实HTTPS未设备验证；CLI正式macOS entitlement及Windows／Linux本机安全库；Web旧D5真11与新恢复候选10注入各自封存，新候选真实联调及手机浏览器矩阵待验。它们不能遮盖第四节的产品合同缺口。
- 后续 App 修改必须以本表为起点，在同一任务修改相应行与实际证据链接；尚在编译／测试的行保留“检查点／未验／待修”，通过后再填准确构建与范围。
- 原始 JSON／PNG／log／包和旧 SHA 清单是历史证据；报告迁移只重写导航，并归档原导航字节。新导航另封清单，不修改 JSON 内原 sourceSHA／旧路径的历史含义。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
