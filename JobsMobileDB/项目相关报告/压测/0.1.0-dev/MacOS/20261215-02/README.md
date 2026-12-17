# <span id="前言">20261215-02 · [**MacOS**](https://www.apple.com/macos/) 合成消息实测</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[汇总及复现命令](../../../README.md) · [1 万](./10000.json) · [10 万](./100000.json) · [100 万](./1000000.json) · [源码与结果 SHA-256](./SHA256SUMS)

- 主机为 [**Apple**](https://www.apple.com/) M5、32 GiB、[**MacOS**](https://www.apple.com/macos/) 27.2.1 arm64。[**Apple Clang**](https://developer.apple.com/xcode/cpp/) 21.0.0、[**CMake**](https://cmake.org/) 4.5.1、Release，`0.1.0-dev` 来自 JobsIM 基线 `dd042b40` 的未提交工作树。源码身份以摘要为准，可在[压测目录](../../../README.md)运行 `shasum -a 256 -c 0.1.0-dev/MacOS/20261215-02/SHA256SUMS`。
- ABI 1，内嵌 [**SQLite**](https://www.sqlite.org/) 3.53.0，[**WAL**](https://www.sqlite.org/wal.html)、FULL、双 fullfsync、外键，无加密，单写双读。单请求默认 5 秒。初始数据每批 512 条。种子 20261215，正整数 ID 的每五条分一条到冷会话，每八条一个时间戳槽，正文按固定公式生成 64、128、256 或 512 字节。正文以同一字符填充，不能推算真实数据压缩率。补拉用负整数 ID，新增发送用初始最大值后的 ID，均属于热会话，时序不重叠。按会话、时间戳和唯一 ID 索引读取。
- `raw` 的四组数组用相同下标关联同一轮。`us` 从调用 ABI 前到结果解析完成，包括 ABI 内解析，不含测试程序准备请求、线程创建及宿主渲染。`queueUs`、`executeUs` 由核心提供，后者已包含写请求的 `commitUs`。`finishUs` 从屏障释放到该请求完成 [**WAL**](https://www.sqlite.org/wal.html) 采样。吞吐按 12,900 条唯一新增消息除以各轮屏障到收齐结果的时间之和，排除轮间准备、预填与验收。三个规模分别为 12,586、14,225、14,092 条／秒，含并行读取，不能替代持续饱和写入吞吐。
- 关闭后先以另一账号开原库，预期拒绝。正确账号重开后每 500 条按 ID 反向扫描，逐条核对 ID、时间、会话、正文，要求总数为初始数加 12,900。按发送 ID 重投 100 次并核对原回执。批量确认两次，再开库核对待发为零。仅在所有断言通过时输出 `passed=true`。
- 试跑时首轮发送前的最近一条可能跳过整五 ID 的冷会话记录。初版参考序列只允许跳一条，导致 1 万档有正确性告警。调整参考序列以排除冷会话后重跑全部档位。该问题在探针预期值，未修改数据库逻辑。芯片、缓存和背景负载会改变时间，精确结果查原始样本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
