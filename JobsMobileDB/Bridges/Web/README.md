# <span id="前言">[**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) 与 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[浏览器入口](./Worker.mjs)通过[原生导出](./Mobile.cpp)执行与移动端相同的 [**C++**](https://isocpp.org/) 核心。使用 [**Emscripten**](https://emscripten.org/) 4.0.17、[**WasmFS**](https://emscripten.org/docs/api_reference/Filesystem-API.html#new-file-system-wasmfs)、[**JSPI**](https://v8.dev/blog/jspi) 和 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)。只验证了桌面 [**Chrome**](https://www.google.com/chrome/) 159，[**JSPI**](https://v8.dev/blog/jspi) 构建仍有实验性提示。需要安全上下文、[**Dedicated Worker**](https://developer.mozilla.org/en-US/docs/Web/API/DedicatedWorkerGlobalScope) 和 [**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API)。能力不足拒绝打开，不回退到内存库。

**构建与实测**　在库根目录运行。开发机准备 [**Emscripten**](https://emscripten.org/)、[**CMake**](https://cmake.org/)、[**Node.js**](https://nodejs.org) 22.12 以上、[**OpenSSL**](https://www.openssl.org/) 与 [**Chrome**](https://www.google.com/chrome/)。测试复用官网锁定的 [**Playwright**](https://playwright.dev/) Core。浏览器在独立临时上下文运行，证书仅供本次回环 HTTPS。可设置 `CHROME_BIN` 指定本机浏览器。构建物写入指定临时目录。

```shell
out="$(mktemp -d)"
emcmake cmake -S . -B "$out" -DJMDB_TESTS=OFF -DCMAKE_BUILD_TYPE=Release
cmake --build "$out" --parallel 3
npm --prefix Site ci --ignore-scripts
node Bridges/Web/Test.mjs "$out"
```

把同一构建的 `Worker.mjs`、`Mobile.mjs` 和 `Mobile.wasm` 放在同源目录，分别使用 [**JavaScript**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript) 和 [**WebAssembly**](https://webassembly.org/) MIME 类型。以模块 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) 打开 `Worker.mjs`，发送 `{id, request}`，接收 `{id, result}`。外层编号关联应答，内部写入 ID 用于持久去重。沿用[调用协议](../../README.md#abi)，`path` 只允许 1 至 64 位英文字母、数字、下划线或短横线加 `.db` 后缀。每个 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) 同时只持有一个库，显式关闭后再换库。

- [**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API) 按文件名独占，同源其它标签收到 `busy`。只有内部 `open`、`capabilities`、`write`、`resolve`、`read`、`close` 对外开放。工作线程串行，原生的并发读、取消、备份与检查点不适用。浏览器使用 DELETE 与 FULL，独立统计。
- 异常中断时停止投递，重建 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker)、重开原文件并核对回执。清除站点数据、浏览器回收或隐私模式会影响持久性，用户离线数据须另行同步。
- [跨标签页测试](./Test.mjs)校验双开拒绝、约束回滚、提交后关闭原标签、另一标签重开、旧句柄拒绝与重投。浏览器测试协议将临时来源配额限制为 64 KiB 后提交 512 KiB，返回 `unknown`、引擎码 778。恢复限额后重新打开，原行仍在，失败操作无回执。[执行证据](../../项目相关报告/核心验证/tests.txt)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
