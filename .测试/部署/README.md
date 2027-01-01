# JobsIM 部署测试

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、测试入口与证据](#%E6%B5%8B%E8%AF%95%E5%85%A5%E5%8F%A3%E4%B8%8E%E8%AF%81%E6%8D%AE)
- [二、脚本归属与部署限制](#%E8%84%9A%E6%9C%AC%E5%BD%92%E5%B1%9E%E4%B8%8E%E9%83%A8%E7%BD%B2%E9%99%90%E5%88%B6)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：17（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在本期工程根目录运行 `node .测试/部署/内嵌资源.mjs`。[单系统检查](./内嵌资源.mjs)需要 zsh、Bash 和 PowerShell 7。每次复制一个系统目录，独立展开部署、反部署两套脚本中的文件并逐字节核对。该检查不访问营业实例。

本轮只保留 `部署/Windows/` 的副本可完成 Web 构建。六平台共 12 个主脚本的内嵌资源展开一致。MacOS 隔离回归通过 264 项，四种 Linux 的宿主测试通过 147 项、跳过 6 项，PowerShell 宿主测试通过 77 项。终端二维码另通过 50 项。Windows 和 Linux 仍需在各自系统验证完整部署。

本目录汇总 JobsIM 部署与反部署的测试入口。

## 一、<span id="测试入口与证据">测试入口与证据</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 范围 | 测试入口／记录 | 证据边界 |
| --- | --- | --- |
| MacOS | [运行测试](./MacOS/README.md) | 受控双PG／NATS／HTTPS、真实PTY选择及配对反部署，按当前报告输入核对 |
| 四Linux发行版 | [隔离验证](./Linux/README.md) | 八个Bash实现／desktop转交、真实私有文件／CMS与保护反例；非目标Linux原生执行 |
| Windows | [生命周期测试](./Windows/README.md) | PowerShell解析／主机函数、真实CMS／SAN及故障反例；非Windows原生SQL／ACL／Job或桌面验收 |
| 移动端联调 | [三端资料与设备传输](./移动端联调/mobile.test.mjs) | 在本期根运行 `node --test .测试/部署/移动端联调/mobile.test.mjs`，使用 OpenSSL 和设备替身核对同网、穿透、正式地址、设备回读与撤回。真实设备另验 |
| 内嵌版本解析 | [官方目标及模块报告](./依赖版本/README.md) | 显式transport反例、数值比较和进程回收，真实网络查询另列 |
| 离线二维码 | [生成及实际解码](./二维码/README.md) | HTML／SVG／PNG、凭据URL拒绝、Mac实际PNG解码；不等于真实手机扫码 |

[当前需求符合性与分项证据](../../.项目相关报告/测试/部署/20261118-成对部署反部署/README.md)以需求2.11、T-44～46／ARCH-33逐项对照，不以某入口退出0代替完整交付。

## 二、<span id="脚本归属与部署限制">脚本归属与部署限制</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

测试源码放在本目录，部署实现位于[部署](../../部署/README.md)。测试不接管正在使用的联调服务；集成模式必须明确选择外置测试state，创建的测试账户、数据库、媒体和备份默认保留。不得用演示、语法检查或归档可列目录代替真实服务与恢复验收。

[NATS部署限定验证](../../.项目相关报告/测试/部署/NATS/README.md)：新增loopback JetStream归属、私有token／配置、持久范围及先应用后broker停止。Mac真实独立broker与只读检查通过；Linux语法、Windows Parser／C#桥仅宿主检查，非目标系统执行。当前完整八库＋NATS聚合恢复仍未验，旧PG报告不覆盖broker。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
