# <span id="前言">JobsIM 原生桌面与 [**iOS**](https://developer.apple.com/ios/) 功能对照</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、核对范围](#scope)
- [二、登录、消息和联系人](#workflows)
- [三、设置与账户工具](#settings)
- [四、本轮实现与验证 · 2026-12-19](#desktop-status)

</details>
<!-- jobs-toc:end -->

---

## 一、<span id="scope">核对范围</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

按[桌面需求](../../../需求/IM需求明细表.md/IM需求明细表.md#desktop-settings)核对用户实际能执行的操作。下表记录 2026-12-19 本轮调整前的源码基线。入口、默认值与生命周期以移动端为参照。两端各自的构建、运行和待测项另见[原生桌面盘点](../README.md#native-desktop)。服务字段和权限见[接口契约](../../../代码/项目代码/后端/Go/接口契约/README.md)。

| 对照端 | 界面与状态 | 通讯与持久化 |
| --- | --- | --- |
| iOS | [主页](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMRootVC/IMRootVC.swift)、[个人中心](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)、[设置](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift) | [服务目录](../../../代码/项目代码/项目代码/iOS/JobsIM/Services)。区分系统偏好、各账号本地记录和服务端确认值 |
| MacOS | [登录](../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/SignIn.swift)、[工作区](../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/Workspace.swift)、[主题与语言](../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/Preferences.swift) | [会话](../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/ChatSession.swift)、[客户端](../../../代码/项目代码/项目代码/MacOS/Sources/JobsIMCore/IMClient)。原登录态、草稿、历史保留在进程内 |
| WindowsOS | [主窗](../../../代码/项目代码/项目代码/WindowsOS/MainWindow.xaml)、[操作与生命周期](../../../代码/项目代码/项目代码/WindowsOS/MainWindow.xaml.cs) | [客户端](../../../代码/项目代码/项目代码/WindowsOS/Client.cs)、[本机外观](../../../代码/项目代码/项目代码/WindowsOS/Appearance.cs)。原登录态、草稿、历史保留在进程内 |

## 二、<span id="workflows">登录、消息和联系人</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| iOS 入口与行为 | MacOS 与 WindowsOS 调整前的共同范围 | 待对齐项和验收边界 |
| --- | --- | --- |
| [登录门](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAuthVC/IMAuthVC.swift)、[连接](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAuthSettingsVC/IMAuthSettingsVC.swift)、[记住密码](../../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMRememberedLoginStore/IMRememberedLoginStore.swift) | 注册、登录、退出、地址与实例 CA、Debug 注入、纸飞机动画 | 区分调试与正式入口，登录历史和默认关闭的密码保存互相独立。核对换址、换账号、取消记住、找回和改密后的清理，验证离线、过期和重复提交 |
| [会话列表](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMConversationsVC/IMConversationsVC.swift)、[聊天](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift)、[会话设置](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMChatSettingsVC/IMChatSettingsVC.swift) | 列表和历史、搜索、私聊和群聊、文字与文件、重试、撤回、内存草稿 | 分验会话归档和置顶、未读与在线、编辑引用、个人和共享置顶、转发与来源、提及、语音、图片及视频预览、通话、背景、历史清理、离线恢复和草稿冲突 |
| [通讯录](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactsVC/IMContactsVC.swift)、[好友申请](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMContactRequestComposerVC/IMContactRequestComposerVC.swift)、[群管理](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMGroupGovernanceVC/IMGroupGovernanceVC.swift) | 联系人搜索、好友请求与响应、发起私聊、创建群聊 | 逐项核对本人会话、星标、黑名单、带验证材料的申请、头像和名片、群邀请确认、群成员权限及退出后的清理 |
| [个人资料](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMUserProfileVC/IMUserProfileVC.swift)、[二维码](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMProfileQRCodeVC/IMProfileQRCodeVC.swift) | 侧栏显示本人昵称、用户名，单账号工作区 | 本人 ID 和注册时间只读，编辑后回读确认。另验头像更换与历史、联系方式、二维码、切换／移除本地账号和权限失效 |

## 三、<span id="settings">设置与账户工具</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

移动端由 `IMSettingsVC.reloadRows()` 根据会话和编译条件分组。两套原生桌面调整前都仅提供主题、语言和登出等分散入口，缺少登录后的设置页。下表按功能分开核验。

| 分组 | iOS 入口、默认值与存储范围 | 桌面核验事项 |
| --- | --- | --- |
| 基础 | [主题、语言、字号](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMSettingsVC/IMSettingsVC.swift)，字号小、标准、大，未设为标准 | 主题与语言原有偏好默认跟随系统。核对设置入口、修改立即生效、重开恢复，保留当前会话 |
| 通知 | [系统授权与本地提醒](../../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMNotifications/IMNotifications.swift)。通知和正文预览按账号隔离，默认关闭 | 未授权不显示已开启。核对新消息、重复拉取、历史翻页、本人消息、停用及退出。拒绝授权或关闭预览时保护正文 |
| 隐私 | [用户名接洽](../../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMProfileDiscoveryService/IMProfileDiscoveryService.swift)、[进群确认](../../../代码/项目代码/项目代码/iOS/JobsIM/Services/IMGroupInviteConfirmation/IMGroupInviteConfirmation.swift)和位置标签，取服务端值 | 分别核对 `me/profile-discovery`、`conversations/invitation-confirmation`、`me/location`。失败时保留原值，授权由系统负责 |
| 登录设备 | [设备列表](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMDevicesVC/IMDevicesVC.swift)，按当前账号读取有效登录 | `auth/sessions` 区分本机与异机。本机走登出，异机经确认撤销并刷新 |
| 账号安全 | [恢复码](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMSettingsVC/IMRecoveryMaterialsVC/IMRecoveryMaterialsVC.swift)、[改密](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMPasswordChangeVC/IMPasswordChangeVC.swift)、[注销](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMAccountDeletionVC/IMAccountDeletionVC.swift) | 保护一次性材料，变更凭据后收尾旧会话。对改密、注销和取消分别验证原操作核对、重试、身份和截止时间 |
| 我的举报 | [本人列表](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMReportVC/IMReportVC.swift)、[发起举报](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMReportComposerVC/IMReportComposerVC.swift) | `reports` 限本人。查看处理状态与新建举报分别核验，证据仅含主动选择的消息或材料 |
| 存储与数据 | [正式导出](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMDataExportVC/IMDataExportVC.swift)、[迁移](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMMigrationVC/IMMigrationVC.swift)、本地历史、[云草稿](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMCloudDraftsVC/IMCloudDraftsVC.swift) | 区分本地已加载历史、`me/export` 账号目录摘要与 `me/data-exports` 正式任务。导出、下载、取消、迁移和草稿恢复各自验收 |
| 调试 | 仅 Debug 按条件提供服务器、[本机收讫](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMReceiptVC/IMReceiptVC.swift)、[崩溃诊断](../../../代码/项目代码/项目代码/iOS/JobsIM/UI/IMCrashDiagnosticsVC/IMCrashDiagnosticsVC.swift)及有权实例的数据重置 | 核对 Release 不出现调试材料。普通管理员登录不代表获得本机持久收讫资格或数据库重置权 |

## 四、<span id="desktop-status">本轮实现与验证 · 2026-12-19</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

前文保留调整前基线。下表按当前源码列出实际操作和剩余差异。隔离联调用独立 HTTPS 服务和临时账号。WindowsOS 的通信层由 .NET 运行，图形界面在 MacOS 交叉编译。发布包摘要见[资产盘点](../README.md#native-desktop)。

[MacOS 登录窗口实测](../../../测试/前端/MacOS/README.md#manual)覆盖 Debug 调试连接的默认收起、展开后地址和 CA 的显示、登录与注册切换、记住密码默认值和找回密码页往返。Release 只显示独立的登录设置入口。WindowsOS 窗口操作仍待实测。

| 操作 | MacOS | WindowsOS | 验证与差异 |
| --- | --- | --- | --- |
| 登录与注册 | [登录](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/SignIn.swift>)及[钥匙串](<../../../代码/项目代码/项目代码/MacOS/Sources/JobsIMCore/IMClient/LoginHistory.swift>) | [登录](<../../../代码/项目代码/项目代码/WindowsOS/MainWindow.Login.cs>)及[当前用户 DPAPI](<../../../代码/项目代码/项目代码/WindowsOS/LoginHistory.cs>) | Debug 连接自动填入，默认收起可展开，正式版通过独立设置配置。纸飞机运行 1.2 秒，位移缩至原先 55%，停稳后蓝底淡入。试验过调试资料与发布包隔离。见[动效](./JobsIM-Flight.mp4) |
| 登录记录与找回密码 | 成功登录后可点用户名筛选历史，凭据按安装、服务身份和账号隔离 | 点击用户名或按 ↓ 选择。手输账号取消记住时先验证连接。[历史记录](<../../../代码/项目代码/项目代码/WindowsOS/LoginEntries.cs>)按地址和信任分别回填。改密按账号 ID、找回按用户名清除同一实例和恢复代际下各入口的旧密码 | 记住密码和动态验证码默认关闭。选择记录后须主动登录，取消记住、改密或找回清除旧密码。两端已验恢复码找回及原请求重试，Mac 已验临时钥匙串，Windows [多地址离线检查](../../../测试/前端/WindowsOS/LoginTests.cs)通过。Windows 当前用户加密及两端管理员重置凭据待实测 |
| 偏好与通知 | 左下「设置」或 ⌘, 打开[分栏设置](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/DesktopSettings.swift>)。[浅色](./MacOS-设置-浅色.png) · [深色](./MacOS-设置-深色.png) | 右上「设置」或 Ctrl + , 打开[设置](<../../../代码/项目代码/项目代码/WindowsOS/MainWindow.Settings.cs>)，Esc 返回。使用[任务栏、标题与提示音](<../../../代码/项目代码/项目代码/WindowsOS/MainWindow.Preferences.cs>) | 主题和语言默认跟随系统，三档字号默认标准。提醒和预览按账号默认关闭，仅后台新同步的当前聊天消息可提醒。离屏截图覆盖 Mac 基本设置。系统权限、真窗口切换和提醒待实测，未接远程推送 |
| 资料、隐私和设备 | [资料](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/ProfileSettings.swift>)、[系统定位](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/PrivacySettings.swift>)与[设备](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/DeviceSettings.swift>) | [档案、位置、设备和举报](<../../../代码/项目代码/项目代码/WindowsOS/MainWindow.Profile.cs>)，城市或区县手填，再授权系统定位 | 实例已验昵称、签名、生日、地址、联系方式、搜索与邀请确认偏好、城市标签开关、异机撤销和本人举报。共享只提交地名和 0.1 度网格。系统定位待实测。举报支持选择好友并填原因，未接证据选择 |
| 联系人与在线 | [联系人或私聊菜单](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/ContactActions.swift>)、[在线租约](<../../../代码/项目代码/项目代码/MacOS/Sources/JobsIMCore/IMClient/IMClient+Presence.swift>) | 设置内的联系人操作与[在线接口](<../../../代码/项目代码/项目代码/WindowsOS/Client.Settings.cs>)，联系人列表显示星标及当前获权状态 | 星标按账号保存在本机。两端已验拉黑、解除、删除和前后台在线接口。在线仅对许可账号显示，后台释放，异常中断后服务端按租期过期 |
| 账号安全 | [安全](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/SecuritySettings.swift>)和[登录页核对](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/LoginDeletion.swift>)。生成恢复码需记住密码并通过系统身份验证 | [安全窗口](<../../../代码/项目代码/项目代码/WindowsOS/MainWindow.Account.cs>)要求手工输入当前密码。登录页可查原进度 | 两端已验改密、恢复码、注销申请、重新验证、宽限期内撤销和重登。使用本机原申请。未验跨设备收据导入、Mac 系统生物识别和恢复码撤销注销 |
| 数据工具 | [导出](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/DataSettings.swift>)及[聊天输入框云按钮](<../../../代码/项目代码/项目代码/MacOS/Sources/Desktop/CloudDraftButton.swift>)。未决草稿操作在当前会话内核对 | [数据工具](<../../../代码/项目代码/项目代码/WindowsOS/MainWindow.Data.cs>)内操作当前聊天云草稿。[正式导出](<../../../代码/项目代码/项目代码/WindowsOS/MainWindow.Exports.cs>)及未确认的草稿写入请求按账号加密保存 | 账号摘要、已加载的可见消息文本 JSON 与正式导出分开。两端已验本人摘要、导出原请求、ZIP 下载及取消，独立文字草稿的保存、回读、旧版本冲突和清除。另存为窗口待验。未接完整迁移和回复引用恢复 |

**其余差异**　两端登录会话、已加载消息和普通输入草稿仅在内存中，尚未接入本地业务库、跨重启发件箱或设备耐久收讫。头像历史、二维码、账号切换、完整群治理、会话归档、编辑与引用转发、语音视频通话、富媒体处理及 iOS 的调试诊断工具等仍未完全对齐。调试页只展示可核对的连接资料，未开放数据库重置。详见 [MacOS 核验](../../../测试/前端/MacOS/README.md)和 [WindowsOS 核验](../../../测试/前端/WindowsOS/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
