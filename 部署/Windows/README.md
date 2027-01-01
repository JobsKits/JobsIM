# <span id="前言">JobsIM Windows 原生部署</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、成对入口与操作](#entries)
  - [1.1、学术服务平台的独立 Debug 接入](#host-chat-debug-deployment)
  - [1.2、部署流程图](#deployment-flow)
- [二、原生数据库与工具](#database)
- [三、两种真实运行模式](#modes)
- [四、访问、扫码与生命周期](#access)
- [五、反部署与原点保护](#inverse)
- [六、备份与运维子动作](#backup)
- [七、验证边界](#verification)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：114（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**单独复制**　把整个 `Windows/` 放在同一期 JobsIM 工程的 `部署/` 下即可。部署、反部署、归零仅需本平台入口及项目源码和依赖。脚本移到工程外时，请将 `JOBS_DEPLOY_ROOT` 设为本期 JobsIM 工程根目录的绝对路径。

## 一、<span id="entries">成对入口与操作</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

Wi-Fi 地址、证书交付、临时公网确认和部署前归零可按提示用左方向键返回。仅显示当前路线的实际上一页。

本平台使用 [PowerShell 7.4+](https://learn.microsoft.com/powershell/) 原生入口，提供「本地调试」和「正式上线」两条路线。本地调试使用同 Wi-Fi 的私有 IPv4，并在访问方式中提供可信 HTTPS Tunnel，启用公网前另行确认。原生 [Go](https://go.dev/)、[PostgreSQL](https://www.postgresql.org/) 与 [NATS JetStream](https://docs.nats.io/nats-concepts/jetstream) 为当前运行路线；不要求 WSL、Docker 或 TiDB。源码、SDK、实例数据、备份与恢复钥分别管理，不安装系统服务或修改防火墙／全局代理／系统 CA。

| 入口 | 用途 |
| --- | --- |
| [双击部署](./【Windows】双击部署（快捷入口）.cmd) | 匹配唯一含 `deployment.entry` 的同名 PowerShell 实施包，默认进入交互部署 |
| [双击反部署](./【Windows】双击反部署（快捷入口）.cmd) | 匹配唯一含 `undeployment.entry` 的反部署包，默认先选“仅停止保留”或“进入清理” |
| [数据库数据归零](./【Windows】数据库数据归零.cmd) | 默认先备份到系统桌面，再清空本地受管 [**PostgreSQL**](https://www.postgresql.org/) 的业务数据。[操作与数据范围](../README.md#database-reset) |
| [部署实现](./【Windows】部署.ps1/【Windows】部署.ps1) | 自包含工具准备、模式、数据库、TLS、构建、进程与原点 |
| [反部署实现](./【Windows】反部署.ps1/【Windows】反部署.ps1) | 自包含同一生命周期内核，默认反部署菜单；不借停止备份冒充逆操作 |
| [隔离测试](../../.测试/部署/Windows/README.md) | 宿主执行与 Windows 原生未验边界 |

**请先退出本实例的 CLI**，归零会一并删除当前用户默认目录中本实例所有账号的 CLI [**SQLite**](https://sqlite.org/) 数据（含未发送消息）。业务库备份不含这些数据，选择保留或取消归零时不会删除。

三个快捷入口依次在 `%ProgramW6432%\PowerShell\7`、`%ProgramFiles%\PowerShell\7` 和 `PATH` 中查找 `pwsh.exe`，透传参数和退出码。无参双击失败时暂停，带参数调用失败时直接返回。也可从本目录运行以下命令。

```powershell
& './【Windows】部署.ps1/【Windows】部署.ps1' -Check
& './【Windows】部署.ps1/【Windows】部署.ps1' -Plan -Mode server
& './【Windows】部署.ps1/【Windows】部署.ps1'
& './【Windows】反部署.ps1/【Windows】反部署.ps1'
```

`check / plan / status / help` 只读，不联网、不启动工具、不写缓存、密钥或锁。真实动作只在 Windows 执行。`-Mode local` 和 `-Mode server` 只能与 `check` 或 `plan` 配合。部署时从菜单选模式。查询状态、停止、备份、归零和反部署遇到 `-Mode` 都会提前退出。

**先核对实例目录。** 默认目录为当前用户 LocalApplicationData 下的 `JobsIM/Instances/<项目路径摘要>/local` 或 `server`。两模式并行时还须分配不同端口。运维默认指向本地调试目录，除非用 `-State` 或 `JOBS_IM_DEPLOY_STATE` 指定外置实例。维护正式实例前，用 `-Plan -Mode server` 核对输出的 `state`，再把实际目录作为 `-State` 参数传入。

**移动工程后**，仓库根路径变化会改变默认实例目录。基础版与标准版也各有自己的默认目录。脚本保留旧实例，拒绝接管收据中项目路径或用户身份不匹配的目录。需要原数据时请先从原工作区备份，勿改写收据或把两期指向同一目录。

### 1.1、<span id="host-chat-debug-deployment">学术服务平台的独立 Debug 接入</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

学术联合调试只需选择 JobsIMKits 目录，学术部署会自动调用本入口并验证本轮回执。需要独立启动宿主调试服务时，可在 Windows 控制台使用下列命令，随后将 `ACADEMIC_JOBSIM_READY_FILE` 指向该实例根目录中的 `host-chat-ready.json`。使用已有原生 Go、Node、NATS、OpenSSL、系统 curl／tar、工程前端依赖与原生 [**PostgreSQL**](https://www.postgresql.org/) 19.x 工具。Go、Node 和 NATS 可复用已核对的本项目工具缓存。请为调试实例提供独立的绝对目录。脚本生成并记住一组未占用的回环端口，从本实例自己的业务 [**PostgreSQL**](https://www.postgresql.org/)、独立 journal、NATS 和 CA 启动，合成账号只存在于该实例。 [学术服务平台部署说明](../../../../学术服务平台/部署/Windows/README.md#jobsim-deployment-modes)

```powershell
$jobsIm = Resolve-Path '.\【Windows】部署.ps1\【Windows】部署.ps1'
$debugState = Join-Path $env:LOCALAPPDATA 'JobsIM\AcademicDebug\local'
& $jobsIm host-run -State $debugState -Yes
# 由宿主的收尾流程或另一终端发起配对停止。
& $jobsIm stop -State $debugState -Yes -NoBackup
```

严格 HTTPS 健康通过且网关提供的聊天组件与当前源码一致后，脚本在实例根发布私有 `host-chat-ready.json`，提供 `url`、`caFile`、`bearer`、`deploymentId`。宿主须核对 `host-process.json` 归属、本轮启动身份及严格 HTTPS，才使用收据。收据与密钥由本用户的文件 ACL 保护。宿主关闭时只回收本轮受管进程，正常停止撤回本轮就绪文件并保留调试数据与 CA。强制退出后重新接入时必须重新核验进程及健康。 [学术服务平台需求](../../../../学术服务平台/.需求/项目需求与开发评审/项目需求与开发评审.md#jobsim-business-bridge)

入口使用同一个 Web 源码目录读取 Node 版本要求、构建页面及核验网关组件。[Web 源码路径](../README.md#web-entries)

进入部署菜单和可选归零前，脚本读取 TypeScript、Vite 和 JobsMobileDB 包的必要文件。`node_modules/@jobs/mobile-db` 可以是目录联接或符号链接，最终目标必须是[本期 JobsMobileDB 的 Web 包](../../项目代码/项目依赖/JobsMobileDB/项目代码/Packages/Web/)。搬迁后若仍指向旧路径或另一期，在[本期 Web 目录](../../项目代码/大前端代码/PC／Web端代码/Web/)按锁文件运行 `npm ci`，重新核对链接后再部署。

磁盘门禁使用 GB，工具版本和采用路径使用紧凑的蓝色边框表格。已有本机受管调试实例可用回车保留数据，从归零方式菜单选「返回」或按 ← 可重新选择。[终端预检](../README.md#terminal-preflight) · [数据库归零](../README.md#database-reset)

<span id="component-sites">**组件官网**</span>　部署结果提供本实例的 `/website/JobsIMKits/` 和 `/website/JobsMobileDB/` 直达链接。两个子站与主站一起构建，沿用原来三个二维码和浏览器打开顺序。若缺少 [**Three.js**](https://threejs.org/) 依赖，请在 [Web 源码目录](../../项目代码/大前端代码/PC／Web端代码/Web/) 按锁文件执行 `npm ci`。构建也可复用 `项目代码/项目依赖/JobsMobileDB/.官网` 内版本一致的依赖。

### 1.2、<span id="deployment-flow">部署流程图</span>

[部署包流程图](./【Windows】部署.ps1/README.md#deployment-flow) · [反部署包流程图](./【Windows】反部署.ps1/README.md#undeployment-flow)

```mermaid
flowchart TD
  A["双击 Windows 部署快捷入口"] --> M{"选择部署模式"}
  M -->|调试| D["选择局域网或临时公网，确认是否归零"]
  M -->|正式上线| R["配置正式 HTTPS 域名和证书"]
  M -->|取消| X["结束本次操作"]
  D --> T["选择 PostgreSQL 路线并准备工具"]
  R --> T
  T --> B["配置业务库和独立恢复日志库"]
  B --> P["核对端口、实例归属和备份策略"]
  P --> S["构建并启动服务，准备前端产物"]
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
  K -->|CLI| W{"能打开独立 CMD？"}
  W -->|是| L["在新窗口编译、核对实例并登录"]
  W -->|否| N["提示处理办法，保留部署结果"]
  L --> E["退出客户端，服务继续运行"]
```

## 二、<span id="database">原生数据库与工具</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

默认由 fzf 选择“本实例原生双 PG 自动准备”：发现 `JOBS_IM_PG_BIN`、PATH 的 initdb、Program Files 的 PostgreSQL 安装，或拖入已安装的 PostgreSQL 19 `bin` 目录。脚本核验原生架构与版本后，在本实例建立物理独立的业务／journal 集群，生成随机管理员和八域非超级用户、数据库及必要的 `pg_control_system()` 查询资格。无需手填八个 URL；治理独占 schema 沿用 identity 库。连接资料仅进入实例私有 profile；角色密码通过 psql stdin 输入，管理员证明通过私有环境与 pwfile 使用，不进参数／报告。

Windows 入口要求已安装的同架构工具。新实例需要 PostgreSQL 19.x，既有 PostgreSQL 18 托管实例读取各自的数据目录主版本，并继续复用原配套工具。安装包须有可校验的摘要才可自动准备，共享 PostgreSQL 安装不纳入本项目删除范围。[EDB PostgreSQL 安装包](https://www.enterprisedb.com/downloads/postgres-postgresql-downloads)

高级路线可明确选择已有外部 PG。仅该路线要求维护者在当前进程注入八域 `JOBS_IM_<ROLE>_DATABASE_URL`，role 为 identity、directory、conversation、message、media、control、sync、journal；业务与 journal 必须是不同物理集群。连接串不写命令行／源码／共享记录，不自动建库、提权、DROP 或接管外部服务。

部署模式确定后，内嵌[依赖版本组件](./【Windows】部署.ps1/【Windows】部署.ps1)核对 Go、fzf、Node LTS、NATS 及可选 cloudflared 的官方当前稳定目标。只有实际版本达标、原生 PE 架构相符的健康候选才复用；否则按官方 SHA 下载到当前用户 `JobsIM/ManagedTools/<项目摘要>/` 的版本目录，不覆盖显式或系统程序。Go／fzf 引导使用[锁清单](./【Windows】部署.ps1/【Windows】部署.ps1)，选定模式后仍重新查当前稳定元数据。网络类故障退避重试，坏来源／摘要／架构立即停止；已有依赖不重装，旧版本及无收据缓存不盲删。

OpenSSL 必须支持 CMS AES256-GCM，还需系统 tar／curl 与 PG 的 pg_dump／pg_restore／initdb／postgres／pg_ctl／psql。工程 npm 依赖按源码锁预先准备，构建在选定 Node 的 npm CLI 上执行。发现后端业务库更新时，**回车下载、回归并更新源码 `go.mod` 和 `go.sum`，任意输入后回车跳过**。终端显示 Go 下载与测试输出。更新失败且锁文件核对一致时沿用现有版本，源码留有未结束的锁更新记录时暂停部署。

Go／Web 可运行产物写入实例 `Bin/`／`WebDist/`。下载按 Content-Length／实际写入字节预留，ZIP 按实际展开长度检查。备份查询各域实际库大小，按源文件与 dump 大小为 tar、CMS、解密副本计算额外空间。各阶段保留 4 GiB，负预算、溢出或空间不足时停止。Windows 实机最低内存、CPU 与并发容量待实测。

## 三、<span id="modes">两种真实运行模式</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

「本地调试」确认已发现的私有 Wi-Fi IPv4 及端口后继续。手机与模拟器根据终端打印的实际局域网 HTTPS 地址接入。回环用于内部探针和依赖。该地址只开放 HTTPS 网关，本实例托管 PG、NATS 与内部角色继续监听回环。终端通过严格 HTTPS 检查后，给出手机填写的真实根地址、实例公开 CA 证书与 SHA256 指纹。IP 变化时重新选择局域网模式。原证书缺少该 IP 时，用原实例的 CA 与服务端密钥签发本轮证书，保留基准 TLS 文件。

健康检查通过后，两项调试配置都自动生成本轮局域网连接描述并提供 `connection.json` 与公开 `ca.crt` 的局域网下载。终端显示实际 URL、文件路径和 CA SHA256 指纹。浏览器信任项目 CA 后可用 HTTPS 下载，也可从部署机按终端路径把两份公开文件传到手机。在 JobsIM 选择「导入部署地址」导入地址，在「实例专用证书信任」导入 CA 并核对指纹，再主动验证并连接。地址变化时取新一轮文件。

[移动端构建资料](../../.需求/IM需求明细表.md/IM需求明细表.md#mobile-build-handoff)由本期的[交付脚本](./【Windows】部署.ps1/【Windows】部署.ps1)统一写入 `.jobsim-local/mobile/`。局域网和临时公网调试都用同网 HTTPS 网关，三端共用 `部署地址.json` 和 `信任证书.crt`。正式上线只交付正式地址和实例身份。宿主调试不更新移动工程。

看到「移动端构建资料已就绪」后，可在对应开发环境中手动运行 iOS、Android 或鸿蒙。无需先连接设备。部署和补送只准备资料，不安装、启动或切换移动应用。未就绪时先核对本期目录、收据和证书。显式指定构建资料时仍可用 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 和 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE`。

支持终端样式时，网关、文件下载和验真的网页地址以加粗绿色下划线显示。其余终端和落盘日志保留一份完整可复制的纯文本地址。局域网运行中已有 ngrok 和令牌时，运行菜单提供「临时分享公开 CA（ngrok）」，确认后只分享 CA 文件，最长 10 分钟，完整指纹以可信部署终端为准。

调试访问菜单默认「局域网 IP（同网真机，默认）」，也可选「局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）」。部署严格校验本机 HTTPS 并完成 Web 构建，单独确认公开后查询官方稳定版，按需校验安装或尝试更新。更新未完成时，复用原生架构、版本和回源能力复检通过的候选。隧道使用空会话配置，传入实例公开 CA 并验证实际 Wi-Fi IP 对应的 SAN。公开模式只使用合成资料，取得 URL 的人可到达登录入口，访问业务仍须通过 JobsIM 的账号与 CSRF 检查。

选定数据源和工具路线后，依赖、数据库、编译及 HTTPS 检查期间显示当前阶段和已耗时。支持原地刷新的交互终端在同一行逐秒更新耗时，行尾显示旋转标记，实际业务输出后继续计时。重定向与纯文本终端保留阶段起止，业务输出和日志沿用原有记录路径。服务就绪或准备失败时停止刷新并报告实际耗时与结果。中断时清除进度行，终端关闭或中断后的进程回收沿用原流程。

取得本次真实公网 HTTPS URL 后，优雅重启本次 Go 并把 `JOBS_IM_PUBLIC_URL` 固定为该 origin，保留部署 ID、数据、NATS 和独立局域网连接描述。公网健康、实例身份与网页校验均通过后，以浏览器信任的域名打开官网，无需导入实例 CA。域名分配与连接注册共用 45 秒启动等待。注册后，公网探测最多等待 60 秒重试临时 DNS、连接或边缘网关错误。准备失败、公开校验失败或隧道晚退时撤换旧公网二维码和描述，精确停止本次隧道，将 Go 绑定回局域网 origin 后重验健康。菜单可重试、诊断或停止。已是健康局域网入口时不重启其 Go。公网可用性、不同运营商及原生 App 全流程仍需实际验证。

交互终端的公网探测超时后，可选择继续等待当前域名、重建穿透或回退到局域网。按 Esc 回退，非交互运行也会明确记录回退。选择 Tunnel 的部署回退后保留局域网服务与连接资料，可从运行菜单打开网页或重试穿透。

正式上线使用独立 state 和公有 CA，并沿用原有目标确认。必须提供 `JOBS_IM_SERVER_URL`、`JOBS_IM_SERVER_CA_FILE`、`JOBS_IM_SERVER_CERT_FILE`、`JOBS_IM_SERVER_KEY_FILE`。URL 为 HTTPS origin，端口须与监听一致，不含用户信息／路径／查询／片段。脚本校验 CA 链、服务端用途、DNS SAN、有效期及公私钥匹配，再把原件逐字复制到实例；原外部证书／私钥不更改，已有不匹配材料不覆盖／换根。默认监听 `0.0.0.0`，可用 `JOBS_IM_SERVER_BIND` 指定明确 IP；仅健康探针将域名解析到回环，不改系统 hosts。域名解析、主机采购、防火墙与系统服务托管由部署者另行落实，不生成假公网验收。

| 配置 | 默认／边界 |
| --- | --- |
| `JOBS_IM_HTTPS_PORT` | 9443；服务器 URL 端口须匹配 |
| `JOBS_IM_INTERNAL_PORT` | 18101；按 Go 源码动态发现9个角色，使用 base～base+8 |
| `JOBS_IM_BUSINESS_PG_PORT`／`JOBS_IM_JOURNAL_PG_PORT` | 托管路线17432／17433，两个物理集群，不接管占用端口 |
| `JOBS_IM_NATS_PORT` | 4222，仅回环；不能与 HTTPS／内部角色／PG 重复 |
| `JOBS_IM_NATS_URL` | 须精确匹配本次回环端口，不含秘密 |
| `JOBS_IM_NATS_MAX_FILE_BYTES` | 至少512MiB，默认512MiB |
| `JOBS_IM_NATS_MAX_MEMORY_BYTES` | 至少32MiB，默认32MiB；不是宿主完整资源限额 |
| <span id="voip-process">可选 iOS 来电</span> | 按[四项推送配置](../README.md#voip-configuration)设置当前进程环境。部署与反部署脚本的 `Start-BackendProcess` 只向 `JobsIMd.exe` 传入环境名、应用标识和两个私有文件路径，保留其他子进程的过滤规则。已验证脚本解析与变量选择，Windows 主机上的证书访问和推送仍待验 |
| 工具覆盖 | `JOBS_IM_GO`、`JOBS_IM_FZF_BIN`、`JOBS_IM_NATS_BIN`、`JOBS_IM_CLOUDFLARED_BIN`、`JOBS_IM_PG_BIN`、`JOBS_IM_OPENSSL`；只作用于当前任务 |

NATS 秘密仅在实例 `Secrets/`，只通过配置路径启动；JetStream 位于 `Application/JetStream/`，不放 Caches。启动核工具／配置摘要和认证 PING／JetStream，关停先应用、后 broker、再本实例 PG。共享 broker／系统服务和未知端口不接管。

## 四、<span id="access">访问、扫码与生命周期</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

服务与页面检查通过后，终端只显示一份「部署结果」。其中包括设备、系统、内网与公网出口 IP、查询到的地域、电脑时区时间、部署模式、Tunnel 状态、构建归档、连接资料和入口二维码。公网出口及地域查询最多等待 6 秒，无法取得时会显示查询未成功或暂无可用信息。项目官网、后端管理和用户端各显示一个醒目的单行标题和一份可复制的完整 HTTPS 地址。默认局域网调试、穿透回退及 Cloudflare Quick Tunnel 成功后，支持颜色且尺寸足够的交互控制台在三个当前校验通过的 HTTPS 网址下显示黑白二维码。回退恢复局域网地址，运行菜单重试穿透成功时刷新三个入口。终端空间不足、无颜色或重定向时，继续使用完整网址和离线扫码页。离线扫码页按用途显示三张图像，可从运行菜单选择「打开网页二维码」，也可手动打开部署结果所列文件。部署机交互终端在调试实例的后端管理二维码下显示已核对的管理员账户和密码。终端无二维码时紧跟后台网址。适用于本机、局域网、穿透成功和穿透失败回退。连续展示同一入口时只打印一份。正式部署及重定向输出不显示两项，部署日志和 PowerShell Transcript 均不保存账密。换地址时另发新页，旧页及退出后的当前页均标记失效并撤下本轮图像。[二维码组件](./【Windows】部署.ps1/【Windows】部署.ps1)

打印完成后按回车，默认浏览器依次打开项目官网和后端管理，再进入运行菜单。当前 Windows 帐户的 HTTPS 信任检查失败时，脚本输出证书说明并照常打开页面。首次使用局域网 HTTPS 时，核对终端显示的 `TLS/ca.crt` 和完整 SHA256，再运行 `certmgr.msc`，在当前用户的「受信任的根证书颁发机构」导入并从菜单重新打开。撤销时在同一存储按原指纹移除。[Windows 当前用户证书存储](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/inspect-certificates-manage-certificate-stores)

- 各调试访问方式均可从本轮部署机的交互终端查看已核对的管理员账号和密码。经过 HTTPS 信任检查的后台地址用短时单次凭证预填，登录直接使用账号和密码。
- 正式生产环境首次在部署机浏览器创建管理员。终端显示验证器绑定二维码和手动绑定密钥。用验证器扫码或输入密钥，回到后台设置页填写账号、密码、确认密码、可选助记词及当前动态码。配置邮件发送后可验证找回邮箱，完成后自动登录。
- 运行菜单用上下方向键选择项目官网、后端管理、浏览器 Web 用户端、CLI 终端／命令行用户端、「打开网页二维码」或「其他」。回车执行，Esc 收起菜单，收起后按回车或 O 再打开。「其他」提供停止本轮服务并保留资料、查看穿透诊断、重新发送移动端联调文件。在子菜单按左方向键返回。
- 选择<span id="cli-window">「CLI 终端 / 命令行用户端」</span>并按回车后，系统会打开独立的[**命令提示符（CMD）**](https://learn.microsoft.com/zh-cn/windows-server/administration/windows-commands/cmd)窗口。编译进度和客户端交互只在新窗口显示。客户端使用本轮已验证的地址和适用的公开 CA 连接。核对实例后，在 `jobsim>` 输入 `help`，通过[中文菜单](../../项目代码/大前端代码/CLI端代码/README.md#cli-help)选择登录、注册或忘记密码。输入 `help` 可再次打开 [**fzf**](https://formulae.brew.sh/formula/fzf) 菜单，用 ↑／↓ 选择，回车确认，← 或 Esc 返回。若选择器不可用，按编号操作。登录后可管理好友、修改个人资料，或输入 `conversations` [查看会话](../../项目代码/大前端代码/CLI端代码/README.md#terminal-chat)。输入 `quit` 退出客户端，按任意键关闭窗口，服务继续运行。若未能开窗，请检查桌面会话、`cmd.exe`、[**Go**](https://go.dev/) 和磁盘空间后从原菜单重试。原窗口保留部署结果，不接收登录输入。
- 同网调试就绪后，脚本分别尝试向唯一在线的授权 Android 和鸿蒙设备交付资料。Windows 上的 iOS 设备可手动传输。用「其他 → 重新发送移动端联调文件」选择 iOS、Android 或鸿蒙。工具或设备不满足条件时，可按上方路径手动传输。设备直传结果与移动工程是否就绪分别报告。

本地实例的 CA 供对应回环或 Wi-Fi 连接档案验证主机名、SAN、有效期和部署身份，原生端使用实例专用信任。Quick 公网描述使用 `tlsTrust=system`，由系统信任的边缘证书保护，实例 CA 指纹另标为 `originCaSha256`，不能拿回环 CA 当作公网证书。正式域名按系统认可的公有 CA 验证。新公网描述的端侧导入尚未验证，五端验收另记。

本次原生程序在独立进程组及 Job Object 中启动，收据绑定 PID、启动时刻、程序路径／SHA、PG数据目录或 NATS配置SHA。Ctrl+C／正常关闭只回收本次进程，保留数据；父宿主消失时 Job 兜底回收。再次启动先精确停止并等待同项目旧宿主封存，未知 PID、旧无进程组证明、工具漂移或占用端口均保留并拒绝接管，不按名称强杀。控制台、真实关窗、ACL及完整进程树行为须在 Windows 目标机验收。

## 五、<span id="inverse">反部署与原点保护</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

反部署先由 `fzf` 选择「仅停止并保留」（默认）或「进入清理」，最后确认默认取消，选择执行后再以独立空行回车复核。确认清理范围后，按回车进入[共用归零流程](../README.md#database-reset)，输入任意字符再回车跳过。已有实例的部署方向相反，回车跳过，输入字符进入归零。`-Yes` 只跳过普通确认及可选归零，清理范围仍须独立确认。

首次新／空 state 在任何资源写入前记录 `origin.json`，区分原不存在和原有空目录。会话结束、应用／NATS／托管 PG 均停止后封存逐文件 SHA、Windows对象ID／所有者SID／链接数、目录及使用的共享工具路径。反部署持实例外独占锁，仅按清单逐个普通文件／空目录撤回：程序、WebDist、媒体、NATS持久副本、专属业务 PG 和实例生成资料；原有空目录保留。共享 SDK／工具、源码、外部证书原件均不删除。新建但由本地／服务器共同复用的机器工具缓存保留，来源收据记录其范围。

撤回 `frontend-build.json` 前，脚本使用本机已核验的 Node 检查本期移动资料。仅撤回本实例的匹配文件。工具不可用或归属不明时保留资料并提示。仅停止和数据库归零保留构建资料。

旧非空实例没有原点仍可按原 PID 收据停止／备份，但不能“补登记为己有”后删除。未知顶层项、后改文件、链接／junction或其祖先、不同用户 SID、未封存状态、活动反部署、并发写入、备份／解密钥变化均阻断，保留原源和证据。删除前逐步比对剩余快照，已完成部分写入 `undo.json`，重试沿原策略／原备份核对，不悄悄重新备份后清零。

新反部署保留 `Postgres`、`Application`、独立恢复 journal、TLS、Secrets、owner、原点记录、既有备份及匹配恢复钥。跳过归零时业务数据保留，完成归零时物理目录和数据库结构仍保留。外部 PostgreSQL 由维护者管理。保留资源的撤回记为部分反部署，返回退出码 2，后续部署使用新 state 并按恢复合同处理独立恢复域。旧检查点按既定范围及原备份校验续跑。

## 六、<span id="backup">备份与运维子动作</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

`stop`／`backup` 是保留型运维动作，不等同反部署。默认 stop 停止后备份，`stop -NoBackup` 仅停止保留。八域 custom dump 经 pg_restore 清单检查，本项目文件、TLS、NATS持久数据／秘密、必要连接配置及原点一起 CMS AES256-GCM 加密到 state 外。托管 PG 只为 dump 启动本次已核验集群，归档物理文件前完成停止／检查点；非 PG 源SHA不得改变，匹配钥和配置文件不豁免竞争检查。解密载荷须与原载荷SHA逐字一致，并明确含broker清单、8域非空dump／list、配置和实例身份，拒绝重复／越界条目后再登记归档SHA；备份失败保留源和现场，不能继续清理。

恢复私钥默认放在 state 同级 `RecoveryKeys/<实例名>`，加密归档放 `Backups/<实例名>`，可分别用 `JOBS_IM_RECOVERY_DIR`／`JOBS_IM_BACKUP_DIR` 指定；两者不得位于 state 内或互相包含。只允许当前用户的 ACL，设置失败即阻断。外部 PG 维护者须确认本实例各域无其它写者；本入口不代其停服务或备份全服务器权限。加密与解密SHA通过不等同跨库／journal／JetStream隔离恢复演练，未提供覆盖当前journal的自动恢复向导。

## 七、<span id="verification">验证边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[Windows宿主隔离证据](../../.项目相关报告/测试/部署/20261118-成对部署反部署/WindowsOS/summary.json)按实际输入记录：PowerShell解析、两实现一致性、C#桥编译、原点逐文件逆操作、取消、未知／后改／链接、独占锁、失败／中断续行、journal及恢复材料保留、Quick严格origin参数、真实OpenSSL加解密和服务器SAN／密钥校验。宿主夹具明确替换SID／ACL及进程探针，PG dump在相应用例中为注入，不伪装真实Windows数据库。

Windows原生下载／架构与版本探针、ACL、双PG初始化／SQL、控制台／Job／关窗、真实备份恢复、双击菜单、Quick公网及手机读写均待目标环境验收。没有可控Windows目标时，不对用户实例执行部署／反部署来替代验证。

清理清单同时绑定 Windows 文件对象 ID、所有者 SID、链接数与内容 SHA；state／目录同字节换壳、归属变化和多硬链接均阻断。旧清单缺对象身份时保留现场，不自动补领删除权。当前宿主测试使用实际 macOS inode／uid／链接数替身及原生桥编译；Windows FILE_ID_INFO／ACL API 的目标机执行仍待验。

<a id="🔚" href="#前言">返回前言</a>
