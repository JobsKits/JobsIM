# JobsIM WindowsOS 原生客户端验证

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、离线检查](#offline)
- [二、隔离实例联调](#live)
- [三、成品检查与只读连接](#debug-bundle)
- [四、Windows 目标机待验](#windows)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：52（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[验证工程](./JobsIM.Client.Tests.csproj) 直接链接[原生客户端](../../../项目代码/大前端代码/PC／Web端代码/WindowsOS/README.md)使用的 [Client.cs](../../../项目代码/大前端代码/PC／Web端代码/WindowsOS/Client.cs)、文案和窗口资源。[测试入口](./Program.cs) 支持无服务的离线检查和显式开启的本地 HTTPS 联调。需要 [**.NET 11 SDK**](https://dotnet.microsoft.com/download)，本目录执行。

[端到端加密用例](./SealedTests.cs)随离线检查运行。使用进程内临时密钥，检查明文拒发、原密文重试、签名与会话绑定、三端 256 KiB 附件、缺失成员和设备变动。Windows 实机需另验 CNG 密钥持久化、换机审批、撤销和接收后另存。下方旧版联调记录保留原日期。

## 一、<span id="offline">离线检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```powershell
dotnet run --project JobsIM.Client.Tests.csproj
```

[语言与主题用例](./Program.cs)核对繁体区域、跟随系统的译名和切换语言后的密码提示。默认不连接任何 JobsIM 服务。首次构建可能还原 SDK 依赖。离线断言覆盖 HTTPS 原点限制、十语文案完整与唯一、注册确认的焦点事件、相同但无效的密码和两次输入不一致时的提示优先级、核对调试、线上、未知下限及管理员改密的密码要求与十语提示、邮箱拆分、逐条联系方式验证状态和同源找回入口、窗口动态资源映射、地址修改事件接线、发信准入、UTF-8 字节上限、历史分页边界、完整游标与回退拒绝、原单字段。[登录检查](./LoginTests.cs)另验凭据为空时禁用、注册图形码与绑定入口、短信体验与后台提示隔离、国际区号搜索、共用区号及号码回填、调试分组默认收起、历史入口、连接导入、指纹不符拒绝、实例和代际隔离、勾选与取消密码、改名和用户名重新分配。失败返回非零。

2026-12-22 在 MacOS ARM64 上用 .NET SDK 11.0.101 交叉构建自包含的 `win-x64` Release。核对可执行文件为 x86-64，离线检查 37 项全部通过。测试程序直接引用客户端源码和窗口资源，未在此步骤启动 WPF 窗口。

<span id="vmware">**VMware Fusion · Windows 11 ARM64**</span>　已确认虚拟机桌面和 PowerShell 可见。前台输入发生冲突，随后 PowerShell 显示「未响应」。未取得 JobsIM 窗口交互或 [CLI 系统凭据库诊断](../../CLI/auth_https_test.go)的运行结果。两项均待验。[Windows x64 目标机检查](#windows)单独记录。

## 二、<span id="live">隔离实例联调</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

仅在可清理的本机调试实例执行。实例须允许注册，注册下限为 4，使用本机默认不信任的隔离 CA。将临时 HTTPS 回环地址及对应 CA 文件路径传给测试进程。

```powershell
$origin = Read-Host '隔离服务 HTTPS 回环原点'
$ca = Read-Host '隔离实例的 CA 公钥证书完整路径'
dotnet run --project JobsIM.Client.Tests.csproj -- --isolated $origin $ca
dotnet run --project JobsIM.Client.Tests.csproj -- --settings $origin $ca
dotnet run --project JobsIM.Client.Tests.csproj -- --multi-account $origin $ca
```

测试会创建三个以 `win_` 开头的随机账号、两组好友关系、私聊、群聊、消息和一个测试附件。结束时尝试退出账号，不删除实例数据。由隔离实例所有者统一清理。禁止使用生产实例。

找回密码专项用下列命令，仅在相同约束的独立实例中执行。另建一个随机账号，申请一次性恢复码，检验调试实例拒绝 3 字符、接受 4 字符、同一请求重试、重复消费拒绝、旧密码失效和新密码主动登录。测试不输出恢复码或密码。

```powershell
dotnet run --project JobsIM.Client.Tests.csproj -- --recover $origin $ca
```

以下两项也限定在上述隔离实例，各自创建一个临时账号。账号安全测试会真实申请注销，并在期限内立即撤销。导出测试会申请个人导出，在内存中校验 ZIP，然后取消并核对服务器状态。

```powershell
dotnet run --project JobsIM.Client.Tests.csproj -- --account $origin $ca
dotnet run --project JobsIM.Client.Tests.csproj -- --export $origin $ca
```

2026 年 12 月 19 日在 MacOS 上直接链接 WindowsOS 客户端代码，连接独立 HTTPS 回环服务完成下列检查。

| 测试 | 通过项数 | 主要覆盖 |
| --- | ---: | --- |
| <span id="multi-account">[多账号登录](./AccountSwitchTests.cs)</span> | 18 | `--multi-account` 注册两个独立随机账号。核对添加、失败与返回、重复账号和跨部署拒绝、同一私聊的两份草稿、待发原单归属、在线释放、目标设备撤销、隐藏条目和退出。添加期间从另一设备撤销原会话，确认本机仍有账号资料时也无法返回。另有 9 项离线检查覆盖控件接线、未登录状态、断网重试、等待验证和迟到响应 |
| [设置与资料](./SettingsTests.cs) | 17 | `--settings` 使用两名随机用户，含资料与邮箱、隐私与位置、会话撤销、在线状态、举报与本人摘要、拉黑及删除好友。旧云草稿已停用 |
| [找回密码](./LoginTests.cs) | 6 | 连接身份、密码下限、重复请求、旧码与旧密码失效、新密码登录 |
| [账号安全](./LoginTests.cs) | 10 | 改密、登出后核对、拒绝换会话重试、恢复码、注销期限、请求无凭据、恢复码查询、密码撤销与重新登录 |
| [个人导出](./ExportTests.cs) | 9 | 账号绑定、只查询、重复提交、按任务号恢复、短票与完整 ZIP、截断拒绝、取消后复核。另有两项离线检查覆盖缺失清单内容、越界和重复路径 |

2026 年 12 月 19 日，MacOS 上完成 10 项离线与 31 项真实服务断言。确认系统信任拒绝未知 CA，指定证书后可注册、申请好友并同意、按用户名和联系人打开同一私聊、以同一请求标识重复建群取得同一群、核实成员代际、读取群成员、双方收发、第三人读取、原单查询去重、附件字节比对和退出重登。私聊及群聊都用单事件页面验证先取最新页、再取上一页、继续从原增量游标读取新消息。此处通过查已提交的原单验证去重，尚未注入真实断网或刷新令牌超时。

## 三、<span id="debug-bundle">成品检查与只读连接</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

按[构建说明](../../../项目代码/大前端代码/PC／Web端代码/WindowsOS/Build.ps1/README.md#debug)生成两种包后，在本目录执行。[检查代码](./DeploymentTests.cs)直接读取 PE 资源，可在非 Windows 开发机构建并执行。

```powershell
$dist = '../../../项目代码/大前端代码/PC／Web端代码/WindowsOS/Dist'
$debugDll = "$dist/JobsIM-win-x64-Debug/JobsIM.dll"
$releaseDll = "$dist/JobsIM-win-x64/JobsIM.dll"
$receipt = Read-Host 'frontend-build.json 完整路径'
$ca = Read-Host '公开 TLS/ca.crt 完整路径'
dotnet run --project JobsIM.Client.Tests.csproj -- --inspect $debugDll $releaseDll $receipt $ca
```

`--inspect` 包含离线断言及 13 项成品、配置和证书检查。将其换为 `--bootstrap` 可追加两次无账号的 HTTPS 握手，核对正确的部署 ID 能通过，错误的部署 ID 会在认证前被拒绝。

2026-12-19 从本轮 Debug 和 Release 压缩包提取 DLL，37 项离线与 13 项配置检查均通过。其中 5 项核对多地址下的实例隔离、分别回填、单独取消记住、找回后清理及改名后按账号 ID 清理。核对两包应用程序和 DLL 与生成件逐字节一致。另验显式收据、实例目录、缺收据阻断、无配置隔离构建及恢复正常构建。Release 清单未含调试资源，程序集中未发现本轮地址、部署 ID 或 CA。

## 四、<span id="windows">Windows 目标机待验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. 在 Windows x64 普通用户环境完整解压，启动两次，检查只唤起一个窗口。验证缩放、窗口最小化恢复、分栏拖动和高对比度。
   - 通过左上角 **切换账号** 添加账号。核对勾选标记、上下方向键、登录页返回和错误提示。首次登录和确认退出后没有返回入口。检查十种语言下菜单末项与读屏名称。
   - 添加期间断网，点 **返回应用** 后按 Esc，核验中不得重复提交或显示旧聊天。联网后可重试。再从另一设备撤销原会话，核对返回入口消失，仍可登录其他账号。
   - 两个账号在同一私聊输入不同文字，快速往返。检查草稿、待发提示、联系人、窗口标题、提醒、输入框撤销历史互相隔离。撤销目标设备后再次切换，原账号仍可使用。分别确认或取消移除其他账号、退出当前账号，退出后不得自动切换。
2. 对照错误证书与受信根分别登录。检查语言和主题切换后重启保留偏好，默认不保存密码。勾选后重启，点击用户名或按 ↓ 选择历史并核对回填。分别从下拉选择和手输原用户名，勾选后取消，重启时仅保留用户名。离线时核对未能确认连接的提示。用两个地址登录同一实例，改密和找回后分别确认两处旧密码均不可回填，其他账号不受影响。移除历史后重启确认该地址的用户名记录已移除。检查 DPAPI 文件只在同一用户、版本和已验证连接下生效。
3. 使用隔离账号切换两个会话，各留一份不同草稿，验证输入法、Enter 发送和 Shift+Enter 换行。断网发送后恢复网络，核对原单无重复，再检查关闭时的草稿提示。
4. 验证联系人多选建群、上下文复制、文件选择及另存为，多页历史展开，退出后迟到的响应不得恢复旧正文。
5. 登录前输入密码和动态验证码，再修改服务器地址，应恢复系统信任并清除两项凭据。切换会话时模拟断网，核权前禁止显示缓存和发信。服务端撤回成员资格后确认客户端不再展示旧正文。
6. 同时打开两版本，核对 Debug 默认收起调试分组、Release 独立连接页。导入配对文件、切换语言后应保留实例证书。手动修改不应被覆盖。重启 Debug 验证同实例更新，核对纸飞机停稳后才出现蓝色气泡，以及高对比度和系统关闭动画时直接显示最终图标。
7. 仅用隔离账号验证改密和注销确认框。生成恢复码后切换窗口，确认原码不可见。重启后在登录页核对本机发起的申请，验证宽限期内可撤销，再重新登录。
8. 导出时验证文件选择、覆盖提示和主动取消。中断下载或离开页面时不覆盖目标文件，正常下载后检查 ZIP 可打开。取消任务后已另存的文件仍在。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>我是有底线的➤点我回到首页</b></a>
