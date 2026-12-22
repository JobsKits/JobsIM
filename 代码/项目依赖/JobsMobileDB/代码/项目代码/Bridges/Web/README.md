# <span id="前言">[**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) 与 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

浏览器通过 WebAssembly 调用 JobsMobileDB 的共享存储核心。

## 一、<span id="浏览器运行环境与构建">浏览器运行环境与构建</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[浏览器入口](./Worker.mjs)通过[原生导出](./Mobile.cpp)执行与移动端相同的 [**C++**](https://isocpp.org/) 核心。使用 [**Emscripten**](https://emscripten.org/) 4.0.17、[**WasmFS**](https://emscripten.org/docs/api_reference/Filesystem-API.html#new-file-system-wasmfs)、[**JSPI**](https://v8.dev/blog/jspi) 和 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)。已验证桌面 [**Chrome**](https://www.google.com/chrome/) 159 与安卓模拟器 WebView 145，133 缺少 JSPI。[宿主记录](https://github.com/JobsKits/JobsIM/blob/main/项目相关报告/测试/回归/20261220-真机与高负载/README.md#hosts)。[**JSPI**](https://v8.dev/blog/jspi) 构建仍有实验性提示。需要安全上下文、[**Dedicated Worker**](https://developer.mozilla.org/en-US/docs/Web/API/DedicatedWorkerGlobalScope) 和 [**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API)。能力不足拒绝打开，不回退到内存库。

**构建与实测**　在项目根目录运行。开发机准备 [**Emscripten**](https://emscripten.org/)、[**CMake**](https://cmake.org/)、[**Node.js**](https://nodejs.org) 22.12 以上、[**OpenSSL**](https://www.openssl.org/) 与 [**Chrome**](https://www.google.com/chrome/)。测试复用官网锁定的 [**Playwright**](https://playwright.dev/) Core。浏览器在独立临时上下文运行，证书仅供本次回环 HTTPS。可设置 `CHROME_BIN` 指定本机浏览器。构建物写入指定临时目录。

```shell
out="$(mktemp -d)"
emcmake cmake -S 代码/项目代码 -B "$out" -DJMDB_TESTS=OFF -DCMAKE_BUILD_TYPE=Release
cmake --build "$out" --parallel 3
npm --prefix 官网 ci --ignore-scripts
node 代码/项目代码/Bridges/Web/Test.mjs "$out" --pressure
```

## 二、<span id="数据读写与异常恢复">数据读写与异常恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

把同一构建的 `Worker.mjs`、`Mobile.mjs` 和 `Mobile.wasm` 放在同源目录，分别使用 [**JavaScript**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript) 和 [**WebAssembly**](https://webassembly.org/) MIME 类型。以模块 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) 打开 `Worker.mjs`，发送 `{id, request}`，接收 `{id, result}`。外层编号关联应答，内部写入 ID 用于持久去重。沿用[调用协议](../../../../README.md#abi)，`path` 只允许 1 至 64 位英文字母、数字、下划线或短横线加 `.db` 后缀。每个 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) 同时只持有一个库，显式关闭后再换库。

- [**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API) 按文件名独占，同源其它标签收到 `busy`。只有内部 `open`、`capabilities`、`write`、`resolve`、`read`、`close` 对外开放。工作线程串行，原生的并发读、取消、备份与检查点不适用。浏览器使用 DELETE 与 FULL，独立统计。
- 已排队的同句柄相邻默认写入共享提交，每组最多 16 个请求、4 MiB、128 步，每个请求最多 8 步。单笔仍限 1 MiB，不额外等待凑批。显式时限、排序选项、读和关闭分隔批次。各笔独立返回，提交前有错且确认回滚后再拆分处理。
- 浏览器新库使用 16 KiB 页减少大字段写入次数，探针空库占用 80 KiB。已有库页大小保持不变，见[4 KiB 原库交替核验](../../../../.项目相关报告/压测/0.1.0-dev/MacOS/20261220-06/WebUpgrade.txt)和[16 KiB 原库回执重放](../../../../.项目相关报告/压测/0.1.0-dev/MacOS/20261220-08/WebUpgrade.txt)。
- 目标不存在时，在同名锁下先检查附属日志。在 `.JobsMobileDB.access/` 下保留同名零字节探针测试同步访问。通过后在随机临时库建表、校验语句并关闭。再次检查目标与日志，用独占写入流把完整初始库写入新目标，随后清理临时库。已有库跳过这一步，独占句柄被拒绝时不会用写入流替代。
- 预检拒绝时没有目标。正式文件写入完成后才拒绝同步访问，恢复权限后可用原账号重试。建库需要临时空间。如果在复制过程中断电、崩溃或配额不足，可能残留临时文件或空目标。遇到 `format` 或孤立日志时核验来源和备份，不自动清除。
- [顺序读取](./OPFS.js)只在独占句柄下合并连续的 4～64 KiB 读取。每个句柄按需申请一个 128 KiB 缓冲区，写入和截断前失效，关闭后释放。写入和刷盘直接交给浏览器。[大消息、重开和拒锁实测](../../../../.项目相关报告/压测/0.1.0-dev/MacOS/20261220-08/README.md#browser)。
- [浏览器包](../../Packages/Web/index.mjs)的 `close()` 立即停止接收新请求，等待已接收的请求各自完成，再关闭并释放工作线程。重复调用共享同一结果。关闭控制消息不占用 64 个数据请求或 8 MiB 输入额度。等待超过 5 秒的请求仍可能返回 `timeout`。逐项核对结果，关闭成功只表示关库完成。重试时使用原操作 ID 与相同内容。
- 异常中断时停止投递，重建 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker)、重开原文件并核对回执。清除站点数据、浏览器回收或隐私模式会影响持久性，用户离线数据须另行同步。
- [跨标签页测试](./Test.mjs)校验双开拒绝、约束回滚、提交后关闭原标签、另一标签重开、旧句柄拒绝与重投。浏览器测试把临时来源配额限制为 64 KiB 后提交 512 KiB，本次返回 `cannot_open`、引擎码 14。恢复限额后重新打开，原行仍在，失败操作无回执。[执行证据](../../../../.项目相关报告/压测/0.1.0-dev/MacOS/20261220-08/Web.txt)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
