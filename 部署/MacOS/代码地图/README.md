# <span id="前言">JobsIM MacOS 部署代码地图</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、入口与主要方法](#jobs-toc-heading-1)
- [二、服务、信任与退出](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、入口与主要方法 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 入口 | 定位与职责 |
| --- | --- |
| [部署快捷入口](../【MacOS】双击部署（快捷入口）.command) | 从自身位置转交部署脚本，保留参数和退出码 |
| [反部署快捷入口](../【MacOS】双击反部署（快捷入口）.command) | 从自身位置转交反部署脚本，默认undeploy |
| [终端配色](../README.md#terminal-colors) | 无参数快捷入口仅给本轮设置默认彩色模式。两份实施脚本中的 `jobsim_display_color` 统一判断输出通道、宿主和配色开关。`jobs_intro_text` 和 `jobs_prompt_print` 分别用于自述和输入提示。`log_message` 通过 `jobsim_display_text` 处理网址与退出码，保留日志原文 |
| [部署实现](../【MacOS】部署.command/【MacOS】部署.command) | `initialize`、`parse_arguments`、`dispatch_action`确定真实路径、模式及只读边界；`select_im_mode`、`prepare_im_tools`处理键盘选择与官方目标/能力核验 |
| [工具缓存](../../公共组件/依赖版本/tool-cache-macos.sh) | `find_nats`、`select_native_node` 和 `read_cached_native_tool` 查找可复用工具。`install_cached_tool` 在安装锁内复查，优先使用匹配官方摘要的安装包。 |
| [反部署实现](../【MacOS】反部署.command/【MacOS】反部署.command) | 独立内嵌相同生命周期，`undeploy_instance` 编排范围确认、共用归零和原点登记的运行资源撤回 |
| [共用归零脚本](../../公共组件/数据库数据归零/reset.sh) | `jobsim_reset_apply` 先调用 `jobsim_reset_cli check` 预检，业务库清理和消息队列隔离后调用 `jobsim_reset_cli apply` 清理本实例的 CLI [**SQLite**](https://sqlite.org/)。清理失败时[保留断点](../../README.md#database-reset) |

`origin_begin`、`origin_record`、`origin_load`、`origin_verify_tree` 记录并验证新建和复用资源。`origin_upgrade` 持实例锁接续可验证的旧收据。设备编号变化时同时核对部署 ID 和已登记的顶层资源。`resource_protected` 及 Application 最小身份保护保留独立恢复事实和匹配钥。`undeploy_snapshot`、`undeploy_verify_plan`、`undeploy_delete_plan` 按冷态快照逐项核对卷 UUID、inode、SHA 和目录全集。旧快照继续按原设备编号校验，`remove_instance_reference` 只处理当前实例匹配引用。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、服务、信任与退出 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`prepare_clusters/prepare_databases/prepare_tls/start_nats/launch_im_backend`保留真实双PG、按域库、独立journal、NATS及TLS。`process_live/process_matches/nats_process_matches/check_cluster`区分实际活跃进程、已退出僵尸态及未知身份；`backup_instance`逐步传递错误并核解密目录，`require_host_space`按真实字节保留4GiB，不把估算当最低机器验证。

`require_web_source` 在启动前核对三站源码与 Web 依赖，`build_web` 检查两个子站的发布文件。`show_im_web_entries` 探测五个页面和四个脚本后，`prepare_im_qr` 在原有三个入口下方列出[组件官网](../../../代码/项目官网/README.md#self-hosted-sites)地址。

`select_im_mode` 区分同 Wi-Fi 局域网调试与公信 HTTPS 上线。`write_frontend_build_receipt` 在严格 HTTPS 健康后发布明确带端口的用户地址和当前实例公开收据。`start_im_tunnel` 取得域名后等待 cloudflared 注册连接，再由 `verify_public_origin` 限时探测公网 API 并比对本轮部署身份。公网探测共用 60 秒时限，`render_deploy_stage` 逐秒刷新，探测结束后输出总用时。`attempt_public_access` 与 `recover_private_after_tunnel` 处理业务入口切换和局域网恢复。等待超时由 `select_im_tunnel_timeout` 按进程状态提供继续等待、重建或回退。`prepare_server_tls` 与 `local_api_json` 核对正式 SAN、私钥和真实主机名。`print_im_deployment_summary` 在主日志集中输出部署资料，`prepare_im_qr` 生成带用途标记的离线访问页。首次回车打开官网和后台，`monitor_im_session` 与 `start_im_browser_menu` 管理运行菜单，`run_im_other_menu` 负责诊断和移动端补送。`start_session_guardian` 与 `cleanup` 按本轮归属关闭当前进程。

`prepare_im_qr` 在本轮 HTTPS 入口验真之后生成本地 HTML、SVG 和 PNG，并输出本轮的三张入口卡。`render_im_entry_qr` 在每条已验证的当前调试网址下（默认局域网、穿透回退或临时公网）从交互输入的终端描述符读取尺寸，按实际空间绘制整方格或紧凑码。较矮而够宽时输出整方格到滚动区，无法绘制时给出原因。运行菜单的 `open_im_qr_page` 仅在当前页面及图片齐全时打开，`expire_im_qr` 保留原页失效说明并清除对应图片。默认从 `AccessQR/index.html` 开始，地址切换使用新的本轮子目录。[浏览器扫码页](../README.md)

[CLI 菜单](../README.md#cli-window)调用 `open_im_cli`，通过本轮一次性 `.command` 打开新终端。`run_im_cli_window` 在新窗口内按需编译，以 `interactive` 启动中文菜单。沿用当前地址与信任配置，通过 `--fzf` 复用本轮选定的 [**fzf**](https://formulae.brew.sh/formula/fzf)。原窗口继续由 `monitor_im_session` 监视服务。

`run_deploy_stage` 在版本解析器、依赖检查以及后端、Web 和二维码工具的构建中记录阶段起止和实际退出码。`render_deploy_stage` 在同一行刷新计时、ZIP 数量或 Tunnel 等待时长，行尾持续旋转，正常输出后重绘。本轮 `deploy.log` 保留纯文本起止。`offer_backend_dependency_update` 接收空行确认或非空输入跳过，`stage_module_updates` 校验确定版本并在私有模块副本运行回归。更新阶段的 `render_go_module_progress` 读取 Go 缓存的归档状态和临时归档实际字节数，`build_backend` 使用通过验证的候选。

`log_deployment_value` 统一记录网关、同网下载、证书联调码及已验真的网页入口。优先结果汇入同字号结果表，由 `refresh_deployment_results` 在备用屏分组对齐，按当前窗口尺寸重排长值。退出后回到普通行，主终端及日志可复制完整值。

同一 Wi-Fi 模式经 `wifi_lan_ip` 获取本机 Wi-Fi 私有 IPv4，`prepare_lan_tls` 核对 SAN 或签发会话证书。`launch_im_backend` 和 `local_api_json` 使用同一地址完成绑定和严格 HTTPS 验证。`write_lan_connection_file` 提交同网真机交付文件，`write_connection` 更新实际网页入口的公开描述，`log_phone_setup` 打印两份资料的真实路径及公开 CA 指纹。`handoff_lan_files_to_iphone` 和 `sync_running_iphone` 使用同网地址，Tunnel 探测成功后仍可补送。`send_iphone_debug_configuration` 使用配对开发通道写入并读回 App 私有联调文件，尝试唤起 App 并在限时内核对生效确认。`request_ngrok_ca_share` 在局域网运行菜单单独取得确认，再把一次性分享请求提交给本轮后端。`prepare_im_qr` 和 `start_im_browser_menu` 使用当前已经通过验证的访问地址。`open_im_web_entry` 在系统信任检查失败时仍打开普通 HTTPS 地址，由默认浏览器验证证书。

实现边界见[平台说明](../README.md)，实际证据与未验项见[测试入口](../../../测试/部署/MacOS/README.md)。

<a id="🔚" href="#前言">回到首页</a>
