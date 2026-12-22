# JobsRelayKits · 用户态私网 jobs-mesh 0.1.0

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、先跑独立示例](#run)
- [二、用持久化控制库管理自己的试验网](#operator)
- [三、独立设备的签名授权](#offline)
  - [3.1、按设备自动分发与撤销](#sync)
- [四、已有 Headscale 私网](#headscale)
- [五、2026-12-20 本地复核](#evidence)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：101（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

用两台逻辑设备验证谁可以通过虚拟地址访问哪项服务。内置示例发送带序号的数据，由对端校验并回显。每次收发重新核对授权，不修改系统网卡、默认路由或防火墙。当前支持用户态 IPv4 主机路由和 UDP 回显服务，适用于受信本地操作者和隔离测试。

[需求与边界](../../../需求/项目需求与开发评审/README.md#interop) · [项目验收计划](../../../测试/README.md#matrix)

## 一、<span id="run">先跑独立示例</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行。准备 [**Rust**](https://www.rust-lang.org/) 1.89 以上和原生 C 编译器。首次需获取锁定依赖。已验 Rust 1.95.0、[**BoringTun**](https://github.com/cloudflare/boringtun) 0.7.1 与内置 [**SQLite**](https://sqlite.org/) 3.51.3。仅独立对端测试另需 [**Go**](https://go.dev/) 1.27.3。

```sh
cargo build --locked --release
cargo run --locked --release -- demo
cargo run --locked --release -- stress 10000
cargo test --locked
cargo test --locked --test reference -- --ignored
```

- `demo` 在内存建两个私网、四个设备，实际传输九次。中段用本机 UDP 转发进程内的加密报文，前后更换本地端口。两端真实收发，路径质量样本由测试注入。该转发器仅用于测试，未接入 TURN。
- `stress` 接受 3 至 100000 次顺序回显。结果为单行 JSON，路径和回执校验、旧授权失效、重放拒绝有任意失败就以非零退出。两种命令结束后资源自动回收。
- 独立 [**WireGuard**](https://www.wireguard.com/embedding/) 互通测试由 [官方 Go 实现](https://git.zx2c4.com/wireguard-go/) 与用户态网卡主动发起，在回环地址上完成握手和虚拟网络双向收发。常规测试跳过该外部工具链，须单独执行最后一条命令。

## 二、<span id="operator">用持久化控制库管理自己的试验网</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下在类 Unix 终端执行。默认构建产物目录为 `target/release`。自定义了 `CARGO_TARGET_DIR` 时使用该目录。先在专用临时目录生成两个新设备密钥，不覆盖已有文件。不要在命令行传入邀请或私钥，不要启用命令跟踪。

```sh
umask 077
J="${CARGO_TARGET_DIR:-target}/release/jobs-mesh"
LAB="$(mktemp -d)"
DB="$LAB/mesh.sqlite"
for ID in alice bob
do
    "$J" keygen "$LAB/$ID.key"
    "$J" db "$DB" invite 7 "$ID" | "$J" prove "$LAB/$ID.key" "$ID" | "$J" db "$DB" enroll
    "$J" db "$DB" approve "$ID"
    for OP in publish approve-route install
    do
        "$J" db "$DB" route "$ID" "$OP"
    done
done
"$J" db "$DB" grant alice bob 8123
"$J" db "$DB" status
"$J" db "$DB" echo alice bob 8123 "$LAB/bob.key" 127.0.0.1:48123 &
```

等到服务端显示 `listening` 后在同一个终端执行。回显只等待一次请求，最多七秒。端口占用时更换双方的外层端口。撤销后最后一条命令应立即拒绝。

```sh
"$J" db "$DB" ping alice bob 8123 "$LAB/alice.key" 127.0.0.1:48123
"$J" db "$DB" revoke alice
"$J" db "$DB" ping alice bob 8123 "$LAB/alice.key" 127.0.0.1:48123
```

| 操作 | 规则 |
| --- | --- |
| 登记 | 邀请绑定设备编号，300 秒内仅一次成功。设备用独立 Ed25519 身份证明签署含隧道公钥的邀请。原生对端可由管理员线下核验公钥后用 `native` 登记。所有登记仍须审批 |
| 分配 | 每个编号为 N 的私网使用 `10.90.N.0/24`，分配 1 至 254 的主机位。租期 300 秒。管理员 `renew` 保持地址。按时续租可通过[签名更新](#sync)延续原会话，过期后续租须重新授权服务。撤销后地址隔离 600 秒，设备编号和旧公钥不可复用 |
| 路由 | 先发布、再批准、最后安装到用户态转发表。可在命令末尾提供冲突网段，含该主机地址则拒绝。`withdraw` 撤回路由并清除相关授权。未自动扫描宿主路由 |
| 服务 | `grant` 与 `deny` 限定同网、来源、目标与 UDP 端口，反方向须独立授权。未授权、租约过期、密钥轮换、配置代次过时均拒绝。每帧最多 1200 字节 |
| 轮换与恢复 | `rotate` 需要管理员核验新隧道公钥，重新发布、审批、安装并授权。使用同一受保护的控制库重开进程以恢复状态。实验完成后清理该次实验目录 |

**本地试验与设备分发分开运行。** 本节的两个进程在同一受信机器使用控制库。独立设备请按下节预置公钥和导入签名授权，控制库只留管理端。Unix 新密钥权限为 0600，其他平台须预先设置专用访问权限。未实现硬件密钥托管、后台自动续租、系统虚拟网卡或任意业务代理。

## 三、<span id="offline">独立设备的签名授权</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**先跑不依赖其他机器的验收。** [离线回归](./tests/offline.rs)中的最后一条进程命令会建立三个临时目录，分别运行控制端、Alice 和 Bob。每台设备仅持有自己的私钥和单表状态库。测试先签发两份授权，再预先生成撤销通知并删除本次测试控制目录。两端仍可在旧授权有效期内通过真实 WireGuard 隧道完成 32 字节随机挑战回显。应用通知后双端授权归零，后续连接被拒绝。

```sh
cargo test --locked --test offline
cargo test --locked --test offline three_directories_without_controller_access -- --exact
```

**实际分发流程**　管理端和两台设备使用独立的受保护目录。每个终端将 `J` 指向自己安装的 `jobs-mesh` 可执行文件。命令中的 `SIGNER` 是通过可信渠道核验的管理端公钥字符串。控制端保留独立签名私钥，设备自行生成设备密钥。首次授权需完成上一节的单次邀请与签名登记，控制端负责 `invite`、`enroll`、审批、路由与授权，设备用本机 `self.key` 执行 `prove`。仅交换邀请与登记证明，不交换私钥。

1. 控制端执行 `"$J" issuer-keygen admin.key`，保管新建的专用签名私钥，将输出的 `signer` 公钥交给设备。再次查看公钥用 `"$J" issuer-public admin.key`。一个控制域独立使用一把密钥。
2. Alice 在本机执行 `"$J" trust local.sqlite self.key 7 alice "$SIGNER"`，Bob 用同一条命令把设备名换成 `bob`。目标文件必须尚不存在。不要从待验证快照提取信任根。设备编号、网络编号和本地隧道公钥共同绑定接收者。
3. 另一条私有通道将下面生成的两个文件分别交给相应设备。签名保证来源与完整性，不提供内容保密。勿公开上传或记录原文。

```sh
umask 077
"$J" db control.sqlite grant alice bob 8123
"$J" db control.sqlite export admin.key alice 120 > alice.json
"$J" db control.sqlite export admin.key bob 120 > bob.json
```

4. Alice 执行 `"$J" device local.sqlite self.key apply < alice.json`，Bob 使用 `bob.json`。各自执行 `"$J" device local.sqlite self.key status` 查看当前代次、有效期和授权数。每次导入都以单个事务替换本设备的全部授权。同代、旧代、过期、未来签发、错误签名或错发的快照拒绝写入。分发途中漏掉某一代，可直接导入更新的完整快照。
5. 先在 Bob 启动回显，再在七秒内由 Alice 发起测试。下面按同机双目录演示。若是两台机器，分别把第一、第二个地址改为本机和对端的明确私网 IPv4，外层端口两端一致。命令不自动开放防火墙、修改路由或切换到其他传输。

```sh
"$J" device local.sqlite self.key echo alice bob 8123 127.0.0.1 127.0.0.1 48123
"$J" device local.sqlite self.key ping alice bob 8123 127.0.0.1 127.0.0.1 48123
```

6. 控制端执行 `"$J" db control.sqlite revoke bob`，重做第 3 步的两条 `export`，不要再授权。双方重复第 4 步。设备端重新导入后每次收发都会检查代次，旧会话随即失效。脚本应先核对导出成功再交付新文件，避免覆盖可用文件。

**时效与风险**　有效期为 1 至 300 秒，任一端已验证的租约先到期则提前拒绝。离线期间没有主动推送，未收到新快照的设备最长可继续使用旧授权至其有效期结束。可按[自动同步](#sync)轮询受保护的本地文件通道。跨机传输、校时及签名密钥轮换由部署者负责。需保护设备本地信任库和时钟，不能防止拥有设备管理权限者整库回滚、删除后重新建立信任或更改系统时钟。密钥更换必须通过独立可信流程重新登记。

**格式与限制**　使用 [**JWS 紧凑序列化**](https://www.rfc-editor.org/rfc/rfc7515.html#section-3.1)，固定 [**Ed25519**](https://www.rfc-editor.org/rfc/rfc9864.html) 与类型 `jobs-mesh-grants-v1+jws`，签验由 [**ring**](https://docs.rs/ring/latest/ring/signature/struct.Ed25519KeyPair.html) 完成。仅签发涉及本设备的有效单向 UDP 授权，不传其他设备目录、原始授权表、邀请摘要、审计日志、用户身份密钥或私钥。最多 512 条授权，签名串最大 512 KiB。超限拒绝本次导出，禁止截断。

### 3.1、<span id="sync">按设备自动分发与撤销</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**验收计划**　先在本机隔离目录启动独立发布端和两台设备的拉取进程。只使用受保护的单设备文件通道传递既有签名快照。按控制端实际审批和撤销分发，刷新快照不得更改设备租约、路由审批或业务授权。验证配置变化、并发、重放、错发、损坏、时钟回拨、断开至到期、重新连接，以及撤销后存量与新会话均停止。验收包括加密回显、完整回归、独立 WireGuard 互通与代码检查。当前未接入公网推送服务，不外传私钥，不改变系统网络。

**运行方法**　先完成[管理员签名密钥和设备信任初始化](#offline)，每台设备使用各自的状态库和专属通道。以下示例以 Alice 为例。发布端在本地新建空目录，设备对应目录由受信传输提供。两边的 `CHANNEL` 指向各自的本地目录。同机试验可在两端使用同一专用目录。请勿把密钥或控制数据库放入通道。类 Unix 系统目录需为 0700，文件需为 0600，不接受软链接或多硬链接文件。其他平台由部署者预先限制目录访问权限。

```sh
# 发布端，在控制端受保护的工作目录运行
umask 077
CHANNEL="$(mktemp -d)"
printf '%s\n' "$CHANNEL"
"$J" db control.sqlite publish admin.key alice "$CHANNEL" 60 500 0
```

```sh
# 设备端，在已完成 trust 的目录运行，事先设置本机 CHANNEL
"$J" device local.sqlite self.key pull "$CHANNEL" 500 0
```

- 为 Bob 另建专用目录，并分别启动发布与拉取。控制端按设备维护互斥文件 `publisher.lock`，绑定签名者及接收者。仅需将 `snapshot.json` 通过已授权的私有传输原子替换到对应设备目录。跨机传输由部署环境提供，接收端不需要发布锁。通道只含签名授权，不含控制数据库或任何私钥。
- 发布端最后三项为快照有效秒数、轮询毫秒数、轮数。设备端最后两项为轮询毫秒数和轮数。有效期 2 至 300 秒，轮询 50 至 60000 毫秒，发布轮询不超过有效期的四分之一。建议设备端采用相同或更短的间隔，并预留文件同步耗时。轮数 0 表示前台持续运行，1 表示单次，其他正整数表示相应轮数。用 Ctrl+C 结束，已发授权到期前仍按当前权限处理。
- 首次、实际授权变化或交付文件丢失时重新签发。剩余时间不超过有效期一半时自动刷新。单纯刷新不打断仍有效的会话，也不会批准新服务、延长设备租约或恢复已撤销的设备。设备需由管理员独立续租。逾期后重新续租不会恢复旧服务权限，必须重新审批。
- 收到已应用的相同快照仍验证签名与有效期，不重复导入。损坏、错签、错发、过期、回拨或旧代次均拒绝。持续运行期间通道失败会报告 `delivery_failed` 并重试，恢复后报告 `current` 或 `applied`。发布成功事件为 `published`。检查本机状态可运行 `"$J" device local.sqlite self.key status`。若拒绝持续存在，检查时间、权限、签名者、设备路径和授权，不要删除信任库绕过代次检查。
- 两端持久记录已观察的时间，持续运行的进程并用单调时钟检测回拨。只要信任库未被整体篡改或回滚，已观察到的过期时刻不会因重启后时钟回调而失效。断开时旧凭据至多有效至签名期限或任一设备租约截止。撤销抵达后新请求立即受限，旧会话每次收发前检查，等待回显时也每约 200 毫秒复核。中断直至过期后重新连接必须建立新会话。

**按时续租**　管理员须在旧租期结束前分别执行 `"$J" db control.sqlite renew alice` 和 `"$J" db control.sqlite renew bob`，并预留两端收到新快照的时间。发布器看到期限变化即更新。签名快照与两端原租期均未中断、设备身份、密钥、路由、方向、端口和整组授权均未变化，才允许原会话继续。单端续租无法延长另一端的权限。控制库沿用 `snapshot_delivery.digest`，分别记录全量内容和排除租期的授权指纹。升级前的单指纹不能证明授权连续时，要求新建会话。

**断线恢复**　任一端快照或租期到期后，旧会话失效。即便控制端按时签发了相同规则，也要在恢复后重新取得本地许可，重新创建隧道。设备端 `Session::permit` 返回的修订号绑定本地连续授权代次。会话使用最新已核验的租期，并在每次收发前检查。撤权再授权、撤路再安装和轮换密钥都会使原会话失效。撤销的设备不能续租。

**持续回显**　在两端签名更新已运行、服务已获批时，先在 Bob 的设备目录运行第一行，再在 Alice 的设备目录运行第二行。两端复用各自的同一条隧道和 UDP 套接字，每次请求都重新生成 32 字节随机挑战。可在探测期间从管理端续租、撤权，或中断专用通道观察到期拒绝。

```sh
"$J" device local.sqlite self.key echo alice bob 8123 127.0.0.1 127.0.0.1 48123 300
"$J" device local.sqlite self.key ping alice bob 8123 127.0.0.1 127.0.0.1 48123 300 20
```

追加参数仅限两个回环地址。双方次数应一致，取值为 1 至 10,000。发起端最后一个数为相邻请求暂停毫秒数，范围 0 至 200，总暂停不得超过 60 秒。启动满 90 秒后不再发起新一轮。成功后 `rounds` 表示轮数，`payload_bytes` 表示累计业务字节。中止时进程以非零状态退出并输出已完成轮数。省略追加参数时仍是单次回显。

**复验**　执行 `cargo test --locked --test delivery -- --nocapture` 和 `cargo test --locked --release --test delivery -- --nocapture`。[测试](./tests/delivery.rs)使用独立控制目录、两个设备目录、两个交付目录，启动两个发布进程和两个拉取进程，只有回环临时端口承载实际加密数据。在授权恢复前后核对 32 字节随机挑战，移开通道直至有效期结束，再恢复通道并撤销设备，确认旧会话、空闲监听和新请求均拒绝。该场景不依赖外部节点。

## 四、<span id="headscale">已有 Headscale 私网</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

适配 [**Headscale**](https://headscale.net/stable/usage/getting-started/) 已批准的设备与 [**Tailscale**](https://tailscale.com/docs/concepts/userspace-networking) 客户端。以下仅面向自己管理的隔离网络。服务端名册由受信管理工具获取，移除所有多余字段，尤其是预授权密钥。禁止落盘完整导出。已有客户端负责访问策略、虚拟网卡和底层路径。没有客户端直注册或替代 DERP 的声明。

1. 先在测试控制端创建独立用户和两个单次邀请，两个客户端分别使用独立套接字登录。核对它们在线，控制端只开放所需目标。用户态测试可使用 `--tun=userspace-networking`，不修改系统路由。
2. 从 `headscale nodes list -o json` 提取 `ip_addresses`、`node_key`、`online` 及可选的 `expiry`。组成含 `captured`（采集时 Unix 秒）和 `nodes`（上述数组）的对象。经标准输入送入 `jobs-mesh headscale-probe 本机地址 对端地址 客户端绝对路径 本地套接字绝对路径`。使用可信程序及专用客户端。不要接受另一台设备提供的自述。
3. 命令现场读取客户端 `status --json`，核对两端地址归属、节点公钥、在线、过期与可见性。仅接受 100.64.0.0/10 主机地址。快照 15 秒失效，须留出超过 7 秒的验证窗口。再让原客户端完成发现与 TSMP，应返回 `ok=true` 且 `service_verified=false`。双向各测一次。令任一试验节点到期后重新取名册并复测，两端应拒绝。
4. 只核验时，可额外把当前客户端状态作为 `client` 成员输入 `headscale-view`。绑定真实接口的 `headscale-echo` 和 `headscale-ping` 另要求系统可绑定私网地址、本方有效授权及外部策略放行。失败不会改走公网。用户态客户端不提供可绑定的系统地址，这部分仍待实机验证。

## 五、<span id="evidence">2026-12-20 本地复核</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 证据和边界 |
| --- | --- |
| MacOS ARM64 代码检查 | `cargo fmt --check`、`cargo clippy --locked --offline --all-targets -- -D warnings` 通过。常规测试 26 项通过，额外独立对端测试 1 项通过 |
| [路径质量](./src/quality.rs) | 三项新增测试覆盖缺失回执、抖动、丢包、过期和权限回收。[双路径实测](../../../测试/路径联调/README.md)连续三轮验证直连、中继和恢复 |
| 自动同步 | 调试版 10 项通过，优化版连续三轮各 10 项通过。快照 3 秒、轮询 100 毫秒。撤销到双端拒绝且空闲监听退出，优化版观察到 244／230／243 毫秒，均含测试观察间隔 |
| 续租、停发与恢复 | 优化版每轮两端在原租期到期前人工续租，跨原截止时刻完成 300 次连续回显。断开双方分发通道后，原会话因快照过期退出。恢复后按 3 轮 × 4 组并发 × 每组 120 次发包，每请求间隔 4 毫秒。三轮优化版各完成 1,440 次，含启动和等待耗时 2,107／2,177／2,174 毫秒 |
| 活动中撤销 | 每轮启动 3 组双端持续会话，确认首包后撤销 Bob。至两端授权数为零且 6 个进程均因授权失效退出，观察到 281／308／315 毫秒。双方新请求和被撤设备续租均拒绝。仅限同机回环文件同步，未测远程传播时延或公网容量 |
| 回归纠错 | 加入时间回拨检查后，旧离线用例在真实发包后复用发送前的秒级时间，跨秒时触发拒绝。修正测试时间来源，连续复跑 10 次通过。新增复现并修正断线过期后新会话可重用旧许可的问题。另验旧信任库保序迁移、目录权限、链接替换、文件损坏、断线过期、重新授权和撤销 |
| 独立设备 | 5 项新增回归覆盖错签、错发、过期、越权、同代重放、跨重启拒旧、四线程导入竞态、旧会话中止以及独立进程实际收发。另用 [**Node.js**](https://nodejs.org/) 标准密码接口独立验签通过。仅同机分目录和回环，未实测异地设备 |
| 设备与路由 | 四个线程竞争同一邀请只有一次成功。地址池 254 个槽位全部占用后拒绝新增。进程重开、租约、冲突、撤销、隔离复用、方向、端口、重复帧及两进程实际回显已验 |
| 独立对端 | wireguard-go `v0.0.0-20261024220952-b3bc704ef0ee` 主动发起，BoringTun 校验后回显，对端核对业务字节。仅用户态回环，未测内核驱动 |
| 真实控制端 | Headscale 0.29.8 与两个 Tailscale 1.106.7 用户态客户端在仅允许回环的临时沙箱注册。第一次本地 HTTP 中继未通过 TLS。客户端直连发现后，双向 TSMP 通过，`headscale-probe` 双向通过。控制端令 B 到期后 A 拒绝离线目标，B 报未连接。测试进程及密钥已清理。后续已另测[虚拟 TCP 业务与到期](../../../.项目相关报告/多节点回归/README.md#mesh)。未验证 DERP、跨公网或子网审批 |
| 顺序压力 | 每次 256 字节。1,000 次全部回显，667 次直连、333 次测试转发，p95 为 106 微秒。两轮 10,000 次均全部回显，每轮 6,667 次直连、3,333 次转发。两轮 p50／p95／p99 分别为 71／518／3594 和 55／160／404 微秒。加入自动同步后另跑 10,000 次均成功，p50／p95／p99 为 57／367／1596 微秒。续租与本地许可更新后另跑 10,000 次全部成功，p50／p95／p99 为 21／49／56 微秒。计入握手和逐包授权，限同机内存数据库，非公网性能或并发容量 |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
