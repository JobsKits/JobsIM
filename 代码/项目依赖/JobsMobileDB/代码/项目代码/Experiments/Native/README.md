# <span id="前言">共享核心语言对照</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：23（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[公共接口](./Probe.h) · [**C++**](https://isocpp.org/) [样本](./Probe.cpp) · [**Rust**](https://www.rust-lang.org/) [样本](./Probe.rs) · [同一调用端](./Runner.c) · [原始结果](../../../../.项目相关报告/原生平台/README.md)

## 一、<span id="主机构建与复现">主机构建与复现</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**复现**　使用 [**Apple Silicon**](https://developer.apple.com/documentation/apple-silicon) [**MacOS**](https://www.apple.com/macos/)、[**Xcode**](https://developer.apple.com/xcode)、[**CMake**](https://cmake.org/) 3.21 以上及 [**Rust**](https://www.rust-lang.org/) 1.95。用 `rustup target list --installed` 核对 `aarch64-apple-darwin`、`aarch64-apple-ios`、`aarch64-apple-ios-sim`、`aarch64-linux-android` 和 `aarch64-unknown-linux-ohos`。将 `ANDROID_NDK_HOME`、`OHOS_NATIVE_HOME` 分别指向 [**NDK**](https://developer.android.com/ndk) 根和 [**DevEco Studio**](https://developer.huawei.com/consumer/cn/deveco-studio/) 的 `openharmony/native`。在此目录运行，首条配置命令按[锁定清单](../../Dependencies.cmake)准备依赖。

```shell
out="$(mktemp -d)"
cmake -S ../.. -B "$out/Source" -DJMDB_TESTS=OFF
for platform in MacOS Simulator iOS Android Harmony; do
    cmake -DPLATFORM="$platform" -DJMDB_DEPS_DIR="$out/Source/_deps" \
      -DOUTPUT="$out" -P Build.cmake || break
done
```

[构建入口](./Build.cmake) 生成每个目标的 `cpp` 和 `rust`，两者都使用同一 [**SQLite**](https://www.sqlite.org/) 源码和驱动。若已通过离线目录提供依赖，直接给循环传入该目录，无需首条配置。主机产物自动执行。测试只接受尚未存在的文件名，正常结束时移除自己的测试文件。若重跑提示文件存在，先保留异常现场，换新目录执行。

## 二、<span id="模拟器运行与适用范围">模拟器运行与适用范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**模拟器**　仅在已启动一个专用 [**iOS**](https://developer.apple.com/ios/) 模拟器、一个 ARM64 [**Android**](https://developer.android.com/) 模拟器时运行以下命令。两者都向临时目录写入合成数据。失败会保留目标文件供诊断。

```shell
dir="$(adb -e shell mktemp -d /data/local/tmp/jmdb-XXXXXXXX)"
for lang in cpp rust; do
    xcrun simctl spawn booted "$out/Simulator/$lang" "$out/Simulator/$lang.db" || break
    adb -e push "$out/Android/$lang" "$dir/$lang" || break
    adb -e shell chmod 500 "$dir/$lang" || break
    adb -e shell "$dir/$lang" "$dir/$lang.db" || break
    adb -e shell rm "$dir/$lang"
done
adb -e shell rmdir "$dir"
```

**边界**　接口仅用于比较输入复制、函数调用、提交与内存释放。[**Rust**](https://www.rust-lang.org/) 侧的手写外部声明与 [**C++**](https://isocpp.org/) 侧的引擎头文件仅供对照，不进入生产构建。两种样本都没有正式核心的调度、回执与配置检查。设备目标只交叉链接，临时签名不足以安装和验收真机。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
