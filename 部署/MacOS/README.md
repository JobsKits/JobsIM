# <span id="前言">JobsIM MacOS 原生部署与反部署</span>

<img src="../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、当前交付与入口](#entry)
  - [1.1、学术服务平台的独立 Debug 接入](#host-chat-debug-deployment)
  - [1.2、部署流程图](#deployment-flow)
- [二、环境与外置资源](#environment)
- [三、首次连接与生命周期](#connection)
  - [3.1、同一 Wi-Fi 真机调试](#wifi-device-debug)
  - [3.2、二维码、信任与退出](#connection-lifecycle)
- [四、加密备份与恢复边界](#backup)
- [五、自托管 NATS JetStream](#nats)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：133（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**单独复制**　把整个 `MacOS/` 放在同一期 JobsIM 工程的 `部署/` 下即可。部署、反部署、归零仅需本平台入口及项目源码和依赖。脚本移到工程外时，请将 `JOBS_DEPLOY_ROOT` 设为本期 JobsIM 工程根目录的绝对路径。

## 一、<span id="entry">当前交付与入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

第二个 `fzf` 证书交付面板按 `←` 返回部署模式。部署前归零提示按 `←` 返回本轮最后显示的配置页。反部署清理与归零选项可按屏幕提示逐页返回。返回时会清理上一个页面排队的按键，看到上一页提示后再确认。

此入口在普通用户下原生构建[**Go**](https://go.dev/)与WebDist，创建两个物理独立的 [**PostgreSQL**](https://www.postgresql.org/) 19 集群：业务集群内按 identity、directory、conversation、message、media、control、sync 分七库七用户；journal 位于第二集群。网关同源提供 HTTPS 与 WebDist。当前是可运行开发切片，不能作为生产容量、完整管理后台、强保护或 RPO0 验收。

- [双击部署（快捷入口）](./【MacOS】双击部署（快捷入口）.command)：自述确认后经fzf选择本地调试或正式上线；关闭运行终端将结束本轮服务和两集群。
- [双击反部署（快捷入口）](./【MacOS】双击反部署（快捷入口）.command)先选择仅停止保留或进入清理。确认撤回范围后，按回车进入归零菜单或输入字符跳过。
- [数据库数据归零](./【MacOS】数据库数据归零.command)用于本机受管调试实例，使用 [**fzf**](https://formulae.brew.sh/formula/fzf) 方向键选模式与目录，默认先备份到系统桌面。[操作与数据范围](../README.md#database-reset)
- [部署源码](./【MacOS】部署.command/【MacOS】部署.command)与[反部署源码](./【MacOS】反部署.command/【MacOS】反部署.command)各自内嵌生命周期，不依赖外置状态函数库；动作包括 `check / plan / status / run / sync-iphone / undeploy / backup / stop`。
- [测试与实际记录](../../.测试/部署/MacOS/README.md)、[后端契约](../../项目代码/服务端代码/Go/接口契约/README.md)。

**请先退出本实例的 CLI**，归零会一并删除当前用户默认目录中本实例所有账号的 CLI [**SQLite**](https://sqlite.org/) 数据（含未发送消息）。业务库备份不含这些数据，选择保留或取消归零时不会删除。

```sh
./【MacOS】部署.command/【MacOS】部署.command --check
./【MacOS】双击部署（快捷入口）.command
'./【MacOS】部署.command/【MacOS】部署.command' sync-iphone
./【MacOS】双击反部署（快捷入口）.command
```

<span id="terminal-colors">**终端配色**</span>　双击或在终端执行时，自述与成功结果为绿色，阶段标题、确认提示和失败为粗体红色，风险提示为黄色，版本表为蓝色，工具路径为青色。访问网址用绿色下划线，下载出口用蓝色下划线。样式只加到实际终端的显示内容，重定向、`deploy.log` 和机器读取的地址保持纯文本。脚本不修改终端主题或系统配置。

无参数双击部署或反部署快捷入口时，默认仅对本次运行启用彩色。即使终端继承了空值或非空的 `NO_COLOR`，也能显示彩色提示和符合条件的终端二维码。设置 `JOBS_IM_DEPLOY_COLOR=never` 可关闭颜色，`auto` 会遵循 `NO_COLOR`。直接执行实施脚本或传入参数时默认采用 `auto`。首屏若提示「终端使用纯文本」，可按括号内的原因排查。重定向、`TERM` 为空或为 `dumb`、`PLAIN_OUTPUT=1` 和 Sourcetree 环境始终使用纯文本。

```sh
JOBS_IM_DEPLOY_COLOR=always ./【MacOS】双击部署（快捷入口）.command
```

`check / plan / status` 不联网、不运行工具探针，不创建实例、生成密钥、安装工具或启停资源。`--mode`只供只读计划，正常部署由fzf选择。`--yes`仅跳过普通开场，不能跳部署模式、公开范围或最终清理确认；`--state`指定源码外私密目录，路径含空格可用，目录及祖先不能为链接，不接管陌生非空目录。`stop --no-backup`是仅停保留的运维动作，不代表清理。

### 1.1、<span id="host-chat-debug-deployment">学术服务平台的独立 Debug 接入</span>

学术联合调试只需选择 JobsIMKits 目录，学术部署会自动调用本入口并验证本轮回执。需要独立启动宿主调试服务时，使用 `host-run --yes --state <独立绝对目录>` 运行部署主入口，再将 `ACADEMIC_JOBSIM_READY_FILE` 指向该实例根目录中的 `host-chat-ready.json`。服务只绑定 `https://127.0.0.1:<端口>`，使用独立业务数据库、journal 数据库和 NATS。首次运行自动挑选可用端口。操作者也可通过 `JOBS_IM_HTTPS_PORT`、`JOBS_IM_PG_PORT`、`JOBS_IM_JOURNAL_PORT`、`JOBS_IM_INTERNAL_PORT`、`JOBS_IM_NATS_PORT` 指定端口。重启同一调试实例沿用其已保存端口，换端口时使用另一独立 `--state`。部署复用本机受管工具，待当前 Web 组件经严格 TLS 和字节核验后才宣布就绪。 [MacOS 部署主入口](./【MacOS】部署.command/【MacOS】部署.command) · [学术服务平台部署说明](../../../../学术服务平台/部署/MacOS/README.md#jobsim-deployment-modes)

JobsIM 在标记后的专用实例内生成并配对 `customer`、`customer2` 与 `admin` 的合成聊天账号。凭据存放在该实例的私有目录。`host-chat-ready.json` 为模式 `0600` 的运行期交接文件，包含 `url`、`caFile`、`bearer`、`deploymentId`。宿主后端以专用 CA 验证 JobsIM HTTPS，浏览器和 iOS 模拟器只使用宿主自己的服务地址。关闭宿主运行终端时回收本轮 JobsIM 进程和交接收据，数据库与 CA 随独立实例保留。

部署从同一个 Web 源码目录读取 Node 版本要求、构建页面与核验聊天组件。当前 Web 布局优先，目录不存在时兼容旧布局。[Web 源码路径](../README.md#web-entries)

正式上线独立运行正常 JobsIM HTTPS 实例，通过 `JOBS_IM_HOST_CHAT_CONFIG` 配置真实专用账号，学术服务平台按正式域名和服务端凭据连接。 [服务契约](../../项目代码/服务端代码/Go/接口契约/README.md#host-chat-implementation)

磁盘门禁使用 GB，工具版本和采用路径使用紧凑的蓝色边框表格。已有本机受管调试实例可用回车保留数据，从归零方式菜单选「返回」或按 ← 可重新选择。[终端预检](../README.md#terminal-preflight) · [数据库归零](../README.md#database-reset)

### 1.2、<span id="deployment-flow">部署流程图</span>

[部署包流程图](./【MacOS】部署.command/README.md#deployment-flow) · [反部署包流程图](./【MacOS】反部署.command/README.md#undeployment-flow)

```mermaid
flowchart TD
  A["双击 MacOS 部署快捷入口"] --> M{"选择部署模式"}
  M -->|调试| D["选择局域网或临时公网，确认是否归零"]
  M -->|正式上线| R["配置正式 HTTPS 域名和证书"]
  M -->|取消| X["结束本次操作"]
  D --> T["准备 Go、Node.js、PostgreSQL 等工具"]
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

## 二、<span id="environment">环境与外置资源</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

基础工具包括nc、[**Go**](https://go.dev/)（兼容下限取本轮构建所需模块的 `go.mod` 声明）、[**PostgreSQL**](https://www.postgresql.org/) 配套 bin、[**Node.js**](https://nodejs.org/)／npm、支持CMS AES256-GCM的[**OpenSSL**](https://openssl.org/)、curl与lsof。正常部署查询官方元数据，核对Go、[**fzf**](https://github.com/junegunn/fzf)、Node、[**NATS**](https://nats.io/)及数据库稳定目标，明确选择临时穿透后另核[**cloudflared**](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/)；版本和所需功能都通过才复用。选择器缺失可按[引导锁](./【MacOS】部署.command/【MacOS】部署.command)校验准备，最终采用仍重新查目标。业务依赖先用外置清单副本报告更新。交互终端列出后端可更新版本后，直接回车尝试更新，输入任意字符后回车跳过。回车先验证外置候选。更新阶段在交互终端原地显示目标模块 ZIP 的缓存数量、当前写入的字节数及已用时间。Go 尚未写入 ZIP 时显示正在等待下载或校验。候选版本核对和后端模块测试通过后，永久写入源码 `go.mod` 和 `go.sum`，使用更新后的源码锁构建。检查超时、更新或回归失败、输入结束以及非交互或 `--yes` 模式继续按源码锁构建。二维码模块只报告更新。没有可验证原生数据库包时要求合格候选，不自动跨主版本迁移既有集群。

<span id="tool-cache">**工具缓存与复用**</span>。正常部署会查询官方稳定版本，先检查显式路径、系统工具和用户工具目录。已有版本达标、功能可用时直接运行。核验行中的「实际」与「官方目标」相同且位置指向已有程序时，无需再次下载。

- [**NATS**](https://nats.io/)、[**Node.js**](https://nodejs.org) 与配套的 [**npm**](https://www.npmjs.com/)、[**fzf**](https://formulae.brew.sh/formula/fzf) 及按需启用的 [**cloudflared**](https://github.com/cloudflare/cloudflared) 共用[缓存逻辑](./【MacOS】部署.command/【MacOS】部署.command)。首次准备时按工具、版本和架构保存到 `~/Library/Developer/JobsServices/IMServer/Toolchains/Tools/`。新会话从这里核对安装收据、程序摘要、版本和运行能力。归零或反部署保留共享工具。
- 缺少可用程序或版本落后时，先按官方 SHA-256 核对已有安装包。旧会话留有匹配包时直接使用，保留原文件。没有合格包才下载。安装损坏时用缓存包另建健康副本，同版本并发请求共用安装结果。日志与临时进度文件仍按部署会话隔离。
- [**Go**](https://go.dev/) 继续使用[专用缓存](./【MacOS】部署.command/【MacOS】部署.command)，官方归档通过 SHA-256、版本、原生架构与编译器检查后，安装到 `~/Library/Developer/JobsServices/IMServer/Toolchains/Go/`。 若只存在原工具目录，沿用 `~/Library/Application Support/JobsIM/Toolchains/`。
- 需要固定本机路径时可指定 `JOBS_IM_GO`、`JOBS_IM_NODE`、`JOBS_IM_NATS_BIN`、`JOBS_IM_PG_BIN`、`JOBS_IM_OPENSSL`、`JOBS_IM_FZF_BIN`、`JOBS_IM_CLOUDFLARED_BIN`。显式指定的 NATS 或 Node.js 版本不达标时，按提示更新指定路径或取消指定。前端依赖仍需提前准备，部署入口不自动执行 `npm install`。

新实例使用 PostgreSQL 19.x，支持 `~/Library/Developer/JobsServices/IMServer/Toolchains/PostgreSQL/19/bin/`、Postgres.app 或 Homebrew `postgresql@19`，亦可用 `JOBS_IM_PG_BIN` 指定。现有双 PostgreSQL 18 集群继续使用配套的 18.x 工具。存量实例的两库迁移独立于部署和归零，归零保留数据库结构与物理集群。[Postgres.app 下载](https://postgresapp.com/downloads.html) · [Homebrew PostgreSQL 19](https://formulae.brew.sh/formula/postgresql@19)

`JOBS_IM_NODE` 可指定 Node 可执行文件。未指定时，按当前 PATH、JobsIM 的受管工具目录和 Homebrew 的稳定 `opt/node` 入口发现候选，实际执行 Node 和 npm 探针。选中符合官方目标的候选后，仅将其目录加入本轮部署和子进程的 PATH。所有自动候选均不合格时，才获取并校验本轮官方归档。下载保留目标卷 4 GiB 空间，传输失败后重新核对。空间不足或下载目标写入失败时直接结束重试，诊断路径见本轮输出。

部署脚本用 `-buildvcs=false` 编译依赖解析器和后端，并在可扫码的范围编译离线二维码工具。这些构建省略 [**Git**](https://git-scm.com/) 版本信息，避免采集工作区状态时触发仓库的 Markdown 目录过滤器。依赖检查与各编译阶段显示名称和已用时间。支持原地刷新的交互终端在同一行逐秒更新耗时，行尾显示旋转标记，子命令输出后继续计时。阶段成功或失败时显示实际用时和结果。按 `Ctrl+C` 清除进度行并沿用原中断流程。重定向与纯文本终端仍显示正常业务输出和阶段起止。`deploy.log` 的计时记录保留阶段开始、结束及实际结果，子命令输出沿用各自的诊断路径。

默认 state 是用户 Application Support 下由实际项目路径哈希区分的独立实例目录，不进入源码。`Application/` 存部署身份、应用秘密和媒体；`MainDatabase/`、`JournalDatabase/` 存物理数据库；`TLS/` 存实例 CA 与服务端密钥；`Secrets/` 存操作员／域数据库密码；`Processes/`、`owner`、`receipt.txt` 为归属与进程收据；`Logs/` 为本实例日志。文件使用私密 umask，实例目录700。不得把这些文件提交到 Git 或回显。

| 可配置变量 | 默认／含义 |
| --- | --- |
| `JOBS_IM_DEPLOY_STATE` | 外置实例目录，命令行 `--state` 优先 |
| `JOBS_IM_HTTPS_PORT` | 9443。真机联调绑定 Mac Wi-Fi 的私有 IPv4，其他标准模式绑定 `127.0.0.1` |
| `JOBS_IM_PG_PORT` / `JOBS_IM_JOURNAL_PORT` | 16543 / 16544，数据库只绑定127.0.0.1 |
| `JOBS_IM_INTERNAL_PORT` | 18101，按Go源码动态发现角色，当前连续九个内部端口 |
| `JOBS_IM_PUBLIC_HOST` | 本地证书SAN主机；服务器模式从显式HTTPS origin取得主机，仍只监听回环 |
| `JOBS_IM_PUBLIC_URL` | 服务器模式须明确提供 HTTPS origin。本地真机联调由脚本生成 Wi-Fi HTTPS 地址，临时穿透采用实际 Quick 地址 |
| `JOBS_IM_TLS_CERT` / `JOBS_IM_TLS_KEY` / `JOBS_IM_TLS_CA` | 服务器模式的真实SAN证书、匹配私钥和信任链，不覆盖不匹配的旧TLS |
| `JOBS_IM_BACKUP_DIR` | `~/Documents/JobsIMBackups/实例名`，必须位于 state 之外 |
| `JOBS_IM_RECOVERY_DIR` | state 同级 RecoveryKeys/实例名，必须与数据、加密归档分开保管 |

端口冲突会拒绝运行，不杀占用者。两个 [**PostgreSQL**](https://www.postgresql.org/) 集群仅监听回环 TCP，所有管理、备份和应用连接均显式使用 `127.0.0.1`；不创建 Unix socket，因此实例目录包含中文、空格或较长路径时不受 MacOS Unix socket 路径上限影响。既有 `Sockets/` 目录保留，不迁移数据库或修改已有密码。

<span id="instance-location"></span>**实例位置与从零部署**

- 新实例位于 `~/Library/Application Support/JobsSoftwareProjects/IMServer/Instances/<实例名>`。清空桌面应用的 Build 目录时，若卸载工具提示清理关联文件，请保留服务器数据、工具和密钥。旧实例仍可在 `~/Library/Application Support/JobsIM/Instances/<实例名>` 原址使用。两处出现同名实例时，请核对后用 `--state` 明确选择。
- 选择「本地调试」和访问方式后，若原引用还在但整个调试实例已缺失，选择「从零部署新的调试实例」会创建空数据库和新证书。默认取消。检测到残留实例、同名正式实例、显式指定其他路径或使用 `--yes` 时不会自动切换。
- 新服务通过健康检查、写好连接文件后，脚本将旧引用留存为 `.jobsim-local/previous-*.ref`，再更新 `.jobsim-local/instance.ref`。旧备份单独保留。旧账户和附件不会导入，请重新注册并重新构建绑定旧身份的调试应用。
- 后续重开先加密备份，再沿用当前实例和证书。移动同一工作树时保留私有引用，由脚本核对原部署身份和路径归属。

从原工程调整为[分期目录](../README.md#edition-state)后，先在基础版执行 `status`。看到工作树移动提示时，双击部署并选择「仅局域网」，保留数据，等本轮服务就绪。`check`、`plan`、`status` 可用 `--mode server` 查看正式实例路径。原文件在实例的 `.Deployment/owner-relocation.*/owner` 中留存。部署入口核对并更新收据与资源登记，反部署仍按登记的原归属处理。

MacOS 实例原点收据 `.Deployment/origin` 核对当前用户、实例路径以及卷 UUID 和 inode。同卷、同目录的设备编号变化不影响新格式收据。旧格式收据在下一次确认操作并持有实例事务锁后核对原实例。旧设备编号变化时，再核对已绑定的部署 ID 和登记的全部顶层资源。校验通过才更新原点格式，原资源登记保留。`check`、`plan`、`status` 不迁移收据。校验失败时停止操作并保留现场。

## 三、<span id="connection">首次连接与生命周期</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

健康检查通过后输出用户 URL、deploymentId、信任信息及本轮公开连接描述 `connection.json` 的实际路径。该文件提供地址和公开实例信息，口令和令牌仍由原有凭据储存管理。

终端日志只显示一份「━━━━━━━━━━ 部署结果 ━━━━━━━━━━」。同一位置集中列出设备、系统、网络与时区、模式与穿透、网页、构建、证书和连接资料。项目官网、后端管理、用户端依次显示一次标题和完整 HTTPS 网址。随后列出 [JobsIMKits 和 JobsMobileDB](../../.官网/README.md#self-hosted-sites) 两条同源网址。脚本会检查五个页面和四个脚本，检查通过后公布地址。支持彩色的终端用单行粗体红字突出标题。调试模式的彩色交互终端在三个已校验的网址下分别显示黑白二维码。默认局域网或穿透回退时使用同网 HTTPS 地址，穿透成功时使用临时公网 HTTPS 地址。按实际行列选择整方格或紧凑码。较矮而够宽时仍输出整方格，窗口放大后可在终端滚动记录中查看完整码。可扫码的运行同时提供一个本地网页二维码路径。部署机的交互调试会话在后台卡片内醒目显示已复核的「管理员账户」和「管理员密码」，包含成功穿透及回退。正式上线和重定向输出隐藏两项。部署日志与二维码文件只保留公开入口。正式首次创建显示终端验证器二维码及手动绑定密钥，按回车通过默认浏览器打开项目官网和后台，再进入运行菜单。「其他」支持按左方向键返回，包含保留资料的停止操作、穿透诊断、iPhone／Android／鸿蒙资料补送。运行菜单直接提供「打开网页二维码」。

在运行菜单用 ↑／↓ 选择<span id="cli-window">「CLI 命令行用户端」</span>，按回车打开独立的[**终端**](https://support.apple.com/zh-cn/guide/terminal/welcome/mac)窗口。首次打开时在新窗口编译，本轮再次打开会复用已编译的客户端。客户端沿用本轮已验证的地址和适用的公开 CA。核对实例后，在 `jobsim>` 输入 `help`，通过[中文菜单](../../项目代码/大前端代码/CLI端代码/README.md#cli-help)选择登录、注册或忘记密码。输入 `help` 可再次打开 [**fzf**](https://formulae.brew.sh/formula/fzf) 菜单，用 ↑／↓ 选择，回车确认，← 或 Esc 返回。若选择器不可用，按编号操作。登录后可管理好友、修改个人资料，或输入 `conversations` [查看会话](../../项目代码/大前端代码/CLI端代码/README.md#terminal-chat)。用 `quit` 退出客户端，原窗口的部署结果和运行菜单仍可查看，服务继续运行。若系统无法自动开窗，请按提示在另一个终端窗口运行本轮的一次性启动文件。若创建文件失败，请检查本轮目录的权限和可用空间。

「本地调试」使用当前 Wi-Fi 的私有 IPv4，手机及模拟器复制终端打印的实际 HTTPS 地址与端口，或用菜单打开用户网页。回环用于内部服务。iOS、Android 和鸿蒙均见[同一 Wi-Fi 真机调试](#wifi-device-debug)。

「本地调试访问方式」默认选择「局域网 IP（同网真机，默认）」。需要临时公网访问时，选择「局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）」。两项均先严格验证局域网 HTTPS、构建 Web 并生成同网连接资料。选择 Tunnel 后，脚本再单独请求公开确认，查询 `cloudflared` 官方稳定版，校验安装或尝试更新。更新未完成时可复用通过回源能力复检的本机候选。隧道以本实例 CA 和实际 Wi-Fi IP 校验 HTTPS 回源。取得真实网址后，同一实例的 Go 网关改用公网浏览器地址，独立 PG、NATS、实例身份和局域网连接资料继续保留。cloudflared 注册连接后，脚本在 60 秒内重试公网探测中的临时 DNS、连接或边缘网关错误。支持原地刷新的终端在同一行显示「已等待 N 秒 / 60 秒」和旋转标记，探测结束后终端和日志显示本次用时。临时穿透任一步骤等待超时且进程仍在运行时，交互终端用 `fzf` 选择继续等待当前进程、重新建立穿透或回退到局域网。进程退出后只提供重建和回退，并在域名申请被限流时显示 HTTP 429。重建先停止本轮旧隧道，Esc 回退。未取得可用公网地址时保留同网服务，局域网官网和后台按回车或从菜单打开。公网 API、实例身份及页面验真通过后，按回车打开 Tunnel 官网和后台。浏览器可使用公信证书。穿透失败或结束时恢复已验真的局域网入口。运行菜单可选择「查看穿透诊断」，或选择「开启临时穿透（需另行确认公开）」重试。诊断含网络预检、cloudflared 日志及公网探测记录。公网连接描述使用系统信任，回源 CA 指纹记录在 `originCaSha256`。正式上线使用明确的域名、带端口的 HTTPS 地址、匹配的私钥与公信链，由部署方配置解析、反向代理和公网可达性。

移动端默认读取[本期构建资料](../README.md#mobile-build-handoff)，也可通过 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 显式指定 `frontend-build.json`。已装客户端可直接导入同网连接描述 `phone-connection.json` 和公开 CA。启用 Tunnel 后，`connection.json` 和网页菜单跟随验真的公网地址。三端同网联调继续使用首次结果中的 `phone-connection.json` 和公开 CA，公网结果提示参照前面的同网资料。仅局域网运行时可在运行菜单选择「临时分享公开 CA（ngrok）」，用已安装的 ngrok 及本轮认证单独确认后分享证书，最长 10 分钟，证书指纹以可信部署终端为准。

默认本地调试沿用当前工作树的原实例目录。正式上线默认使用该目录旁的 `-server` 实例目录，可显式指定状态路径。对指定正式实例执行维护或反部署时，用终端打印的实例路径作为 `--state`。

### 3.1、<span id="wifi-device-debug">同一 Wi-Fi 真机调试</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 让 Mac 和要调试的手机接入同一 Wi-Fi。双击部署入口，选择「本地调试（同一 Wi-Fi 真机）」及默认「局域网 IP（同网真机，默认）」。两个调试选项都会核验同网 IPv4 和 HTTPS，终端显示可复制的实际地址。支持样式的终端给 URL 加绿色下划线。
- 看到「移动端构建资料已就绪」后，手动运行 iOS、Android 或鸿蒙任一端。未连接手机也可准备三端工程。ADB、HDC 分别在只有一台已授权目标时尝试将两份中文名文件送至 Android 下载目录和鸿蒙文档目录中的独立子目录，回读核对后显示路径。
- 健康检查通过后，终端显示本轮同网 `phone-connection.json`、公开 `ca.crt`、局域网下载 URL、完整 SHA256 指纹及六位「iOS Debug 同 Wi-Fi 证书联调码」。唯一已配对的实体 iPhone 和目标 JobsIM 文件容器可用时，脚本会尝试在 iPhone 的 JobsIM 文件区写入 `部署地址.json` 和 `信任证书.crt`，结果与目录见终端。两份新文件都从手机读回并核对后，脚本才尝试用已安装的 `ios-deploy` 逐个清理能确认归属的旧交付，工具从 PATH 或当前 Flutter SDK 缓存查找。旧目录须符合脚本生成格式且只含一对标准旧文件，连接收据与公开 CA 均须读回验证。旧目录清空后才可移除。根目录旧 `connection.json` 须和本轮描述逐字节一致。工具缺失、无法核实或清理失败时，终端报告保留或未完成。浏览器已经信任签发 CA 时，可使用终端上现有网关的 HTTPS 下载链接。首次尚无信任时，从部署机按所列路径取两份公开文件，经设备文件传输保存到手机。
- 保持同 Wi-Fi 部署终端开启。iPhone 稍后连接、重连或 JobsIM 安装／重装后，后台会按间隔核对并补送缺失资料。当前容器内已经核对一致的资料可直接使用。也可用运行终端菜单的「其他 → 重新发送移动端联调文件 · iPhone」。对仍在运行的既有同网实例，可在另一个终端运行新版部署入口的 `sync-iphone`，通过收据和 HTTPS 核验后补送，当前服务继续运行。
- 配对 iPhone 安装支持自动联调的 JobsIM Debug 后，部署脚本会通过配对开发通道将本轮局域网 URL 和公开 CA 一起写入 App 私有文件区，由你手动打开或切回 JobsIM。App 进入前台及前台运行期间会自动检查新交付。仅在当前未配置服务器或正使用局域网调试地址时，才会在严格验证 HTTPS 和部署身份后同时更新生效服务器与实例信任。「已交付」只表示文件读回已核对，连接结果在 App 内确认。如系统请求访问本地网络，允许 JobsIM 访问。
- 使用手动方式时，在 iPhone 的 JobsIM 登录页点右上角齿轮，打开「服务器连接」，再点右上角的导入图标。选择直传的 `部署地址.json` 和 `信任证书.crt`、局域网下载的 `connection.json` 和 `ca.crt`，或从部署机拷贝的同网 `phone-connection.json` 及 `ca.crt`。也可在连接页手输 HTTPS 地址，再通过「更多设置 → 实例专用证书信任」选本轮公开 CA。
- 六位联调码用于 **iOS Debug 手动导入 CA**。当地址是带明确端口的同网私有 IPv4 HTTPS 地址，选择 CA 后可在「输入可信 Mac 终端上的 6 位局域网校验码，或完整 SHA256 指纹」弹窗输入终端所示短码。随后检查弹窗显示的地址及完整 SHA256，确认实例信任并点「验证并连接」。已自动联调成功的配对 Debug 可直接连接。从网址导入 CA 使用完整 SHA256。如系统请求访问本地网络，允许 JobsIM 访问。
- 如需用 Safari，先传入并手动安装同一公开 CA 证书，再在「设置」→「通用」→「关于本机」→「证书信任设置」中为该证书开启完全信任。JobsIM App 使用上一条的实例专用信任。 [Apple 的手动证书信任指引](https://support.apple.com/zh-cn/102390)
- 局域网仅开放这一个 Wi-Fi 地址的 HTTPS 网关。数据库、NATS、内部 Go 角色仍在回环，临时穿透由独立模式控制。当前 IP 已在有效证书的 SAN 中时复用证书，缺少该 IP 时用原 CA 和服务端密钥签发本轮临时证书，原实例数据、CA 和基准 TLS 文件保留。Wi-Fi 地址变化时重新启动局域网模式并导入新一轮的连接文件，或手工填写新日志中的地址。

### 3.2、<span id="connection-lifecycle">二维码、信任与退出</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

Wi-Fi 真机调试、有效的临时穿透和配置了真实地址的服务器模式使用[离线二维码编码器](./【MacOS】部署.command/【MacOS】部署.command)。部署后可从运行菜单选「打开网页二维码」用默认浏览器查看三张图片，或复制终端中唯一的本轮 `AccessQR/index.html` 路径手动打开。页面与对应 SVG／PNG 文件可离线读取，扫码地址仍须服务在线。切换或回退入口时，新地址写入独立页面，旧页和会话结束后保留失效说明。无图形会话或图片／浏览器失败时可复制完整 HTTPS 网址。仅本机回环显示本机网址。正式管理员私有验证器二维码沿用独立的终端显示与手动密钥。

部署／反部署选择与运行中的网页菜单均使用终端备用屏全屏绘制；调整窗口尺寸时只重绘菜单，退出选择后归还原终端屏幕。Esc只收起网页菜单，回车重开；Ctrl+C由菜单明确传回中断标记，再沿原控制器收尾本轮资源，不能把选择器的普通取消误当停止。既有工具先以只读过滤校验全屏和按键动作能力，不升级机器上的fzf。菜单缩放、选择和中断的限定证据见[专项报告](../../.项目相关报告/测试/部署/MacOS/20261118-终端菜单缩放/README.md)。

已打开的部署控制器不会重新载入修改后的脚本；Esc收起再回车仍使用该会话内的原函数。后台补送和新增菜单入口随下一次正常部署启动生效。可从另一个终端执行新版 `sync-iphone` 给已运行的同网实例补送。旧会话画面残留时可先Esc收起，再使用Terminal的⌘K清屏，回车重开；这仅清理当前显示，继续缩放仍可能出现旧表现。暂停菜单并非Shell提示符，不要向其中输入`clear`当作命令执行。

由可信部署终端取得并核对 CA／指纹，原生端只在对应连接档案内信任该 CA，仍校验 SAN、主机名与有效期。MacOS 用默认浏览器打开已通过部署校验的 HTTPS 页面。系统信任检查失败时也会打开页面并显示证书指纹和信任步骤，由浏览器继续验证证书。后台预填仅在系统信任检查通过时签发。脚本不修改系统全局信任。自签 CA 私钥属于本实例维护者，CA 公钥可交给客户端核对；反部署后需由维护者按受控记录手动清理曾安装的浏览器／系统信任，不自动删除机器全局证书。

TLS 首次生成先写实例内私有 `.TLS-pending.*` 目录，补齐 CA 的签证用途／SKI 与服务端 SAN、serverAuth、KeyUsage、SKI／AKI，严格验证通过后才提交。失败保留 pending 与私有日志，不把半成品放入生效的 `TLS/`；已有有效材料逐字节复用，残缺或未知材料保留并阻断。旧证书未通过严格验证时不自动换根：先备份并核对 CA 指纹、有效期与扩展，CA 合格才可按原 CA 受控重签服务端证书；CA 本身不合格时需要另行安排客户端信任迁移，不能仅重签服务端便声称修复。

运行终端保持前台；Ctrl+C／TERM／退出会回收本轮匹配的服务与两集群。停止时核对 PID、启动时间、命令路径、项目收据和物理集群标识，拒绝强杀陌生进程。部署、停止和归零会核对本实例原点、锁文件身份及原持锁 PID。只有能证明原进程已退出时，入口才恢复遗留锁并记录旧 PID。活动或归属不明的锁保留现场。事务失败时保留日志、密钥和数据供诊断。

## 四、<span id="backup">加密备份与恢复边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

已有实例重启前会自动备份。单独执行 `backup` 或默认的 `stop` 会暂停实例，完成后保持停止。脚本逐库导出七个业务库和独立 journal，用 `pg_restore --list` 检查目录，连同实例收据、应用与媒体、TLS 和 Secrets 加密写入 `.cms.partial`。核对解密清单、生成 SHA-256 摘要，并复查来源和事务锁后，才发布 `.cms` 并移除本轮暂存。

**如果备份中断，请先保留现场。**

- 遇到 `Cannot stat` 或 `Couldn't visit directory`，先核对原实例目录和挂载卷。若原路径或事务锁已被替换，脚本会跳过该路径的服务收尾和解锁。不要删除 `Lock` 或工作树中的 `.jobsim-local/instance.ref`。
- 在终端显示的备份目录中保留隐藏的 `.staging-*`。其中的 `.dump` 是未加密的数据库导出，可能不完整。请限制访问，不要外发。单个 `.cms.partial` 或旧版缺清单、摘要的 `.cms` 均不能作为完整备份。
- 恢复私钥默认在 `<实例父目录>/RecoveryKeys/<实例名>/key.pem`，可由 `JOBS_IM_RECOVERY_DIR` 指定其他目录。请将匹配的原密钥单独离线保管。丢失后，新生成的同名密钥无法解密旧归档。

备份包含独立 journal 的导出以供取证／重建，但**不允许将当前 journal 随业务库回滚**。目前没有自动恢复／升级迁移／回滚向导；加密归档可解密、dump 可列目录，仅证明归档结构有效，不等于数据库恢复、媒体完整性、恢复后旧 epoch／会话拒绝或跨机恢复已通过。恢复应在隔离环境按后端受控恢复合同继续实现并验证；不要直接覆盖当前业务目录或独立 journal。此入口运行账号兼具其域数据库建表／迁移权限，尚未宣称生产级迁移账号与运行账号分离。

反部署先以 `fzf` 选择「仅停止并保留全部资料」（默认）或「进入反部署清理」。清理分支独立确认撤回范围后，按回车进入[共用归零流程](../README.md#database-reset)，输入任意字符再回车跳过。已有实例的部署方向相反，回车跳过，输入字符进入归零。新反部署保留 MainDatabase 和 Application，既有反部署断点沿用此前已确认的计划。

只删除原点标为本实例新建且身份相符的业务库、程序、媒体及运行资源。独立 `JournalDatabase`、`Application/instance.json`及其父目录、`Secrets`、`TLS`、外置备份、恢复私钥和归属审计默认保留；销毁独立恢复事实及匹配钥须另行授权，backup／clear都不能扩大到此范围。清理成功仍报告 `partial`，不称完整还原部署前环境；复用或未知资源保留，缺有效原点的旧部署不能追认清理资格。

持本实例事务锁，仅停PID/启动时间/命令与物理集群身份相符的进程。新建的冷态快照核卷 UUID 与 inode、文件SHA和目录全集，链接、未知顶层及并发变更阻断；只逐项unlink/rmdir，不递归清空state。断点在 `.Deployment/undeploy`，续跑只处理原计划，不能重备份或重新初始化扩大范围。已有旧版反部署快照保留原校验条件，设备编号不匹配时暂停，保留尚未清理的资源。部署发现断点或受保护遗留即拒绝新建业务库。只有匹配当前实例的本机reference才移除，共享工具、源码及用户全局信任不处理。

governance占用第八个内部端口（base+7），其独占schema映射到identity数据库并纳入identity.dump，不额外建同名数据库。Go安全恢复工具的单业务库演练不覆盖多业务库聚合恢复，当前没有跨库自动恢复向导。

## 五、<span id="nats">自托管 NATS JetStream</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

NATS按可验证稳定目标优先复用健康既有工具，必要准备先校验来源及SHA；不可验证就明确失败，不调用全局包管理器或关闭同步冒充成功。`check / plan / status`只读源码角色、路径与收据，不运行版本探针、生成token/配置/JetStream或启停broker。

| 变量 | 默认与限制 |
| --- | --- |
| `JOBS_IM_NATS_BIN` | 既有可执行文件；默认查询 PATH，MacOS 还可发现唯一用户受管 NATS 分发 |
| `JOBS_IM_NATS_PORT` | 4222，只监听 `127.0.0.1`，必须与所有动态角色／PG／HTTPS端口不同 |
| `JOBS_IM_NATS_URL` | `nats://127.0.0.1:4222`，必须与本次端口一致；不接管外部broker，不含认证信息 |
| `JOBS_IM_NATS_TOKEN_FILE` | `Secrets/nats.token`，只能指定本实例Secrets内普通文件；值不进argv／日志／环境 |
| `JOBS_IM_NATS_MAX_FILE_BYTES` | 536870912（512MiB），可显式调大；后端单实例stream上限256MiB，额外空间仍需磁盘预算 |
| `JOBS_IM_NATS_MAX_MEMORY_BYTES` | 33554432（32MiB），可显式调大；不是整个宿主资源限制 |

配置 `Secrets/nats.conf` 与 token 一并私有保存，broker只接受 `-c 配置路径`。持久数据为本实例 `Application/JetStream/`，从不写入Caches／临时目录；既有数据缺token、配置不一致、PID／启动时间／工具／配置摘要不匹配均保留并拒绝接管。端口被占不按名称或端口杀进程。启动先验真配置、认证PING与JetStream标志，再启动Go；停止先应用，后broker，数据保持。

当前Go入口发现9个内部角色（identity、directory、conversation、message、media、control、journal、governance、sync）＋gateway；内部端口按源码顺序动态预检，当前是base至base+8。governance schema位于identity库，sync使用独立库，共8个物理业务／日志域数据库。Go进程仅接收无秘密NATS URL和token文件路径；后端自行建立带部署身份的JetStream流与durable消费者，不将HTTP补偿回放当成NATS替代。

默认备份先停应用与broker，归档明确包含全部域dump、独立journal导出、`Application/JetStream`、私有NATS配置／token及broker范围清单；缺原收据、未证实已停或配置漂移时拒绝标完整。broker归档不是两份PG dump能替代的，解密目录验真也不等于JetStream／跨库恢复演练；恢复在隔离环境核验，不能覆盖当前journal或用旧broker事件绕过当前owner权限／epoch。

官方依据：[NATS配置](https://docs.nats.io/reference/config/)、[运行JetStream](https://github.com/nats-io/nats.docs/blob/master/running-a-nats-service/running/README.md)。实际采用版本及其官方目标由每次正常部署查询，不把固定版本或历史专项当作任意时间的最新版。

候选八域CMS协调恢复使用 `jobsimops --mode deployment-restore-plan|deployment-restore --deployment-spec <私有spec>`；路径相对spec解析，实际写入须 `--offline`。目标原入口只读 `restore-layout.conf`取端口，`restore.pending`时拒启动。最新current ledger交接、旧broker隔离重建及当前未完成实测边界见[恢复候选](../../.项目相关报告/实现进度/20261116-剩余能力闭环/服务端恢复.md)，不能据此将`safe_restore`标为已验。

<a id="🔚" href="#前言">回到首页</a>
