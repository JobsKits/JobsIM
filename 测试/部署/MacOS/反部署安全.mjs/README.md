# <span id="前言">MacOS 反部署安全夹具</span>

![JobsIM](../../../../代码/项目代码/前端/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、范围与执行](#jobs-toc-heading-1)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、范围与执行 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

使用已有Node运行同目录 `反部署安全.mjs`，从当前两份正式MacOS实现读取函数，在中文/空格临时目录验证原点、逐项清理、独立journal和实例钥保护、未知/链接/替换/并发变更、断点、reference及确认/失败门禁。只用合成普通文件，不启停数据库或用户实例，不安装依赖。

同一 Wi-Fi 用例使用固定私有 IPv4 验证模式选择、无穿透的菜单和纯文本日志。另用实际 OpenSSL 在隔离目录签发局域网会话证书，核对原 CA、服务端密钥与基准 TLS 文件。若 `PATH` 中不是支持严格校验的 OpenSSL，可用 `JOBS_IM_OPENSSL` 指定已安装的可执行文件。

访问范围用例核对仅本机时跳过编码器、扫码文件和扫码菜单，穿透退出时清理旧扫码状态。耗时用例用真实短时子进程及伪终端核对同一行重绘、正常及分段输出和原失败退出码。部署日志检查阶段起止，重定向检查 stdout 与 stderr 原通道。

默认报告写项目中央的成对部署反部署MacOS专项；`JOBSIM_UNDEPLOY_REPORT`可指定新目录。保留逐组日志、结果及源码前后SHA，失败退出非零，测试依赖与正式原生脚本依赖分开。

<a id="🔚" href="#前言">回到首页</a>
