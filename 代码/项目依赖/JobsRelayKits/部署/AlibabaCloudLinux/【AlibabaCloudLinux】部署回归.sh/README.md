# JobsRelayKits · AlibabaCloudLinux 部署回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行命令与双节点回归](#%E8%BF%90%E8%A1%8C%E5%91%BD%E4%BB%A4%E4%B8%8E%E5%8F%8C%E8%8A%82%E7%82%B9%E5%9B%9E%E5%BD%92)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本脚本在独立测试机上检查部署、停机与双节点接管。

## 一、<span id="运行命令与双节点回归">运行命令与双节点回归</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在独立测试机从本目录执行。使用临时实例、回环端口 17386 和 17086，最多等待启动 900 秒，退出后释放测试进程。

```shell
bash "./【AlibabaCloudLinux】部署回归.sh"
```

先体检，再验证启动、转发、排空期间的只读状态、恢复后的完整探针、备份、重复停止、原配置重启并核对版本索引。支持[可信预构建制品](../../README.md#commands)或本机源码构建，按需下载锁定依赖。通过时仅清理本次临时实例，失败保留现场。不会启用线上服务。端口冲突请设置 `JR_TEST_PORT` 和 `JR_TEST_API_PORT` 后重试。失败目录包含临时测试密钥，请勿公开。

**双节点**　复用本轮已验程序，在私有临时目录并行运行 alpha 和 beta。依次验证甲排空、版本切换、备份和停止时，乙的进程、配置、版本和转发保持正常。另测非法名称和端口冲突。默认 `JR_TEST_NODE_A_BASE=26300`、`JR_TEST_NODE_B_BASE=26500`，可调整为两段不相交的[端口范围](../../README.md#nodes)。不会自动确认移除或恢复。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
