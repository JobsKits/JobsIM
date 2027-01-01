# CLI 权威同步真实终端联调

![JobsIM](../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、执行条件与同步用例](#%E6%89%A7%E8%A1%8C%E6%9D%A1%E4%BB%B6%E4%B8%8E%E5%90%8C%E6%AD%A5%E7%94%A8%E4%BE%8B)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本测试在隔离账号之间核对命令行客户端的同步行为。

## 一、<span id="执行条件与同步用例">执行条件与同步用例</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

显式执行 `python3 sync-https.py --environment-file <固定57私密seed> --binary <候选CLI> --data-root <不存在的本轮私有目录> --report-dir <不存在的新中央报告目录>`。仅 Python 标准库，不安装依赖；检查 freshSyncRealm／persistentData、固定回环44443及57 binary摘要、严格CA／主机名，拒绝旧数据或旧报告目录。每个自身TTY限180秒、阶段30秒、4GiB磁盘门禁；失败只正常退出或停止本入口自己的进程组，不控制服务器／PG／NATS。

实际新建本轮两账号，通过真实PTY明确选择 process-only 会话，缺钥匙服务时不写明文凭据；不冒充OS安全库正向。密码不进argv／环境／普通SQLite或报告，不保存原终端缓冲。新 profile／DataRoot 绑定原实例CA；仅观察自己本地SQLite，不用SQL改服务端。

用例覆盖好友／群、双向消息、真实schema1快照／增量、缺媒体对象明确拒绝产生的未提交原意图、本人只读查单、另一新peer同clientMsgId实际成功不确认本人队列、真实recall/global、退出后新device／UUID与旧库清理，以及被移出群后合法普通本地历史与后续global。缺媒体拒绝不是未知提交。辅助peer同ID由另一个本轮本人控制family真实API产生；该family仅存在进程内并在finally logout。没有拦截CLI HTTP计数，不宣称实测零创建POST；不扩大503／响应丢失故障注入。

所有finally只退出本轮自己的TTY／撤控制family，保留私有数据作继续核查，不删除既有账号或SQL清群。报告只保存断言、公有ID、源码／binary摘要、脱敏状态；原payload／sendAdmission仅保留在原私有DataRoot，不复制进报告。失败轮保留，重跑使用新目录。完整I／生产恢复／跨系统与OS安全库仍需单独验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
