# JobsRemoteKits · 鸿蒙原生桥接

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、构建与检查](#build)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[桥接源](./Bridge.cpp)把 [12 个函数](../../Core/Include/JobsRemoteKits.h)映射到 [ArkTS 类型](./Index.d.ts)。传入本机单调毫秒时间，先校验参数类型、个数、数值范围，再调用核心。会话句柄只交给本机可信代码。

## 一、<span id="build">构建与检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以已安装工具链的 native 目录设置 OHOS_NATIVE，在此目录执行。产物仅针对 arm64-v8a。

```sh
cmake -S . -B "$OUT" -DCMAKE_TOOLCHAIN_FILE="$OHOS_NATIVE/build/cmake/ohos.toolchain.cmake" -DOHOS_ARCH=arm64-v8a -DOHOS_STL=c++_static
cmake --build "$OUT"
```

在 DevEco Native 26.0.0.105 编出 `libjobs_remote_kits.so`。宿主通过 CMake 引入该目录并配套注册类型声明。先对 `jr_new` 的结果判空，退出时调用 `jr_stop` 和 `jr_free`。[本机适配测试](./Verify.cjs)使用同一桥代码和 MacOS 库，在 Node-API 环境跑过 12 项导出、错误参数与授权回收。鸿蒙设备加载尚待验证。两套基础工程的示例当前走离线 WebAssembly 路线。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
