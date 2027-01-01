# <span id="前言">JobsMobileDB 靶场共用示例</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：19（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在首页「数据库」打开 JobsMobileDB。默认账号 A，首次打开为空。生成 1,000 条历史消息，离线发送一次，退出重进仍有 1 条待发。连续确认两次后共 1,001 条，待发 0 条，已发送 1 条。每页 50 条，末页 1 条。回滚用例在事务末尾重复插入同一主键，再次开库检查计数。切换 B 后独立读写。重置只清空当前账号示例并递增代次，历史操作回执不会阻止下次生成。

## 一、<span id="调用方式与复验">调用方式与复验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[原生示例](./Demo.cpp)只通过[公共接口](../../../项目代码/Include/jmdb.h)调用核心。宿主提供应用私有目录，限制账号为 A 或 B。工作线程把 UTF-8 请求交给 `jmdb_demo_run`，读取返回值后调用一次 `jmdb_demo_release`。[接口声明](./include/jmdb_demo.h)、[**Android**](https://developer.android.com/) [入口](./JNI.cpp)和[鸿蒙异步入口](./Harmony.cpp)随源码交付。浏览器从[演示模块](../../../项目代码/Bridges/Web/Demo.mjs)调用独立 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) [实现](../../../项目代码/Bridges/Web/Worker.mjs)，依赖安全上下文、[**JSPI**](https://v8.dev/blog/jspi)、[**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API) 和 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)。所有数据都是明文样例，不接触真实会话。

**复验**　在产品的 `.测试/接入验证/` 目录执行。[**CMake**](https://cmake.org/) 3.21 以上会按[固定摘要](../../../项目代码/Dependencies.cmake)校验依赖。离线构建可为配置命令追加 `-DJMDB_DEPS_DIR="$deps"`。命令生成的输出目录由调用者管理。

```sh
out="$(mktemp -d)"
cmake -S Cpp -B "$out/host" -DCMAKE_BUILD_TYPE=MinSizeRel
cmake --build "$out/host" --parallel 3
ctest --test-dir "$out/host" --output-on-failure
cmake -DOUT="$out/Source.tar.gz" -P Cpp/Package.cmake
```

| 目标 | 构建配置与交付 |
| --- | --- |
| [**iOS**](https://developer.apple.com/ios/) | 在上述配置中加入 `-DCMAKE_SYSTEM_NAME=iOS`、`-DCMAKE_OSX_DEPLOYMENT_TARGET=13.0` 和目标 SDK。真机用 arm64，模拟器用 arm64、x86_64。将各自的 `Native/Engine/libJobsMobileDB.a` 与 `Cpp/include` 交给 `xcodebuild -create-xcframework`，链接 [**libc++**](https://libcxx.llvm.org/)。 |
| [**Android**](https://developer.android.com/) | 使用 [**NDK**](https://developer.android.com/ndk) 28.2.13676358 的 `android.toolchain.cmake`，传 `-DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_static`。分别指定 `ANDROID_ABI` 为 arm64-v8a、armeabi-v7a、x86_64，分目录复制 `libjmdb_demo.so`。 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) | 使用 [**DevEco Studio**](https://developer.huawei.com/consumer/cn/deveco-studio/) 的 `ohos.toolchain.cmake` 和 `-DOHOS_STL=c++_static`，分别指定 `OHOS_ARCH` 为 arm64-v8a、x86_64。[**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 调用异步接口，[**仓颉**](https://cangjie-lang.cn/)使用 [**C**](https://www.open-std.org/jtc1/sc22/wg14/) 入口。 |
| 浏览器 | 用 [**Emscripten**](https://emscripten.org/) 4.0.17 执行 `emcmake cmake -S ../../项目代码 -B "$out/web" -DJMDB_TESTS=OFF -DCMAKE_BUILD_TYPE=Release` 和 `cmake --build "$out/web"`，保留 `Mobile.mjs`、`Mobile.wasm`、`Worker.mjs` 与同版 `Demo.mjs`。 |

## 二、<span id="源码分发与版本核对">源码分发与版本核对</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**分发版源码**　[构建适配](./Prepare.cmake)将内核、此处的演示源文件及 [Archive](./Archive/) 内的清单和说明模板映射到构建临时目录。解包后的 `Demo/` 沿用移动端约定，Android 和鸿蒙的源码包使用同一份输入。

**版本核对**　0.1.0-dev 使用 [**SQLite**](https://www.sqlite.org/) 3.53.0。各仓随附同一源码快照、许可和 `SHA256SUMS`，在宿主根目录用 `shasum -a 256 -c` 加清单相对路径检查。更新共享代码后由源仓重新生成全部制品。万条测试使用单独的库，浏览器额外验证 200 页，不能按界面计时跨端排名。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
