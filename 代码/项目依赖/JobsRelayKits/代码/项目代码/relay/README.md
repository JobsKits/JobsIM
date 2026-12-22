# JobsRelayKits · jobs-relay 0.1.0

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行本机节点](#start)
- [二、本机接口 v1](#api)
- [三、切换后端与复验](#backend)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：46（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

标准浏览器可以使用这台独立的 [**TURN**](https://www.rfc-editor.org/rfc/rfc8656.html) 节点。业务宿主先确认用户有权接入，再由可信服务签发两份短期凭据。节点只处理网络分配和转发。无需安装私网代理。

## 一、<span id="start">运行本机节点</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**多节点**　以 `pool-init` 读取 2 至 8 份同模式节点配置并生成独立调度配置，`pool` 启动调度服务。[运行三进程、复验重启与接管](../../../测试/双节点验收/README.md)及[长连接探针](../../../测试/双节点验收/README.md#sustain)均可独立运行。仅回环管理，节点之间不复制分配表。需要 C 编译器构建随附 SQLite。

在本目录使用 [**Rust**](https://www.rust-lang.org/) 和 C++17 工具链。下列命令用独立的临时配置，适用于 MacOS 或 Linux。完整的安装、升级和反部署见[各平台脚本](../../../部署/README.md#commands)。

```shell
cargo build --locked --release
cargo test --locked -- --include-ignored
lab="$(mktemp -d)"
nodebin="$(cargo metadata --format-version 1 --no-deps | node -p 'JSON.parse(require("fs").readFileSync(0)).target_directory')/release/jobs-relay"
"$nodebin" init --config "$lab/node.json"
printf '本次配置路径 %s\n' "$lab/node.json"
"$nodebin" serve --config "$lab/node.json"
```

上例用 Node 读取 Cargo 自定义产物位置。使用默认输出目录也可直接运行 `./target/release/jobs-relay`。第二个终端对同一配置执行下列命令，`cfg` 指向上一步输出的文件。调试服务在首个终端按 Ctrl+C 结束。

```shell
cargo run --locked --release -- check --config "$cfg"
cargo run --locked --release -- stress --config "$cfg" --clients 16 --packets 120
cargo run --locked --release -- status --config "$cfg"
```

- 浏览器打开 [本机管理](http://127.0.0.1:7080/)和[双端示例](http://127.0.0.1:7080/demo)。只在可信的单用户调试环境使用。调试预填允许本机程序获取本实例管理权限，配置和共享密钥不可复用到线上。
- `init` 拒绝覆盖已有文件。Unix 权限为 0600，Windows 应使用当前用户专属目录。调试地址固定在回环范围，转发仅允许到本节点同租户同会话的另一项有效分配。多方各拿一份凭据。
- `serve` 同时启动 UDP、TCP，配置证书后启用 TLS/TCP。默认 3478、5349，分配端口 49152 至 51999，节点向对端发送 UDP。支持分别运行 IPv4、IPv6 单地址实例。未实现 TCP 对端分配、双地址分配和多机共享分配表。
- `--production` 初始化时必须指定实际非回环地址、可公布的地址和证书。可传 `JR_RELAY_IP`、`JR_PUBLIC_IP`、`JR_CERT`、`JR_KEY` 与 `JR_TLS_NAME`。证书和私钥为绝对路径的 PEM 文件。若为域名证书，填写匹配的 DNS 名，检查返回给浏览器的地址、DNS 和端口映射。控制面仅监听本机回环 HTTP，不向外部发布。生产探针通过两份同节点分配验证双向数据、续租和回收，输出 `pending-external`，还须[异机双向转发及撤权验收](../../../测试/异地验收/README.md#remote)。

## 二、<span id="api">本机接口 v1</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

使用 HTTP 的 `Authorization: Bearer` 认证及 JSON 正文，正文上限 4096 字节。默认端口 7080。管理、签发、只读令牌分别为服务端配置的 `admin_token`、`issuer_token` 和 `observer_token`。只读只能查状态，签发令牌只可签发和撤销，管理令牌可调用全部接口。签发方当前为跨租户的受信后端，禁止将此令牌或管理权限交给最终客户端。外层服务负责绑定租户、用户、权限和会话代次。

| 请求 | 输入与返回 |
| --- | --- |
| GET `/v1/status` | 进程代次、按 UDP 端口范围约束的容量、预留数、版本、采样时间、角色、是否排空、活动分配、授权数量、流量和异常计数 |
| POST `/v1/ice` | 必填 tenant、subject、session，限 1 至 64 位英数及 `-_.`。可选 policy 为 auto、direct 或 relay，transport 为 all、udp、tcp 或 tls，provider 为 native 或 coturn。每次调用独立签发，返回 iceServers、iceTransportPolicy、到期秒数时间戳和主动撤销能力。直接模式不返回中继凭据 |
| POST `/v1/lease` | 调度器通过签发身份提交 tenant、session、两个不同 subjects、transport、进程 instance、accept_until 及 expires。节点先检查容量和额度并实际占有两个 UDP 端口，再一次性返回两份凭据。任一端失败会撤销整对 |
| POST `/v1/session` | 管理或签发身份提交 tenant、session。默认核对 A 和 B，传入两个不同 subjects 时核对二者在本机的有效原生授权。返回 active 和进程代次。调试示例据此决定是否恢复。直连记录不提供中继凭据，断开依赖终端配合 |
| POST `/v1/tickets` | 管理员提交 transport，预留两个端口。测试专属租户 jr-diagnostic 不允许常规签发。两端凭据仅用于本次互验，各自只能领取一次 |
| POST `/v1/finish` | 管理员提交测试 session，汇总两端收发，释放并撤销本次预留。未传输、单端和环境未核实均须单列 |
| POST `/v1/revoke` | 按 tenant 和 session 关闭该会话的自有分配并取消对应授权，返回 closed、externalMayRemain。重试只统计本次实际撤销。业务方还须拒绝对已结束会话再次签发 |
| POST `/v1/drain`、`/v1/resume` | 暂停或恢复新中继签发与分配，保留存量到达其期限。用 status 查看剩余数。切换节点须由端点重新协商 |
| POST `/v1/rotate` | 为当前进程轮换临时口令的签发密钥，已签发授权继续有效至到期或撤销。重启丢弃内存状态并更换签发代次 |
| GET `/v1/debug` | 仅调试模式，要求本机同源和专用请求头。线上不注册此接口及 /demo |

通过命令行 `tickets`、`witness`、`finish` 分离管理端与两个测试端。`reconcile` 离线核对同一轮的三份回执。独立 `observer` 和 `watch` 使用只读身份监测，`soak` 在隔离调试环境持续建立与释放会话。参见[完整命令与结果判定](../../../测试/异地验收/README.md)。

示例请求体适用于首台终端，另一端应保留 tenant、session 并更换 subject。宿主将返回的标准 ICE 参数交给浏览器。仅中继时两端均指定 relay，失败即停止。

```json
{"tenant":"team-a","subject":"pc-a","session":"meeting-17","policy":"relay","transport":"udp","provider":"native"}
```

认证失败返回 401 或 403，参数不合规和后端不可用返回 422，签发限流 429，排空期间拒绝新中继返回 503。接口路径 v1 内允许新增可选字段，破坏性更改另开主版本。未提供跨进程幂等键和分布式撤销。通过调度池签发时另有[租户令牌与全池配额](../../../测试/双节点验收/README.md#tenant)。默认临时凭据 600 秒，单节点 512 项分配、每租户 128、每主体 8。配额是保护配置，[压力与隔离记录](../../../.项目相关报告/负载与权限回归/README.md#load)仅代表本机样本。

[流量调度](./src/traffic.rs)按单调时钟每秒最多处理 50,000 次。控制面 4,000 次，其中新来源最多 2,000 次。媒体 46,000 次，先平滑发送再按流轮转。已授权数据每流上限 32 帧、192 KiB，整机每节点 2,048 帧、4 MiB。超过 100 毫秒不再出队转发。撤销、权限到期或原分配变更时，旧队列无权借用新身份继续发送。

节点状态的 `queue` 给出当前占用、历史峰值和上限。`stats.media_queued`、`media_dequeued`、`queue_overflow`、`queue_expired`、`queue_cancelled` 和 `queue_max_wait_us` 依次记录排入、取出、超限、超时、取消和最大等待微秒数。按同一实例的差值分析。回环过载演练见[隔离测试](../../../测试/双节点验收/README.md#isolation)。

## 三、<span id="backend">切换后端与复验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 在受保护的配置中给 `coturn` 对象提供 `urls` 数组和独立 `secret`。后者为与管理员自建 [**coturn**](https://github.com/coturn/coturn) 相同的共享秘密，至少 32 个字符，禁止写入代码、站点及命令历史。重启后按请求选择后端。自有节点不会分发密钥。
- 兼容限时口令沿用 [**coturn REST 约定**](https://github.com/coturn/coturn/wiki/turnserver)，外部节点不接受本方主动删除分配。业务撤销后按其自身的到期和回收规则处理。不允许将其标为本方即时撤权成功。
- `compare` 只对自己启动在 127.0.0.1 上的隔离测试节点运行。设置 `JR_TEST_PORT`、按需设置 `JR_TEST_TLS_PORT`，用受保护环境变量提供 `JR_TEST_SECRET`。对照节点单独使用不同监听及分配端口、相同测试证书和仅本机允许的测试对端，禁用对外监听。执行参数与 stress 一致，详见[实测条件](../../../.项目相关报告/首轮实测/README.md#load)。
- 当前采用 rustls 0.23 的 ring 兼容提供方，上游已标弃用，正式发行前须核对依赖和平台兼容。第三方源码、发行许可、长期服务托管及正式运行审查仍需独立完成。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
