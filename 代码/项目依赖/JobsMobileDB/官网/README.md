# JobsMobileDB 独立官网

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb) ![Type Website](https://img.shields.io/badge/type-Website-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、构建及预览](#start)
- [二、静态托管与批次更新](#publish)
- [三、公开测评格式](#schema)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：30（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[首页](./public/index.html)用离线保存笔记说明同一事务里的三份记录，提供[接入样例](./public/index.html#start)、[数据库与版本](./public/index.html#databases)、[本机回归报告](./public/index.html#test-report)及[同设备数据库测评](./public/index.html#results)。[官网](https://jobskits.github.io/JobsIM/JobsMobileDB/)随 [JobsIM 主站](https://github.com/JobsKits/JobsIM/blob/main/官网/README.md#github-pages)一起构建和发布。本机报告只列当期结果，按[手机和主机实验](../项目相关报告/压测/README.md)的原始样本核对。蓝色小问号解释毫秒、分位数、并发任务和每个场景。桌面悬停临时显示，手机轻点展开，再点一次或点空白处收起。独立的同设备测评目前没有可公开排名的批次。

[**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 的 arm64 模拟器用例通过，[**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 完成 arm64 交叉编译。iPhone 13 已用正式库完成[两轮标准压测和大消息并发诊断](../项目相关报告/压测/0.1.0-dev/MacOS/20261220-08/README.md#device)，总览取两轮标准测量，普通消息分开列出按时、返回超时和晚到成功。大消息专项另列 1、2、4、8 路，每档 64 笔，按时、晚到和返回超时分别计数。[**Chrome**](https://www.google.com/chrome/) 159 已验证同源 [**WebAssembly**](https://webassembly.org/) 核心通过 [**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) [实现](../代码/项目代码/Bridges/Web/Worker.mjs) 在 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system) 上[跨标签页互斥及重开](../代码/项目代码/Bridges/Web/Test.mjs)。原生使用 [**WAL**](https://www.sqlite.org/wal.html)，浏览器使用 DELETE，两者为 FULL。能力核对与正式性能对比分开。

## 一、<span id="start">构建及预览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录使用 [**Node.js**](https://nodejs.org/) 22.12 以上与 [**npm**](https://www.npmjs.com/) 按[锁文件](./package-lock.json)构建。运行测试需要系统 [**Chrome**](https://www.google.com/chrome/)、[**OpenSSL**](https://openssl-library.org/) 和本机回环端口。自定义浏览器可用环境变量 `CHROME_BIN` 指向可执行文件。

```sh
npm ci --ignore-scripts
npm run build
npm test
```

- [构建器](./build.mjs)打包页面逻辑和三维场景，附 [**Three.js**](https://threejs.org/) 0.180.0 的 MIT 许可。示例原样取自 [Example.cpp](../代码/项目代码/Tests/Example.cpp)、[Support.hpp](../代码/项目代码/Tests/Support.hpp) 和 [jmdb.h](../代码/项目代码/Include/jmdb.h)。更改示例、桥接或版本后重新构建。
- 离线可以整体移动 `public/` 后直接打开 `index.html`。页面保留示例和交互，显示离线状态。通过 HTTPS 打开时才会拉取测评报告。测试在临时目录复制站点并启动仅回环可达的 HTTPS 服务。自签证书只在此测试浏览器上下文放行，不改系统信任。
- [三维示意](./Src/layers.mjs)从几何体生成。点按切换记录，横拖或左右方向键旋转，Home 复位。支持减少动态效果。离屏暂停，图形上下文不可用时用三层静态图。网页没有连接真实业务数据库。
- [本地实测记录与截图](../项目相关报告/官网/README.md)。重新截图时把 `SITE_CAPTURE_DIR` 指向空的临时目录。名称含 `fixture` 或 `fallback` 的截图可能含隔离样本，不作为产品成绩发布。

## 二、<span id="publish">静态托管与批次更新</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将构建后的 `public/` 作为 HTTPS 静态根目录，可挂在子路径。允许读取 [**HTML**](https://html.spec.whatwg.org/)、[**CSS**](https://www.w3.org/Style/CSS/)、[**JS**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript)、TXT 和 [**JSON**](https://www.json.org/)，关闭目录列表，阻止访问点文件和临时文件。索引 `Results/latest.json` 返回 `Cache-Control: no-store`，带批次编号的结果文件按不可变资源缓存。固定文件名的网页、脚本和样式每次访问重新验证。更新站点程序时保留服务中的整个 `Results/`，首次部署才使用源码自带的空索引。

在有写权限的本地站点工作副本里，把下面第一条命令放到正式测评任务末尾。`PUBLIC_SAMPLE` 指向[已脱敏输入](#schema)。第二条仅供人工回退，`PRIOR_BATCH` 为已存档批次数字。两个动作都只写本机的 `public/Results/`，不会上传文件。

```sh
npm run report -- publish "$PUBLIC_SAMPLE"
npm run report -- rollback "$PRIOR_BATCH"
```

[发布工具](./report.mjs)独占同一文件系统的更新目录。先校验输入、派生指标，再落盘 `<批次>.json` 与 `<批次>.sha256`，回读一致后原子替换索引。批次编号必须大于历史最大值，测试时间不得倒退。重复、错序、同名异内容或归档损坏时返回非零，不改变当前索引。进程中断遗留 `.updating/` 时先确认没有写入进程并核对索引和归档，再移除该空目录，用相同字节重试。回退复核历史文件和摘要，增加索引修订号并保留批次、时间上限。摘要可校验传输完整性，发布者身份由可信测评任务和托管端保障。

如果托管端与测评任务不共享目录，发布系统须先传输并回读批次文件，最后替换索引。浏览器每 30 秒、重新联网、页面重新可见或点击「检查更新」时复核批次。单次请求限 5 秒。失败时保留当前标签页上次有效数据及测评时间，提示更新失败。刷新整个网页会重置内存数据。正式托管、远端缓存刷新和正式测评流水线尚未接入。

## 三、<span id="schema">公开测评格式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[校验与统计](./Src/measurement.mjs)由发布端和访问端共用。[测试生成器](./Tests/fixtures.mjs)展示输入形状，只能用于隔离测试。设备应填公开机型，禁止序列号、路径、账号、密钥、聊天内容或任意备注。当前只接受白名单中的设备格式与框架值，新增型号先补校验和反例。数据真实性、同一设备及同一负载需由测评任务取证，格式检查无法代验。

| 输入字段 | 约定 |
| --- | --- |
| `schema`、`batch`、`measuredAt`、`commit` | 固定格式 1、递增正整数、ISO UTC 时间含三位毫秒、40 位小写十六进制提交标识 |
| `setup` | 整批统一 `platform/device/os`、数据量 `rows`、种子 `seed`、写入批次大小 `writeBatch`、冷／热启动 `start`、`timeoutMs`、每项尝试数 `attempts`、加密 `encryption`、持久性 `durability`、日志模式 `journal`、发布构建与工作负载配置摘要 `workload` |
| `series[]` | 各实现的 `name/version` 唯一，至少包含一版 JobsMobileDB。每行 `checks` 下的 `order/isolation/atomicity/recovery` 分别核对顺序、隔离、原子性与恢复，任一失败单列披露 |
| `firstPageMs/enqueueMs/writesPerSecond` | 每行三组数组，各含 1～1000 个样本，逐组长度等于 `attempts`。首屏与补拉时入队单位为毫秒，吞吐量为条／秒。错误和超时填 `null`，计入错误率分母 |

[页面](./Src/main.mjs)按原顺序同列显示同一批次的实现，按每项成功样本升序取第 `ceil(0.95 × n)` 项计 P95，持续写入取中位数。少于 20 个成功样本就注明不足。正确性失败的实现不展示成绩。原始报告含输入、派生的 `summary` 和同源 `url`。页面从样本重新计算并逐项比对，保留真实回退。20 是当前展示下限，正式压力测试的样本量和预算应在运行前另行锁定。

[浏览器回归](./Tests/browser.test.mjs) · [发布与统计回归](./Tests/report.test.mjs) · <a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
