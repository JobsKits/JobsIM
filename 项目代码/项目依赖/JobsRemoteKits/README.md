# JobsRemoteKits · 屏幕协作组件

![SDK](https://img.shields.io/badge/SDK-Apple%20%7C%20Android%20%7C%20HarmonyOS%20%7C%20Web%20%7C%20Desktop-20665d) ![Core](https://img.shields.io/badge/Core-Rust%20%2B%20C%2B%2B-384158)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、会话授权与浏览器演练](#product-capabilities)
- [二、按平台接入](#packages)
- [三、模块与核心流程](#api)
- [四、依赖与运行条件](#requirements)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：96（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

JobsRemoteKits 帮助宿主应用把共享画面的观看、控制申请和撤销分开处理。

**支持平台**　Web 与 MacOS 已实测。iOS、Android 已通过模拟器测试，鸿蒙已编译。Windows、Ubuntu、Debian、Rocky Linux 与 Alibaba Cloud Linux 已交叉链接，待上机验证。

[接入说明](./.接入示例/README.md) · [离线网页](./.接入示例/index.html) · [接口参考](./.接入示例/api.html)

## 一、<span id="product-capabilities">会话授权与浏览器演练</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **支持平台**　Web 已实测浏览器共享与观看。[**MacOS**](https://www.apple.com/macos/) 已实测原生会话授权与撤销。
- **移动端组件**　[**iOS**](https://developer.apple.com/ios/) 15+ 和 [**Android**](https://developer.android.com/) ARM64（API 24+）已通过模拟器测试，[**HarmonyOS**](https://developer.huawei.com/consumer/cn/) ARM64 原生桥已编译。iPhone 13 上的[原生会话与坐标检查](./项目代码/Packages/Apple/README.md#checks)已通过。Android 与鸿蒙原生组件待真机验证。
- **桌面组件**　[**WindowsOS**](https://www.microsoft.com/windows/)（MinGW）、[**Ubuntu**](https://ubuntu.com/)、[**Debian**](https://www.debian.org/)、[**Rocky Linux**](https://rockylinux.org/) 和 [**Alibaba Cloud Linux**](https://www.alibabacloud.com/en/product/alibaba-cloud-linux) 的 x86_64 库已通过交叉链接，待在各系统运行。

- 用[浏览器演练](./.测试/接入验证/Web/README.md)在一台电脑上验证共享与收回控制。
- 通过[原生会话](./项目代码/Packages/Apple/README.md)检查授权是否有效、输入是否重复，并将画面坐标换算成像素。
- 开发者可在[本地 Pod 示例](./.测试/接入验证/Apple/CocoaPods/README.md)一次验证两种移动端目标与 Mac 宿主。

独立版在仓库根的 `.github/Distribution/README.md` 说明构建与发布，按桌面、Apple、Web、Android、鸿蒙交付五份 SDK，版本发布默认创建草稿。`.发布包/` 仅供本地编译、调试和离线部署，由 Git 忽略。JobsRemote 的 `部署/Serve.mjs` 保留原命令和接口，MacOS 本机协助管道和中继凭据签发由 `项目代码/服务端代码/Serve.mjs` 统一处理。JobsRemote 和 JobsIM 随仓的组件副本只保留业务文件，使用产品自身的构建和发布流程。副本只提供本地依赖，是否接入由各产品决定。

需要屏幕共享的应用可单独接入媒体层。授权核心只接受本机批准的控制请求，撤销、超时或停止后不再接受旧输入。平台宿主负责识别用户、确认受众、申请系统权限、显示停止入口和回收资源。

[项目代码](./项目代码/README.md) · [接入示例](./.接入示例/README.md) · [待办](./.TODO/TODO.md) · [组件官网](./.官网/README.md) · [回归入口](./.测试/README.md)

**首次从源码构建浏览器演练**　按[工具链说明](./项目代码/Core/README.md#build)准备 Rust 1.95.0、LLVM 和 Node.js，以下命令从本项目根目录执行。首次安装目标标准库需要网络，已安装时可跳过第一行。

```sh
rustup target add wasm32-unknown-unknown
node 项目代码/Core/Build.mjs wasm32-unknown-unknown
node .测试/接入验证/Web/BuildEmbedded.mjs
```

生成的 `项目代码/Core/Dist/remote.wasm` 只保留在本机。离线练习可直接打开[单文件示例](./.测试/接入验证/Web/Embedded/index.html)。下载成品 ZIP 已含所需模块，解压后可跳过编译。

- **先跑一次。** 在本目录运行 `node .测试/接入验证/Web/Preview.mjs`，打开 `/demo/`。无网络可打开[单文件示例](./.测试/接入验证/Web/Embedded/index.html)。
- **先验拒绝。** 未授权时尝试输入，确认拦截。再获准、输入、收回、重试。预期画面继续，旧操作被拒绝。
- **只看集成要点。** [浏览器双端演练](./.测试/接入验证/Web/README.md) · [开发者官网](./.官网/README.md) · [回归与压测](./项目代码/Core/README.md#results)。

## 二、<span id="packages">按平台接入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 消费端 | 可用入口 | 已验证的范围 |
| --- | --- | --- |
| 浏览器 | [媒体、会话与画布](./项目代码/Packages/Web/README.md) | Chrome 直连与本机 TURN 转发，iPhone 13 Safari 同机双端回归。普通选屏只看 |
| Apple · [**iOS**](https://developer.apple.com/ios/) | [本地包](./.测试/接入验证/Apple/iOS/Package.swift) · [授权调用](./.测试/接入验证/Apple/iOS/Consent.swift) | 模拟器编译与会话测试通过，iPhone 13 原生探针两轮各通过 16 项原生检查 |
| Apple · [**MacOS**](https://www.apple.com/macos/) | [终端示例](./.测试/接入验证/Apple/MacOS/Package.swift) · [演示助手](./项目代码/Packages/MacOS/README.md) | 本机授权、去重与撤销通过 |
| Apple · [**CocoaPods**](https://cocoapods.org/) | [组件规格](./项目代码/Packages/Apple/JobsRemoteKits.podspec) · [示例与安装](./.测试/接入验证/Apple/CocoaPods/README.md) | Mac arm64 运行通过，移动端 arm64 模拟器和设备目标均已链接，未在设备上运行 |
| 跨平台 C | [C11 调用](./.测试/接入验证/C/Consent.c) | 本机链接静态库，验证授权与撤销 |
| Android | [Java 与 Kotlin 接入包](./项目代码/Packages/Android/README.md) | ARM64 AAR、模拟器原生调用 |
| 鸿蒙 | [ArkTS 原生桥](./项目代码/Packages/HarmonyOS/README.md) | ARM64 动态库编译，数值适配在本机测试，鸿蒙实机待验 |
| WindowsOS、MacOS、Debian、AlibabaCloudLinux、RockyLinux、Ubuntu | [C++17 接入](./项目代码/Packages/Desktop/README.md) · [共用终端示例](./.测试/接入验证/Cpp/Demo.cpp) | 已在 MacOS 运行。Windows 与 GNU/Linux 交叉链接，各目标系统另验 |

基础原生包只管理会话和输入许可。独立的 MacOS 演示助手经本机授权后，仅能对指定 PDF 翻页和滚动。宿主内的离线示例统一运行同源 WebAssembly，与原生绑定分开验收。

<details>
<summary>Apple 接入流程</summary>

[本地包和原生库](./项目代码/Packages/Apple/README.md)与[本地 Pod](./.测试/接入验证/Apple/CocoaPods/README.md)使用同一份封装。每个应用目标只选一种方式。

```mermaid
flowchart TD
  A{宿主接入方式} -->|本地包| B[导入 JobsRemoteKits]
  A -->|Podfile| C[安装本地 Pod]
  C -->|成功| B
  C -->|失败| D[核对组件目录与锁文件]
  B --> E{目标}
  E -->|iOS| F[编译设备与模拟器目标]
  E -->|MacOS| G[运行授权示例]
  G --> H[检查拒绝、允许和撤销]
```

</details>

<details>
<summary>浏览器、移动原生桥和桌面接入流程</summary>

[浏览器](./.测试/接入验证/Web/README.md)需要浏览器模块或已内嵌该模块的离线页。

```mermaid
flowchart TD
  A{准备方式} -->|源码| B[编译 WebAssembly]
  B -->|成功| C[生成离线页并启动预览]
  B -->|缺少目标| D[准备 wasm32 标准库后重试]
  C --> E[本机双端演练]
  A -->|离线| F[直接打开单文件练习]
```

[Android 组件](./项目代码/Packages/Android/README.md)面向 ARM64 应用。

```mermaid
flowchart TD
  A[原生静态库] --> B[构建 AAR]
  B -->|失败| C[核对 SDK 和 NDK]
  B -->|成功| D[引入应用并调用会话]
```

[鸿蒙组件](./项目代码/Packages/HarmonyOS/README.md)通过原生桥接入。

```mermaid
flowchart TD
  A[ARM64 静态库] --> B[编译原生共享库]
  B -->|成功| C[注册类型并从 ArkTS 调用]
  B -->|失败| D[核对工具链和 ABI]
```

[六个桌面入口](./.接入示例/README.md#desktop)共享一份 C++ 终端演练。

```mermaid
flowchart TD
  A[选择系统目录] --> B{目标架构与静态库可用}
  B -->|否| C[按目标系统准备工具链和静态库]
  B -->|是| D[构建终端示例]
  D --> E[运行契约测试和交互演练]
```

</details>

## 三、<span id="api">模块与核心流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

组件本身不提供独立业务后端。身份验证与系统操作由宿主管理，原生绑定和浏览器模块都在本机处理会话。

```mermaid
flowchart TD
  A[宿主核实身份和共享范围] --> B[本机确认观看]
  B --> C[原生绑定或浏览器模块]
  C --> D[会话检查授权、顺序与时效]
  D -->|有效| E[坐标换算并交回宿主]
  D -->|失效或重复| F[拦截输入]
  B --> G[停止后释放句柄]
```

[公开头文件](./项目代码/Core/Include/JobsRemoteKits.h)只传递定宽整数和数值。组件内部拥有会话槽位，调用方负责释放句柄，不跨进程传递。每位观看者每个共享范围使用独立句柄。

1. 在共享者确认后 `jr_new`、`jr_start`。建立观看。观看不能获得控制权限。
2. 对端提出申请时 `jr_request`。在本机同意后 `jr_grant`，拒绝调用 `jr_deny`。许可代数只用于当前连接，不能代替身份认证。
3. [C++](./项目代码/Core/Sources/Mapping.cpp)按可见画面宽高换算坐标。执行前调用 [Rust](./项目代码/Core/Sources/Session.rs) 的 `jr_accept` 校验本机时间、许可代数与递增序号。宿主串行处理授权和实际操作，避免撤销后再执行排队输入。
4. 收回执行 `jr_revoke`，仅撤销输入。更换对象或停止共享须停止原轨道、清空输入及画面，调用 `jr_stop`、`jr_free`，不保留可复用许可。

[构建入口](./项目代码/Core/Build.mjs)输出九个目标的静态库与一份 WebAssembly。先运行 `node 项目代码/Core/Build.mjs` 构建本机库，再用 `node 项目代码/Core/Verify.mjs` 验证原生与浏览器模块，更新后重建[内嵌示例](./.测试/接入验证/Web/BuildEmbedded.mjs)和相应原生包。

## 四、<span id="requirements">依赖与运行条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 用途 | 工具与条件 | 声明 |
| --- | --- | --- |
| 原生核心与浏览器模块 | [**Rust**](https://www.rust-lang.org/) 1.95.0、LLVM、[**Node.js**](https://nodejs.org/) 24 为构建基线 | [工具链与目标](./项目代码/Core/README.md#build) |
| Apple | <u>[**Swift**](https://www.swift.org/)</u> 工具版本 5.9，移动端最低 15、Mac 最低 12，本地 Pod 实测工具版本 1.17.0 | [组件清单](./项目代码/Packages/Apple/Package.swift) · [锁文件](./.测试/接入验证/Apple/CocoaPods/Podfile.lock) |
| 原生移动端 | Android SDK 36、NDK 28.2.13676358、最低 API 24，鸿蒙需目标平台 SDK | [Android 构建](./项目代码/Packages/Android/Build.mjs) · [鸿蒙桥接](./项目代码/Packages/HarmonyOS/README.md) |
| 桌面示例 | CMake 3.21 起与 C++17 工具链 | [构建示例](./.测试/接入验证/Apple/MacOS/CMakeLists.txt) · [组件](./项目代码/Packages/Desktop/CMakeLists.txt) |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
