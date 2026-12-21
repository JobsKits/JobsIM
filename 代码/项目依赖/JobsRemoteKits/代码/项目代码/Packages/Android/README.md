# JobsRemoteKits · Android 原生组件

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、接入与生命周期](#jobs-toc-heading-2)
- [二、构建与验证](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[JobsRemoteKits.aar](./JobsRemoteKits.aar) 支持 Android ARM64（`arm64-v8a`，最低 API 24）。[Java 会话接口](./Session.java)可直接供 Java 和 Kotlin 调用。[JNI 桥](./Bridge.cpp)复用[核心库](../../Core/README.md)的同一套授权状态与坐标算法。组件不申请录屏权限，不接管系统输入，屏幕传输和对端身份由宿主处理。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、接入与生命周期 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

把 AAR 放入应用模块的 `libs/`，在该模块 Gradle 依赖中添加 `implementation(files("libs/JobsRemoteKits.aar"))`，导入 `com.jobskits.remote.Session`。可参考 [Kotlin 调用](./Smoke.kt)与 [Java 调用](./Smoke.java)中的离线自测。真实应用将以下动作分别绑定到相应事件。

| 共享者侧动作 | 调用及预期 |
| --- | --- |
| 选定对象、本机确认共享 | 每个对端与共享目标新建一个 `Session()`，调用 `start()` 成功后可观看 |
| 收到控制申请 | `request()` 进入待确认，拒绝用 `deny()`。只有用户明确同意才调用 `grant(30_000)`，参数为毫秒。零表示未获授权 |
| 收到输入 | 先用 `Session.pixel(offset, extent, pixels)` 分别转换去除黑边后的横纵坐标，负值丢弃。仅 `accept(revision, sequence)` 返回真时交给目标画布。序号按次递增，范围为 1 至 4294967295 |
| 收回或结束 | `revoke()` 使原授权失效并保留画面，`stop()` 结束共享。调用 `close()` 回收句柄，可重复关闭。离开页面、切换对端或共享窗口前主动关闭 |

本机使用单调时钟。宿主通过 `state()` 刷新过期状态。授权版本只表示当前许可，不用于识别对端。不要通过网络传递本地句柄。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、构建与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从本目录运行[构建入口](./Build.mjs)。设置 `ANDROID_HOME` 或 `ANDROID_SDK_ROOT`。默认 NDK 为 `28.2.13676358`，可用 `ANDROID_NDK_HOME` 指定。仅模拟器测试需要 Android Build Tools 36.1.0、ADB 与可使用 Kotlin 2.2 语言级别的 `kotlinc`。可通过 `KOTLINC` 指定实际编译器，`ANDROID_BUILD_TOOLS` 指定已安装的工具版本。

```sh
# 首次缺少核心静态库或核心源码变更时，先按核心说明准备工具链并执行
node ../../Core/Build.mjs aarch64-linux-android
# 只构建 AAR 并检查导出
node Build.mjs
# 选择已授权的 ARM64 测试设备，传入实际序列号后附加回归
adb devices
node Build.mjs emulator-5582
```

2026-12-20 在 MacOS ARM64 使用 [**Node.js**](https://nodejs.org/) 26.15.0、JDK 21、SDK 平台 36、上述默认 NDK 与 Build Tools 构建。已核验 11 个 JNI、12 个 C 导出。Android API 36 ARM64 模拟器通过 `app_process` 加载本次编译的 DEX 与共享库，Kotlin 调用通过，Java 循环 1,000 个会话通过。覆盖只看、拒绝、过长时限、授权、重复序号、超范围版本、撤销、关闭及坐标边界。脚本清理本轮设备临时目录，保留本地 AAR。

本次未安装宿主 APK，未验真机、其他架构或发布混淆。宿主中的离线 WebAssembly 练习与本包的 JNI 证据分别记录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
