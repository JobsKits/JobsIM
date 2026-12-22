# JobsRelayKits · 接入示例

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、示例与运行结果](#%E7%A4%BA%E4%BE%8B%E4%B8%8E%E8%BF%90%E8%A1%8C%E7%BB%93%E6%9E%9C)
- [二、本机编译与调试](#%E6%9C%AC%E6%9C%BA%E7%BC%96%E8%AF%91%E4%B8%8E%E8%B0%83%E8%AF%95)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[中继](../项目代码/relay/README.md)和[私网](../项目代码/mesh/README.md)共用跨平台源码。以下命令从[工程根目录](../../README.md)执行，需安装 Rust、Cargo 与 C++17 工具链。

## 一、<span id="示例与运行结果">示例与运行结果</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 示例 | 运行后可以验证什么 |
| --- | --- |
| [Rust 中继](./Relay/local_pair.rs) | 在本机动态端口启动调试节点。两个客户端经 TURN 交换 ping 和 pong，撤销会话后检查活动分配与授权均为零 |
| [Rust 私网](./Mesh/example.rs) | 由 `jobs-mesh demo` 调用。通过本机 UDP 对端和模拟路径样本验证路由切换、回显与撤销 |
| [C++17 帧适配](./Cpp/frame.cpp) | 与[原生实现](../项目代码/relay/Native/Frames.cpp)直接链接，校验 STUN 报文长度并拒绝截断数据 |
| [浏览器双端](./Web/demo.html) | 随中继编译。按[浏览器测试说明](../../测试/浏览器/README.md)启动调试服务并访问 `/demo` |

```sh
cargo run --locked --manifest-path 代码/项目代码/relay/Cargo.toml --example local_pair
cargo run --locked --manifest-path 代码/项目代码/mesh/Cargo.toml -- demo
```

## 二、<span id="本机编译与调试">本机编译与调试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

C++ 示例在 MacOS、Linux 及 Windows 的 MinGW 环境下可用以下命令构建。MSVC 开发者命令提示符中使用 `cl /std:c++17 /EHsc /utf-8 代码/接入示例/Cpp/frame.cpp 代码/项目代码/relay/Native/Frames.cpp /Fe:frame.exe`。

```sh
c++ -std=c++17 代码/接入示例/Cpp/frame.cpp 代码/项目代码/relay/Native/Frames.cpp -o frame
./frame
```

本机调试示例不修改系统路由，不读取线上凭据。跨公网和目标操作系统上的运行情况另见[验收计划](../../测试/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
