# <span id="前言">[**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 原生模块</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：23（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 通过 [JobsMobileDB.ets](./JobsMobileDB.ets) 和 [**N-API**](https://nodejs.org/api/n-api.html) [模块](./Native.cpp) 调用 [ABI 1](../../Include/jmdb.h)。当前[实测范围](../../../../.项目相关报告/原生平台/README.md)覆盖本地编译与独立宿主测试。未做 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 设备或模拟器运行验收。

## 一、<span id="宿主调用与资源释放">宿主调用与资源释放</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**使用**　宿主将 [**CMake**](https://cmake.org/) [工程配置](./CMakeLists.txt) 接入现有原生构建，随应用打包一次 `libjmdb.so`。将 [类型目录](./Types/libjmdb.so/oh-package.json5) 作为模块级 `oh-package.json5` 中 `libjmdb.so` 的本地文件依赖，路径从宿主配置文件计算。把封装纳入相同模块的 [**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 源集。

- 用 `new JobsMobileDB(openJSON)` 启动异步打开。路径由宿主根据应用私有目录组成，必须使用绝对 `.db` 文件。等待 `ready()`，解析返回字符串并检查 `ok`。调用 `execute(json)` 提交带参数的请求，封装会设置当前句柄。整数用十进制字符串标记。批量格式见[可执行样例](./Tests/Host.mjs)。
- 原生模块在排队前复制输入，单次最多 1 MiB，全模块至多 64 个操作、8 MiB 输入。异步工作线程只调用共享核心，完成回调在原环境交还结果并释放内存。命令之间有依赖时顺序等待。控制请求和业务请求共用运行时异步池，工作线程繁忙时取消可能稍后才生效。
- 页面释放前停止提交，按需发送 `cancel`，再等待 `close()`。关闭期间的迟到结果会被封装拒绝。桥接队列满时需待操作完成后重试关闭。任务中断或写入响应丢失要按原 ID 核对。页面已排队的渲染动作由宿主校验生命周期和账号。

## 二、<span id="原生编译与主机复查">原生编译与主机复查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**编译**　在此目录将 `OHOS_NATIVE_HOME` 指向 [**DevEco Studio**](https://developer.huawei.com/consumer/cn/deveco-studio/) 的 `openharmony/native`，使用已安装的 API 26 工具链。若依赖已准备，可附加 `-DJMDB_DEPS_DIR="$JMDB_DEPS_DIR"` 复用[校验过的源码](../../Dependencies.cmake)。

```shell
out="$(mktemp -d)"
cm="$OHOS_NATIVE_HOME/build-tools/cmake/bin/cmake"
"$cm" -S . -B "$out" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_TOOLCHAIN_FILE="$OHOS_NATIVE_HOME/build/cmake/ohos.toolchain.cmake" \
  -DOHOS_ARCH=arm64-v8a -DOHOS_STL=c++_static
"$cm" --build "$out" --target jmdb_napi --parallel 3
"$OHOS_NATIVE_HOME/../ets/build-tools/ets-loader/bin/ark/build-mac/bin/es2abc" \
  --extension=ts --module --output "$out/JobsMobileDB.abc" JobsMobileDB.ets
```

**主机复查**　使用 [**MacOS**](https://www.apple.com/macos/) 与 [**Node.js**](https://nodejs.org/) 26.15，要求安装目录提供 [**Node-API**](https://nodejs.org/api/n-api.html) 头文件。测试临时映射模块入口，在主机执行同一份封装及原生异步函数，核对取消、回滚、重开、分页和释放。字节码生成只检查语法。SDK 的 [**TypeScript**](https://www.typescriptlang.org/) 严格检查另提示 TS28014，未验证 [**N-API**](https://nodejs.org/api/n-api.html) 模块。完整 [**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 类型检查、签名 HAP、页面退出和后台切换均未验。

```shell
host="$(mktemp -d)"
cmake -S . -B "$host" -DCMAKE_BUILD_TYPE=Release \
  -DJMDB_NODE_INCLUDE="$(node -p "require('path').resolve(process.execPath, '../../include/node')")"
cmake --build "$host" --target jmdb_napi --parallel 3
node Tests/Host.mjs "$host/libjmdb.node"
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
