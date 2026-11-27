# <span id="前言">MacOS 成对原生集成</span>

![JobsIM](../../../../代码/前端/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、运行与授权范围](#jobs-toc-heading-1)
- [二、证据](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、运行与授权范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

已有 Python 仅作为测试驱动，正式部署不依赖它。执行同目录 `成对原生集成.py --yes`，自动创建全新的源码外私密夹具、独立端口及合成 CA／服务器证书，使用真实 PTY 和 fzf 操作部署与反部署入口。模拟正式入口的域名解析和公开 CA 只注入测试进程。`--local-only`实际验证同网调试、严格实例 TLS、带端口的构建收据、构建后的 Web 资产和仅停保留。两种模式均以扫描不到 `devicectl` 的 Command Line Tools 运行，保护真机文件。用 `--report` 可指定一个尚未创建的报告目录。

实际覆盖服务器模式的工具/版本检查、原生双PG/NATS、外置SAN证书、Go/Web构建、严格TLS双账户聊天及默认备份反部署。保留journal、实例最小身份及匹配钥、外置归档和恢复钥，核业务资源清理与端口释放，结果为partial。公网Quick、真实终端GUI关闭、跨机灾备和生产保护由独立实测界定，不由本入口的本地通过推断。

聊天验证从当前 PATH、Homebrew 稳定入口和 JobsIM 用户级工具目录发现 Node。可在初始 PATH 缺少 Node 的进程中检查部署入口的工具发现逻辑。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、证据 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

原始PTY日志和结果进入[MacOS专项](../../../../项目相关报告/测试/部署/20261118-成对部署反部署/MacOS/)，私有凭据及数据库留fixture而不进报告。保留失败原件及后续审计；原日志发现备份缺项时不能只凭退出0和summary计为通过。

<a id="🔚" href="#前言">回到首页</a>
