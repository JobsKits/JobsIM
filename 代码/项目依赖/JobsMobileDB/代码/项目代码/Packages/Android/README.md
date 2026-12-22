# <span id="前言">JobsMobileDB · [**Android**](https://developer.android.com/) 本地库</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：35（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本包为安卓宿主提供 JobsMobileDB 的原生存储接口。

## 一、<span id="宿主安装">宿主安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装**　将整个目录放到宿主根目录的 `jobsmobiledb/`。[**Gradle**](https://gradle.org/) 根工程声明与应用同版本的 `com.android.library` 插件，启用内置 [**Kotlin**](https://kotlinlang.org/)，在 `settings.gradle` 和调用模块的 `build.gradle` 分别加入以下配置。

```groovy
// settings.gradle
include ':jobsmobiledb'

// build.gradle
dependencies {
    implementation project(':jobsmobiledb')
}
```

[模块配置](./build.gradle)最低支持 `API 26`，按宿主提供的编译平台构建，未指定时使用 `API 37`。已附带 [3 种架构的原生库](./src/main/jniLibs)，移除旧版散装库和同名桥接类，避免加载两份内核。

## 二、<span id="离线消息与自定义读写">离线消息与自定义读写</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**离线消息**　首次用空的私有目录试跑。以下 [**Java**](https://dev.java/) 代码在工作线程串行执行，每次先核对 `ok` 和 `verified`，遇到失败就停止。重开后应有 1 条待发，重复确认后只记 1 条已发送。

```java
import com.jobs.mobiledb.Demo;
import org.json.JSONObject;
import java.io.File;

// 在工作线程中调用
void verifyQueue(File directory) throws Exception {
    for (String action : new String[]{"seed", "send", "reopen", "ack"}) {
        JSONObject reply = Demo.execute(directory, "A", action, 0);
        if (!reply.getBoolean("ok") || !reply.getBoolean("verified")) {
            throw new IllegalStateException(action);
        }
    }
}
```

**自定义读写**　[示例接口](./src/main/java/com/jobs/mobiledb/Demo.java)只操作模拟数据。业务侧将应用私有的新库文件和迁移、语句配置交给 [JobsMobileDB](./src/main/java/com/jobs/mobiledb/JobsMobileDB.java)，依次等待 `ready()`、`call(command)` 和 `closeAsync()`。使用[协程扩展](./src/main/java/com/jobs/mobiledb/Coroutines.kt)时可挂起等待 `execute(command)`。取消后按原操作标识查询回执，避免重复写入。

## 三、<span id="原生库复核与分发">原生库复核与分发</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**复核原生库**　在本目录执行。以下命令用 [**CMake**](https://cmake.org/) 从[源码归档](./Native/Source.tar.gz)和[桥接源码](./Native/JNI.cpp)重建一个架构，产物在 `$out/package/libjmdb_jni.so`。其他架构替换 `ANDROID_ABI`。首次构建需要下载固定版本依赖，已有本地依赖时可传 `-DJMDB_DEPS_DIR="$JMDB_DEPS_DIR"`。

```shell
shasum -a 256 -c SHA256SUMS
out="$(mktemp -d)"
cmake -S Native -B "$out" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-26 \
  -DANDROID_STL=c++_static -DCMAKE_BUILD_TYPE=Release
cmake --build "$out" --target jmdb_demo
```

分发时保留[许可](./LICENSE)和[第三方声明](./ThirdPartyNotices.txt)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
