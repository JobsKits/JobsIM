# <span id="前言">Windows 部署隔离测试</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、执行与边界](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、执行与边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[测试源码](./生命周期.ps1/生命周期.ps1)从真实部署脚本的 AST 导入函数。入口参数和取消流程只在隔离环境调用 `Main`，用替身阻断真实部署。SID、ACL 和服务存活探针使用宿主夹具。原点、快照、逐对象清理、锁、中断恢复及备份判断使用生产函数。OpenSSL 加解密、证书 SAN 与匹配钥校验使用真实工具，PG 大小元数据、dump 和 list 使用模拟结果，不接触真实数据库。

```powershell
pwsh -NoLogo -NoProfile -File ./生命周期.ps1/生命周期.ps1 -ReportDirectory <外置结果目录>
```

夹具使用独立随机私有运行目录，不部署／停止／清理用户实例。原始失败与最终输入SHA分开保留，输出[中央证据](../../../.项目相关报告/测试/部署/20261118-成对部署反部署/WindowsOS/summary.json)。当前在Mac宿主PowerShell执行，负向原生退出码使用POSIX false，不是Windows原生测试入口。Windows SID、ACL、PE工具执行、双PG、SQL、Job／控制台／关窗、快捷入口双击、完整跨库恢复和公网／手机均未被host通过替代。

对象身份反例以实际宿主 inode／uid／链接数替代 Windows FILE_ID_INFO／SID：覆盖同字节文件替换、Application及state目录换壳、owner／链接数变化、真实硬链接及缺身份旧清单；Windows原生对象API只编译，未执行。最终确认覆盖空行、非空、空白字符与EOF，`-Yes` 不旁路。

[归零测试](./生命周期.ps1/README.md)在隔离的 `APPDATA` 中检查 CLI [**SQLite**](https://sqlite.org/) 目录和离线工具参数，模拟预检、备份、业务库清理及 CLI 清理失败。宿主用例验证失败断点和重试顺序，原生 [**Windows**](https://www.microsoft.com/windows/) 文件锁及数据库删除仍需目标机验证。

Tunnel 夹具用受控网络和子进程结果覆盖两项访问菜单、网络预检失败、穿透启动失败、公网页面未通过时阻止发布连接文件、重试成功与隧道晚退回落。PowerShell 宿主验证局域网文件在公网切换后仍采用实例 CA 与局域网 IP，公网描述采用系统信任和 BFF 的实际公网 origin。MacOS 宿主的 Windows 生命周期隔离套件 76 项通过，覆盖工作区迁移和跨期归属拒绝、运维模式参数校验、长路径首次签发证书、运行中 ngrok 单独确认和临时资料清理。

Quick Tunnel 夹具验证连接注册、DNS 与边缘网关恢复、证书校验失败及部署身份不匹配，以及完成公网验证前阻止发布的顺序。

<a id="🔚" href="#前言">返回前言</a>
