# JobsRemoteKits · 项目代码

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录与入口](#contents)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从[组件首页](../README.md)准备工具链，运行[独立演练](../.测试/接入验证/Web/README.md)。共享和控制共用同一套会话状态。宿主核实观看者身份并处理平台权限，组件负责检查本次会话是否允许输入。

## 一、<span id="contents">目录与入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 位置 | 职责 | 开始使用 |
| --- | --- | --- |
| [Core](./Core/README.md) | Rust 管理授权、顺序和到期，C++ 映射画面坐标 | [公共接口](./Core/Include/JobsRemoteKits.h)与[构建脚本](./Core/Build.mjs) |
| [浏览器演练](../.测试/接入验证/Web/README.md) | 本机演练、拒绝与收回、离线操作 | [预览服务](../.测试/接入验证/Web/Preview.mjs)和[单文件示例](../.测试/接入验证/Web/Embedded/index.html) |
| [Packages](./Packages/) | 按平台接入 | [Web](./Packages/Web/README.md) · [Apple](./Packages/Apple/README.md) · [MacOS](./Packages/MacOS/README.md) · [Android](./Packages/Android/README.md) · [鸿蒙](./Packages/HarmonyOS/README.md) · [桌面](./Packages/Desktop/README.md) |

[组件官网](../.官网/README.md)位于仓库根目录。调整相对位置后，从组件根目录执行[回归检查](../.测试/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
