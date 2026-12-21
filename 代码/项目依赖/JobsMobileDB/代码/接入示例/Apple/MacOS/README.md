# JobsMobileDB · [**MacOS**](https://www.apple.com/macos/) 写入和重开

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在本目录使用 [**CMake**](https://cmake.org/) 3.21 及以上和 [**Xcode**](https://developer.apple.com/xcode/) 命令行工具。首次构建下载[锁定源码](../../../项目代码/Dependencies.cmake)，离线可在配置命令末尾追加 `-DJMDB_DEPS_DIR="$deps"` 指向已备好的依赖目录。

```sh
out="$(mktemp -d)"
cmake -S . -B "$out"
cmake --build "$out" --parallel 3
ctest --test-dir "$out" --output-on-failure
```

[构建清单](./CMakeLists.txt)直接链接源码目标 `jmdb_apple`。运行 `"$out/OfflineNote"` 可查看结果。[命令行示例](./main.m)用 [JMDBConnection](../../../项目代码/Bridges/iOS/JMDBConnection.h) 在独立临时目录建库，写入一条明文「离线笔记」，关闭连接后重新打开。只读回这一条且清理成功时返回 0。编译产物留在 `$out`。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
