# <span id="前言">原生平台编译与桥接记录</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

2026-12-15 · [对照样本与复现](../../Experiments/Native/README.md) · [**Android**](https://developer.android.com/) [接入](../../Bridges/Android/README.md) · [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) [接入](../../Bridges/Harmony/README.md)

**选型**　保留 [**C++17**](https://isocpp.org/) 一份核心。两份样本都能在本机工具链上生成下表五个目标。[**C++**](https://isocpp.org/) 的优势在于直接复用各平台现有编译器、头文件、调试符号和链接选项。这里的 [**Rust**](https://www.rust-lang.org/) 样本需另备各目标标准库和外部函数声明。运行时间没有显示某种语言在所有环境下都更快。尚无真机崩溃还原和完整应用包体对比。

| 目标及 arm64 工具链 | [**C++**](https://isocpp.org/) 可执行文件字节 | [**Rust**](https://www.rust-lang.org/) 可执行文件字节 | 实际运行 |
| --- | --- | --- | --- |
| [**MacOS**](https://www.apple.com/macos/) 27.2.1，M5，[**Apple Clang**](https://developer.apple.com/xcode/cpp/) 21 | 1,044,640 | 1,045,360 | 两组通过 |
| [**iOS**](https://developer.apple.com/ios/) 模拟器 SDK 27.2，最低目标 16 | 1,044,544 | 1,045,248 | 两组通过 |
| [**iOS**](https://developer.apple.com/ios/) 设备 SDK 27.2，最低目标 16 | 1,044,592 | 1,045,312 | 已链接，未真机验收 |
| [**Android**](https://developer.android.com/) [**NDK**](https://developer.android.com/ndk) 28.2.13676358，[**Clang**](https://clang.llvm.org/) 19，API 26 | 1,292,920 | 1,385,240 | API 36 模拟器两组通过，未真机验收 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 原生 SDK 26.0.0.105，[**Clang**](https://clang.llvm.org/) 15 | 1,197,952 | 1,310,704 | 已链接，未运行 |

同一 [**SQLite**](https://www.sqlite.org/) 3.53.0 源码，[**WAL**](https://www.sqlite.org/wal.html)、FULL，[**C++**](https://isocpp.org/) 和 [**rustc**](https://doc.rust-lang.org/rustc/) 1.95 均使用二级优化。比较的是包含驱动、引擎及各自运行时的可执行文件。苹果目标链接系统库。[**Android**](https://developer.android.com/) 首次试跑因缺少 `libc++_shared.so` 失败，随后两个非苹果目标的 [**C++**](https://isocpp.org/) 样本统一使用静态标准库并复验链接依赖。正式宿主仍须统一自己的运行时配置。

[两种实现](../../Experiments/Native/Probe.h) 接收 4,096 字节，输入按 `(31 × i + 17) mod 256` 生成。接口版本不符须拒绝。第 101 条故意写入重复主键后重开，要求前 100 条也不存在。成功写入 101 条后重开，用唯一主键降序取 50、50、1 条，逐字节核对。六次运行全部通过，复制试验累加值均为 `101998464`。无路径模式只测一次 [**C**](https://www.open-std.org/jtc1/sc22/wg14/) 接口调用、分配、复制、取一个字节和对应释放，不含数据库事务。以下每数为一轮 10 万次的均值，单位为纳秒，另有一轮预热。

| 目标 | [**C++**](https://isocpp.org/) 七轮原始均值 | [**Rust**](https://www.rust-lang.org/) 七轮原始均值 |
| --- | --- | --- |
| [**MacOS**](https://www.apple.com/macos/) | 160.86, 130.69, 97.33, 99.46, 91.50, 93.28, 103.51 | 98.75, 99.02, 140.48, 118.77, 108.58, 96.14, 115.56 |
| [**iOS**](https://developer.apple.com/ios/) 模拟器 | 72.99, 125.72, 103.71, 108.91, 111.39, 108.83, 110.15 | 77.41, 76.42, 108.30, 79.56, 68.76, 122.24, 112.54 |
| [**Android**](https://developer.android.com/) 模拟器 | 157.69, 152.51, 169.84, 163.33, 165.80, 164.32, 174.98 | 206.12, 232.19, 224.08, 282.68, 209.77, 233.51, 274.55 |

**共享核心 0.1.0-dev 的独立复验**　[**Android**](https://developer.android.com/) 和 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 的桥接动态库均实际编译并链接 `arm64-v8a`、`armeabi-v7a` 和 `x86_64`。仅 [**Android**](https://developer.android.com/) 的 arm64 目标在模拟器运行。[**Android**](https://developer.android.com/) [**JNI**](https://developer.android.com/ndk/guides/jni-tips) 采用 [**Java**](https://dev.java/) 和 [**Kotlin**](https://kotlinlang.org/) 协程，测试由 `app_process` 调用。[**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 的 `libjmdb.so` 使用系统 [**N-API**](https://nodejs.org/api/n-api.html)，`es2abc` 在 TS 语法模式生成封装字节码。鸿蒙模拟器首次运行停在许可确认，未继续启动。下方 `NODE_API_OK` 来自 [**Node.js**](https://nodejs.org/) 26.15.0 主机替身，不能证明鸿蒙端运行成功。

```text
JNI_OK version=0.1.0-dev engine=3.53.0 cancel=ok rollback=0 committed=101 replay=1 scope=isolated page=50+50+1 data=int64,emoji,nul
NODE_API_OK 0.1.0-dev 3.53.0 cancel=ok rollback=0 committed=101 replay=1 scope=isolated page=50+50+1 data=int64,emoji,nul
```

[**Android**](https://developer.android.com/) [探针](../../Bridges/Android/Tests/Smoke.kt)和[**N-API**](https://nodejs.org/api/n-api.html) [主机探针](../../Bridges/Harmony/Tests/Host.mjs)覆盖长读取消、重复主键整批回滚、跨账号拒绝、关闭期间停止交付、重开回执、重复投递、超过 2⁵³ 的整数、内嵌 NUL 和 emoji。未验证移动真机、插件卸载、系统杀进程、加密组及设备端线程检查。

**发布前核对**　参见 [**SQLite 源码许可**](https://www.sqlite.org/copyright.html)、[**Rust 许可**](https://rust-lang.org/policies/licenses/) 与 [**LLVM libc++**](https://libcxx.llvm.org/) 的许可说明。两种语言样本无额外包管理器依赖。正式发布仍需按实际引擎构建和分发的工具链运行时清点第三方声明。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
