# JobsRemoteKits · 桌面端 C++17 接入包

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、体验一次授权和收回](#try)
- [二、各端构建](#build)
- [三、宿主的责任](#ownership)
- [四、复验范围](#evidence)
- [五、逐台验证终端程序](#host-check)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：48（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在桌面应用里用 [Session](./Include/RemoteSession.hpp) 管理一次本机授权。[示例](../../../.测试/接入验证/Cpp/Demo.cpp)在同一终端轮流扮演共享者和观看者，接收的是练习画面上的坐标。没有网络连接、屏幕捕获、系统级键鼠操作或常驻服务。

## 一、<span id="try">体验一次授权和收回</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

MacOS 在当前目录按[各端构建](#build)完成编译后运行 `./build/jobs_remote_demo`。输入以下命令，每行按一次回车，授权后 30 秒内完成第一次点击。

```text
share
request
deny
request
allow
click 300 120
revoke
click 300 120
stop
quit
```

第一次拒绝后仍能观看。第二次申请获准后，400 × 240 的观看区域内的点 (300, 120) 映射到 800 × 480 的目标点 (600, 240)。收回后，相同输入会显示「已拦截」。输入 `stop` 结束共享。输入 `quit` 或关闭标准输入释放会话。

## 二、<span id="build">各端构建</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

保留 [Core](../../Core/README.md) 和 `Packages/Desktop` 的相对位置。使用 [**CMake**](https://cmake.org/) 3.18 或更高版本、[**C++**](https://isocpp.org/) 17 编译器和 [Ninja](https://ninja-build.org/) 或原生构建工具。从源码检出时需先在本目录执行 `node ../../Core/Build.mjs` 构建本机静态库。以下命令在本目录运行。WindowsOS 选择 x86_64 MinGW 环境并使用 `-G Ninja`，执行文件名加 `.exe`。

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
ctest --test-dir build --output-on-failure
./build/jobs_remote_demo
```

| 系统 | [构建配置](./CMakeLists.txt)选择的静态库 | 本次验证范围 |
| --- | --- | --- |
| MacOS | `aarch64-apple-darwin` 或 `x86_64-apple-darwin` | 两次分别构建，ARM64 原生与 x86_64 翻译执行各通过 CTest 和示例输入。未测 Intel 硬件 |
| WindowsOS | `x86_64-pc-windows-gnu` | 已交叉链接为 PE DLL，在 MacOS 上演练 Win64 调用约定。未执行目标 DLL、WindowsOS 终端程序或图形客户端，未测 MSVC |
| Debian、Ubuntu、RockyLinux、AlibabaCloudLinux | 共享 `x86_64-unknown-linux-gnu` | 已交叉链接为 ELF 共享库，在 MacOS 上演练 System V 调用约定。四个发行版均待独立执行，未覆盖 Linux ARM64 |

已有应用通过 `add_subdirectory` 引入本目录，调用 `target_link_libraries(MyApp PRIVATE JobsRemoteKits::Desktop)`，然后在需要的文件中引入 `RemoteSession.hpp`。作为子目录引入时不创建示例或测试目标。交叉构建其他架构前，先按[核心构建说明](../../Core/README.md#build)准备匹配的库和编译器。

## 三、<span id="ownership">宿主的责任</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 每个已确认的观看者与共享目标持有一个 `jobs::remote::Session`。构造后检查 `valid()`。对象可移动，不可复制。离开作用域时自动停止并释放句柄，也可提前 `close()`。同一对象由宿主串行操作。
- 得到本机共享许可后才能 `start()`。收到请求时 `request()`，由共享者选择 `deny()` 或 `grant(nowMs, ttlMs)`。传入本机单调时钟和正数毫秒期限。返回 0 表示未授权。授权编号用于识别当前批次，不能替代身份验证。
- 将输入点转换到有效视频区域，调用 `Position::fromView`。宿主核对绑定和目标版本后，用 `accept` 传入归一化坐标、目标分辨率、授权编号、递增序号和本机时间。返回的 `Point` 只有在 `valid()` 为真时可用。
- 收回时立即 `revoke()` 并丢弃未处理的事件。共享结束、对端变化、时钟异常或断线时，宿主负责整理外部资源并按[核心约定](../../Core/README.md#contract)结束对应权限。释放对象只回收核心状态。

## 四、<span id="evidence">复验范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 2026-12-20 使用 CMake 4.5.1 在 MacOS 27.3 上运行[契约用例](./Tests/Contract.cpp)。循环 257 次，覆盖拒绝后重试、移动对象、边界坐标、重复输入、收回、到期、停止以及析构回收。执行 `./Dist/jobs_remote_demo --verify` 返回 0 表示通过。
- 本地双架构程序 `Dist/jobs_remote_demo`分别用 `-DCMAKE_OSX_ARCHITECTURES=arm64` 与 `-DCMAKE_OSX_ARCHITECTURES=x86_64` 编译，部署目标设为 11.0，再用 `lipo -create` 合并。本机 SHA-256 为 `4dd4e724fafd5d6419cbfcdb2ee123efd5192543ea50c0b66d8260aab1471b30`。未作公证或发行签名，未验证最低系统。
- [交叉检查](./Tests/VerifyTargets.mjs)用 `node Tests/VerifyTargets.mjs` 运行。需要 LLVM、Node.js 和 Rust 自带链接器。它分别将契约用例与目标静态库链接，核对公开函数与架构，临时文件在结束后删除。该检查不执行目标文件，不覆盖 C++ 终端输入输出或跨网媒体。
- [调用约定演练](./Tests/VerifyCallingConventions.mjs)用 `node Tests/VerifyCallingConventions.mjs` 运行。需要 MacOS、Xcode 命令行工具、LLVM、两项目标的 Rust 标准库，Apple 芯片还需已有 Rosetta。2026-12-20 以 Rust 1.95.0、LLVM 23.1.7 为两项目标分别生成 LLVM 中间表示，合并后显式保留 Win64 或 System V 的调用约定，移除不适用于 Mach-O 的 COMDAT 分组，再生成 MacOS x86_64 程序。Rosetta 下两次均访问 12 个 C 接口、完成 257 轮并返回 0。仅验证同源代码在相应调用约定下的协作，未加载交付的 DLL、ELF 或对应目标静态库。

## 五、<span id="host-check">逐台验证终端程序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在实际目标系统进入本目录，选下表对应的一行执行。使用已有的 [**Node.js**](https://nodejs.org/)、CMake、CTest 和目标静态库。WindowsOS 使用 64 位 MinGW 编译器与 Ninja，Linux 使用原生 x86_64 的 C++17 编译器与 Make。工具从 PATH 读取。可通过 `CMAKE` 和 `CTEST` 指定工具路径。

| 本次运行环境 | 单机命令 | 本轮实测 |
| --- | --- | --- |
| WindowsOS | `node Tests/VerifyHost.mjs WindowsOS` | 待验 |
| Debian | `node Tests/VerifyHost.mjs Debian` | 待验 |
| Ubuntu | `node Tests/VerifyHost.mjs Ubuntu` | 待验 |
| RockyLinux | `node Tests/VerifyHost.mjs RockyLinux` | 待验 |
| AlibabaCloudLinux | `node Tests/VerifyHost.mjs AlibabaCloudLinux` | 待验 |
| MacOS | `node Tests/VerifyHost.mjs MacOS` | ARM64 临时构建、CTest、示例交互和关闭输入均通过 |

[单机回归](./Tests/VerifyHost.mjs)将参数用作环境断言。在 Linux 读取系统 `os-release` 的 ID 与 VERSION_ID，系统不匹配即退出。参数不会切换系统或下载依赖。脚本在独立临时目录编译并核对归档目标，再运行 CTest 和 `--verify`，用 16 行输入核对拒绝、允许、边界坐标、撤销、停止与退出，最后单独验证控制期间关闭标准输入。脚本结束时删除临时构建。

成功后输出系统、版本、内核、进程架构、静态库和终端程序摘要。请将输出与实际运行方式一同留档，分别标明真机、虚拟机或容器。容器的系统标识来自用户空间，内核可能与宿主共享。终端测试不包含桌面显示协议、录屏、系统权限、键鼠注入或网络互通。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
