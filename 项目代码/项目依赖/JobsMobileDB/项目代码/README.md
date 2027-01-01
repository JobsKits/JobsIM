# JobsMobileDB · 项目代码

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、模块职责与依赖](#%E6%A8%A1%E5%9D%97%E8%81%8C%E8%B4%A3%E4%B8%8E%E4%BE%9D%E8%B5%96)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从 [CMake 入口](./CMakeLists.txt)构建核心。[公共头文件](./Include/jmdb.h)定义接口，[数据库实现](./Core/Database.cpp)与[调度器](./Core/Dispatcher.cpp)负责读写和任务调度。依赖版本和校验值见[依赖声明](./Dependencies.cmake)。

## 一、<span id="模块职责与依赖">模块职责与依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [原生共用示例](../.测试/接入验证/Cpp/README.md)、[各端示例](../.接入示例/README.md)和[各端组件包](./Packages/README.md)用于运行和接入。
- [浏览器](./Bridges/Web/README.md)、[iOS](./Bridges/iOS/README.md)、[Android](./Bridges/Android/README.md)和[鸿蒙](./Bridges/Harmony/README.md)按平台桥接。
- CMake 配套测试在 `Tests/`，实验代码在 `Experiments/`。[验收入口](../.测试/README.md)汇总命令和范围。[包同步工具](./Tools/README.md)可以核对组件包与宿主。
- [官网](../.官网/README.md)在工程根目录维护。独立源码包保留本目录的[许可证](./LICENSE)与[第三方声明](./ThirdPartyNotices.txt)。许可证与项目根目录核对，第三方声明与 Apple、Android 和 HarmonyOS 原生包逐一核对。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
