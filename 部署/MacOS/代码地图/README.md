# <span id="前言">JobsIM MacOS 部署代码地图</span>

![JobsIM](../../../代码/项目代码/项目代码/Web/Public/Logo.svg)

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
| [部署快捷入口](../【MacOS】双击部署（快捷入口）.command) | 从自身位置转交Deployment，保留参数和退出码 |
| [反部署快捷入口](../【MacOS】双击反部署（快捷入口）.command) | 从自身位置转交Undeployment，默认undeploy |
| [部署实现](../Deployment/【MacOS】部署JobsIM.command/【MacOS】部署JobsIM.command) | `initialize`、`parse_arguments`、`dispatch_action`确定真实路径、模式及只读边界；`select_im_mode`、`prepare_im_tools`处理键盘选择与官方目标/能力核验 |
| [反部署实现](../Undeployment/【MacOS】反部署JobsIM.command/【MacOS】反部署JobsIM.command) | 独立内嵌相同生命周期，`undeploy_instance` 编排范围确认、共用归零和原点登记的运行资源撤回 |

`origin_begin`、`origin_record`、`origin_load`、`origin_verify_tree` 记录并验证新建和复用资源。`origin_upgrade` 持实例锁接续可验证的旧收据。设备编号变化时同时核对部署 ID 和已登记的顶层资源。`resource_protected` 及 Application 最小身份保护保留独立恢复事实和匹配钥。`undeploy_snapshot`、`undeploy_verify_plan`、`undeploy_delete_plan` 按冷态快照逐项核对卷 UUID、inode、SHA 和目录全集。旧快照继续按原设备编号校验，`remove_instance_reference` 只处理当前实例匹配引用。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、服务、信任与退出 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`prepare_clusters/prepare_databases/prepare_tls/start_nats/launch_im_backend`保留真实双PG、按域库、独立journal、NATS及TLS。`process_live/process_matches/nats_process_matches/check_cluster`区分实际活跃进程、已退出僵尸态及未知身份；`backup_instance`逐步传递错误并核解密目录，`require_host_space`按真实字节保留4GiB，不把估算当最低机器验证。

`select_im_mode` 区分同 Wi-Fi 局域网调试与公信 HTTPS 上线。`write_frontend_build_receipt` 在严格 HTTPS 健康后发布明确带端口的用户地址和当前实例公开收据。`start_im_tunnel` 在显式确认后核验网络、实例 CA 和实际 Quick 入口。`attempt_public_access` 与 `recover_private_after_tunnel` 处理业务入口切换、失效及回到已验真的局域网。`prepare_server_tls` 与 `local_api_json` 核对正式 SAN、私钥和真实主机名。`prepare_im_qr` 生成离线访问页，`monitor_im_session` 与 `start_im_browser_menu` 监测服务。`start_session_guardian` 与 `cleanup` 按本轮归属关闭当前进程。

`run_deploy_stage` 在版本解析器、依赖检查以及后端、Web 和二维码工具的构建中记录阶段起止和实际退出码。`render_deploy_stage` 在支持的终端同一行刷新耗时，并在正常输出之间重绘。本轮 `deploy.log` 保留纯文本起止。

同一 Wi-Fi 模式经 `wifi_lan_ip` 获取本机 Wi-Fi 私有 IPv4，`prepare_lan_tls` 核对 SAN 或签发会话证书。`launch_im_backend` 和 `local_api_json` 使用同一地址完成绑定和严格 HTTPS 验证。`log_phone_setup` 把真实地址、公开 CA 证书及指纹写入终端和本轮日志，`write_connection` 同时给出 MacOS 浏览器的登录钥匙串信任入口。`prepare_im_qr` 和 `start_im_browser_menu` 使用同一次访问配置。

实现边界见[平台说明](../README.md)，实际证据与未验项见[测试入口](../../../测试/部署/MacOS/README.md)。

<a id="🔚" href="#前言">回到首页</a>
