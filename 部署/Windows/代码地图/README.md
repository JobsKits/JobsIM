# <span id="前言">Windows 部署代码地图</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、文件与职责](#jobs-toc-heading-1)
- [二、函数与资源](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、文件与职责 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 位置 | 职责 |
| --- | --- |
| [部署快捷入口](../【Windows】双击部署（快捷入口）.cmd)／[反部署快捷入口](../【Windows】双击反部署（快捷入口）.cmd) | 唯一实施包发现、参数与退出码透传，不绕过策略 |
| [部署实现](../【Windows】部署.ps1/【Windows】部署.ps1)／[反部署实现](../【Windows】反部署.ps1/【Windows】反部署.ps1) | 相同自包含内核，仅默认动作不同 |
| [平台说明](../README.md) | 模式、数据库、工具、TLS、资源、备份和实际边界 |
| [唯一外置测试](../../../测试/部署/Windows/生命周期.ps1/生命周期.ps1) | 解析及host隔离函数，不启动用户实例 |

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、函数与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 入口 | 核心职责／持久资料 |
| --- | --- |
| `Main`／`Select-RunMode`／`Select-DatabaseRoute` | 介绍确认、fzf模式、实例命名空间、自动双PG／高级外部路线 |
| `Select-LocalAccess`／`Get-WifiPrivateIPv4` | 确认活动 Wi-Fi 私有 IPv4，默认局域网，另选临时域名后保留独立公网确认 |
| `Assert-DeploymentSources`／`Build-Web`／`Write-PublishedWebEntries`／`Write-AccessSummaryCards` | 按[组件清单](../../../代码/项目官网/component-sites.mjs)预检源码并核对两个子站的 15 项固定文件，验证 9 个 HTTPS 路径及脚本响应类型，在部署结果列出[组件官网](../README.md#component-sites) |
| `Start-DeploymentProgress`／`Update-DeploymentProgress`／`Complete-DeploymentProgress` | 记录本轮累计耗时，用支持的 PowerShell 控制台原位更新当前阶段的时钟与行尾旋转标记。`Write-DownloadProgress` 在同一行刷新下载数据。子命令输出及部署结果前收住活动进度，退出和日志沿用原路径 |
| `Find-Tools`／`Resolve-LatestTool` | [公共resolver](../../公共组件/依赖版本/README.md)、当前官方目标与实际健康／原生架构检查，机器版本缓存 |
| `Update-BackendModuleLocks`／`Assert-BackendModuleUpdateComplete` | 检查只读模块副本，部署者直接回车授权更新。公共 resolver 通过下载和回归后写入源码锁。发现未结束的发布记录时停止构建 |
| `Initialize-ManagedPg`／`Start-ManagedPg`／`Stop-ManagedPg` | 本实例物理双PG、非超级角色、随机秘密及精确PID／路径／SHA；SQL密码仅stdin |
| `Prepare-TLS`／`Prepare-ServerTLS` | 本机实例CA或明确服务器证书，严格SAN／用途／有效期／公私钥检查，原件只读 |
| `Resolve-BackendCertificate`／`Remove-SessionCertificate` | 原 CA 与服务端密钥签发本轮 Wi-Fi IP SAN 证书，退出后回收会话证书文件 |
| `Start-Nats`／`Stop-Nats` | `Secrets/nats.*`、`Application/JetStream`、认证就绪及精确停止 |
| `Start-BackendProcess`／`Start-QuickTunnel`／`Wait-InstanceSession` | 独立组／Job，严格校验源站 CA，取得公网 URL 后绑定 BFF 同源，监控进程存活与网页菜单 |
| `Get-DeploymentAdmin`／`Get-ProductionAdminSetup`／`Open-WebEntry` | 调试账号和密码写入私有部署日志，可信 HTTPS 入口可预填。生产管理员从本机运维命令领取首次设置入口及验证器绑定资料 |
| `Write-FinalDeploymentResults`／`Invoke-OtherDeploymentMenu`／`Send-MobileDeploymentFiles` | 一次性部署信息、首次回车打开浏览器及运行菜单。子菜单补发同一实例的公开连接资料 |
| `Open-InstanceCLI`／`Start-InstanceCliWindow` | 从[运行菜单](../README.md#cli-window)启动独立 `cmd.exe` 窗口，沿用本轮工具、地址和信任配置。通过 `--fzf` 复用本轮选定的 [**fzf**](https://formulae.brew.sh/formula/fzf)。编译与 `interactive` 中文菜单只在新窗口运行，原控制台保留结果和运行菜单 |
| [共用归零脚本](../../公共组件/数据库数据归零/reset.ps1) | `Reset-BusinessDatabases` 先调用 `Invoke-LocalCliReset check` 预检，业务库清理和消息队列隔离后调用 `Invoke-LocalCliReset apply` 清理本实例的 CLI [**SQLite**](https://sqlite.org/)。清理失败时[保留断点](../../README.md#database-reset) |
| `Wait-QuickTunnelRegistration`／`Wait-QuickPublicOrigin` | 等待连接注册，限时重试暂时性的公网探测失败，比对本轮部署身份 |
| `Publish-CurrentConnection`／`Write-AccessSummaryCards`／`Write-AccessQR` | 默认局域网、穿透回退或临时公网的实例及页面均通过健康校验后，支持颜色且尺寸足够的控制台在当前三个地址下逐条显示黑白二维码。终端码通过 Unicode 控制台输出，脱离 PowerShell 日志流。重新绑定清除已验地址，运行菜单重试成功时显示更新后的入口 |
| `Get-LanHandoffFile`／`Test-LanHandoffDownloads`／`Request-NgrokCaShare` | 公网切换时保留同网连接描述和下载路径。运行菜单独立确认后，向当前局域网服务提交仅分享公开 CA 的请求 |
| `Write-PhoneSetup`／`Test-AccessQR`／`New-AccessQR`／`Expire-AccessQR` | 局域网 HTTPS 根地址、当前用户信任公开 CA 的路径、指纹及纯文本日志。可达地址生成[离线二维码](../../公共组件/地址二维码/README.md)，回环范围跳过，二维码退出失效 |
| `Initialize-Origin`／`Seal-Origin`／`Get-ResourceSnapshot` | 部署前原点、逐文件SHA＋Windows FileId／owner SID／链接数、项目／状态路径及保留资源 |
| `Confirm-Undeploy`／`Undeploy-Instance` | 默认取消、空行复核、共用归零、保留数据库后按原点撤回运行资源、外部审计 |
| `Remove-VerifiedSnapshot`／`Get-RetainedRecoveryRows` | 全剩余树CAS、逐对象删除／中断记录、独立journal与恢复凭据保留 |
| `Backup-Instance` | 八域dump＋冷态文件／NATS、CMS加密解密SHA验真，外置备份与恢复钥 |

<a id="🔚" href="#前言">返回前言</a>
