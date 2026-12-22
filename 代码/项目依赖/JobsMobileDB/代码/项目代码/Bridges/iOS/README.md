# <span id="前言">[**Apple**](https://www.apple.com/) 平台接入</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：13（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 的 [JMDBConnection](./JMDBConnection.h) 封装阻塞式 [**C**](https://www.open-std.org/jtc1/sc22/wg14/) [ABI](../../Include/jmdb.h)，<u>[**Swift**](https://www.swift.org/)</u> 6 的 [JobsMobileDB](./JobsMobileDB.swift) 在同一个连接上提供异步接口。[可编译示例](./Tests/AppleSmoke.swift)使用 [**iOS**](https://developer.apple.com/ios/) 15 作为最低编译目标，已在 arm64 27.2 模拟器运行，尚无真机证据。

## 一、<span id="宿主接入与任务取消">宿主接入与任务取消</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 用 [**CMake**](https://cmake.org/) [工程配置](../../CMakeLists.txt)链接 `jmdb_apple` 及其依赖。手工接入时链接一次 `libjmdb_apple.a`、`libjmdb.a`、[**Foundation**](https://developer.apple.com/documentation/foundation) 和 [**libc++**](https://libcxx.llvm.org/)。将 `JMDBConnection.h` 加入桥接头，将 <u>[**Swift**](https://www.swift.org/)</u> 文件加入目标。不要混用模拟器和设备切片。
- 宿主在 [**Application Support**](https://developer.apple.com/documentation/foundation/filemanager/searchpathdirectory/applicationsupportdirectory) 内创建受保护的账号独立目录。用 `openURL:configuration:completion:` 或 `JobsMobileDB.open(file:configuration:)` 打开新 `.db` 文件，传[迁移与语句配置](../../../../README.md#abi)。配置由应用自身维护，文件保护、系统密钥和备份排除策略由宿主负责。原型只写模拟数据。
- [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 调用 `submit:completion:`，<u>[**Swift**](https://www.swift.org/)</u> 等待 `call(_:)`。提交时递归保存输入快照，工作队列再校验并序列化，单次上限 1 MiB，每实例普通在途调用上限 64 个。避免在主线程构造或反复编码大批次。连接在全局工作队列调用核心，主队列交付结果。有关联的请求按先后等待。闭包弱持有页面，收到回调先检查账号及页面代次。
- <u>[**Swift**](https://www.swift.org/)</u> 任务取消时尝试取消对应的请求，取消不代表回滚。退出账号显式等待 `close()` 或 `closeWithCompletion:`，并丢弃旧回调。若写入遇到 `stale`、`unknown` 或未收到结果，重开原库按相同操作 ID 核对回执。

## 二、<span id="本地复现">本地复现</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**复现**　在此目录运行。使用 [**Xcode**](https://developer.apple.com/xcode) 当前选中的 SDK，模拟器命令要求已启动一台 arm64 模拟器，多台时将 `booted` 换成目标标识。首条命令只编译、链接设备目标，不签名、不安装。另有本地依赖时在 `-P` 前加 `-DJMDB_DEPS_DIR="$JMDB_DEPS_DIR"`。

```shell
out="$(mktemp -d)"
cmake -DOUT="$out" -P Verify.cmake
cmake -DOUT="$out" -DSIMULATOR=booted -P Verify.cmake
```

[验证入口](./Verify.cmake)用 <u>[**Swift**](https://www.swift.org/)</u> 调 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html)，先使末行冲突，整批回滚后写入 101 行。重开核对插入、重投、50／50／1 分页、大整数、表情和内嵌空字符，同进程打印内嵌与系统引擎版本。[执行证据](../../../../.项目相关报告/核心验证/tests.txt)只覆盖独立进程。真机需要将同一用例放入已签名测试宿主，另测锁屏、后台和释放页面。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
