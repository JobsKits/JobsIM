# JobsRemoteKits · 独立回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、源码与离线演练](#check)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从[组件根目录](../README.md)执行。先按[核心构建说明](../代码/项目代码/Core/README.md#build)准备本机及 WebAssembly 目标工具链。所有命令只使用本组件内的源码，回环检查不连接其他设备。

## 一、<span id="check">源码与离线演练</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```sh
node 代码/项目代码/Core/Build.mjs
node 代码/项目代码/Core/Build.mjs wasm32-unknown-unknown
node 代码/接入示例/Web/BuildEmbedded.mjs
node 代码/项目代码/Core/Verify.mjs
node 测试/Preview.mjs
```

[原生及网页模块](../代码/项目代码/Core/Verify.mjs)分别验证授权、撤权和压力计数。[预览检查](./Preview.mjs)逐项比对官网、双端演练、浏览器组件和离线页的响应，核对离线页内嵌的模块与当前构建一致。结束后关闭回环服务。

在 Mac 上运行 `node 测试/CocoaPods.mjs`，按[本地 Pod 说明](../代码/接入示例/Apple/CocoaPods/README.md)验证两端链接及本机授权和坐标换算。运行 `swift run --package-path 代码/接入示例/Apple/MacOS ConsentDemo` 可交叉验证本地包接入。

需要手动体验时运行 `node 代码/接入示例/Web/Preview.mjs`，访问终端地址的 `/demo/`、`/kits/` 和 `/offline/`。按 Ctrl+C 退出。完整浏览器交互见[官网说明](../官网/README.md)。系统输入、移动真机和异地公网需要各自的环境另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
