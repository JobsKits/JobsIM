# JobsIM 单机同步压测入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、离线合成回归](#self-test)
- [二、如何读同步证据](#evidence)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本脚本用临时数据库集群、JetStream 和 TLS 网关运行热群、WSS 重连补拉及附件并发。运行方式和证据口径见[单机同步压测报告](../../../../.项目相关报告/测试/后端/2026-12-03-单机同步压测/README.md#reproduce)。

## 一、<span id="self-test">离线合成回归</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在本目录用 [**Python**](https://www.python.org/) 3 运行[脚本](./单机同步压测.py)。自测只使用标准库和内存合成页，不安装依赖、不启动服务、不连接网络。

```shell
python3 -B 单机同步压测.py --self-test
```

2026-12-25 通过语法编译和离线自测，核对重复投影、跨请求冲突、缺失 ID、精确序号、限流、断点无进展、循环游标、超过 1 MiB 及快照切换要求。本轮未重新运行单机压测。实际夹具要求显式提供数据库工具目录、服务端、消息代理和证书工具，使用私有临时目录并主动重启夹具内的代理进程，结束后回收。

## 二、<span id="evidence">如何读同步证据</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

原 JSON 字段与最后一次引用的 `*_visible` 指标保留。成功时标准输出追加 `sync_evidence`，测量阶段失败时标准错误输出 `partial_sync_evidence`。两者仅反映 HTTP 解码，设备落库、气泡与合格 ACK 未采集，值为 `null`。未输出游标令牌、消息正文或认证材料。

| 字段 | 口径 |
| --- | --- |
| `messages`、`observer_order` | 每次合成首发记录客户端 ID、服务端 ID、创建代际和创建序号。数组按观察者顺序列出身份、会话、发件人和顺序全部相符的投影次数。在线端要求三批齐全，重连端只要求此前完成的热群及停机批，附件与重连并发。 |
| `observers` | 分端记录页起止位置、流头、字节、过滤范围和失败计数。同一事件重复出现计入 `repeated_origins`，同一消息的其他事件计入 `additional_projections`。同一原单出现额外服务端 ID 单列，另核不同原单共用服务端 ID 或创建顺序。 |
| `latency`、`response_counts` | 原 `latency` 增加请求至响应头、读取、JSON 解码及页校验分位数。`sync_evidence.latency` 按批次统计首发至回包、首发至首次匹配解码和回包至首次匹配解码。解码早于发端回包另计，后一区间不采负值。HTTP 429 计数后中止，不将失败轮次记作成功。 |

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>
