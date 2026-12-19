# <span id="前言">AlibabaCloudLinux 部署代码地图</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、文件定位](#jobs-toc-heading-1)
- [二、函数关系](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、文件定位 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 文件 | 职责 |
| --- | --- |
| [部署脚本](../【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh) | 同 Wi-Fi 本地调试与正式上线、工具核验、双 PG 与 NATS、TLS、健康后实际地址与公开前端构建收据、二维码和前台生命周期 |
| [反部署脚本](../【AlibabaCloudLinux】反部署.sh/【AlibabaCloudLinux】反部署.sh) | 独立内嵌同源函数，原点清单、私有锁、冷备份验真、默认journal保护及逐对象撤回 |
| [平台说明](../README.md) | 配置、路径、身份、能力与未验证边界 |
| [官方版本](../../公共组件/依赖版本/README.md) | 仅版本／摘要解析与只读业务库报告，不接管生命周期 |
| [离线二维码](../../公共组件/地址二维码/README.md) | 只在本机生成实际入口的HTML／SVG／PNG |
| `check_deployment_sources`／`build_web`／`show_im_web_entries`／`print_summary_web_entries` | 按[组件清单](../../../代码/项目官网/component-sites.mjs)预检源码并核对两个子站的 15 项固定文件，验证 9 个 HTTPS 路径及脚本响应类型，在部署结果列出[组件官网](../README.md#component-sites) |

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、函数关系 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`main → parse_arguments → dispatch_action`；部署经 `configure_deployment → prepare_current_tools → prepare_clusters / prepare_databases / prepare_tls → start_backend_for_url → write_frontend_build_receipt / write_connection → build_web → attempt_quick_access（可选）→ monitor_instance`。

`run_deploy_stage` 在工具解析、依赖检查与 Go／Web 等构建中记录阶段起止。支持原地刷新的终端由 `render_deploy_stage` 串行显示业务输出和计时，用同一行刷新归档进度与行尾旋转标记。`finish_deploy_stage` 回收该阶段的渲染进程及临时输出通道，保留实际退出码。

`start_quick_tunnel` 取得临时域名并等待连接注册，`verify_public_origin` 限时重试暂时性的公网探测失败并核对本轮部署身份。

`write_connection` 在严格局域网 HTTPS 就绪后交付连接资料。私网下载继续使用本轮 `phone-connection.json`，Tunnel 验真后另向标准运行回执写入公信入口。`request_ngrok_ca_share` 由运行菜单独立确认后写本轮请求。切换或退出公网由 `recover_local_access` 与进程监督收尾。

`monitor_instance` 收到 [CLI 菜单](../README.md#cli-window)请求后调用 `open_deployed_cli`。它请求桌面打开独立终端，或提示在另一终端执行本轮一次性命令。`run_deployed_cli_window` 在新终端按需编译，以 `interactive` 启动中文菜单。沿用本轮地址和信任配置，通过 `--fzf` 复用已选定的 [**fzf**](https://formulae.brew.sh/formula/fzf)。

[共用归零脚本](../../公共组件/数据库数据归零/reset.sh)中的 `jobsim_reset_apply` 先调用 `jobsim_reset_cli check` 预检，业务库清理和消息队列隔离后调用 `jobsim_reset_cli apply` 清理本实例的 CLI [**SQLite**](https://sqlite.org/)。清理失败时[保留断点](../../README.md#database-reset)。

反部署经 `undeploy_select → undeploy_confirm → jobsim_reset_maybe → undeploy_snapshot → undeploy_delete_plan`。新计划只撤回已登记运行资源，保护 MainDatabase、Application、独立 journal 与匹配秘密。旧备份断点沿原校验续跑。`cleanup` 负责本次进程和锁的退出。各发行版与双入口仅平台常量和默认动作不同，交付脚本本身无生成器依赖。
<a id="🔚" href="#前言">返回前言</a>
