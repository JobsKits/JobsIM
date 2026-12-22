# JobsRelayKits · 两端异地验收与节点监测

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、同一台 Mac 上试跑](#local)
- [二、真实异地验收](#remote)
- [三、独立只读监测与持续压测](#monitor)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：52（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**先在本机复现，再换成两个网络。** 节点管理端负责签发和收尾，两端只各拿一份五分钟以内的测试票。每端独立建立 TURN 分配，实际发送并核对对方回显的随机数据。验收期间只传测试数据。无需开放节点的管理端口。

[命令实现](../../代码/项目代码/relay/src/probe/witness.rs) · [节点预约与回收](../../代码/项目代码/relay/src/diagnostic.rs) · [本机实测](../../.项目相关报告/生产准备/README.md) · [部署](../../部署/README.md#commands)

## 一、<span id="local">同一台 Mac 上试跑</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 JobsRelayKits 根目录打开终端。本例使用[本机包](../../部署/README.md#local-build)，其他平台用各自构建的 `jobs-relay`。选择空闲端口，在独立目录创建临时调试实例。保留当前终端，在每行执行成功后继续。

```shell
umask 077
R="$PWD/发布包/MacOS-arm64/jobs-relay"
D="$(mktemp -d)"
"$R" init --config "$D/node.json"
"$R" serve --config "$D/node.json" &
node_pid=$!
```

等启动窗口报告监听地址后，在同一终端先运行状态检查。状态成功后继续。启动顺序可互换。任一进程失败仍要执行最后的收尾命令。重测时为 `--out` 换一个新目录，旧票不能复用。

```shell
"$R" status --config "$D/node.json"
"$R" tickets --config "$D/node.json" --transport udp --out "$D/round1"
"$R" witness --config "$D/round1/A.ticket" > "$D/round1/A.json" &
a_pid=$!
"$R" witness --config "$D/round1/B.ticket" > "$D/round1/B.json"
wait "$a_pid"
"$R" finish --config "$D/node.json" --out "$D/round1" > "$D/round1/finish.json"
"$R" reconcile --config "$D/round1"
"$R" status --config "$D/node.json"
```

同轮离线核对预期 `receiptsMatch=true`。独立打开两端结果文件，预期两次 `echoVerified=true`、两次 `released=true`。收尾看到 `bothDirectionsObserved=true`、`ticketsRevoked=2`，独立实例的 active、reserved、grants 回到 0。本机两端通常为 `distinctSourceAddresses=false`。按第三节需要先跑监测，再停止此终端启动的实例。临时目录含凭据，试验结束后仅清理此次创建的目录。

```shell
kill -INT "$node_pid"
wait "$node_pid"
```

## 二、<span id="remote">真实异地验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. 在受控测试服务器按[线上步骤](../../部署/README.md#commands)部署，确认公网地址、绑定地址、TLS 域名、证书和防火墙规则与计划一致。配置文件留在服务器。本机 `check` 使用两份分配、双向转发、续租、释放，仍应显示 `pending-external`。同节点内部端口互通不证明外部 UDP 分配端口可达。
2. 准备两台授权设备，分别接入独立网络。记录节点和两端构建、网络类别、时间和入口类型。校准时钟。下面的 `R` 代表各机可信可执行文件，`CFG` 是节点本地的配置文件路径，`OUT` 是节点独占且尚未创建的目录。先在节点执行。

```shell
"$R" check --production --config "$CFG"
"$R" tickets --production --config "$CFG" --transport tls --out "$OUT"
```

3. 经受保护的通道分别交付 A.ticket 和 B.ticket。每端仅接收自己的文件，保留仅当前用户可读写的权限。节点上的 controller.json 留作收尾。两端从独立可信来源核对服务证书的签发机构，`CA` 是相应 PEM 信任文件。请勿复制节点配置、管理令牌或服务端私钥。分别在两台设备执行对应的一条命令。

```shell
"$R" witness --production --config ./A.ticket --ca "$CA" > A.json
"$R" witness --production --config ./B.ticket --ca "$CA" > B.json
```

4. 两端保留不含凭据的结果和退出码。节点完成收尾。中途取消也执行 `finish`，它会立即撤销本次两票并关闭仍在使用的分配。缺少该步骤时，剩余预留在票过期后清理。节点重启、票已过期或已撤销后无法取回旧结果，须重新签发。

```shell
"$R" finish --production --config "$CFG" --out "$OUT" > "$OUT/finish.json"
"$R" status --production --config "$CFG"
```

5. 在独立目录中汇集本轮两端的 A.json、B.json 和节点的 finish.json。只收这三份回执。检查来源可信后设置 `RESULTS` 为该目录，任意一机离线复核。命令不连接节点，不读取票据。核验同一轮编号、角色、入口、双方成功、回收及节点收发。线上模式另要求节点观察到两个不同来源地址。若两端共用出口，保留人工核对结论。回执为普通 JSON，工具能排除混用与缺漏，不能证明文件未被修改或两条网络真正独立。

```shell
"$R" reconcile --production --config "$RESULTS"
```

6. 换新目录分别用 `--transport udp`、`--transport tcp` 再跑。两端相应去掉 `--ca "$CA"`。测试票绑定入口和两端预留端口，不允许改为任意目标。排空时拒绝签发，同时最多八组。已领取的票不能二次分配。

| 证据 | 如何判定 |
| --- | --- |
| 设备 A 与 B | 各自退出码为 0、回执匹配且已释放，入口一致。只看到节点收发计数仍可能是单边失败 |
| 节点 | 双向观察为真、两侧已领取且有收发、两票撤销。正常收尾时 closedAllocations 为 0。主动中断时单列被终止数 |
| 网络 | 记录两端独立接入条件。源地址不同仅为辅助信号。结果中的 operator-verification-required 保留人工环境核对，不据此自动标记跨公网通过 |
| 故障与恢复 | 单独一次在等待另一端时执行 finish，旧票必须失败，再换新票重测。另用受控浏览器和外部对端验证真实媒体、换网及分配端口，分开留证 |

## 三、<span id="monitor">独立只读监测与持续压测</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在第一节的隔离节点运行期间执行。只读配置单独导出，只给有权限的运维进程使用。线上导出和监测都要加 `--production`。监测只读取本机回环状态，不向外发送通知。

```shell
"$R" observer --config "$D/node.json" --out "$D/status.observer"
"$R" watch --config "$D/status.observer" --seconds 60
"$R" soak --config "$D/node.json" --seconds 620 --clients 3 --packets 50
```

- [监测](../../代码/项目代码/relay/src/probe/watch.rs)每秒检查一次，单次最多等待两秒。不可达显示 unreachable，样本偏差超过五秒显示 stale。进程代次变化、排空、占用达到九成、限流、丢弃和 I/O 异常分别上报。相同状态合并，两次连续正常才报告 recovered。输出为逐行 JSON。结束时仍异常返回非零，运行中发生过的事件另看 alerts 和各行记录。进程自身若停止，需要外部托管方监督。
- [持续压测](../../代码/项目代码/relay/src/probe/soak.rs)只允许运行在空闲、独占的本机调试实例。每秒尝试启动一轮，错过的轮次跳过，每种已开启的入口并发 1 至 8 对，每对 1 至 1000 次往返，时长 1 至 86400 秒。每轮都重新建连，按 30 轮检查存量，结束核对计数差。未配 TLS 只测 UDP 与 TCP。P50、P95 和 P99 是整轮完成时间，单位为微秒。单个长会话和多天运行需另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
