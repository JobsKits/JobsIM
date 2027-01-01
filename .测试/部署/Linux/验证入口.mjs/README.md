# <span id="前言">验证Linux成对入口</span>

![JobsIM](../../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、执行与边界](#jobs-toc-heading-2)
- [二、证据](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：24（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、执行与边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

移动端用例验证就绪提示、穿透时传入同网地址、自动交付与手工补送。传输与回读见[共用测试](../../移动端联调/mobile.test.mjs)。

使用已有Node测试工具执行同目录验证入口.mjs；测试工具的Node依赖不属于部署生命周期。可用JOBSIM_LINUX_REPORT指定独立证据目录，JOBSIM_TEST_OPENSSL指定已有OpenSSL3，不安装工具。实际断言覆盖新建／复用、旧无清单、受保护journal与实例秘密、备份失败／变更、软硬链接、清零／取消、重复及中断重试。只读版本解析、真实Linux生命周期、Cloudflare公网、桌面启动和服务器证书仍分别验收。

```bash
node './验证入口.mjs'
```

四个发行版分别按系统名定位部署和反部署脚本，例如 `【RockyLinux】部署.sh/【RockyLinux】部署.sh`。桌面入口夹具让不同系统和动作的替身包共存，核对只调用对应包、目标缺失时拒绝启动。归零夹具另外核对转交给部署脚本的 `reset-database` 和实例参数。

<span id="instance-isolation">**实例和依赖隔离**</span>　从服务器切到本地再返回，检查恢复布局中的端口和 NATS 令牌路径只在对应实例生效。显式指定的令牌路径或地址与目标实例冲突时必须停止。`--state` 和 `JOBS_IM_DEPLOY_STATE` 不读取或删除默认实例的引用。Web 依赖用断链、指向另一工作树的同内容包、缺少 TypeScript 或 Vite 入口分别验证，均须在确认及归零前停止。

```bash
JOBSIM_LINUX_CASE_FILTER='^instance-|^reset-deploy' node './验证入口.mjs'
```

[组件官网](../../../../部署/Ubuntu/README.md#component-sites)用例检查源码或依赖缺失时，脚本在归零前停止。用合成页面和实际归档命令核对文件完整性，再模拟子站返回 404 或脚本返回 HTML 的情况，确保九次 HTTPS 检查全部通过后才公布入口。部署结果显示两个直达链接，原三个二维码和浏览器打开顺序保持不变。

[数据库归零](../../../../部署/README.md#database-reset)用例用 [**Go**](https://go.dev/) 替身核对离线参数与实例标识。默认目录不存在时跳过 CLI [**SQLite**](https://sqlite.org/) 清理，预检失败时业务数据和消息队列保持原样，清理失败时保留断点并禁止报成功，重试完成后才移除断点。

```bash
JOBSIM_LINUX_CASE_FILTER='reset-cli-' node './验证入口.mjs'
```

[命令行用户端](../../../../项目代码/大前端代码/CLI端代码/README.md)的独立窗口用例用终端模拟器和编译器替身，在伪终端里核对编译失败、并发开窗、缓存复用、三种部署地址与公开证书参数。核对 `interactive` 启动参数和 [**fzf**](https://formulae.brew.sh/formula/fzf) 路径，缺少工具时省略 `--fzf`。部署窗口和日志中均不能出现编译输出或交互菜单。无桌面、远程登录和启动器失败时检查手动启动命令，另用真实运行菜单验证返回部署结果和再次选择。各发行版桌面实际开窗另验。

```bash
JOBSIM_LINUX_CASE_FILTER='cli-window|return-to-deployment' node './验证入口.mjs'
```

构建计时用例验证同一行更新耗时、行尾四帧旋转、分段构建输出、失败退出码、Ctrl+C 清理、纯文本模式及重定向日志。归档用例模拟轮询超时，核对旧文件字节排除、下载和模块进度、分段告警及错误采集通道。伪终端用例使用 Python 3 和 Bash 4 或更新版本，可用 `JOBSIM_LINUX_BASH` 指定已有 Bash，缺少测试依赖时跳过伪终端用例。

备份失败用真实上层 `if dispatch_action`／`if undeploy_instance` 条件调用，注入停服、PG准备、broker清单、dump／list、tar、CMS加密／解密和解密dump复验失败，断言不继续宣称备份或删除。八域dump使用明确替身，CMS由已有OpenSSL3真实完成；不把合成dump当真实PG有效导出。中断重试夹具显式执行真实退出清理的锁释放。

事务锁夹具核对活动持锁进程与异常文件均保留。Linux 原生运行另外使用系统 `flock` 验证旧 PID 退出后恢复互斥，并检查业务与独立 journal 样本。

默认局域网与可选临时域名、公开确认、局域网连接资料保留、Tunnel 验真失败后的回落，以及 ngrok 证书分享的运行期确认与清理由生产函数配合进程和网络替身核验。字节预算边界按本轮宿主实际剩余空间计算。`JOBSIM_LINUX_LIBRARY` 与 `JOBSIM_LINUX_CASE_FILTER` 可选择只读旧输入及定向用例，结果输出至独立目录。

Quick Tunnel 夹具核对注册连接后才探测公网，模拟 DNS 失败及 HTTP 503 后恢复，并验证探测时限及证书失败后停止重试。

网页二维码夹具核对部署结果中的三个完整网址和单个本地路径、无图形环境的文案、运行菜单的打开动作，以及地址变化后原页面和码图失效。桌面浏览器由替身接收文件路径，二维码内容由独立工具专项核验。

临时公网黑白整方格二维码夹具通过 120 列 × 60 行彩色伪终端核对首次部署和运行菜单启用穿透。每张图紧跟自己的完整网址，核验的调试账密紧跟后台二维码，两者均只写交互终端。窄终端、输出重定向、纯文本、局域网、正式部署和非标准 Tunnel 域名继续提供本地扫码页。相同入口的连续展示、非交互输出和正式模式不会重复或泄露调试凭据。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、证据 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[报告目录](../../../../.项目相关报告/测试/部署/20261118-成对部署反部署/Linux/summary.json)保留源SHA、逐项结果、失败原件及外置临时目录位置；不将不同层的测试数量累加为产品验收数。
<a id="🔚" href="#前言">返回前言</a>
