# <span id="前言">JobsMobileDB · [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 本地库</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：30（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本包为鸿蒙宿主提供 JobsMobileDB 的原生存储接口。

## 一、<span id="宿主安装">宿主安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装**　将本目录完整复制到宿主的 `JobsByHarmonyPackages/JobsMobileDB/`。在根工程 `build-profile.json5` 的 `modules` 数组登记本地模块，再向 `entry/oh-package.json5` 的 `dependencies` 添加同名依赖，最后在宿主根目录执行 `ohpm install --all`。

```json5
// build-profile.json5 → modules
{ "name": "jobs_mobile_db", "srcPath": "./JobsByHarmonyPackages/JobsMobileDB" }

// entry/oh-package.json5 → dependencies
"jobs_mobile_db": "file:../JobsByHarmonyPackages/JobsMobileDB"
```

## 二、<span id="离线消息与自定义读写">离线消息与自定义读写</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**离线消息**　在 [**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 页面传入应用私有的空目录。以下调用先写入模拟消息，重开后应有 1 条待发，重复确认后只记 1 条已发送。

```typescript
import { Demo } from 'jobs_mobile_db';

async function verifyQueue(directory: string): Promise<void> {
  for (const action of ['seed', 'send', 'reopen', 'ack']) {
    const result = await Demo.execute(directory, 'A', action);
    if (!result.ok || !result.verified) {
      throw new Error(action);
    }
  }
}
```

**自定义读写**　[示例接口](./src/main/ets/Demo.ets)只操作模拟数据。[通用接口](./src/main/ets/JobsMobileDB.ets)通过 `new JobsMobileDB(openJSON)` 传入打开命令，指定账号独立的新库文件、迁移和语句。依次等待 `ready()`、`execute(commandJSON)` 和 `close()` 的返回值，解析后核对 `ok`。写入结果不明时用原操作标识核对回执。两种入口共享一份[原生库](./libs)，宿主无需在 `entry/libs` 重复放置。

## 三、<span id="原生库复核与分发">原生库复核与分发</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**复核原生库**　在本目录运行以下命令，用 [**CMake**](https://cmake.org/) 从[源码归档](./Native/Source.tar.gz)和[桥接源码](./Native/Native.cpp)重建一个架构，产物为 `$out/libjmdb_demo.so`。替换 `OHOS_ARCH` 即可构建 `x86_64`。首次构建需要下载固定版本依赖，已有本地依赖时可传 `-DJMDB_DEPS_DIR="$JMDB_DEPS_DIR"`。

```shell
shasum -a 256 -c SHA256SUMS
native="$DEVECO_SDK_HOME/default/openharmony/native"
export PATH="$native/build-tools/cmake/bin:$PATH"
out="$(mktemp -d)"
cmake -S Native -B "$out" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$native/build/cmake/ohos.toolchain.cmake" \
  -DOHOS_ARCH=arm64-v8a -DOHOS_STL=c++_static -DCMAKE_BUILD_TYPE=Release
cmake --build "$out" --target jmdb_demo
```

分发时保留[许可](./LICENSE)和[第三方声明](./ThirdPartyNotices.txt)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
