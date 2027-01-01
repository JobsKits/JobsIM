# JobsRelayKits · 当前主机发布包验收

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、在目标主机上运行](#run)
- [二、判读结果](#result)
- [三、2026-12-22 跨平台核验](#devices)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：27（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[验收入口](./verify.mjs)在本机回环运行两个程序，适用于 MacOS、Windows 和 Linux。依赖 [**Node.js**](https://nodejs.org/) 20 或更新版本，只使用内置模块。不需 npm、系统服务、管理员权限、外部网络或证书。请使用可信制品，校验清单本身不能证明来源。

## 一、<span id="run">在目标主机上运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将 `jobs-relay` 和 `jobs-mesh` 放到同一目录，Windows 文件名带 `.exe`。尽量附带包含这两个文件摘要的 `SHA256SUMS`。在项目根目录执行对应命令，替换程序目录和结果文件名。默认仅在终端输出一行 JSON，`--out` 只写入新文件，要求父目录已存在。

```shell
node .测试/平台验收/verify.mjs .发布包/MacOS-arm64 --out mac-result.json
node .测试/平台验收/verify.mjs "./linux-release" --out linux-result.json
```

```powershell
node "./.测试/平台验收/verify.mjs" "./windows-release" --out windows-result.json
```

- 保留本目录和相邻的[双节点验收脚本](../双节点验收/control.mjs)。优先对照仓库内两份 Cargo.toml，独立携带工具时缺失的版本清单按本工具对应的 `0.1.0` 处理。每种发行版在各自环境单独运行。
- [制品检查](./artifacts.mjs)识别 Mach-O、ELF 和 PE。发现宿主、Node、程序架构不符或已知转译环境时停止。检测范围受操作系统报告限制，结果无法证明使用物理机。清单存在时两项均须匹配，缺失时仅给出实际摘要并标记 `computed-only`。
- [临时进程管理](./runtime.mjs)只运行临时副本，单节点优先申请空闲回环端口，双节点沿用[故障回归流程](../双节点验收/README.md#repeat)。环境变量采用白名单，结束后回收本次子进程及临时文件。中途按 Ctrl+C 取消。强制结束宿主或断电后须按实例归属核查残留。
- 如果系统禁止在临时目录执行程序，请为当前终端指定有执行权限的私有临时目录。发行版运行库缺失、系统阻止启动或端口发生竞争时，按失败阶段核查，保持原系统安全设置。

## 二、<span id="result">判读结果</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 检查项 | 通过条件 |
| --- | --- |
| host、artifacts、versions | 实际主机信息、两个程序的文件头、版本和摘要均按检查范围核对。设备名、本机路径和令牌不写入报告 |
| mesh | 九次回显，包含六次直连和三次本机转发，重放被拒、撤销生效 |
| init、serve、turn | 配置为调试回环，临时节点就绪，UDP 和 TCP 各完成一次真实双向转发 |
| sustain | 同一批分配持续两秒，两个协议均有连续往返，分配、释放、错误和残留计数符合预期 |
| control | 调度进程中断后回收 80 份预留，40 个会话接管成功，拒绝重放与过时代次。Windows 去除授权后停止，其余平台另验 SIGINT |
| tenants | 两个临时节点及独立调度进程。实跑三次租户授权与停用，核验临时文件、终端脱敏、跨租户拒绝、旧凭据拒绝、其他租户可继续操作和最终清零 |
| cleanup | 本轮临时目录和程序完成回收 |

退出码 0 和 `ok=true` 仅证明这两个摘要在该环境的上述项目通过。失败项带错误代码，未执行项为 `skipped`。同一开发版本可能含不同功能，`poolConfig` 明示旧配置 `legacy-no-quota-fields` 或带配额字段 `with-quota-fields`。字段存在仅说明配置格式，配额执行另按调度器测试核验。公网、真实异机、长期运行和系统服务托管须另验。

**单独执行租户验收**　在项目根目录运行 `node .测试/双节点验收/control.mjs .发布包/MacOS-arm64/jobs-relay --tenants`。MacOS 与 Linux 检查同一用户持有的普通文件及 0600 权限。Windows 通过系统 PowerShell 只读核查文件所有者和 NTFS 访问列表，不允许用户、系统和本机管理员以外的读取授权。文件读入后立即删除，命令只允许输出授权状态、到期时间与回收计数。旧包缺少租户命令时该项记录为 `skipped` 和 `tenant_cli_unavailable`，整套验收不通过。

**工具回归**　在项目根目录执行 `node --test .测试/平台验收/verify.test.mjs`。覆盖程序头识别、摘要清单、拒绝错误制品和保护已有报告。合成程序头只用于解析单测，不计平台实测。MacOS 27.3 arm64 发布包副本（中继摘要前缀 `8f579c40`、组网摘要前缀 `a2663e0f`）通过 11 项。三份租户临时文件通过权限检查，七次越权、三次失效凭据请求被拒，四个会话全部回收。其他平台与制品须独立复验。

## 三、<span id="devices">2026-12-22 跨平台核验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[官网实测](../../.官网/index.html#platform-evidence)及[本机记录](../../.项目相关报告/跨平台实测/README.md#results)分列环境。MacOS 27.3 arm64 再次通过 11 项。iPhone 13（iOS 27.4）用临时开发签名包直接调用中继、组网原生库，两轮均通过，范围不含桌面验收脚本或真实换网。Windows 11 ARM64 虚拟机已确认，两个 ARM64 程序通过文件校验，客户机内运行待验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
