# JobsIM WindowsOS 代码地图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与职责](#modules)
- [二、状态与验证边界](#flow)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

本地图定位 [WindowsOS 原生桌面工程](../README.md)。[**WPF**](https://learn.microsoft.com/dotnet/desktop/wpf/) 窗口和 [**C#**](https://learn.microsoft.com/dotnet/csharp/) 通信层在同一可执行程序内运行。依赖的业务接口以 [JobsIM 网关契约](../../../后端/Go/接口契约/README.md) 为准。

## 一、<span id="modules">入口与职责</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 位置 | 定位点 | 职责 |
| --- | --- | --- |
| [JobsIM.csproj](../JobsIM.csproj) · [app.manifest](../app.manifest) | `net11.0-windows10.0.19041.0`、`win-x64` | Windows GUI、当前用户权限、每屏 DPI、自包含发布。图标 [JobsIM.ico](../JobsIM.ico) 取自[产品图标](../../../../../icon.png) |
| [App.xaml](../App.xaml) · [App.xaml.cs](../App.xaml.cs) | `OnStartup`、`OnExit` | 在本 Windows 会话内以用户 SID 隔离命名事件，重复启动恢复原窗口，退出注销等待 |
| [MainWindow.xaml](../MainWindow.xaml) | `Welcome`、`Workspace`、`Rows`、`Chat` | 登录、双栏会话、可多选联系人、消息正文、草稿与核对栏 |
| [MainWindow.xaml.cs](../MainWindow.xaml.cs) | `ClearSession`、`RefreshAll` | 退出、计时刷新、丢弃旧会话响应、显示阶段错误 |
| [连接设置](../MainWindow.Connection.cs) · [连接校验](../LoginConnection.cs) | `ConfigureLogin`、`SetConnection`、`Import` | 调试折叠、正式版连接页、部署文件和 CA 校验、服务器身份与信任作用域 |
| [登录门](../MainWindow.Login.cs) · [认证接口](../LoginConnection.cs) | `SetAuthMode`、`SubmitCredentials`、`Recover` | 登录、注册、历史选择、双重验证、恢复码或管理员重置凭据找回密码 |
| [切换账号](../MainWindow.Accounts.cs) · [内存账号与会话](../DesktopAccounts.cs) · [身份复核](../Client.cs) | `OpenAccountMenu`、`BeginAddAccount`、`CancelAddAccount`、`VerifyAccount`、`DesktopAccounts.Switch` | 左上角账号选择、保留来源账号、验证目标再切换、隐藏非当前条目、确认退出及各自草稿和待发记录 |
| [凭据存储](../LoginHistory.cs) · [账号历史](../LoginEntries.cs) | `WindowsVault`、`LoginHistory`、`LoginEntries` | 当前用户 DPAPI 加密、按实例和恢复代际分文件、按地址与信任分别回填、取消记住、跨地址清除失效密码、移除本机记录 |
| [设置](../MainWindow.Settings.cs) · [文案](../SettingsWords.cs) · [偏好](../MainWindow.Preferences.cs) | `ShowSettings`、`LoadPreferences`、`UpdatePresence` | 分栏导航、快捷键、字号、主题、语言、前后台在线状态、当前会话提醒与按账号保存的星标 |
| [资料与隐私](../MainWindow.Profile.cs) · [接口](../Client.Settings.cs) | `EditProfile`、`PrivacyPreferences`、`DevicePreferences`、`MyReports` | 本人资料、系统定位、登录设备、举报、联系人与隐私读取和修改 |
| [数据工具](../MainWindow.Data.cs) · [云草稿](../Client.Drafts.cs) | `DataTools`、`PrepareDraft`、`FinishDraft` | 账号摘要、已加载历史 JSON、独立文字草稿的原请求和冲突校验 |
| [账号安全](../MainWindow.Account.cs) · [接口](../Client.Account.cs) · [文案](../AccountWords.cs) | `AccountSettings`、`CheckAccountProgress`、`AccountTicket`、`DeletionRights` | 修改密码、生成一次性恢复码、注销进度与宽限期内撤销。新申请绑定原会话，登录前可重新核对，证明仅用于指定操作 |
| [个人导出](../MainWindow.Exports.cs) · [接口](../Client.Exports.cs) | `ExportTools`、`PersonalExport`、`DownloadExport`、`ValidateExport` | 加密记录申请号和取消号，核对导出状态，申请短票并流式校验 ZIP。切换账号或离开设置页会放弃未发布的下载 |
| [DesktopAccounts.cs](../DesktopAccounts.cs) · [MainWindow.xaml.cs](../MainWindow.xaml.cs) | `ThreadState`、`Select`、`Load`、`Earlier`、`Submit` | 每会话草稿、分页游标、选择版本、成员资格更新、待发送原单 |
| [Client.cs](../Client.cs) | `ParseOrigin`、`Request`、`Call` | HTTPS 原点、证书信任、Bearer 凭据、串行访问与访问过期刷新 |
| [Client.cs](../Client.cs) | `Find`、`Create`、`ValidatePage`、`Send`、`UploadDocument` | 用户查找、私聊群聊、历史校验、按原单核对与附件上传 |
| [Appearance.cs](../Appearance.cs) · [Words.cs](../Words.cs) | `ConfigureAppearance`、`ApplyAppearance`、`Words.All` | 系统通知、DWM 材质和实色降级、十语资源、本机偏好 |
| [Build.ps1](../Build.ps1/README.md) | `Start-JobsBuild` | SDK 检查、独立生成并核对产物，输出 `Dist` |
| [构建工具](../BuildSupport/Program.cs) · [部署资料](../DebugDeployment.cs) | `Prepare`、`FromReceipt`、`Refresh` | 构建前解析公开收据与 CA，限制作用域。Debug 启动核对同一实例，Release 排除该代码和资源 |
| [FlightMark.cs](../FlightMark.cs) | `UpdatePlayback`、`Route`、`OnRender` | 登录标志飞行路线、尾迹与落位，页面隐藏时取消逐帧事件 |

## 二、<span id="flow">状态与验证边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 登录和注册前探测 `bootstrap`。调试自动配置要求响应中的部署 ID 与构建资料一致，凭据仅在校验成功后发送。已登录请求串行执行，遇到 `ACCESS_EXPIRED` 才进入刷新。刷新结果未知时返回登录界面。会话对象、账号凭据不写入偏好文件。
- `ServerChanged` 在地址修改后恢复系统信任。更换或清除根证书时 `ClearLoginSecrets` 同时清除密码、动态验证码及旧登录请求标识。选取历史账号前先验证实例，提交前再次核对自动回填凭据的作用域。
- 切换账号和添加途中返回应用共用 `VerifyAndActivate`，先核对服务器的部署 ID、恢复代际及目标账号的 `me` 响应，激活前再次核对 `DesktopAccounts.Version` 和对应入口。断网可重试，来源会话确认失效时移除返回入口。
- 旧连接释放在线状态并暂停轮询。每次更换前台账号递增 `DesktopAccounts.Version`，快速切回原账号也丢弃上次激活时的迟到响应。聊天草稿与发送原单只跟随所属的内存连接。退出当前账号和移除非当前行分别处理，重启后不恢复会话。见[多账号回归](../../../../../测试/前端/WindowsOS/README.md#multi-account)。
- 会话切换以当前客户端对象与本次选中版本过滤延迟响应。选中会话或当前会话移出列表后，先隐藏正文与草稿，单独请求会话核实成员身份。成员代际变化后移除旧消息和待发送状态。
- 历史从 `after=0&tail=true` 取最新页。增量刷新使用完整的 `epoch:sequence`，拒绝代际变化、序列倒退和跨会话正文。向前翻页独立维护 `EarlierEnd`，按事件序号确定上一页范围，防止去重和权限过滤使某页可见消息不足时误判已到末页。
- 按用户名查找后打开私聊传 `viaUsername`。从联系人建群传 `contactSelection` 并为相同选择和群名保留尚未确认的请求 ID。发送前校验可写、成员代际、准入快照和 UTF-8 字节数。
- 发信保存首次的家族、成员代际、恢复代际、准入快照和消息标识。重试先查 `message-results`，仅明确返回 `MESSAGE_RESULT_NOT_FOUND` 且重新核对准入成功才复用原参数提交。附件单独核对原请求及摘要。
- [独立验证工程](../../../../../测试/前端/WindowsOS/README.md) 直接编译此处通信层和文案表并读取窗口资源。真实协议和 Windows 桌面交互分开验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>我是有底线的➤点我回到首页</b></a>
