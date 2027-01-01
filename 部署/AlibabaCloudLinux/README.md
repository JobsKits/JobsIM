# <span id="前言">JobsIM · AlibabaCloudLinux 原生部署与反部署</span>

<img src="../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、入口与运行边界](#jobs-toc-heading-2)
  - [1.1、部署流程图](#deployment-flow)
- [二、模式、机器与工具](#jobs-toc-heading-4)
- [三、参数、路径与归属](#jobs-toc-heading-5)
- [四、访问、信任与生命周期](#jobs-toc-heading-6)
- [五、反部署、备份与验证](#jobs-toc-heading-7)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：90（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**单独复制**　把整个 `AlibabaCloudLinux/` 放在同一期 JobsIM 工程的 `部署/` 下即可。部署、反部署、归零仅需本平台入口及项目源码和依赖。脚本移到工程外时，请将 `JOBS_DEPLOY_ROOT` 设为本期 JobsIM 工程根目录的绝对路径。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、入口与运行边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

部署模式之后的局域网地址、调试访问和归零选择支持按提示用 `←` 回到最近显示的配置页。

[**AlibabaCloudLinux**](https://www.alibabacloud.com/product/alibaba-cloud-linux)使用本平台自包含Bash4+，不转调其他系统脚本，不经过Docker或虚拟机。本机仅有MacOS宿主隔离验证；本发行版安装、真实PG／NATS运行、公网与桌面双击仍需目标机验收，不能由语法检查代替。

| 入口 | 当前行为 |
| --- | --- |
| [双击部署](./双击部署（快捷入口）.desktop) | 图形终端打开后回车授权，fzf选择本地调试或正式上线 |
| [双击反部署](./双击反部署（快捷入口）.desktop) | fzf先选实例模式，再选仅停保留或资源清理 |
| [数据库数据归零](./数据库数据归零.sh) | 终端执行，默认先备份到桌面，再清空本地受管调试实例的业务数据。[操作与数据范围](../README.md#database-reset) |
| [【AlibabaCloudLinux】部署.sh](./【AlibabaCloudLinux】部署.sh/README.md) | `menu / run / check / plan / status / stop / backup` |
| [【AlibabaCloudLinux】反部署.sh](./【AlibabaCloudLinux】反部署.sh/README.md) | 默认仅停止并保留。选择清理后复核范围，可选业务归零，按检查点撤回已登记资源 |

**请先退出本实例的 CLI**，归零会一并删除当前用户默认目录中本实例所有账号的 CLI [**SQLite**](https://sqlite.org/) 数据（含未发送消息）。业务库备份不含这些数据，选择保留或取消归零时不会删除。

桌面文件只从自己的本地目录解析唯一同名脚本包；缺包、多包、相对路径或URI输入会停止。需要图形桌面、终端模拟器，以及用户按文件管理器规则允许启动；脚本不替用户修改桌面信任。无桌面直接用终端或SSH执行：

```bash
/bin/bash './【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh'
/bin/bash './【AlibabaCloudLinux】反部署.sh/【AlibabaCloudLinux】反部署.sh'
```

磁盘门禁使用 GB，工具版本和采用路径使用紧凑的蓝色边框表格。已有本机受管调试实例可用回车保留数据，从归零方式菜单选「返回」或按 ← 可重新选择。[终端预检](../README.md#terminal-preflight) · [数据库归零](../README.md#database-reset)

**分期与模式**　按[分期部署](../README.md#edition-state)检查工作树和实例。切换模式时重算端口、NATS 地址与密钥文件路径。显式实例独立处理。搬迁后首次部署保留数据，收到本期调试收据后再归零。启动前核对当前工作树的 JobsMobileDB、TypeScript 和 Vite。

<span id="component-sites">**组件官网**</span>　部署结果提供本实例的 `/website/JobsIMKits/` 和 `/website/JobsMobileDB/` 直达链接。两个子站与主站一起构建，沿用原来三个二维码和浏览器打开顺序。若缺少 [**Three.js**](https://threejs.org/) 依赖，请在 [Web 源码目录](../../项目代码/大前端代码/PC／Web端代码/Web/) 按锁文件执行 `npm ci`。构建也可复用 `项目代码/项目依赖/JobsMobileDB/.官网` 内版本一致的依赖。

### 1.1、<span id="deployment-flow">部署流程图</span>

```mermaid
flowchart TD
  A["运行 Alibaba Cloud Linux 部署快捷入口"] --> M{"选择部署模式"}
  M -->|调试| D["选择局域网或临时公网，确认是否归零"]
  M -->|正式上线| R["配置正式 HTTPS 域名和证书"]
  M -->|取消| X["结束本次操作"]
  D --> T["准备 Alibaba Cloud Linux 原生部署工具"]
  R --> T
  T --> P["核对端口、实例归属和备份策略"]
  P --> B["初始化业务库和独立恢复日志库"]
  B --> S["构建并启动服务，准备前端产物"]
  S --> H{"实例及 HTTPS 健康检查通过？"}
  H -->|失败| F["检查部署日志"]
  H -->|通过| Q{"已选择且确认公开临时地址？"}
  Q -->|否| O["打印一次部署结果"]
  Q -->|是| C["启动 Cloudflare Tunnel 并验证公网 HTTPS"]
  C -->|健康| O
  C -->|尚未就绪| U{"继续等待、重新建立或回退？"}
  U -->|等待或重试| C
  U -->|回退局域网| O
  O --> J{"三端构建资料核验通过？"}
  J -->|是| Y["提示用户手动运行 iOS、Android 或鸿蒙"]
  J -->|否| G["提示未就绪，保留公开文件导入方式"]
  Y --> I["交互终端按回车打开官网和后台"]
  G --> I
  I --> K["运行菜单"]
  K -->|返回部署结果| V["查看已打印的结果，服务继续运行"]
  V -->|回车| K
  K -->|CLI| W{"能打开独立终端？"}
  W -->|是| L["在新窗口编译、核对实例并登录"]
  W -->|否| N["提示处理办法，保留部署结果"]
  L --> E["退出客户端，服务继续运行"]
```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、模式、机器与工具 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

本地调试要求可用的私有局域网 IPv4，严格 HTTPS 核验双 PG、JetStream 和 Go；回环用于内部依赖与探针。「本地调试访问方式」默认「局域网 IP（同网真机，默认）」。需要临时域名时选择「局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）」。两种选择都先完成局域网 HTTPS 和本轮连接资料交付。Web 构建和本机 HTTPS 就绪后单独确认公开，查询 `cloudflared` 官方稳定版，按需校验安装或尝试升级。更新未完成时可复用回源能力复检通过的工具。隧道用本轮空配置启动并校验实例 CA 与源站 SAN；取得真实地址后只重启本轮Go以绑定同源PublicURL，等待 cloudflared 注册连接后，再以系统公有信任链核验公网 API、部署身份和网页。公网探测最多等待 60 秒重试临时 DNS、连接或边缘网关错误，验真后浏览器访问 Tunnel 域名无需导入项目 CA。穿透失败或运行中退出时撤回旧公开描述和二维码，停匹配隧道，恢复已核对的局域网 PublicURL，局域网严格健康通过后继续提供重试／诊断／停止菜单，不重建PG、NATS或身份。不会关闭TLS校验、安装全局根证书或修改本人cloudflared配置。公开入口单独回车确认，取得地址者可到达登录页，只使用允许公开的联调资料。

交互终端的公网探测超时后，可选择继续等待当前域名、重建穿透或回退到局域网。按 Esc 回退，非交互运行也会明确记录回退。选择 Tunnel 的部署回退后保留局域网服务与连接资料，可从运行菜单打开网页或重试穿透。

正式上线必须提供真实、带明确端口的 HTTPS origin 及匹配证书、私钥和公有 CA，保留目标确认，校验 SAN 与密钥对。需要操作者已准备域名与可信反向入口，应用仍仅监听回环。公网严格健康失败不报告部署完成。两模式使用不同实例路径与本机引用，不能拿本地标签替代服务器验证。

CPU与总／可用内存只报告，尚未测定最低支持档位。新的重型下载／构建保留至少4GiB可用磁盘；下载按官方响应的实际字节数、解包按压缩流实际展开字节数另加4GiB预留，无法确认大小时停止该安装。备份按当前文件逻辑字节与实测dump／源快照估算归档及验真空间，另保留4GiB；不清缓存腾空间。未经最低资源／并发压测，不承诺原生方案具体节省多少内存。

基础环境为Bash4+、curl、GNU coreutils／tar、lsof、nc、OpenSSL3及发行版原生[**PostgreSQL**](https://www.postgresql.org/) 配套工具。PG获取以[本发行版官方安装说明](https://www.postgresql.org/download/linux/redhat/)为准，入口不sudo、不自动安装或升级用户数据库主版本。

正常部署按[官方版本解析器](./【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh)核对Go、fzf、Node LTS、NATS的当前稳定目标；仅明确公开时另核cloudflared与必要能力；显式指定的旧／坏工具停止，不覆盖原件。健康且版本足够的工具复用；缺失的可验证资产按官方SHA下载至机器级版本目录，元数据暂不可用会退避重试、Ctrl+C取消；无可信摘要不安装。PG官方目标单独报告，仍核验业务需要的18工具，不臆造Linux PG官方二进制包。后端 Go 依赖先报告可更新版本。直接回车执行下载和回归，通过后写回源码 `go.mod` 和 `go.sum`。任意输入后回车跳过。非交互部署自动跳过，Web 和二维码依赖只报告更新。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、参数、路径与归属 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

```bash
/bin/bash './【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh' check
/bin/bash './【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh' run --mode local --access local
/bin/bash './【AlibabaCloudLinux】反部署.sh/【AlibabaCloudLinux】反部署.sh' undeploy --mode local
```

`check / plan / status`只读，不创建实例、不查询网络最新版本、不安装工具或启停服务。`--access lan` 选择同网调试，`--access quick` 选择临时穿透。公开仍需独立回车。`--state`选择独立私有绝对路径，拒绝源码目录、符号链接及链接祖先；`--yes`只用于已明确授权的常规自动化，不跳过清理确认。`stop --no-backup`是仅停运维子动作，保留资料，不能称为完整反部署。

| 配置 | 位置／约束 |
| --- | --- |
| `JOBS_IM_DEPLOY_STATE`／`--state` | 独立实例；默认按项目哈希、发行版、local／server分开 |
| `JOBS_IM_TOOLS_ROOT` | 默认XDG机器数据目录下JobsTools／JobsIM，版本缓存与共享工具保留 |
| `JOBS_IM_BACKUP_DIR`／`JOBS_IM_RECOVERY_DIR` | 实例外且彼此独立的加密归档与恢复私钥 |
| `JOBS_IM_GO`／`JOBS_IM_FZF_BIN`／`JOBS_IM_NODE`／`JOBS_IM_NATS_BIN`／`JOBS_IM_CLOUDFLARED` | 分别使用完整`JOBS_IM_`前缀显式指定健康工具，不覆盖本机原件 |
| `JOBS_IM_PG_BIN / JOBS_IM_OPENSSL` | 已安装 PostgreSQL 工具目录与 OpenSSL 可执行路径，新实例要求 19.x，已有集群要求同主版本 |
| `JOBS_IM_PUBLIC_URL` | 服务器正式HTTPS origin，不含路径、凭据、查询或片段 |
| `JOBS_IM_CONTACT_BINDING_DELIVERY_FILE` | 正式生产首次创建管理员时的邮箱验证配置，使用仅当前用户可读的文件 |
| `JOBS_IM_SERVER_CERT`／`JOBS_IM_SERVER_KEY`／`JOBS_IM_SERVER_CA` | 分别使用完整`JOBS_IM_`前缀；服务器配套材料，私钥须本人0600文件 |
| `JOBS_IM_HTTPS_PORT`／`JOBS_IM_PG_PORT`／`JOBS_IM_JOURNAL_PORT`／`JOBS_IM_INTERNAL_PORT`／`JOBS_IM_NATS_PORT` | 完整`JOBS_IM_`前缀；默认9443／16543／16544／18101起／4222，均回环 |

首次确认后记录`.Deployment/resources.v1`与`resources.tsv`：uid、根目录dev／inode、首次原点、实例部署ID、资源created／reused及设备／inode。已存在资源不会追认为新建；旧无清单实例不会被猜测清理。双PG按物理标识核验，按当前Go入口发现九角色与八物理域数据库；governance schema沿identity库，journal独立。TLS、Secrets、Application／媒体、JetStream、WebDist与会话产物分工保存，源码和用户共享工具不属于删除范围。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">四、访问、信任与生命周期 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

有桌面的部署机按回车后以默认浏览器打开项目官网与后端管理。系统信任检查未通过时仍打开对应网页，并提示检查证书。首次使用实例 CA 时，核对终端的 SHA256 指纹后，通过桌面证书管理或浏览器独立证书管理导入公开 `TLS/ca.crt`。无图形桌面的会话可从终端取得完整地址。[Linux Chromium 证书管理](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/linux/cert_management.md)

同网真机联调选择「本地部署」及与手机同网的活动私有 IPv4，也可用 `JOBS_IM_LAN_IP` 显式指定本机有效地址。就绪后自动准备本轮局域网连接文件 `phone-connection.json` 和公开 `ca.crt`，开启 Tunnel 后仍可通过私网 IP 下载。网关上的下载文件名为 `connection.json`。完整下载 URL、文件路径和 CA SHA256 指纹见终端。浏览器已信任证书时可使用 HTTPS 下载，首次未建立信任时，从部署机按终端路径取两份公开文件，经设备文件传输保存到手机。在 JobsIM 登录设置选择「导入部署地址」导入地址，在「实例专用证书信任」导入公开 CA，核对指纹后验证并连接。内部服务、数据库和 NATS 继续绑定回环。

工具准备、Go 和 Web 构建阶段显示名称和已用时间。支持原地刷新的交互终端在同一行逐秒更新耗时，行尾显示旋转标记，实际业务输出后继续计时。阶段成功或失败时报告用时与实际结果。按 `Ctrl+C` 清除进度行并沿用原中断流程。重定向、纯文本终端和 `operation.log` 的计时内容保留阶段起止与结果，手机接入步骤仍写入 `operation.log`。

健康检查通过后，终端打印一次「部署结果」，包括设备、操作系统、内网和公网地址、可取得的公网地区、当地部署时间、模式、穿透状态和实例资料。官网、后台和 Web 用户端在终端各显示一个单行标题及完整 HTTPS 地址。调试部署使用当前已验证的入口。默认同网或穿透回退时使用局域网 HTTPS 地址，穿透成功时使用临时公网 HTTPS 地址。颜色和尺寸达标的交互终端会在三个网址下显示黑白二维码，按终端尺寸选择整方格或紧凑码。网页扫码页由离线工具生成 HTML、SVG 和 PNG，终端列出本轮网页文件路径。纯文本、尺寸不足、重定向输出及正式上线通过网页扫码页获取图像。仅本机回环模式只提供可复制网址。需要扫码时从运行菜单选择「打开网页二维码」，也可手动打开该文件。地址变化时旧页标记失效并撤下图像，当前地址另发新页。退出后本轮扫码页标记失效。 [离线二维码工具](./【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh)

回车后打开官网和后台，再进入 fzf。方向键选择官网、后台、Web 用户端、CLI、「打开网页二维码」或「其他」，按回车执行。「其他」可停止服务并保留资料、查看穿透诊断或重新发送移动端联调文件，左方向键返回上层。调试部署和补送分别对唯一可用的授权 ADB、HDC 设备传送并回读文件。Android 查看下载目录，鸿蒙查看文档目录，iOS 按终端路径手动传输。

选中<span id="cli-window">「CLI 终端 / 命令行用户端」</span>并按回车，系统会另开终端。首次打开时在新窗口编译，本轮再次打开会复用已编译的客户端。客户端沿用本轮已验证的地址和适用的公开 CA。核对实例后，在 `jobsim>` 输入 `help`，通过[中文菜单](../../项目代码/大前端代码/CLI端代码/README.md#cli-help)选择登录、注册或忘记密码。输入 `help` 可再次打开 [**fzf**](https://formulae.brew.sh/formula/fzf) 菜单，用 ↑／↓ 选择，回车确认，← 或 Esc 返回。若选择器不可用，按编号操作。登录后可管理好友、修改个人资料，或输入 `conversations` [查看会话](../../项目代码/大前端代码/CLI端代码/README.md#terminal-chat)。用 `quit` 退出客户端，原窗口保留部署结果和运行菜单，服务继续运行。

脚本使用现有的 `gnome-terminal`、`konsole`、`xfce4-terminal`、`x-terminal-emulator` 或 `xterm`。通过 SSH 连接、没有图形桌面或无法自动开窗时，请用同一用户另开终端连接这台部署机，执行提示中的 `/bin/bash` 命令。启动文件只供本轮使用一次。若创建文件失败，请检查本轮目录的权限和可用空间。

本机、局域网或成功穿透的调试部署均可在本轮交互终端的后台入口卡查看已核对的管理员账号与密码。后台地址通过浏览器信任检查后会自动填充。正式生产环境首次由操作者创建管理员，并通过邮箱验证码与验证器绑定。绑定二维码及手动录入密钥仅显示在部署机的交互终端，可通过「其他」重新显示。

[三端构建资料](../README.md#mobile-build-handoff)就绪后，手动运行 iOS、Android 或鸿蒙。无需连接设备，仍可通过 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 显式指定构建收据。已经安装的同网手机应用可以直接导入本轮 `phone-connection.json` 和公开 CA。支持终端样式时，网关、文件下载和验真的网页地址以加粗绿色下划线显示。其余终端和落盘日志保留一份完整可复制的纯文本地址。仅在局域网模式运行且已准备 ngrok 与认证令牌时，运行菜单才显示「临时分享公开 CA（ngrok）」。确认后最多分享 10 分钟，指纹以可信终端为准。

Quick公开描述使用真实公网URL与`tlsTrust=system`；`originCaSha256`只用于后端直连核对，不能冒充Cloudflare公网证书根。原直连描述保留`caSha256`语义。新system-trust描述的原生端导入仍需专门验收；本任务没有改端侧解析或放宽安全校验。

**关闭此运行终端，服务将结束。** 正常退出、INT／TERM／HUP沿同一清理，另有父进程身份监测兜底；只核对本次PID、启动时间、可执行路径／配置摘要后结束进程，不按名称或端口强杀。新启动仅在确认模式后停原匹配实例，再启新实例；后续失败保留数据并说明旧实例已停，不承诺自动恢复旧进程。部署、停止和归零会用实例原点账本、锁文件身份及原持锁 PID 核对遗留锁，确认原进程已退出后由系统 `flock` 串行恢复并记录旧 PID。活动或归属不明的锁、端口冲突和活动反部署保留现场。真实关窗、断电、父进程异常与公网行为仍须Linux目标机验收。

终端保护只在可可靠读回与恢复当前TTY配色时生效；未知终端／无TTY／NO_COLOR使用原状态或纯文本，不修改系统终端Profile。操作日志在本次Sessions运行目录，工具版本目标与业务库报告各自留文件。部署机交互终端在调试实例的后端管理二维码下显示已核对的管理员账户和密码。终端无二维码时紧跟后端管理网址。适用于本机、局域网、穿透成功和穿透失败回退。连续展示同一入口时只打印一份。正式部署及重定向输出不显示两项。部署日志和二维码备份省略管理员账密。生产验证器资料及设置链接仅用于本轮交互。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">五、反部署、备份与验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

反部署首先选择仅停止保留或进入清理。范围确认后按回车进入[共用归零流程](../README.md#database-reset)，输入任意字符再回车跳过。已有实例的部署方向相反，回车跳过，输入字符进入归零。新清理计划保留 MainDatabase 和 Application，只撤回原点登记的运行资源。旧断点沿已确认的数据策略继续，若原计划包含冷备份，仍须核对 broker 清单、恢复钥和解密内容。业务逻辑备份继续验证八域 dump 与 CMS 内容。独立 journal 保留。

只对created清单资源以原身份／内容快照逐文件unlink及逐目录rmdir；遇软链接、硬链接、挂载边界、未知对象、身份／权限改变或并发写入拒绝清理。检查点记录原计划、数据策略和已尝试项，中断只能沿原计划核对重试。**JournalDatabase、Secrets、TLS、owner及Application／instance.json默认保留**，与已有备份／恢复钥、共享SDK、源码同样不由普通清零销毁；有保留项时返回未完全还原状态，禁止把原state直接初始化成新身份。销毁受保护资料须另行明确授权。

[独立测试入口](../../.测试/部署/Linux/README.md)与[源码绑定证据](../../.项目相关报告/测试/部署/20261118-成对部署反部署/Linux/summary.json)记录Bash语法、帮助／非Linux拒绝及临时文件夹的归属、加密备份／验真、清零、取消、并发与中断反例。MacOS上适配stat参数的隔离结果不等于四发行版原生安装、数据库服务、Cloudflare公网、桌面双击或真机完成。
<a id="🔚" href="#前言">返回前言</a>
