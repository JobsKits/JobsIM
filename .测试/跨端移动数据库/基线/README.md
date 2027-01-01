# <span id="前言">三端存储基线复现</span>

## 🔥 前言

> 当前总行数：59（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

[主机入口](./Replay.py/README.md)生成隔离数据库，重放三套现有 SQL 和两组优化。下面用同一生成器的 1 万条样例测原生驱动，读写只发生在临时副本。每端九条记录，按 `original`、`page`、`split` 三组轮换，三轮均完成且每条都有 `verified=true` 才可用于[功能复核](../../../.项目相关报告/跨端移动数据库/基线/README.md)。未接入聊天 App，未真机验收。

## 一、<span id="运行条件与苹果端探针">运行条件与苹果端探针</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**运行前**　在本目录用 [**zsh**](https://www.zsh.org/) 和 [**Python**](https://www.python.org/) 3.10 以上。主机入口不需要移动 SDK。模拟器测试不安装应用。下列编译、依赖和日志留在本轮 `out` 目录，合成库在另一私有临时目录。可用 Ctrl+C 取消，保存标准错误诊断，取消或异常退出不能判为通过。原生程序未设置总时限，锁等待设为 5 秒。

**[iOS 探针](./AppleProbe.swift)**　使用 Apple Silicon、[**Xcode**](https://developer.apple.com/xcode/) 的 [**Swift**](https://www.swift.org/) 6 工具链及已启动的唯一 arm64 模拟器。已在 27.2 验证。先按[工程说明](../../../项目代码/大前端代码/移动端代码/iOS/README.md#native-run)安装依赖。编译使用工程锁定的 [**GRDB**](https://github.com/groue/GRDB.swift) 7.11.1 及当前 IMJSON 源码，直接链接模拟器系统引擎，生成独立测试程序。若 `simctl list devices booted` 返回多个目标，先在模拟器中只保留要复核的设备启动。本模式由模拟器直接运行，未走实体设备签名及应用安装流程，不能用于 iPhone 真机。

```shell
(
  set -euo pipefail
  xcrun simctl list devices booted
  out="$(mktemp -d)"
  seed="$(python3 ./Replay.py/Replay.py --run --fixture iOS)"
  echo "$out" "$seed"
  ios="../../../项目代码/大前端代码/移动端代码/iOS"
  grdb="$ios/Pods/GRDB.swift"
  core="$ios/JobsByPods/JobsIMCore/Core"
  opts=(-sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios17.0-simulator -swift-version 6 -O -parse-as-library)
  xcrun --sdk iphonesimulator swiftc "${opts[@]}" -whole-module-optimization -D SQLITE_ENABLE_FTS5 -D GRDBFRAMEWORK \
    -import-objc-header "$grdb/Support/grdb_config.h" \
    -module-name GRDB -emit-module -emit-module-path "$out/GRDB.swiftmodule" -emit-object -o "$out/GRDB.o" "$grdb"/GRDB/**/*.swift
  xcrun --sdk iphonesimulator swiftc "${opts[@]}" -I "$out" -lsqlite3 "$out/GRDB.o" \
    "$core"/{IMJSON,JSONDecoder,NSDecimalNumber}/*.swift ./AppleProbe.swift -o "$out/probe"
  xcrun simctl spawn booted "$out/probe" "$seed" | tee "$out/iOS.jsonl"
)
```

## 二、<span id="安卓端探针与构建">安卓端探针与构建</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**[Android 探针](./AndroidProbe.java)**　使用 [**Android SDK**](https://developer.android.com/studio) 36、Build Tools 37.0.0、JDK 21 和已授权调试的单台 arm64 目标。下列命令默认 `-e` 选择模拟器。连接已开启开发者模式和 USB 调试的测试手机，确认电脑授权后可将 `target=-e` 替换为 `target=-d` 选择直连真机。若存在多台同类目标请先只连接要测的一台。实测目标为 Android 16 API 36 模拟器。厂商限制独立运行时、架构不符或系统拒绝执行均应单独记录，不能计作通过。

命令从 Google Maven 与 Maven Central 获取锁定依赖，下载到临时目录，核验摘要后才编译。先将 `ANDROID_HOME`、`JAVA_HOME` 指向已安装的 SDK 和 JDK。程序以调试权限在设备本轮独立临时目录运行，加载业务依赖同版的 [AndroidX SQLite 驱动](https://developer.android.com/jetpack/androidx/releases/sqlite#2.7.1)。不接触应用沙盒，正常结束清除本轮设备文件。中途失败时保留显示的临时目录，排查后只清理该目录内本轮文件。

```shell
(
  set -euo pipefail
  target=-e
  adb "$target" get-state
  [[ "$(adb "$target" shell getprop ro.product.cpu.abi)" == arm64-v8a ]]
  out="$(mktemp -d)"
  seed="$(python3 ./Replay.py/Replay.py --run --fixture Android)"
  echo "$out" "$seed"
  src="$PWD/AndroidProbe.java"
  cd "$out"
  base=https://dl.google.com/dl/android/maven2/androidx/sqlite
  curl -fsSL "$base/sqlite-bundled-android/2.7.1/sqlite-bundled-android-2.7.1.aar" -o bundled.aar
  curl -fsSL "$base/sqlite-android/2.7.1/sqlite-android-2.7.1.aar" -o api.aar
  curl -fsSL https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/kotlin-stdlib/2.1.20/kotlin-stdlib-2.1.20.jar -o stdlib.jar
  shasum -a 256 -c - <<'HASHES'
b5e01f31b0cc42b01a9f12836bfb6ee745b389e5be53a0813acfe12b445788a1  bundled.aar
1f4c8887570a1cca255fd263ddb29a34c77eee64ada1cf8062de6aa23bf649b6  api.aar
1bcc74e8ce84e2c25eaafde10f1248349cce3062b6e36978cbeec610db1e930a  stdlib.jar
HASHES
  unzip -p bundled.aar jni/arm64-v8a/libsqliteJni.so > libsqliteJni.so
  unzip -p bundled.aar classes.jar > bundled.jar
  unzip -p api.aar classes.jar > api.jar
  jar="$ANDROID_HOME/platforms/android-36/android.jar"
  "$JAVA_HOME/bin/javac" --release 11 -classpath "$jar:bundled.jar:api.jar:stdlib.jar" -d . "$src"
  "$ANDROID_HOME/build-tools/37.0.0/d8" --min-api 26 --lib "$jar" --output probe.jar AndroidProbe.class bundled.jar api.jar stdlib.jar
  remote="$(adb "$target" shell mktemp -d /data/local/tmp/JobsIM-Replay-XXXXXXXX)"
  [[ "$remote" =~ '^/data/local/tmp/JobsIM-Replay-[a-zA-Z0-9]{8}$' ]]
  echo "$remote"
  adb "$target" push probe.jar libsqliteJni.so "$seed" "$remote/"
  adb "$target" shell "chmod 444 '$remote/probe.jar' && dalvikvm -Djava.library.path='$remote' -cp '$remote/probe.jar' AndroidProbe '$remote'" | tee Android.jsonl
  adb "$target" shell "cd '$remote' && rm probe.jar libsqliteJni.so seed.db && cd .. && rmdir '$remote'"
)
```

**构建提示**　按文档从空目录复跑时，GRDB 既有的两处 `Sendable` 警告和 Java 独立编译时的 `RestrictTo.Scope` 注解警告可见。两端均完整输出九条核对记录，未修改第三方源码。

## 三、<span id="鸿蒙重放范围">鸿蒙重放范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**鸿蒙**　[当前重放](./Replay.py/README.md)覆盖允许查看云记录时的 RDB 等价查询，未在 ArkTS 及真实 RDB 中执行。无在线调试设备，尚缺端侧结果。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
