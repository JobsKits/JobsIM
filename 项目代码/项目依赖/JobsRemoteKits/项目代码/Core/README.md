# JobsRemoteKits · 共享会话与坐标核心

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、接入顺序](#contract)
- [二、构建与回归](#build)
- [三、首轮压测记录](#results)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：40（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

共享端通过 [C 接口](./Include/JobsRemoteKits.h) 或 [WebAssembly 模块](#build) 判定当前会话是否允许处理一条输入。[**Rust**](https://www.rust-lang.org/) 负责授权、期限和顺序，[**C++**](https://isocpp.org/) 负责映射可见画面坐标。两种交付形式使用同一份[会话实现](./Sources/Session.rs)和[映射实现](./Sources/Mapping.cpp)，不涉及系统输入注入、屏幕录制或网络连接。

## 一、<span id="contract">接入顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 共享端操作 | 需要宿主保证的条件 |
| --- | --- | --- |
| 建立观看 | `jr_new()` 取得句柄，`jr_start(h)` 从空闲进入观看 | 每对已核实的设备与本次目标独占一个句柄。本机选屏并确认受众后才开始。句柄为 0 时停止建立 |
| 申请控制 | `jr_request(h)` 进入待确认，`jr_deny(h)` 回到观看 | 只接受当前对端的请求。多人房间只看，宿主不调用控制接口 |
| 本机授权 | `jr_grant(h, nowMs, ttlMs)` 返回本次授权编号，0 表示失败 | 仅在本机同意后调用。授权时间必须大于 0 且不超过一小时。传入共享端本地单调时钟，单位毫秒 |
| 查看状态 | `jr_state(h, nowMs)` 返回空闲 0、观看 1、待确认 2 或控制 3 | 按时刷新。时钟回退、非有限值或到达截止时间立即取消控制。到期检查由调用触发，无后台计时器 |
| 应用事件 | `jr_accept(h, grant, seq, nowMs)` 只允许当前授权、期限内且严格递增的非零序号 | 先按身份、通道、目标版本和事件类型校验参数。本机串行应用返回 1 的事件，序号达上限时须重新授权 |
| 结束 | `jr_revoke(h)` 保留画面。停止共享用 `jr_stop(h)`，销毁用 `jr_free(h)` | 本机立即停止使用输入，释放已按下的键、清空队列、清屏并按归属释放媒体。换人、换屏或断线须废弃旧上下文 |

- 授权编号仅区分同一运行实例里的不同批次，不能充当身份凭证或跨重启的会话令牌。多端竞争、唯一操作者及延迟到达的同意操作由宿主在调用前核对。新实例需要新的通道绑定。
- 每个模块实例最多容纳 256 个句柄。句柄和授权编号使用正整数，不回绕。编号耗尽时分配失败，需关闭旧连接后重建实例。无本地持久化。
- 观看端先扣除留黑边距。对横纵轴分别调用 `jr_map(offset, extent)`，得到 0 至 1 的比例。共享端用 `jr_pixel(ratio, size)` 换算到当前画面像素，最远边缘落在最后一个像素。返回 −1 时丢弃整条事件。浏览器传参前应核对数值类型和无符号整数范围，避免隐式截断。

## 二、<span id="build">构建与回归</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行。核验环境使用 [**Node.js**](https://nodejs.org/) 26.15.0、Rust 1.95.0、[**LLVM**](https://llvm.org/) 23.1.7、支持 C++17 的本机编译器。这里记录的是实测组合。自定义 LLVM 安装可通过 `LLVM_HOME` 指向包含 `bin/clang++` 和 `bin/llvm-ar` 的目录。[构建入口](./Build.mjs)只读取现有工具和目标标准库。

```sh
node Build.mjs
node Build.mjs wasm32-unknown-unknown
node Verify.mjs
```

- 无参数时生成本机库。支持指定一个或多个下表目标。`node Build.mjs all` 依次构建全部目标。缺目标时可用 `rustup target add 目标名` 单独准备。浏览器也可设置 `WASM_SYSROOT` 指向同版官方标准库解包后含 `lib/rustlib/wasm32-unknown-unknown` 的路径。
- 原生端添加 `Include` 头文件路径并链接对应 `Dist/<目标>/libJobsRemoteKits.a`。浏览器使用 `WebAssembly.instantiate(bytes)` 加载无导入的 `Dist/remote.wasm`，通过 `instance.exports` 调用同名接口。重建后另行同步各宿主内嵌的模块。
- [回归入口](./Verify.mjs)验证现有分发文件。[原生测试](./Tests/Native.cpp)需要本机编译器和 Rust 主机信息。[浏览器模块测试](./Tests/Wasm.mjs)也可单独运行 `node Tests/Wasm.mjs`。

| 目标 | 本机核验结果 |
| --- | --- |
| `aarch64-apple-darwin`、`x86_64-apple-darwin` | MacOS ARM64 原生及 x86_64 翻译执行均通过，不代表 Intel 实机 |
| `aarch64-apple-ios`、`aarch64-apple-ios-sim`、`x86_64-apple-ios` | iOS 设备和模拟器各架构静态库已交叉编出 |
| `aarch64-linux-android`、`aarch64-unknown-linux-ohos` | Android、鸿蒙 ARM64 静态库已交叉编出 |
| `x86_64-unknown-linux-gnu`、`x86_64-pc-windows-gnu` | Linux、Windows GNU 工具链静态库已交叉编出。Debian、AlibabaCloudLinux、RockyLinux、Ubuntu 和 WindowsOS 分别待原生实测 |
| `wasm32-unknown-unknown` | WebAssembly 已在 Node.js 通过实例化和协议测试，宿主环境另验 |

## 三、<span id="results">首轮压测记录</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

2026-12-20，Apple M5、MacOS 27.3。每轮创建并开始共享、请求、本机允许、按序接受 20 次输入、收回后拒绝 1 次输入、停止并释放。下表为单轮计数和耗时。各环境线程数、调用开销不同，不能直接横比。

| 环境 | 线程 | 完整会话 | 有效事件通过 | 撤销后正确拒绝 | 单轮耗时 |
| --- | ---: | ---: | ---: | ---: | ---: |
| MacOS ARM64 原生 | 8 | 100,000 | 2,000,000 | 100,000 | 37.07 ms |
| MacOS x86_64 翻译执行 | 8 | 100,000 | 2,000,000 | 100,000 | 31.38 ms |
| Node.js WebAssembly | 1 | 100,000 | 2,000,000 | 100,000 | 9.87 ms |

- 额外验证拒绝、过期、重复事件、乱序、旧授权、异常时钟、无效坐标和释放。原生 16 线程竞争同一序号仅放行一次。WebAssembly 256 槽位同时占满后拒绝额外申请并验证会话隔离。
- 九份静态库均核对 12 个公开函数。WebAssembly 模块为 2,018 字节，SHA-256 为 `4d65a3220b4583c01544486925d79e4a53318174a226c2e4ba5541275d211ca5`。
- 本项只统计内存中的会话变更和合成事件。采集、编码、转发、端到端时延、长时运行与设备资源消耗均未计入。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
