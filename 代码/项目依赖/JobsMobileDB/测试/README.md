# JobsMobileDB · 测试入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行命令与压测选项](#%E8%BF%90%E8%A1%8C%E5%91%BD%E4%BB%A4%E4%B8%8E%E5%8E%8B%E6%B5%8B%E9%80%89%E9%A1%B9)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录提供 JobsMobileDB 的功能验证和压力测试。

## 一、<span id="运行命令与压测选项">运行命令与压测选项</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下命令在工程根目录执行。CMake 自带的[事务示例](../代码/项目代码/Tests/Example.cpp)、[契约](../代码/项目代码/Tests/Contract.cpp)和[负载程序](../代码/项目代码/Tests/Workload.cpp)跟随源码工程，以保持源码包可单独构建。

```sh
node 代码/项目代码/Tools/Sync.mjs --product
out="$(mktemp -d)"
cmake -S 代码/项目代码 -B "$out" -DCMAKE_BUILD_TYPE=Release -DJMDB_TESTS=ON
cmake --build "$out" --parallel 3
ctest --test-dir "$out" --output-on-failure
"$out/Workload" 10000
```

最后一行单独运行压测。核对输出中的 `passed=true`、`initialRows=10000` 和 `rounds=100`。

`--product` 检查独立组件和示例。具备 JobsIM 源码时，再用 `--local` 检查内嵌依赖及消费端声明。首次构建的联网和离线依赖准备见[核心测试](../README.md#start)，跨端覆盖和实测范围见[项目相关报告](../.项目相关报告/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
