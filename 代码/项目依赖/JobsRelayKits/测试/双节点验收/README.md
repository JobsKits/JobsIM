# JobsRelayKits · 双节点故障与长连接验收

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、从仓库根目录直接复验](#repeat)
- [二、手动体验接管](#manual)
- [三、宿主接入约定](#api)
- [四、长连接与短连接分开验](#sustain)
- [五、租户授权与全池配额](#tenant)
- [六、突发和过载隔离](#isolation)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：63（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本实验只在自己的隔离电脑上运行。两个独立的 [jobs-relay](../../代码/项目代码/relay/README.md) 进程处理流量，第三个进程负责选节点和收回旧授权。中继节点不共享分配表。终端必须重新协商，切换会短暂停顿。[负载和权限](../../.项目相关报告/负载与权限回归/README.md)、[前轮实测](../../.项目相关报告/多节点回归/README.md)单列恢复时间、控制进程崩溃及未测范围。

## 一、<span id="repeat">从仓库根目录直接复验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

MacOS arm64 可用[本机调试包](../../部署/README.md#local-build)。在其他机器上先按[源码说明](../../代码/项目代码/relay/README.md#start)构建，将下方 `B` 改为实际可执行文件路径。需要 Node.js 20+。浏览器项另需按[浏览器说明](../浏览器/README.md#pool)装好 Chrome 与官网测试依赖。

```shell
B="$PWD/发布包/MacOS-arm64/jobs-relay"
node 测试/双节点验收/control.mjs "$B"
node 测试/双节点验收/control.mjs "$B" --tenants
node 测试/浏览器/pool.mjs "$B" all
```

- [控制进程测试](./control.mjs)临时申请回环端口，清除传给子进程的外部 JR 配置。第一批并发创建 40 个会话，强制停止本次调度子进程，保留节点并核实 80 份预留，再重启调度器。旧授权必须回收，重放必须全部返回 HTTP 409。第二批并发将 40 个会话切到备用节点，逐项比较到期时间，再拒绝旧代次。Unix 用 SIGINT 停服，Windows 走逐项撤销。只验控制接口，未产生 40 路视频。
- [浏览器测试](../浏览器/pool.mjs)使用调试页、合成视频与数据通道。核对两端实际选中节点、两次递增的解码帧及消息、节点双向字节和最终回收。丢包只作用于专用回环测试转发器。双停、撤销和用户结束均须停下，迟到响应不得恢复业务。
- `--tenants` 启动独立的双节点与调度池，实测[租户命令](#tenant)、文件保护、越权与失效令牌拒绝、停止后跨租户隔离和最终回收。
- 上述各项都自行创建配置与进程，结束后回收。若中途强制结束整个测试宿主，须先按启动时的实例归属核实遗留进程，不要按端口或程序名批量结束进程。

## 二、<span id="manual">手动体验接管</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

下列命令在仓库根目录运行。先核实端口空闲，使用专用调试目录。另可用[多实例部署](../../部署/README.md#nodes)启动两个节点，将节点配置路径传给调度器。部署脚本管理节点，调度进程仍独立启动。

```shell
B="$PWD/发布包/MacOS-arm64/jobs-relay"
LAB="$(mktemp -d)"
printf '实验目录 %s\n' "$LAB"
JR_PORT=23100 JR_API_PORT=23101 JR_TLS_PORT=23102 JR_MIN_PORT=23110 JR_MAX_PORT=23209 "$B" init --config "$LAB/first.json"
JR_PORT=23300 JR_API_PORT=23301 JR_TLS_PORT=23302 JR_MIN_PORT=23310 JR_MAX_PORT=23409 "$B" init --config "$LAB/second.json"
"$B" pool-init --config "$LAB/pool.json" --port 23500 --node "$LAB/first.json" --node "$LAB/second.json"
```

在三个终端分别设置同一个 `B` 和上一步打印的 `LAB`，按顺序各执行一行并保持运行。

```shell
"$B" serve --config "$LAB/first.json"
"$B" serve --config "$LAB/second.json"
"$B" pool --config "$LAB/pool.json"
```

打开[双节点演示](http://127.0.0.1:23500/pool-demo)，启动后等两端出现稳定回执，观察实际节点。按 Ctrl+C 停掉被选中的那一端。等待备用节点的两次收发采样，再恢复原节点。结束页面会话，核对活动、预留、授权和待清理均归零，再依次停调度与两个节点。先保留调度配置与同目录 SQLite，未清完前不要替换节点顺序或删除日志。

## 三、<span id="api">宿主接入约定</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[调度服务](../../代码/项目代码/relay/src/pool/mod.rs)只监听 IPv4 回环。可配置 2 至 8 个同模式自有节点，重复端口和复用角色密钥均拒绝。线上初始化及启动都必须带 `--production`，不给调试页或取令牌入口。配置内有各节点签发、观察令牌及调度服务令牌，使用本机受保护目录。Unix 文件须仅属主可读写，其他系统需自行设专属访问控制。禁止把服务令牌发给业务浏览器。调试页仅限可信单用户电脑。

| 接口 | 受信宿主的责任与返回 |
| --- | --- |
| GET `/v1/status` | 观察或服务令牌，查看就绪、排空、采样、预留、会话和待收回数。就绪是一次采样，最终准入由目标节点锁内复核 |
| POST `/v1/start` | 服务令牌或对应租户令牌，提交 tenant、唯一 session、transport 及两个不同的 subjects。线上必填真实主体，调试缺省 A、B。选 udp、tcp 或 tls。宿主核验业务许可后分别交付 peers 中各自一份，禁止把两份凭据同时给任一远端 |
| POST `/v1/session` | 提交 tenant 与 session。active 为假时停止。active 为真且 available 为假代表旧节点失联或重启，不能据此判定媒体可用 |
| POST `/v1/switch` | 同时提交当前 generation。拒绝过时代次，最多从第 1 代切到第 4 代。复用原租户、主体、传输和最晚到期时间。备用不足时保留仍有效的旧代次，宿主可决定停止 |
| POST `/v1/revoke` | 先停止宿主交付，再提交 tenant 和 session。允许重复，先到的取消也会阻断迟到的创建。`closed` 为本次关闭数，`pending` 为尚未回收数，`state` 区分确认、待处理、已过期未确认、未发放即封禁。仅 `confirmed` 为真表示已确认。撤销必须经过调度器，不能只在断联的单节点上操作 |

认证头采用 `Authorization: Bearer <令牌>`。服务令牌可管理池内全部租户，业务宿主承担租户和设备鉴权。没有可选节点、从未发放的请求恢复后可以使用原标识重试。一旦尝试签发即保留防重放记录。响应丢失时先查状态并撤销原会话，不通过重放找回明文凭据。调度器在节点自身的计量之外执行[单池配额](#tenant)。不同调度池、直接签发和跨地域节点不共享额度。

[选择与切换](../../代码/项目代码/relay/src/pool/routes.rs)跳过排空、响应过期、容量不足及模式不符的节点，按当前活动与预留占比选择，在 4 秒尝试窗口内依序检查最多八个候选，单次请求另有超时。节点按配置和可分配的端口范围取较小容量，签发前实际绑定两个 UDP 端口。换代时检查原节点，若明确撤销或认证失败则停止。在旧节点不可达期间，原凭据可能短暂继续有效。调度器会记录待撤销，旧授权最晚由节点到期处理。不能承诺网络分区期间即时全局撤销。

[本机持久化](../../代码/项目代码/relay/src/pool/journal.rs)在配置旁创建 `.routes.sqlite`，只允许一个调度器。先记发放意图再请求凭据，切换后原代次进入回收队列。每批最多 32 项，失败按 2 至 30 秒重试，超过凭据期限后移除。会话摘要额外保留 300 秒防迟到重放。含租户、内部会话和节点名，不保存 ICE 口令。进程重启一律结束旧会话并尝试回收，未完成的继续重试。日志不是跨机复制，不能用旧备份恢复已撤销权限。

## 四、<span id="sustain">长连接与短连接分开验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在空闲、隔离的调试节点上执行。令 `cfg` 指向单个节点配置。默认凭据期限 600 秒，可运行 300 秒测试。运行 630 秒前须在新建的隔离配置内将 `ttl` 改成 1000 并重启，设置独立测试证书才包括 TLS。程序会拒绝超过凭据期限减 15 秒的测试，不延长授权来通过验收。

```shell
"$B" sustain --config "$cfg" --seconds 300
"$B" soak --config "$cfg" --seconds 60 --clients 2 --packets 20
```

[长连接](../../代码/项目代码/relay/src/probe/sustain.rs)为每种入口保持同一对分配，约每 200 毫秒发送带序号的 997 字节往返，约每 45 秒刷新和重绑。首次刷新故意传入过期挑战码，核验带完整性保护的 438 响应再重试一次。任意有效样本间隔达到 3 秒、报文不符、出现额外分配、计数失衡或丢包均失败。可在运行中另开终端先执行 `drain`，跨过一次刷新后再 `resume`，结束时必须恢复接单。[轮换压测](../../代码/项目代码/relay/src/probe/soak.rs)反复新建和释放，单独统计。两项均不代替公网或多日稳定性验证。

**突发与定速要分开记录。** `stress` 默认不控制发包速度。设置 `--rate 100` 表示每对连接每秒目标 100 次通道往返，范围 1 至 1000，0 恢复不限速。采用跳过迟到时刻的定时器，实际速度以输出耗时为准。工具拒绝超出原授权或权限时长的定速计划。单次通道往返超过 3 秒记为失败，禁止把超时解释为通过。

```shell
"$B" stress --config "$cfg" --clients 32 --packets 1000 --rate 100
"$B" stress --config "$cfg" --clients 64 --packets 1000 --rate 100
"$B" status --config "$cfg"
```

在独立空闲调试节点上去掉 `--rate 100` 可复验突发。节点本身的入口保护保持开启。触发限额时核对 `stats.ingress_limited`、`stats.drops` 增量和最终剩余授权，失败即停止该命令，后续未执行的入口不计入通过。

## 五、<span id="tenant">租户授权与全池配额</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在[手动体验](#manual)启动的调度器旁操作。以下两条命令分开执行，第二条会结束该租户当前全部受管会话。

```shell
"$B" tenant-grant --config "$LAB/pool.json" --tenant alpha --seconds 300 --out "$LAB/alpha.tenant"
```

- 发放对应 `POST /v1/tenant-grant`，正文为 `{"tenant":"alpha","seconds":300}`。仅全池服务令牌可用。时长 30 至 3,600 秒，同一租户同时只允许一份。签发文件用新路径，Unix 权限 0600，仅交给该租户的可信业务服务。命令不会打印令牌。写文件失败时若服务端已签发，须等待到期或评估全租户停用的影响。
- 业务服务在本机使用文件内的 `api_port` 和 `token` 调用本租户的 start、session、switch、revoke。服务仍须核验用户和真实设备身份。租户令牌不能观察整个池、管理其他租户或再次发放。新会话和切换均受凭据剩余时间约束，切换不延长原期限。令牌只在内存保存摘要，调度器重启即失效。只将各端的短期 ICE 凭据分别交给浏览器。

```shell
"$B" tenant-stop --config "$LAB/pool.json" --tenant alpha
```

- 停用对应 `POST /v1/tenant-stop`，正文为 `{"tenant":"alpha"}`。仅全池服务令牌可用。使令牌失效，并收回该租户在池中的全部会话，包含全池服务为其创建的会话。返回 `keyRemoved`、`retiredSessions`、`pending`。离线节点仍可能等到凭据到期。该操作不会永久封禁租户，也不影响绕过此池直接签发的凭据。线上命令额外带 `--production`。
- 新建配置的 `tenant_limit` 和 `subject_limit` 分别取成员节点对应最小值，旧配置缺省为 128、8。每对占租户两个名额，两个不同主体各占一个。切换到备用节点仍按一对计。旧节点失联时，所有副本收回或到期才释放。缺少主体摘要的旧记录在清理前阻止该租户继续申请。配额不足返回 429，未签发的标识可在释放后重试。
- 查看池状态 `quota` 的占用、未结清会话、旧记录和拒绝计数。查看撤销结果时区分 `confirmed`、`pending`、`expired`、`blocked`。已过期未确认不能当作节点已答复。[授权](../../代码/项目代码/relay/src/pool/tenant.rs) · [计量与回收](../../代码/项目代码/relay/src/pool/quota.rs)

## 六、<span id="isolation">突发和过载隔离</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

使用独立空闲的回环调试节点，配置至少四个可用分配。启用调试证书后突发覆盖三种入口。先后单独执行，避免与其他压力任务混跑。长连接复验用独立配置，将 `ttl` 设为至少 1,275 秒后重启。

```shell
"$B" stress --config "$cfg" --clients 32 --packets 1000
"$B" stress --config "$cfg" --clients 64 --packets 1000
"$B" status --config "$cfg"
"$B" isolation --config "$cfg"
"$B" soak --config "$cfg" --seconds 90 --clients 4 --packets 64
"$B" sustain --config "$cfg" --seconds 1260
```

[隔离探针](../../代码/项目代码/relay/src/probe/isolation.rs)让一对 TCP 连接发送 32 批各 512 帧，另一对 UDP 完成 80 次逐条核对的往返。两个方向都做刷新。必须确实触发队列溢出、正常连接在重叠时段仍有回执、授权回收与队列计数平衡。撤销后额外送入独特标记，观察 250 毫秒。未产生队列溢出也判定测试失败，记录后独立复验。过载流允许丢弃，不能合并到无定速常规压测中。[样本与失效边界](../../.项目相关报告/负载与权限回归/README.md#load)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
