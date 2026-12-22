# <span id="前言">[**Android**](https://developer.android.com/) 异步桥接</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[**Java**](https://dev.java/) 的 [JobsMobileDB](./src/main/java/com/jobs/mobiledb/JobsMobileDB.java) 和 [**Kotlin**](https://kotlinlang.org/) 的[挂起函数](./src/main/java/com/jobs/mobiledb/Coroutines.kt) 共用一个 [**JNI**](https://developer.android.com/ndk/guides/jni-tips) [入口](./JNI.cpp)。首轮以 [**Android**](https://developer.android.com/) API 26、[**NDK**](https://developer.android.com/ndk) 28.2.13676358 编译，使用 [ABI 1](../../Include/jmdb.h)。[实测范围](../../../../.项目相关报告/原生平台/README.md)包含 API 36 模拟器，未真机验收。

## 一、<span id="宿主接入与资源释放">宿主接入与资源释放</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**接入**　宿主用 [**CMake**](https://cmake.org/) [配置](./CMakeLists.txt) 构建一次 `jmdb_jni`。将 `src/main/java` 加入宿主源集，启用混淆时合并 [consumer-rules.pro](./consumer-rules.pro)。仅用 [**Java**](https://dev.java/) 时可不编译 `Coroutines.kt`，使用挂起函数需宿主提供 `kotlinx-coroutines-core`。多原生模块项目按[**NDK** 运行时说明](https://developer.android.com/ndk/guides/cpp-support)统一运行时，下面的单模块测试用静态链接。不要把核心重复链接进多个插件。

- 在账号服务内持有 `JobsMobileDB(file, config)`，传入应用私有目录的绝对 `.db` 文件和含 `scope`、`migrations`、`statements` 的配置。目录要已存在。连接配置和命令格式见[可运行样例](./Tests/Smoke.kt)。
- 等 `ready()` 完成并检查 `ok`。[**Java**](https://dev.java/) 对命令调用 `call(JSONObject)`，返回 `CompletableFuture<JSONObject>`。[**Kotlin**](https://kotlinlang.org/) 可在协程里调用 `execute(command)`。有关联顺序的操作等前一个完成再提交。大批请求的 [**JSON**](https://www.json.org/) 构造、序列化和响应消费放在后台，切回 UI 前检查页面生命周期。
- [**JNI**](https://docs.oracle.com/en/java/javase/21/docs/specs/jni/) 用标准 UTF-8 字节数组，原生函数只在工作线程调用，结果由原库释放。普通请求共用四个工作线程、64 个等待位置和 8 MiB 输入上限。单个请求最多 1 MiB。队满在提交阶段抛出 `RejectedExecutionException` 或通过异步异常返回。数据库拒绝执行时看响应中的 `ok` 和 `error`。
- 命令可带唯一 `request`。中止协程时尝试将此编号发往取消线程，[**Java**](https://dev.java/) 也可调用 `cancel(request)`。取消与提交存在竞争，不能据此推断写入失败。没有结果时，重开后通过原操作 ID 调 `resolve`。
- 释放时调用 `closeAsync()` 并检查响应。对象立即停止接单，已在打开的对象会在获得句柄后释放。重复关闭不重复退还句柄，取消外层 Future 不会中断释放。已送达后由宿主排队的 UI 更新仍由宿主按账号代次拦截。

## 二、<span id="编译与设备验证">编译与设备验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**验证**　开发机准备 [**JDK**](https://openjdk.org/) 21、[**CMake**](https://cmake.org/) 3.21 以上、SDK Platform 36、Build Tools 37.0.0、[**NDK**](https://developer.android.com/ndk) 28.2、[**Kotlin**](https://kotlinlang.org/) 2.4.0 和协程库。配置 `ANDROID_HOME`、`ANDROID_NDK_HOME`、`KOTLIN_HOME`，分别指向 SDK、指定版本的 [**NDK**](https://developer.android.com/ndk) 和包含 `bin/kotlinc`、`lib/kotlinx-coroutines-core-jvm.jar` 的编译器目录。若已备好[锁定依赖](../../Dependencies.cmake)，可在 `-P` 前加 `-DJMDB_DEPS_DIR="$JMDB_DEPS_DIR"`。

在此目录选择单条命令。模拟器先用 Device Manager 启动一个 ARM64 实例。真机要开启开发者模式与 USB 调试、解锁并信任本机。目标须支持 arm64-v8a、API 26 及以上，允许 `adb shell` 从测试目录执行 `app_process`。多个目标时在 `-P` 前加 `-DSERIAL=设备序号`，序号来自 `adb devices`。

```shell
cmake -DMODE=emulator -DOUTPUT="$(mktemp -d)" -P Tests/Run.cmake
cmake -DMODE=device -DOUTPUT="$(mktemp -d)" -P Tests/Run.cmake
```

[测试入口](./Tests/Run.cmake) 编译本地 SO、[**Java**](https://dev.java/) 与 [**Kotlin**](https://kotlinlang.org/)，再由 [**D8**](https://developer.android.com/tools/d8) 生成 DEX。设备只在 `/data/local/tmp` 的新随机目录运行探针，不安装 App 或修改应用数据库。首次构建约一分钟，单条构建命令限时 240 秒，端上测试限时 60 秒。输出 `JNI_OK` 且进程成功才通过，正常清理探针文件。Ctrl+C 可中断，失败时查看终端中的临时目录与错误栈，按需检查设备日志。宿主打包、签名、页面生命周期和真实硬件持久性仍需单独验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
