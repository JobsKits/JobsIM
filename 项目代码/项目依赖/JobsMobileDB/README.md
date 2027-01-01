# JobsMobileDB

![Language C++17](https://img.shields.io/badge/language-C%2B%2B17-0f766e) ![Type Embedded Database](https://img.shields.io/badge/type-Embedded%20Database-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、接入示例与组件交付](#product-capabilities)
- [二、直接运行核心测试](#start)
- [三、模块、调用与恢复](#abi)
- [四、版本、验证和反馈](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：127（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<span id="component-sites"></span>**离线组件官网**　[Swift](./项目代码/Packages/Apple/.官网/index.html) · [Objective-C](./项目代码/Packages/CocoaPods/.官网/index.html) · [Flutter](./项目代码/Packages/Flutter/.官网/index.html)。查看各自的接入路径、存储范围和测试证据。

JobsMobileDB 面向需要离线读写的应用开发者。断网时先保存在本地，重开后可核对操作是否已经成功。**0.1.0-dev 使用明文开发库，只能写入隔离测试数据。**

- **支持平台**　[**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 和[符合运行条件的 Web 浏览器](./项目代码/Bridges/Web/README.md)。[**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 已编译并链接，应用运行待验。

[接入说明](./.接入示例/README.md) · [离线网页](./.接入示例/index.html) · [接口参考](./.接入示例/api.html)

## 一、<span id="product-capabilities">接入示例与组件交付</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **接入示例**　[**MacOS**](https://www.apple.com/macos/) 提供命令行示例。[**Flutter**](https://flutter.dev/) 和 [**React Native**](https://reactnative.dev/)（Expo）提供离线消息示例，范围见[各端组件包](./项目代码/Packages/README.md)。
- 把业务记录、待同步任务和回执写入同一个事务。提交后丢失回调，仍可通过原操作 ID 核对。
- 在[接入示例](./.接入示例/README.md)里按平台或框架选择单页应用、命令行程序或本地组件，无需部署服务。
- 按平台安装[本地包](./项目代码/Packages/README.md)，使用[同步检查](./项目代码/Tools/README.md)验证分发内容和消费端依赖。

[JobsMobileDB 官网](https://jobskits.github.io/JobsIM/JobsMobileDB/) · [离线首页](./.官网/index.html) · [JobsIM官网](https://jobskits.github.io/JobsIM/) · [源码与各端示例](./项目代码/README.md) · [官网构建](./.官网/README.md) · [测试入口](./.测试/README.md)

官网和离线首页的顶栏可选跟随系统、白天或黑夜。默认跟随系统，浏览器会记住选择。

**组件交付**　在 JobsMobileDB 独立项目中，CI 验收 `JobsMobileDB-SDK.tar.gz`，Release 按版本标签创建草稿。构建说明见独立项目的 `.github/Distribution/README.md`。JobsIM 内嵌副本由宿主另行验收。本地编译、调试与离线接入文件放入 `.发布包/`，由 Git 忽略。

**先看效果**　在本目录运行以下命令。打开本机地址，输入一条笔记，点击「写入」，刷新页面，点击「重复提交」。页面仍只有一条记录。展开「查看接入代码」可直接阅读[正在执行的逻辑](./.测试/接入验证/Web/Store.mjs)。

```sh
cd .测试/接入验证/Web
npm ci
npm run dev
```

| 选择示例 | 安装与调用 |
| --- | --- |
| [**iOS**](https://developer.apple.com/ios/) · [示例](./.测试/接入验证/Apple/iOS/README.md) | [**CocoaPods**](https://cocoapods.org/) 通过[依赖清单](./.测试/接入验证/Apple/iOS/Podfile.deps)加载 [JobsByPods 本地组件](./项目代码/Packages/Apple/README.md)，<u>[**Swift**](https://www.swift.org/)</u> 写入，[**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 读取 |
| [**MacOS**](https://www.apple.com/macos/) · [命令行示例](./.测试/接入验证/Apple/MacOS/README.md) | [链接本地源码](./.测试/接入验证/Apple/MacOS/CMakeLists.txt)，写入一条笔记并重开核验 |
| [**CocoaPods**](https://cocoapods.org/) · [独立演示桥](./.测试/接入验证/Apple/CocoaPods/README.md) | [示例组件](./.测试/接入验证/Apple/CocoaPods/JobsMobileDBExample.podspec)通过[本地依赖](./.测试/接入验证/Apple/CocoaPods/Podfile.deps)调用原有数据库，重开核对离线回执 |
| [**C++**](https://isocpp.org/) · [原生接入](./.测试/接入验证/Cpp/README.md) | 共用离线消息样例，覆盖账号隔离与事务回滚 |
| [**Android**](https://developer.android.com/) · [示例](./.测试/接入验证/Android/README.md) | [**Gradle**](https://gradle.org/) 解析[库模块](./.测试/接入验证/Android/settings.gradle)，通过原生接口读写 |
| [**Flutter**](https://flutter.dev/) · [示例](./.测试/接入验证/Flutter/README.md) | [**pub**](https://dart.dev/tools/pub/packages) 通过[路径声明](./.测试/接入验证/Flutter/pubspec.yaml)引入离线消息样例 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) · [示例](./.测试/接入验证/HarmonyOS/README.md) | [**ohpm**](https://ohpm.openharmony.cn/) 解析[本地模块](./.测试/接入验证/HarmonyOS/entry/oh-package.json5)，使用独立数据目录 |
| [React Native · Expo](./.测试/接入验证/ReactNative/README.md) | 通过本地原生模块写入、重开与确认，iOS 与 Android 需要各自的开发客户端 |
| [浏览器示例](./.测试/接入验证/Web/README.md) | [**npm**](https://www.npmjs.com/) 安装[本地依赖](./.测试/接入验证/Web/package.json)，[**Vite**](https://vite.dev/) 插件提供工作线程与运行文件 |

<details>
<summary>各端如何从本地包启动示例</summary>

**[iOS 单页应用](./.测试/接入验证/Apple/iOS/README.md)**

```mermaid
flowchart LR
    A["在示例目录运行 pod install"] --> B{"本地组件安装成功"}
    B -->|否| C["核对 JobsByPods 目录与依赖清单"]
    B -->|是| D["打开工作区，写入并重启读取"]
```

**[苹果桌面命令行](./.测试/接入验证/Apple/MacOS/README.md)**

```mermaid
flowchart LR
    A["编译本地源码及连接桥"] --> B{"依赖摘要通过"}
    B -->|否| C["核对下载或离线源码"]
    B -->|是| D["写入、关闭、重开并核对唯一记录"]
```

**[独立演示桥](./.测试/接入验证/Apple/CocoaPods/README.md)**

```mermaid
flowchart LR
    A["按锁安装两个本地组件"] --> B{"模拟器目标编译通过"}
    B -->|否| C["核对相对路径与部署目标"]
    B -->|是| D["宿主传入独立测试目录并核对回执"]
```

**安卓端**

```mermaid
flowchart LR
    A["读取工具链清单"] --> B{"平台与构建工具匹配"}
    B -->|否| C["按示例说明准备 SDK"]
    B -->|是| D["构建应用并验证离线消息"]
```

**跨平台应用**

```mermaid
flowchart LR
    A["按锁文件解析包"] --> B{"路径依赖有效"}
    B -->|否| C["检查本地包和工具链"]
    B -->|是| D["选择设备，运行单页示例"]
```

**鸿蒙端**

```mermaid
flowchart LR
    A["载入本地库模块"] --> B{"工具链与架构匹配"}
    B -->|否| C["核对开发工具和原生切片"]
    B -->|是| D["编译应用包，运行另验"]
```

**浏览器**

```mermaid
flowchart LR
    A["按锁安装，启动本机服务"] --> B{"支持安全上下文和持久化接口"}
    B -->|否| C["提示浏览器条件"]
    B -->|是| D["写入、刷新、按原标识重投"]
```

</details>

## 二、<span id="start">直接运行核心测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录用支持 [**C++17**](https://isocpp.org/) 的编译器和 [**CMake**](https://cmake.org/) 3.21 以上运行。已在 [**Apple Silicon**](https://developer.apple.com/documentation/apple-silicon) [**MacOS**](https://www.apple.com/macos/) 验证。首次配置联网下载[三份锁定源码](./项目代码/Dependencies.cmake)到临时构建目录，核验 SHA-256。无需部署聊天服务。

```shell
out="$(mktemp -d)"
cmake -S 项目代码 -B "$out" -DCMAKE_BUILD_TYPE=Release -DJMDB_TESTS=ON
cmake --build "$out" --parallel 3
"$out/Example"
ctest --test-dir "$out" --output-on-failure
```

[Example.cpp](./项目代码/Tests/Example.cpp) 在新临时目录建库并提交 `op-42`，关闭重开、核实回执、再投一次。输出仅有一行待同步的“离线笔记”，编号 `9007199254740993`。示例正常退出会清理本次临时库，编译产物留在 `$out`。离线构建在配置命令追加 `-DJMDB_DEPS_DIR="$out/_deps"` 指向先前已下载的目录，另选新构建目录。宿主仅需引入 [**CMake**](https://cmake.org/) [工程配置](./项目代码/CMakeLists.txt)并链接一次 `jmdb`。复用同一个库实例，避免插件各带一份引擎访问同一文件。

| 宿主入口 | 当前证据与可用边界 |
| --- | --- |
| [**iOS**](https://developer.apple.com/ios/) · <u>[**Swift**](https://www.swift.org/)</u> 和 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) · [接入文档](./项目代码/Bridges/iOS/README.md) | 最低构建目标 15，arm64 模拟器 27.2 通过，设备目标已链接。[数据库核心在 iPhone 13 上完成压测和重开核验](./.项目相关报告/压测/0.1.0-dev/MacOS/20261220-08/README.md#device)，桥接层仅在模拟器运行 |
| [**Android**](https://developer.android.com/) · [**Kotlin**](https://kotlinlang.org/) 和 [**Java**](https://dev.java/) · [接入文档](./项目代码/Bridges/Android/README.md) | API 26 构建，API 36 模拟器运行 [**JNI**](https://docs.oracle.com/en/java/javase/21/docs/specs/jni/)，未验真机 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) · [**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) · [接入文档](./项目代码/Bridges/Harmony/README.md) | SDK 26 编译与原生模块链接，主机测试 [**N-API**](https://nodejs.org/api/n-api.html)，未运行鸿蒙应用 |
| 浏览器 · [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) · [接入文档](./项目代码/Bridges/Web/README.md) | [**Chrome**](https://www.google.com/chrome/) 159 运行同源 [**WebAssembly**](https://webassembly.org/)，使用 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system) 和 [**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API)。其它浏览器、移动端标签页未验 |

综合靶场复用[完整离线消息样例](./.测试/接入验证/Cpp/README.md)，另外验证大批量、分页、回滚与账号隔离。[独立示例与客户端验收](./.项目相关报告/独立示例/README.md)按工程列出能力和未验项。

## 三、<span id="abi">模块、调用与恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

应用负责业务配置、私有目录和账号生命周期。引擎在本地运行。示例不需要后端，也不会向服务器发送内容。

```mermaid
flowchart TD
  A["单页示例或应用"] --> B["平台包与桥接"]
  B --> C["共享数据库核心"]
  C --> D["同一个本地事务"]
  D --> E["业务表、待发任务、操作回执"]
  E --> F{"收到成功结果"}
  F -->|是| G["刷新页面"]
  F -->|否| H["重开并按操作标识查询"]
  H --> I{"已有回执"}
  I -->|是| G
  I -->|否| J["按原内容和标识重试"]
  J --> B
```

[公共头文件](./项目代码/Include/jmdb.h)提供 ABI 1。工作线程调用 `jmdb_call(1, bytes, length)`，传入单份 UTF-8 [**JSON**](https://www.json.org/) 对象，输入保持有效到函数返回。结果按 `size` 复制，调用一次 `jmdb_free(result)`。空指针表示没有可信结果。具体用法见[直接调用](./项目代码/Tests/Support.hpp)和[多账号同步样例](./项目代码/Tests/Sync.hpp)。

| 请求 | 约定和默认值 |
| --- | --- |
| `open` | 传沙盒绝对 `.db` 文件名 `path`、账号与环境合成的 `scope`、按版本排列的 SQL 数组 `migrations` 和语句字典 `statements`。父目录须已存在。若 SQLite 只能只读打开，返回 `permission`。只接收宿主自带配置，不能把网络文本传作 SQL 或路径。浏览器只传文件名。 |
| `capabilities` | 打开响应及此查询给出 ABI、库版本、引擎来源、格式、业务结构版本、日志和同步级别。后续原生请求均带本次返回的 `handle`，包装类自动附加。句柄不跨重启保存。 |
| `write` | 用稳定 `id` 和 1 至 4096 个 `steps`。每步指定 `stmt`、`values`，可带预期影响行数 `changes`。条件更新应写成带谓词的语句并要求命中一行。失败撤销整个批次。 |
| `resolve` | 用同一 `id` 查询 `found` 和摘要 `hash`。只有已确认提交或核对原回执匹配才报本机成功。服务端送达另行确认。 |
| `read` | 指定 `stmt`、`values`、`limit`（默认 50，上限 500）和 `maxBytes`（紧凑 JSON 中整个 `rows` 数组的 UTF-8 字节数，含方括号、逗号与转义，默认及上限 1 MiB）。返回 `rows` 和 `more`。单行超过预算报 `too_large`。 |
| `cancel` | 传在途请求的 `request` 标识，只针对本句柄。响应 `requested` 表示是否找到它。执行中协作检查，提交与取消竞态以最终回执为准。 |
| `checkpoint` / `backup` | 原生管理动作。前者被动回收 [**WAL**](https://www.sqlite.org/wal.html) 并返回页数。后者传另一个全新 `path`，在线复制并独立重开检查结构版本、范围、回执数、快速完整性与外键。恢复先在副本上重开，宿主另核业务摘要，禁止覆盖原件。 |
| `close` | 停止此句柄接单，取消未开始请求与长读，等待已开始写入，最后一份租约释放连接和文件锁。切页或换账号时宿主丢弃旧代结果。 |

**参数**　语句字典每项包含 `sql`、`args`、`cols`。空 `cols` 表示写入。每个参数和结果列用一个字符，`i` 为有符号 64 位整数 `{"i":"-9"}`，`b` 为小写十六进制 `{"b":"00ff"}`，`t` 为文本，`f` 为有限浮点数。大写表示允许 `null`。宿主用绑定参数传数据。回执的 SHA-256 覆盖步骤及所用语句定义。相同请求重投返回 `replay=true`，变更内容返回 `conflict`。开发版不清理回执，空间随操作数增长。

**分页**　用范围、稳定排序列和唯一 ID 建联合索引。宿主从末行取严格边界，例如 `WHERE (stamp,id)<(?,?) ORDER BY stamp DESC,id DESC`。每次读取独立快照，刷新才能看见前端插入。宿主在同一查询校验权限代次，切库或排序变化须丢弃边界。固定集合导出请先创建一致性备份。

**调度**　[调度器](./项目代码/Core/Dispatcher.cpp)每库单写、最多两读。核心上限 64 个请求、输入总计 8 MiB、单次 1 MiB。入队等待最多 5 秒，`timeoutMs` 默认 5000，最高 60000，属于协作期限，不能中断已经开始的提交。原生引擎锁等待 250 毫秒。写入显式指定独立 `sequence` 后可设 `foreground=true`，同序列不抢先，连续优先四次后先处理队首。未指定序列的写请求形成顺序屏障。写入需要严格先后时，等待前一个调用返回再提交后一个。结果分别给出排队、执行和首次提交耗时（微秒）。

**首次建库与重试**　原生新库先持久化范围和版本零结构，再在一个事务内执行迁移、校验语句。首次迁移或校验失败后，同账号修正配置可直接重试。已有未知文件不接管。浏览器采用[独立建库和访问校验](./项目代码/Bridges/Web/README.md)，已有库沿用独占句柄。发现来源不明的空文件或孤立日志时，应核验备份，不能根据长度删除。

**大正文**　[请求解析](./项目代码/Core/Dispatcher.cpp)遇到可直接复制的连续 ASCII 字符串时，仍由原解析器核对结构、深度和重复键。中文、表情和转义字符由原解析器处理。[写入回执](./项目代码/Core/Database.cpp)沿用相同的紧凑编码和 SHA-256。苹果平台用系统 CommonCrypto，其余平台沿用 PicoSHA2。业务文本直接借用本次请求内存，语句释放后才结束请求。[1 MB 正文、回执和并发实测](./.项目相关报告/压测/0.1.0-dev/MacOS/20261220-08/README.md#device)。

**日志写回**　原生写连接页面缓存目标为 4 MiB。日志达到 1,000 页后按需建立后台连接，被动写回主库。累计新增 256 页或重置后再尝试，在达到 4,096 页后的调度点，写连接只在检查点空闲时协助，忙时合并一次后台请求。调度点达到 4,608 页或后台不可用时，写连接等待并接手。这些是触发条件，无法限制长读占用时的日志大小。手动写回与自动写回串行，关闭时等待维护线程退出。保留过久的读取快照仍可阻碍写回，请及时释放。[持续写入与故障恢复实测](./.项目相关报告/压测/0.1.0-dev/MacOS/20261220-08/README.md)。

**并发细节**　原生核心对已排队、同句柄、同序列且同优先级的相邻小写入共享一次提交。单项最多 16 KiB、8 步，每组最多 32 项、256 KiB、128 步。大写入单独分组。请求达到 64 KiB 且不超过 8 步时，摘要准备完成后可与同句柄、同序列、同优先级的相邻大写入一起提交，最多 4 项、4 MiB。大组不等待后续请求，也不与小组混合。每次开库后的第一笔小写入从到达调度器算起最多收集 300 微秒，单笔也可能承担这次等待。上组完成 8～23 项后，下一组从上组完成时起最多等待 400 微秒汇合。上组达到 24 项时最多等 950 微秒，根据上一组大小，分别在队列达到 8、16 或 32 项时提前结束等待。遇到不同句柄、序列、优先级、非小写入、已取消项或期限余量不足也结束等待。前台与后台争用时仍限制插队。每项单独核对回执和条件。同一事务内复用回执查询、记录和业务语句，重新绑定参数。提交前出错且已确认回滚时，剔除已过期或取消的请求，按原顺序处理剩余请求。必要时分半定位错误。沿用各自期限和原输入的摘要。已进入提交或结果不明时不自动重投。可选的 `groupSize` 是成功处理该项的实际分组大小，重放仍看 `replay`。读请求可用 `background: true` 标识长扫描，或由同库连接按已执行的语句统计识别，同时只占一个普通读槽。首次冷查询仍可能竞争。备份固定独立快照，期间提交的写入可能留在原库。要求纳入备份的写入请先等待成功。检查点新增十进制字符串 `receipts`（回执条数）和 `databasePages`（主库逻辑页数），均为观测值。网页关闭时等待在途结果，仍须逐笔核对。

**故障**　`condition`、`constraint` 需处理数据冲突。遇到 `busy`、`queue_full` 先退让。遇到 `unknown`、`reopen`、响应丢失或关闭竞态，先排空旧请求，必要时关闭所有租约，重开原库并核对回执后再决定是否重试。需要重试时沿用相同操作 ID 与内容。权限、满盘、格式和密钥错误均保留原件及日志。第一次初始化失败可能留下未完成文件，应换新测试路径复核，不会自动删库。

**升级**　[引擎层](./项目代码/Core/Database.cpp)在打开时逐版本比对迁移摘要，新增迁移、版本号和语句校验同事务执行。升级前备份。旧客户端不能打开高版本库，回退需先在独立副本核对并回放后续写入。没有跨库事务、自动逆向迁移、附件同步或系统密钥托管。要求加密会拒绝打开，不能以此保存真实用户数据。

## 四、<span id="verification">版本、验证和反馈</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 依赖 | 最低要求或本轮锁定版本 | 用途 |
| --- | --- | --- |
| [**CMake**](https://cmake.org/) 与 [**C++17**](https://isocpp.org/) | 3.21 以上 | [共享核心和主机测试](./项目代码/CMakeLists.txt) |
| [引擎与工具头文件](./项目代码/Dependencies.cmake) | 3.53.0、3.12.0、1.0.1 | 持久化、请求序列化和摘要，来源与许可见下文 |
| [**Node.js**](https://nodejs.org/) 与 [**Vite**](https://vite.dev/) | 22.12 以上、8.4.0 | [浏览器示例锁文件](./.测试/接入验证/Web/package-lock.json) |
| [移动工具链](./.接入示例/README.md) | [**CocoaPods**](https://cocoapods.org/) [1.17.0](./.测试/接入验证/Apple/iOS/Podfile.lock) · [安卓工具](./.测试/接入验证/Android/gradle/android-sdk-packages.txt) · [跨端锁文件](./.测试/接入验证/Flutter/pubspec.lock) · [鸿蒙配置](./.测试/接入验证/HarmonyOS/build-profile.json5) | 各端只需准备对应环境 |

- 原生使用 [**SQLite 3.53.0**](https://sqlite.org/releaselog/3_53_0.html) 随包源码，独立符号前缀，[**WAL**](https://www.sqlite.org/wal.html)、FULL 和外键检查，苹果平台额外核对两项 fullfsync。Web 使用 DELETE、FULL。文件格式 1 与业务版本分开校验。[原生工具链和语言取舍](./.项目相关报告/原生平台/README.md)
- [验证记录](./.项目相关报告/README.md) · [上游问题回归](./.项目相关报告/上游回归/README.md) · [混合负载与原始数据](./.项目相关报告/压测/README.md) · [独立官网与发布工具](./.官网/README.md) · [本地预览](./.官网/index.html)
- 本目录自有源码沿用仓库的 [Apache-2.0](./LICENSE)。引擎采用[公有领域声明](https://sqlite.org/copyright.html)。[**JSON for Modern C++ 3.12.0**](https://github.com/nlohmann/json/tree/v3.12.0) 和 [**PicoSHA2 1.0.1**](https://github.com/okdshin/PicoSHA2/tree/v1.0.1) 随包保留 [MIT 声明](./项目代码/ThirdPartyNotices.txt)。官网依赖和许可证见[构建说明](./.官网/README.md)。
- 反馈问题请附版本、宿主系统、错误阶段、引擎码和最小合成样例。不要上传聊天库、绑定值、账号、密钥或完整路径。未单独发布制品或开设独立远端。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
