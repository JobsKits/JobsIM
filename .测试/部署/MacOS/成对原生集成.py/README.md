# <span id="前言">MacOS 成对原生集成</span>

![JobsIM](../../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行与授权范围](#jobs-toc-heading-2)
- [二、证据](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与授权范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

已有 Python 仅作为测试驱动，正式部署不依赖它。执行同目录 `成对原生集成.py --yes`，自动创建全新的源码外私密夹具、独立端口及合成 CA／服务器证书，使用真实 PTY 和 fzf 操作部署与反部署入口。模拟正式入口的域名解析和公开 CA 只注入测试进程。`--local-only`实际验证同网调试、严格实例 TLS、带端口的构建收据、构建后的 Web 资产和仅停保留。两种模式均以扫描不到 `devicectl` 的 Command Line Tools 运行，保护真机文件。用 `--report` 可指定一个尚未创建的报告目录。

严格 HTTPS 检查还会逐字节对照 [JobsIMKits 与 JobsMobileDB 官网](../../../../.官网/README.md#self-hosted-sites)首页、脚本、测评索引和示例文件，核对脚本响应类型。

覆盖服务器模式的工具／版本检查、原生双 PG/NATS、外置 SAN 证书、Go/Web 构建、严格 TLS 双账户聊天及保护性反部署。确认程序已撤回、端口释放、业务数据库与 Application 保留，并核对独立 journal 及匹配钥。归零加密归档由[隔离归零测试](../数据库数据归零.py)验证。公网Quick、真实终端GUI关闭、跨机灾备和生产保护由独立实测界定，不由本入口的本地通过推断。

健康检查去掉终端控制序列后，逐项核对「项目官网」「后端管理」「用户端」和紧接的本轮收据地址，再通过严格 HTTPS 验证服务。合成测试证书显式指定序列号，兼容长路径。

聊天验证从当前 PATH、Homebrew 稳定入口和 JobsIM 用户级工具目录发现 Node。可在初始 PATH 缺少 Node 的进程中检查部署入口的工具发现逻辑。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、证据 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

原始PTY日志和结果进入[MacOS专项](../../../../.项目相关报告/测试/部署/20261118-成对部署反部署/MacOS/)，私有凭据及数据库留fixture而不进报告。保留失败原件及后续审计；原日志发现备份缺项时不能只凭退出0和summary计为通过。

<a id="🔚" href="#前言">回到首页</a>
