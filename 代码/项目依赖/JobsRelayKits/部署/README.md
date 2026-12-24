# JobsRelayKits · 环境准备与双模式部署需求

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、各端交付矩阵 · R12](#targets)
- [二、先准备运行环境，再部署](#workflow)
- [三、两种模式的区别](#modes)
- [四、健康判定、升级与反部署](#rollback)
- [五、当前脚本参数与验收](#commands)
- [六、同机多节点操作与证据](#nodes)
- [七、实测与限制](#limits)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：142（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**已提供独立部署和反部署脚本。** 先按目标主机选择入口。下列命令和模式说明对应当前实现，后文保留完整交付目标。未修改系统路由、防火墙或证书信任。当前本机验证范围见[实测与限制](#limits)。

## 一、<span id="targets">各端交付矩阵 · R12</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[MacOS](./MacOS/README.md) · [Windows](./Windows/README.md) · [Ubuntu](./Ubuntu/README.md) · [Debian](./Debian/README.md) · [Rocky Linux](./RockyLinux/README.md) · [Alibaba Cloud Linux](./AlibabaCloudLinux/README.md) · [RHEL](./RHEL/README.md) · [CentOS Stream](./CentOS/README.md)

```shell
# MacOS 从本目录运行。离线体检不会下载依赖。
./MacOS/【MacOS】双击部署（快捷入口）.command --check --offline
./MacOS/【MacOS】双击部署（快捷入口）.command --debug --site
# 在另一终端复验双向转发并停止
./MacOS/【MacOS】双击部署（快捷入口）.command --status
./MacOS/【MacOS】双击反部署（快捷入口）.command --stop
```

**实现参考**　[JobsIM 的部署入口](https://github.com/JobsKits/JobsIM/blob/main/部署/README.md#systems)和[本机流程](https://github.com/JobsKits/JobsIM/blob/main/部署/MacOS/README.md)，独立实现本组件的检查、安装、升级、诊断和恢复。部署成功要以实际转发或组网结果为依据。

> 前六种沿用 JobsIM 平台范围。后两种来自工程部署规范。具体版本、架构和通过情况按实际机器补填。下表为目标矩阵，具体入口和已实现能力见各系统说明。

| 目标系统 | 快捷入口与执行方式 | 本机调试 | 服务器线上 | 已验版本和架构 |
| --- | --- | --- | --- | --- |
| [**MacOS**](https://www.apple.com/macos/) | 双击 `.command`，原生脚本 | 本机服务、设备代理、浏览器 | 核验目标后部署，长期常驻另评估 | Darwin 27.3.0 arm64，本机 |
| [**Windows**](https://www.microsoft.com/windows/) | 双击 `.cmd` 转交 [**PowerShell**](https://learn.microsoft.com/powershell/) | 桌面 10／11 分测 | [**Windows Server 2025**](https://learn.microsoft.com/windows-server/get-started/whats-new-windows-server-2025) 单独验收 | |
| [**Ubuntu**](https://ubuntu.com/) | 原生 Shell，图形环境另附 `.desktop` | 隔离实例 | 系统服务 | |
| [**Debian**](https://www.debian.org/) | 同上，独立实现与复验 | 隔离实例 | 系统服务 | |
| [**Rocky Linux**](https://rockylinux.org/) | 同上，目录沿用 `RockyLinux` | 隔离实例 | 系统服务 | |
| [**Alibaba Cloud Linux**](https://www.alibabacloud.com/en/product/alibaba-cloud-linux) | 同上，适配无桌面环境 | 隔离实例 | 系统服务 | |
| [**Red Hat Enterprise Linux**](https://www.redhat.com/en/technologies/linux-platforms/enterprise-linux) | 独立 Shell 与快捷入口 | 隔离实例 | 系统服务 | |
| [**CentOS Stream**](https://www.centos.org/centos-stream/) | 独立 Shell 与快捷入口，按规范评估 10 系列 | 隔离实例 | 系统服务 | |

各端完整目标包括一个部署实现、一个配对反部署实现、明确标注的快捷入口、平台说明、可编辑流程图和独立测试。快捷入口只转交，不复制逻辑。命令行支持无人值守前置检查，缺失关键选择时报告未执行，禁止静默放宽策略。

**设备端与网页**　桌面代理需单独验证虚拟接口权限、启停、换网与路由清理。浏览器验证直连接入、仅中继及实际数据。移动端按 JobsRemote 的 [**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 和[**鸿蒙**](https://developer.huawei.com/consumer/cn/) 范围评估，按承诺端交付构建、签名检查、安装和撤回入口，模拟器与真机分验。手机接入服务器的两套环境，服务器部署脚本在管理机或目标主机执行。移动端能打开网页不能替代原生隧道能力验收。

## 二、<span id="workflow">先准备运行环境，再部署</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```mermaid
flowchart TD
    Start["平台快捷入口"] --> Mode{"选择本机调试或服务器线上"}
    Mode -->|本机调试| Dev["隔离目录、调试凭据和访问范围"]
    Mode -->|服务器线上| Prod["核对目标主机、域名和操作权限"]
    Dev --> Check["扫描主机、核对版本与必需能力"]
    Prod --> Check
    Check --> Plan{"依赖是否满足？"}
    Plan -->|缺失或不兼容| Fetch["显示来源和变更范围，下载并校验"]
    Fetch --> Verify{"安装或升级后复检"}
    Verify -->|失败或取消| Restore["清理本轮临时项，恢复旧版本并说明原因"]
    Plan -->|满足| Ready["备份配置，交接本项目旧实例"]
    Verify -->|通过| Ready
    Ready --> Launch["按选定角色启动"]
    Launch --> Test{"入口、转发、策略与路由探针"}
    Test -->|失败| Restore
    Test -->|通过| Report["按角色列出可用入口、证据与运行菜单"]
```

- **启动确认**　按平台显示本次操作范围。交互终端用绿字说明范围、红色加粗提示确认，纯文本保留同样的提示。此处仅空回车继续。模块输入另按目录规则处理，网络变更、清理数据各有独立确认。
- **识别**　先选环境、主机和角色，再检查系统版本、CPU、架构、磁盘、用户权限、现有进程、端口、证书、时钟、域名解析和网络能力。按角色增加虚拟接口、路由权限、持久化存储和备份目录检查。支持不下载、不安装、不改网络的只读体检。
- **清单**　按角色和架构维护受控清单，逐项显示现有版本、官方最新稳定版、项目兼容范围、拟用版本、来源及校验依据。区分运行库、构建工具、系统服务、私网组件与可选诊断工具。已有健康缓存仍核对新版。部署与升级按实例互斥，同一依赖按版本和架构隔离缓存，防止并发替换。无法查询时明确标为未知。
- **准备**　默认预构建包。源码构建才准备 [**Rust**](https://www.rust-lang.org/)、[**C++**](https://isocpp.org/) 工具链与构建依赖。缺少组件时按计划下载并校验签名或可信摘要，再安装到机器或用户级受管目录。已安装工具先核对可复用性，升级前说明影响、备份和恢复方式，由部署者选择。禁止顺带全局升级或改写项目依赖锁。
- **验证**　下载中断、摘要错误、架构不符或安装失败时禁止启用新版本。可回滚到已验旧版本，重新核验实际运行路径和能力。记录实际版本、来源和改动清单，避免把安装命令成功当作环境可用。
- **交互**　普通环境工具仅有一个可用候选时自动复用，多项展示来源供选择。MacOS 与 Linux 可用 [**fzf**](https://github.com/junegunn/fzf) 支持方向键、空格、回车和 Tab。升级须明确选择，回车默认保留已兼容版本。域名或凭据确需输入时专门提示。支持上一步、取消、非交互参数和重复执行。中文、空格路径及不同工作目录均要测试。
- **模块目录例外**　[下游部署](./模块路径与成功记录/README.md#questions)不适用工具自动选择。只有一条成功记录也要逐项回车，缺失或无效时要求重新输入。成功记录从属于[整次部署](./模块路径与成功记录/README.md#commit)，每次更改部署脚本都按[路径用例](./模块路径与成功记录/README.md#cases)复核。
- **反馈**　阶段内显示用时、真实进度和活动指示。完成用绿字加状态文本，纯文本日志保留相同语义。只接管经路径、实例和进程身份核验的本项目服务，端口被占时提供更换或退出。

## 三、<span id="modes">两种模式的区别</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 环节 | 本机调试 | 服务器线上 |
| --- | --- | --- |
| 目标 | 默认仅本机。可明确选择局域网真机或临时网页联调 | 在目标机执行，或由已授权管理机选定远端执行。变更前展示主机、环境、版本和影响 |
| 数据 | 独立端口、目录、临时身份、虚拟地址池及示例数据 | 独立密钥、正式身份、持久化数据、日志和备份，不读取调试凭据 |
| 接入 | 管理及测试页面使用 HTTPS。受信本机可预填临时测试账号，保留手动登录。远程访问隔离凭据 | 先核实域名、证书链、权限及到期检查，关闭测试预填和示例账号。管理端限制来源 |
| 网络 | 回环中继测试仅开放隔离测试目标。跨设备先核实可达地址 | 核对公网映射、监听地址、中继地址池、允许对端、转发端口段及访问限制。策略不符停止上线 |
| 运行 | 前台显示日志，关闭本次调试时回收临时服务与接口 | 受控服务托管，离开部署终端保持运行。先小范围验证，再放量 |
| 验收 | 本机合成数据、虚拟网卡授权路径和拒绝路径 | 从另一网络验证 TLS、分配、真实双向转发、策略撤销和恢复，网页可用仅代表该入口正常 |

**可选网页联调**　桌面调试保留 [**Cloudflare Tunnel**](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/) 选项，仅用于获准的调试网页或接口。单独验证 UDP、中继媒体和私网隧道。穿透失败保留健康本机服务，明确选择并确认降级后才把局域网或回环作为本轮结论。退出只回收本次隧道。

**网络变更**　涉及新建虚拟接口、调整路由、防火墙或证书信任时，先显示精确差异、影响范围与恢复步骤。未经明确选择不修改系统默认路由、全局代理、已有私网、管理连接或其他项目服务。若变更可能切断管理通路，先验证备用管理通路与回滚条件。

## 四、<span id="rollback">健康判定、升级与反部署</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **按角色验证**　检查管理端登录、设备登记、地址及策略下发。中继须能取得分配和实际转发，还要证明越权被拒。只装中继时不把未选的私网角色计入成功。各验证结果区分通过、失败、未测与不适用。
- **部署结果**　按实际存在的用户端、管理端、官网与中继节点分组显示。网页给出可复制链接、本地生成且无秘密的二维码及启动方式。协议端点单列地址和传输类型。禁止打印共享密钥、原始令牌或配置私钥。只自动打开已通过检查且纳入本次部署的官网。
- **运行菜单**　查看状态、日志、版本、重启、排空、备份、恢复、升级、回滚和退出。先停止接收新分配，再等待存量释放。变更前记录旧版本和数据格式，健康检查失败切回兼容版本，验证吊销记录不回退。
- **反部署**　按“仅停止并保留”“移除本实例”“另行清理数据”分开。展示归属清单后确认。恢复本次自建接口、路由、服务和规则。保留共享工具链、原有私网和用户数据。若启用数据库，数据归零须独立入口、先备份并单独输入 `YES` 确认。
- **逐端复验**　从干净机器、已有兼容版本、过旧版本、下载失败、权限不足、重复运行和中途取消分别开始。完成调试、线上、升级、故障回滚及反部署。记录操作前后配置差异、实际依赖版本和[测试结果](../测试/README.md#regression)。

| 交付组合 | 架构与最低环境 | 组件清单和锁版本 | 部署、反部署入口 | 数据恢复目标 | 证据 |
| --- | --- | --- | --- | --- | --- |
| 本机调试 | | | | | |
| 服务器线上 | | | | | |
| 设备端接入 | | | | | |

## 五、<span id="commands">当前脚本参数与验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

无参数时空回车确认，fzf 方向键选择、回车提交，Esc 或 Ctrl+C 退出。已知环境也可直接传参数。各端分别进入对应系统目录操作，保留脚本包与项目的相对层级。默认编译本地锁定源码，设置可信预构建目录后可跳过编译。

| 参数 | 行为 |
| --- | --- |
| `--check` | 只读检查目标平台与工具链。默认查询 Rust 官方稳定版，查询失败显示未知。加 `--offline` 跳过网络查询。反部署体检只校验当前发布 |
| `--instance=名称` | 选择[同机独立节点](#nodes)。默认实例不传此参数。命名节点首次部署需设置基准端口或完整五项端口 |
| `--debug` | 只监听本机，临时身份。服务前台运行，关窗或另一个终端执行 `--stop` 结束 |
| `--production` | 在目标服务器本机执行，首次初始化需非回环地址与证书。确认目标并输入大写 YES 后启用用户会话托管。离开部署终端后继续运行，注销、重启后需重新核验 |
| `--prepare` | 允许在隔离的用户目录下载经 SHA-256 校验的 Rust 官方安装器，安装或更新稳定版 Rust。不会自动安装系统编译器或更改系统 PATH |
| `--offline` | Cargo 与 npm 从已有缓存构建，缺项报错，不更新锁文件 |
| `--site` | 在用户构建目录复制官网源码、按锁安装依赖并构建，使用本机 API 同源静态入口 `/site/`，禁止把管理 API 直接暴露公网 |
| `--reconfigure` | 线上不沿用旧配置，重新初始化并轮换签发与管理密钥。务必先备份并同步接入方 |
| `--status` | 先查 `draining` 和 `active`。排空中只显示状态与存量，不申请新分配。正常状态继续验证调试回环或线上节点自检，异机转发另验。调试进程身份不符或已停止则失败 |
| `--drain`、`--resume` | 暂停新分配、恢复分配。升级前先排空并核对存量退出 |
| `--backup` | 按模式备份当前程序、配置、官网和校验信息。核验复制内容后更新 `backups/<模式>/latest`。日志、进程信息、外部 TLS 材料和独立设备数据不随快照恢复 |
| `--restart` | 通过部署入口重启当前已验版本，复用原配置和凭据，不改变 `current` 和 `previous`。线上需输入 `YES` |
| `--restore` | 通过部署入口恢复同一 `JR_HOME` 和同一模式的最新已验备份。移除后仍可用。核验内容并输入 `YES` 确认旧凭据可用，再复制到独立目录、复检和启动 |
| `--rollback` | 通过部署入口切换至上一份已验证版本及其配置，需交互确认。回退前确认历史凭据仍允许使用 |
| `--stop`、`--remove` | 停止且保留。移除另需大写 YES，先备份，停机后再次比对，内容一致才移入归档目录，不会清空共享工具链与历史文件 |

**同机多节点验收边界**　同一用户、同一 `JR_HOME` 下，保留原默认实例。命名节点各自拥有配置、日志、锁、版本记录、快照和托管服务名，调试与线上分开。允许独立升级、重启、排空、恢复与移除。切换前检查监听端口与转发端口区间，禁止抢占另一节点已登记的端口。不同运行根、其他用户或机器上的冲突仍须由部署者单独核对。多个进程仍共享一台主机，不能据此宣称故障域隔离或自动跨机切换。

**验收证据**　至少两份临时实例同时完成真实本机转发。对节点甲排空、升级、停止、恢复后，节点乙的进程身份、已验版本和配置摘要须保持不变，且转发探针仍通过。另测同名误操作、跨实例快照、重叠端口、非法标识、默认实例兼容与失败保留。分别记录实机、模拟托管及未验环境，禁止记录私钥和原始令牌。

**工作目录**　默认使用用户数据目录中的 JobsRelayKits。Unix 为用户主目录内的 `.local/share/JobsRelayKits`，Windows 为当前用户本地应用数据。可设置 `JR_HOME` 为本人独占的新绝对路径。操作同一实例时保持一致。调试和线上分别存放于 debug 和 production，记录 current 与 previous。原配置重启用 `--restart`，升级时仅在候选版本通过检查后切换。保留运行目录中的 build.log 和 relay.log，Windows 本机日志位于版本目录。Linux 用户服务日志由用户会话日志管理器接管。

**监听配置**　`JR_PORT` 默认 3478，`JR_API_PORT` 默认 7080，`JR_TLS_PORT` 默认 5349。转发端口范围由 `JR_MIN_PORT` 与 `JR_MAX_PORT` 指定，默认 49152 至 51999。调试仅允许回环。线上设 `JR_RELAY_IP` 为实际非回环绑定地址，若经过一对一映射需另设 `JR_PUBLIC_IP`。两者同地址族，公告地址必须可公网路由。设置 `JR_CERT`、`JR_KEY` 为本机 PEM 证书与私钥的绝对路径。初始化时用 `JR_TLS_NAME` 指定证书 DNS 名，随后复用配置中的名称。已有线上实例更换该项需要按 `--reconfigure` 轮换配置。不在日志或命令行传递私钥内容。外部端口由运维按目标网络独立核定。

**制品与依赖**　`JR_BUNDLE` 指向可信预构建目录，放置 jobs-relay 和 jobs-mesh，Windows 带 .exe。必须从独立可信渠道提供 `JR_RELAY_SHA256`、`JR_MESH_SHA256`，复制前后均核验。此模式不构建官网。源码要求 [**Rust**](https://www.rust-lang.org/) 1.89+、Cargo、C++17 与平台原生工具，官网另需 [**Node.js**](https://nodejs.org/) 20+ 和 npm。在 [**Rust 官方稳定版清单**](https://static.rust-lang.org/dist/channel-rust-stable.toml) 或官方下载失败时，优先复用已验证工具链或离线缓存。不关闭证书检查，不修改全局代理。

**升级与交接**　线上重复部署时，程序、配置和静态资源均相同且未要求重配，复验现有实例后直接复用。切换不同版本、重启或恢复前，检查托管项的实际程序与配置路径。若旧服务正在运行，先暂停新分配并最多查询 15 次，存量未清零就取消切换。原本处于排空的节点不会因取消而重新开放。若服务失联，先查日志和归属，确认可以中断存量后才显式执行 `--stop`。

**故障处理**　切换失败保留原版本记录。线上仅对切换前正在运行的旧服务尝试恢复、复验并还原排空状态。若遇同名服务归属不明，保留现场，禁止强停。调试模式可用 `--debug --restart` 重新启动已验版本。归档、快照及历史版本均含敏感配置，请保存在私有目录。旧备份缺少 `latest` 校验索引时应先对可用版本重新执行 `--backup`。恢复前单独核实外部证书、私钥及凭据吊销情况。

**线上验收**　`current` 记录已在该主机启用并通过本机探针的版本。线上节点自检通过时仍显示 `{"acceptance":"pending-external"}`。必须由另一网络复验对外证书、实际双向转发和策略，才能确认公网可用。宿主不能仅凭 `current`、退出码或本机管理页写入公网部署成功记录。

<span id="local-build">**本机编译、调试和离线部署**</span>

整个 `发布包/` 仅在本地保留。新克隆没有这个目录。Apple 芯片 Mac 可在仓库根执行下列命令，以全新的临时目录准备两个程序，再复制到此前不存在的目录。若本地已有版本，请另选空目录，避免覆盖离线文件。

```sh
(
  set -eu
  CARGO_TARGET_DIR="$(mktemp -d)"
  export CARGO_TARGET_DIR
  cargo build --locked --release --manifest-path 代码/项目代码/relay/Cargo.toml
  cargo build --locked --release --manifest-path 代码/项目代码/mesh/Cargo.toml
  mkdir -p 发布包
  mkdir 发布包/MacOS-arm64
  cp "$CARGO_TARGET_DIR/release/jobs-relay" "$CARGO_TARGET_DIR/release/jobs-mesh" 发布包/MacOS-arm64/
  (cd 发布包/MacOS-arm64 && shasum -a 256 jobs-relay jobs-mesh > SHA256SUMS)
  node 测试/平台验收/verify.mjs 发布包/MacOS-arm64
)
```

使用已发布的包时，下载对应架构压缩包和该版本的外层 `SHA256SUMS`，先核验再解压。进入解压目录后，以包内的同名清单复验程序。在仓库根按[离线制品要求](#commands)设置 `JR_BUNDLE`、`JR_RELAY_SHA256`、`JR_MESH_SHA256`。摘要从可信来源独立核对，旧版本说明中的固定值只对原构建有效。启动本地调试示例和停止实例的入口如下。

```sh
./部署/MacOS/【MacOS】双击部署（快捷入口）.command --debug --offline
./部署/MacOS/【MacOS】双击反部署（快捷入口）.command --debug --stop
```

## 六、<span id="nodes">同机多节点操作与证据</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

默认实例沿用原来的目录、服务名和备份摘要。命名节点使用 `--instance=alpha` 或 `JR_INSTANCE=alpha`。两者并用须完全一致。指定空名称、同一命令重复指定名称、首字符非小写字母、非法字符、尾部连字符、超过 32 位、保留名 `default` 和 Windows 设备名均拒绝。名称可含小写英文字母、数字、连字符。操作默认实例前请取消设置 `JR_INSTANCE`。

| 项目 | 默认实例 | 以 alpha 为例 |
| --- | --- | --- |
| 当前版本与操作锁所在运行根 | `JR_HOME` | `JR_HOME/nodes/alpha` |
| 线上服务名，MacOS 和 Linux | `com.jobs.jobsrelaykits.production` | `com.jobs.jobsrelaykits.production.alpha` |
| 线上计划任务，Windows | `JobsRelayKits-production` | `JobsRelayKits-production-alpha` |
| 备份索引，相对运行根 | `backups/<模式>/latest` | 同一相对路径，摘要绑定名称和模式，跨节点恢复被拒 |
| 端口选择 | 未设置时沿用默认值 | 首次指定 `JR_PORT_BASE` 或完整五项，后续省略则沿用已登记端口 |

- **端口**　`JR_PORT_BASE=N` 限 1024 至 65426。UDP/TCP 共用 N，本机 API 为 N+1，TLS 为 N+2，转发范围为 N+10 至 N+109。需要更大配置时，请单独设置 `JR_PORT`、`JR_API_PORT`、`JR_TLS_PORT`、`JR_MIN_PORT`、`JR_MAX_PORT`，不能和基准端口混用。线上更改命名节点端口需 `--reconfigure`，会轮换历史凭据。
- **冲突检查**　同一运行根下，命名节点和默认实例的已登记端口互斥，两个命名节点之间也互斥。调试与线上分别占用端口。默认实例原有的两种模式仍按旧规则运行。启动前先检查，交接时取得运行根的端口锁再复检，等待约 30 秒仍繁忙请稍后重试。`--stop` 保留登记，`--remove` 后释放。冲突时不抢占、不杀进程、不写入新版本索引。同一用户的不同线上根应使用不同名称。
- **操作顺序**　MacOS 下在部署目录打开三个终端，使用同一用户和同一个 `JR_HOME`。前两行各在一个终端运行，保持前台进程。其余命令在第三个终端逐条执行。下例使用本机锁定源码，已配置可信包时自动使用该包。Linux 和 Windows 分别替换为对应脚本。Windows 每个终端分别用 `$env:JR_PORT_BASE = '24710'` 或 `'24910'` 设置端口。

```shell
JR_PORT_BASE=24710 ./MacOS/【MacOS】双击部署（快捷入口）.command --debug --instance=alpha
JR_PORT_BASE=24910 ./MacOS/【MacOS】双击部署（快捷入口）.command --debug --instance=beta

./MacOS/【MacOS】双击部署（快捷入口）.command --instance=alpha --drain
./MacOS/【MacOS】双击部署（快捷入口）.command --instance=beta --status
./MacOS/【MacOS】双击部署（快捷入口）.command --instance=alpha --resume
./MacOS/【MacOS】双击反部署（快捷入口）.command --instance=alpha --backup
./MacOS/【MacOS】双击反部署（快捷入口）.command --instance=alpha --stop
./MacOS/【MacOS】双击部署（快捷入口）.command --instance=beta --status
./MacOS/【MacOS】双击反部署（快捷入口）.command --instance=beta --stop
```

**可重复回归**　从部署目录执行 `./MacOS/【MacOS】部署回归.command/【MacOS】部署回归.command --offline`。需要锁定依赖缓存或已验预构建包。先验默认实例，再用刚才的程序在一次性目录部署 alpha 和 beta。自动验证名称拒绝、端口冲突、甲排空、切换、备份与停止，逐次复验乙的进程、版本、配置和真实转发。涉及 `YES` 的移除、恢复保留单独确认，自动回归不替用户操作。

| 已复核场景 | 命令和观察结果 |
| --- | --- |
| MacOS arm64 两个调试节点 | 隔离副本使用基准 24710 和 24910。甲执行 `--drain`、`--resume`、重新部署、`--stop`、`--restart`、终端确认 `--remove` 和 `--restore`。乙每次 `--status` 均完成 UDP、TCP 回环，PID、版本索引、配置摘要不变。甲恢复后的配置与其备份逐字节一致 |
| 拒绝与并发 | 跨节点快照、冲突名称、空名、目录链接、错误模式和重叠端口均拒绝。基准 27700 和 27900 并发启动均通过。两节点同时申请 27500 时仅一份提交，另一份明确报告冲突，已启动节点仍能转发 |
| 系统托管边界 | MacOS 和六份 Linux 脚本模拟线上服务，PowerShell 7 模拟 Windows 计划任务。复核命名、归属检查和监听与转发范围的双向冲突。未在真实生产主机启用托管，未验证多机高可用 |

## 七、<span id="limits">实测与限制</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- MacOS Apple Silicon 本机实跑了两份锁定 Rust 构建、独立官网构建、设备示例、UDP、TCP 和 TLS 探针、状态复验、备份、排空、恢复、重复停止和非默认目录。另用临时制品和独立目录实测原配置重启、确认移除、确认恢复及恢复后的状态检查。恢复配置与原文件逐字节一致。修改快照后恢复被拒，当前版本索引保持不变。
- 在 MacOS 上用模拟托管命令复核 MacOS 和六个 Linux 脚本，覆盖同名服务拒停、重复部署复用及失败恢复。PowerShell 7 以模拟计划任务复核归属、重复停止和恢复。Windows 与六个 Linux 系统仍需实机测试。未对外发布或开放公网端口。
- 当前运行实例提供独立中继和组网工具。部署执行设备示例，不接管系统网卡，不托管设备账户数据库。未开放归零操作。标准版宿主才执行[模块目录询问](./模块路径与成功记录/README.md)，此处独立部署不询问下游。
- 管理与官网当前仅绑定本机 HTTP。`/demo` 仅在调试模式启用，线上不访问此路由。公网部署需将静态官网分离托管，禁止转发本地控制面。HTTPS 网页调试、穿透、手机扫码、异机探针、系统级自启动与跨平台故障恢复仍属后续验收范围。用户会话托管不能代替生产守护和异机验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
