# <span id="前言">JobsMobileDB 验证与资产盘点</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

2026-12-15 · 0.1.0-dev · ABI 1 · 文件格式 1 · [使用说明](../README.md) · [核心及测试摘要](./核心验证/SHA256SUMS) · [回归输出](./核心验证/tests.txt)

| 入口 | 数据、默认行为与退出 | 实际验证 |
| --- | --- | --- |
| [调度与句柄](../Core/Dispatcher.cpp) | 新租约用随机句柄。按路径独占、同配置复用、单写双读，排队最多 5 秒，单次 1 MiB。关闭拒绝新操作，最后释放库。 | [主机合同](../Tests/Contract.cpp)覆盖同库双开、异进程占用、别名、12 个并发重投、超期和取消。未测持续饥饿、能耗及任意多进程宿主。 |
| [持久化](../Core/Database.cpp) | 原生文件 [**WAL**](https://www.sqlite.org/wal.html)、FULL、外键与苹果附加同步。回执和业务表同库，迁移带版本摘要。备份保留原文件。 | [笔记与任务](../Tests/Example.cpp)、[消息与待发](../Tests/Contract.cpp)都已重开。独立子进程在写前、写入未提交的 [**WAL**](https://www.sqlite.org/wal.html) 帧后、提交未交付业务方时分别收到 SIGKILL。恢复读到 0、0、1 份，重试后各 1 份。未验证断电。 |
| [同步样例](../Tests/Sync.hpp) | 宿主条件写入进度、消息与删除事实，旧权限代次读不到内容。每次翻页新快照。 | 同时间戳、分页中删除、重投已删内容、跨缺口拒绝、撤权回滚、重开和跨账号均通过。样例不连接真实后端。 |
| [**iOS**](https://developer.apple.com/ios/) [接入](../Bridges/iOS/README.md) | 账号持有连接，工作队列执行，主队列交付。 | <u>[**Swift**](https://www.swift.org/)</u> 6 经 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 在模拟器通过，设备目标链接通过。[桥接源码复验](./靶场验证/AppleSmoke.txt)保留前后摘要与最新结果。编译 [**SQLite**](https://www.sqlite.org/) 时 SDK 提示 gethostuuid 被禁用。未做签名、安装或在真机运行。 |
| [**Android**](https://developer.android.com/) [与鸿蒙对照](./原生平台/README.md) | [**JNI**](https://docs.oracle.com/en/java/javase/21/docs/specs/jni/) 线程池与 [**N-API**](https://nodejs.org/api/n-api.html) 异步工作队列，调用方负责生命周期。 | [**Android**](https://developer.android.com/) 模拟器通过，鸿蒙仅交叉编译及主机回调验证。语言对照探针单列。 |
| [Web](../Bridges/Web/README.md) | [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) 串行，[**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API) 独占 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)，DELETE、FULL。 | [**Chrome**](https://www.google.com/chrome/) 159 已验跨标签、退出、重开和限额故障。不可外推到其它浏览器。 |
| [独立示例与 JobsIM](./独立示例/README.md) | 五个独立单页分别演示实际依赖与调用。业务客户端只验证隔离库。 | [版本一致性](../Tools/README.md)与运行状态分开记录。 |
| [靶场入口](../Demo/README.md) | 首页「数据库」进入。明文样例默认 A，分账号持久化。每次操作结束关库，页面离开后忽略回调，重置仅作用于当前样例。 | [逐仓验收表](../../TODO/01-跨端移动数据库/03-JobsBaseConfig演示与验证/README.md#subrepo-checks)记录 13 个入口、11 个实测宿主和鸿蒙两端差异。两套 OC 工程分别验证主工程直连与本地模块接入。[主机回归](../Demo/Contract.cpp)通过。 |
| [独立官网](./官网/README.md) | 本地静态站，正式批次索引为空。 | 测评更新、拒绝损坏、回退及浏览器预览通过，未发布。 |

**可复核范围**　[**Apple**](https://www.apple.com/) M5，[**MacOS**](https://www.apple.com/macos/) 27.2.1，Release 从空构建目录联网获取锁定源码。三项 [**CTest**](https://cmake.org/cmake/help/latest/manual/ctest.1.html) 各连续运行五次。另用 [**ASan**](https://clang.llvm.org/docs/AddressSanitizer.html) 与 [**UBSan**](https://clang.llvm.org/docs/UndefinedBehaviorSanitizer.html) 跑全套，[**TSan**](https://clang.llvm.org/docs/ThreadSanitizer.html) 单跑 Contract。用[上游回归说明](./上游回归/README.md)的编译选项可复测，线程检查单独新建构建目录并替换为 `-fsanitize=thread -fno-omit-frame-pointer`。在库根运行 `shasum -a 256 -c 项目相关报告/核心验证/SHA256SUMS` 校验文件。

[三档混合压力测试](./压测/README.md)保留主机原始样本。尚缺三端真机、鸿蒙宿主运行、加密、同行等条件测评、实际跨版本切换和回退。没有已批准的生产迁移或默认切换。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
