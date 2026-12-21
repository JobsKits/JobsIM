# JobsRemoteKits · 接入示例

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、各端入口](#hosts)
- [二、桌面构建](#desktop)
- [三、验证范围](#checks)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：28（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[浏览器双端演练与离线练习](./Web/README.md)可直接体验共享、申请和撤销。下面的示例用于把授权核心嵌进宿主。先让共享者拒绝一次，再明确允许一次。第二次演练检查首次输入生效、重复序号被拦截、撤销后旧授权失效。

示例中的 `approved` 只来自共享者在本机的决定。函数的返回值表示演练是否符合预期。拒绝控制也可以验证成功。示例只检查会话，不采集画面或发送系统键鼠事件。每次结束都释放本次会话。

## 一、<span id="hosts">各端入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

以下路径相对本目录。使用 Apple 组件可直接运行。编译原生 C、C++ 或运行浏览器示例时，先按[核心说明](../项目代码/Core/README.md#build)生成适合本平台的静态库和 WebAssembly 模块。

| 平台 | 接入源码 | 使用方法 |
| --- | --- | --- |
| Web | [浏览器调用](./Web/Consent.mjs) · [Node 验证](./Web/Verify.mjs) | 使用 `checkConsent(wasmBytes, approved)`，运行 `node Web/Verify.mjs` 覆盖拒绝与允许 |
| Apple · [**iOS**](https://developer.apple.com/ios/) | [本地包](./Apple/iOS/Package.swift) · [授权调用](./Apple/iOS/Consent.swift) | 加入本地包，导入 `ConsentExample`，调用 `checkConsent(approved:)` |
| Apple · [**MacOS**](https://www.apple.com/macos/) | [终端宿主](./Apple/MacOS/ConsentDemo.swift) · [C++](./Apple/MacOS/CMakeLists.txt) | 执行 `swift run --package-path Apple/MacOS ConsentDemo` 复用移动端授权逻辑，或用下方原生入口 |
| Apple · [**CocoaPods**](https://cocoapods.org/) | [接入步骤](./Apple/CocoaPods/README.md) · [示例规格](./Apple/CocoaPods/JobsRemoteKitsExample.podspec) · [Podfile](./Apple/CocoaPods/Podfile) | 执行 `node ../../测试/CocoaPods.mjs`，在 Mac 运行授权与坐标示例，并链接模拟器和设备目标 |
| Android | [Java](./Android/Consent.java) · [Kotlin](./Android/ConsentExample.kt) | 按 [AAR 说明](../项目代码/Packages/Android/README.md)引入组件，在 ARM64 应用内调用 `Consent.check(approved)` 或 `checkConsent(approved)` |
| HarmonyOS | [ArkTS](./HarmonyOS/Consent.ets) | 按[原生构建说明](../项目代码/Packages/HarmonyOS/README.md)生成 `libjobs_remote_kits.so`，注册[接口声明](../项目代码/Packages/HarmonyOS/Index.d.ts)，调用 `checkConsent(approved)` |
| WindowsOS | [CMake](./WindowsOS/CMakeLists.txt) | x86_64 MinGW 工具链，选择 WindowsOS 目录 |
| Linux | [AlibabaCloudLinux](./AlibabaCloudLinux/CMakeLists.txt) · [Debian](./Debian/CMakeLists.txt) · [RockyLinux](./RockyLinux/CMakeLists.txt) · [Ubuntu](./Ubuntu/CMakeLists.txt) | 各系统使用本机 x86_64 工具链，选择对应目录 |
| C 宿主 | [C11](./C/Consent.c) | 引入[公共头文件](../项目代码/Core/Include/JobsRemoteKits.h)并链接目标静态库。示例时间仅用于测试，真实宿主传单调毫秒值 |

## 二、<span id="desktop">桌面构建</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

六个桌面入口复用 [C++ 交互示例](./Cpp/Demo.cpp)和[同一份组件](../项目代码/Packages/Desktop/README.md)。目标架构由工具链决定，目录名只选择入口。以 MacOS ARM64 为例，其他平台替换系统目录和库目录。

```sh
cmake -S Apple/MacOS -B build/desktop
cmake --build build/desktop
ctest --test-dir build/desktop --output-on-failure
./build/desktop/jobs_remote_demo

cc -std=c11 -I ../项目代码/Core/Include C/Consent.c ../项目代码/Core/Dist/aarch64-apple-darwin/libJobsRemoteKits.a -o build/consent
./build/consent
```

在交互终端逐行输入 `share`、`request`、`allow`、`click 300 120`、`revoke`，再次点击确认被拒绝。最后执行 `stop` 和 `quit`。

## 三、<span id="checks">验证范围</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

本机通过 WebAssembly、C11、<u>[**Swift**](https://www.swift.org/)</u> 和六个 CMake 入口的 Mac 构建与授权验证。[本地 Pod](./Apple/CocoaPods/README.md) 已在 Mac 运行，移动端模拟器与设备两种目标已链接。Windows、Linux 另做 SDK 契约交叉链接，仍待目标系统运行。移动端本地包通过模拟器编译，Android Java 和 Kotlin 通过 AAR 编译。鸿蒙原生库随示例打入临时未签名 HAP，适配层在 macOS 通过本地调用测试。移动真机运行待验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
