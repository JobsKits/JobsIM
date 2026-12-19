# JobsIM 单机同步压测

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、负载与采样](#workload)
- [二、对照结果](#results)
- [三、复现](#reproduce)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

实测日期为 2026-12-03。单台 Mac17,4（10 逻辑核、32 GiB），Go 1.27.4，[**PostgreSQL**](https://www.postgresql.org/) 18.7，NATS Server 2.15.3，应用用生产 `jobsimd --service all` 路径。业务和恢复账本使用本机两个独立数据库集群，JetStream 单副本文件存储。所有进程、测试证书、端口、账户、正文和附件均由夹具创建并清理，所有服务仅监听回环地址。

原发布器使用提交 `69203f2f` 的 `sync_nats.go` 覆盖同份 Go 源码，保留其余代码。按原版、改版、原版、改版顺序运行，每轮使用新集群、消息总线存储和测试账户。

## 一、<span id="workload">负载与采样</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 创建 20 个合成账户和一个 20 人热群。8 个写手连续提交 300 条文本，1 个观察端用前台 WebSocket 提示和带原游标的 HTTPS 分页记录消息可见时间。此处提示连接使用自签测试 CA 并执行证书校验。
- 停止 JetStream 并写入 20 条文本，随后启动原总线存储。11 个已保存旧游标的账户并发发起 WSS 和 HTTPS 补拉，逐一校验 320 条预期消息。WSS 握手返回 503 时先走 HTTPS 补偿，再限时重接 WSS。
- 4 个附件工作线程与重连客户端共享同一节点，上传 32 个 1 MiB 文件，绑定群消息后由观察端下载，核对每份 SHA-256。该项目测的是异步附件上传和下载。
- 按最近秩统计 p95／p99。同步分页从发出 GET 到获得可用页面，含同游标重试。消息可见从发出原发信请求到观察端获得包含该消息的同步页。积压每轮采样间隔约 80 ms 加查询时间。JetStream 分别取待投递数与已投递待确认数的峰值。
- 通过 `log_lock_waits=on`、`deadlock_timeout=1ms` 读取已完成锁等待，按 `message.heads` 会话序号、`sync_clock` 来源序号、`sync.owner_import` 导入游标、`sync.events` 流位点、`sync_publication` 发布游标归类。低于采样阈值的等待无分位数据。

## 二、<span id="results">对照结果</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

四轮分别完成 352 条消息、11 个客户端补齐、32 个附件字节校验。共 44 个重连样本和 128 组附件往返。分位值格式为 p95／p99，单位毫秒。各轮分别计算，保留样本小的尾延迟波动。

| 指标 | 原版第一轮 | 改版第一轮 | 原版第二轮 | 改版第二轮 |
| --- | ---: | ---: | ---: | ---: |
| 热群发送吞吐（条／秒） | 71.75 | 66.93 | 52.60 | 76.94 |
| 热群发出至同步可见（各 300 条） | 2834.89／4232.55 | 2441.64／4156.62 | 1829.24／5379.89 | 562.02／4465.33 |
| 重连补拉单页（样本数） | 1335.99／1995.32（83） | 446.33／1617.46（81） | 1295.50／2114.91（84） | 1944.47／3090.72（87） |
| 每端重连至补齐（各 11 端） | 2653.02／2653.02 | 2345.94／2345.94 | 2617.53／2617.53 | 3775.43／3775.43 |
| 附件上传（各 32 次） | 89.82／93.47 | 90.81／92.05 | 77.78／78.05 | 72.96／78.92 |
| 附件下载（各 32 次） | 1847.88／2524.22 | 1882.52／1948.94 | 1441.11／2362.88 | 2986.31／3339.88 |
| 会话序号锁等待（样本数） | 18.62／18.91（122） | 16.78／18.03（87） | 19.93／19.95（94） | 15.90／16.80（92） |
| 原事件导入进度锁等待（样本数） | 63.95／71.10（23） | 77.74／80.18（35） | 56.01／59.85（21） | 60.11／63.89（43） |
| 同步事件流位点相关等待（样本数） | 16.36／16.41（25） | 14.80／22.71（25） | 7.38／9.48（26） | 7.43／7.43（17） |
| 消息 Outbox 待确认峰值（条） | 52 | 54 | 52 | 52 |
| Outbox 峰值等待年龄（秒） | 3.125 | 3.116 | 3.132 | 3.178 |
| 总线重启至发布积压清零（秒） | 2.81 | 2.80 | 2.95 | 3.02 |
| JetStream 峰值待投递／待确认（条） | 6／0 | 22／10 | 5／8 | 6／4 |

4 轮均未采得大于 1 ms 的 `sync_clock` 与 `sync_publication` 等待。热群同步尾延迟两轮均下降，第二轮的重连与附件读取更慢，单机总吞吐未呈同方向变化。发布改动的直接证据来自隔离回归，用阻塞确认验证发布等待期间连接池空闲且发布行可用 `NOWAIT` 获取，并覆盖连续前缀、重复发送与旧恢复代际确认。

调试压测另观察到总线重连时 WSS 握手 503、一次 HTTP 补拉 500、一次附件发信 503。正式四轮的重试计数为零。回环、小群、短时突发属于此处实测范围。长时间运行、移动弱网、真实用户规模和 WebRTC 媒体并发需要单独验收。[四轮原始汇总](./运行结果.json)

## 三、<span id="reproduce">复现</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在项目根目录执行。先将 `JOBSIM_GO`、`JOBSIM_PG_BIN`、`JOBSIM_NATS`、`JOBSIM_OPENSSL` 指向本机安装的可执行 Go、数据库工具目录、NATS Server 和 OpenSSL。NATS 监测端口同样仅绑定回环地址。[压测入口](../../../../测试/部署/MacOS/单机同步压测.py/单机同步压测.py)

```zsh
work=$(mktemp -d -t jobsim-single-node-ab)
backend="$PWD/代码/项目代码/后端/Go"
harness="$PWD/测试/部署/MacOS/单机同步压测.py/单机同步压测.py"
git show '69203f2f:代码/项目代码/后端/Go/sync_nats.go' > "$work/sync_nats_original.go"
python3 - "$backend" "$work" <<'PY'
import json
from pathlib import Path
import sys

backend, work = map(Path, sys.argv[1:])
mapping = {str(backend / "sync_nats.go"): str(work / "sync_nats_original.go")}
(work / "original.json").write_text(json.dumps({"Replace": mapping}))
PY

"$JOBSIM_GO" -C "$backend" build -overlay "$work/original.json" -o "$work/jobsimd-original" ./cmd/jobsimd
"$JOBSIM_GO" -C "$backend" build -o "$work/jobsimd-updated" ./cmd/jobsimd
for run in original-1 updated-1 original-2 updated-2; do
  python3 "$harness" --pg-bin "$JOBSIM_PG_BIN" --jobsimd "$work/jobsimd-${run%-*}" \
    --nats-server "$JOBSIM_NATS" --openssl "$JOBSIM_OPENSSL" > "$work/$run.json"
done
```

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>
