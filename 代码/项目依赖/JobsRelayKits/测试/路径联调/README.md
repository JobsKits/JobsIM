# JobsRelayKits · 私网与真实 TURN 联调

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、验证什么](#path)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在本机独立运行[自有节点](../../代码/项目代码/relay/README.md#start)，在本目录执行下列命令。`cfg` 指向该调试节点的私有配置。仅允许回环环境，执行时不修改系统网卡。

```shell
cargo run --locked -- "$cfg"
```

## 一、<span id="path">验证什么</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[联调程序](./src/main.rs)以两台用户态 WireGuard 设备和同一个服务授权建立双向回显。直连走独立 UDP 套接字，备用路径经两份独立 TURN 分配转发密文。更换 UDP 端口使原直连探测超时。为重现优质路径恢复，给中继探测引入 20 毫秒延迟。探测结果交给[选路器](../../代码/项目代码/mesh/src/paths.rs)。预期顺序为直连、三次 TURN、两次直连。每次检查业务数据一致，最后撤销原授权，回收两项分配。

每轮并行探测直连与中继，每条路径各发三次双向探测，单次超时 100 毫秒。响应内容或来源错误会立即报错。只有超时计入丢包。每轮独立计算，选路器沿用上一轮路径与冷却状态。

程序输出逐次路径、原因和[质量统计](../../代码/项目代码/mesh/src/quality.rs)。`meanRttUs` 是有效往返时间的均值，`jitterUs` 是相邻有效往返时间绝对差的均值，两者单位均为微秒。`lossPerMille` 是超时比例的千分数。无数据时对应统计为 null。有效回执少于两次时不参与本轮选路。供选路的毫秒值向下取整，0 表示小于 1 毫秒。实际环境抖动可能导致复测不符合预期，需保留失败记录。夹具建立后，即使断言失败或超时，也会尝试回收两份分配并输出已有采样与回收数。失败时检查退出状态与 `ok`，见[发生过的一次晚切换](../../.项目相关报告/多节点回归/README.md#fixes)。该实验没有接管系统路由，不能证明真实蜂窝网络切换。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
