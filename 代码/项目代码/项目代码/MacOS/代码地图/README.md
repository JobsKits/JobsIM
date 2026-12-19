# JobsIM MacOS 代码地图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、窗口与操作](#window)
- [二、服务连接](#client)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[使用与构建](../README.md) · [桌面会话测试](../../../../../测试/前端/MacOS/IMDesktopTests.swift)。工程编译 [Sources](../Sources/) 下的本端代码，测试入口独立存放。

## 一、<span id="window">窗口与操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 职责 |
| --- | --- |
| [应用](../Sources/Desktop/JobsIMDesktopApp.swift) · [偏好](../Sources/Desktop/Preferences.swift) · [外观](../Sources/Desktop/Appearance.swift) | 窗口、语言、主题、图标和玻璃材质降级 |
| [账号弹层](../Sources/Desktop/AccountSwitcher/AccountSwitcher.swift) · [多账号会话](../Sources/Desktop/DesktopAccounts/DesktopAccounts.swift) | 左上角头像、当前账号标记、添加其他账户、隐藏非当前条目及退出确认。按登录范围隔离进程内的工作区，切换前校验服务和本人身份，拒绝来源已变的结果 |
| [登录](../Sources/Desktop/SignIn.swift) · [连接配置](../Sources/Desktop/LoginConnection.swift) · [服务器](../Sources/Desktop/ServerProfile.swift) | 登录、注册、恢复码或管理员重置凭据找回，调试折叠区、常规版登录设置及实例信任检查 |
| [历史下拉](../Sources/Desktop/LoginSuggestions.swift) · [本机钥匙串](../Sources/JobsIMCore/IMClient/LoginHistory.swift) | 用户名筛选和高亮，按服务器、证书、实例与恢复轮次隔离已记住的密码 |
| [自动注入](../Scripts/EmbedDeployment.rb) · [调试连接](../Sources/Desktop/DebugDeployment.swift) | 构建时校验公开收据和 CA，打开调试登录页时匹配同一实例，登录前验证部署 ID |
| [纸飞机](../Sources/Desktop/FlightMark.swift) | SwiftUI 逐帧绘制品牌折面、曲线路径和渐隐尾迹，落位后改为静态图标 |
| [工作区](../Sources/Desktop/Workspace.swift) · [新建会话](../Sources/Desktop/NewConversation.swift) | 双栏、查找用户、好友申请和建群 |
| [联系人操作](../Sources/Desktop/ContactActions.swift) · [在线状态](../Sources/JobsIMCore/IMClient/IMClient+Presence.swift) | 联系人和私聊共用聊天设置，支持本机星标、拉黑、解除与删除确认。工作区活跃时续租并分批查询好友可见状态 |
| [会话状态](../Sources/Desktop/ChatSession.swift) · [错误提示](../Sources/Desktop/DesktopError.swift) | 刷新、权限变化、历史合并、内存草稿、原消息重试和退出 |
| [聊天](../Sources/Desktop/ConversationView.swift) · [气泡](../Sources/Desktop/MessageBubble.swift) · [附件](../Sources/Desktop/ReceivedFile.swift) | 消息查询、键盘发送、撤回、复制、选取和保存文件 |
| [设置](../Sources/Desktop/DesktopSettings.swift) · [提醒](../Sources/Desktop/DesktopReminders.swift) · [调试连接信息](../Sources/Desktop/ConnectionSettings.swift) | 桌面设置分栏、主题、语言、字号、系统提醒与正文可见性。仅调试包可核对当前实例信息 |
| [用户档案](../Sources/Desktop/ProfileSettings.swift) · [隐私](../Sources/Desktop/PrivacySettings.swift) · [举报](../Sources/Desktop/ReportSettings.swift) | 编辑个人资料和联系方式，按用户操作更新搜索与邀请偏好、共享城市、提交及查看本人举报 |
| [设备](../Sources/Desktop/DeviceSettings.swift) · [账号安全](../Sources/Desktop/SecuritySettings.swift) | 撤销其他设备、更改密码和验证设备所有者后生成恢复码 |
| [注销申请](../Sources/Desktop/DeletionSettings.swift) · [登录页核对及撤销](../Sources/Desktop/LoginDeletion.swift) · [注销接口](../Sources/JobsIMCore/IMClient/IMClient+Deletion.swift) | 首次申请需原会话确认，登录页可核验本机原请求并在有效期内申请撤销。密码、恢复码与短时证明仅存于内存 |
| [数据工具](../Sources/Desktop/DataSettings.swift) · [正式导出](../Sources/Desktop/PersonalExportSettings.swift) · [云草稿](../Sources/Desktop/CloudDraftButton.swift) | 区分本地 JSON 和服务端 ZIP，明确确认后才会写入或载入云草稿 |

## 二、<span id="client">服务连接</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[IMClient](../Sources/JobsIMCore/IMClient/IMClient.swift) 按账号隔离认证、刷新和退出。[传输层](../Sources/JobsIMCore/IMTransport/IMTransport.swift) 校验目标主机并限制证书作用域。

- [通讯录和会话](../Sources/JobsIMCore/IMClient/IMClient+Directory.swift) 按服务端成员身份更新缓存。
- [聊天历史](../Sources/JobsIMCore/IMClient/IMClient+History.swift) 区分事件游标与消息数量，补齐断线后的缺口。
- [发件与核对](../Sources/JobsIMCore/IMClient/IMClient+Messages.swift) 在同一发送意图内沿用消息标识，核验发送授权。
- [媒体](../Sources/JobsIMCore/IMClient/IMClient+Media.swift) 对照上传能力、文件大小和回执，下载仍需用户凭据。
- [设置接口](../Sources/JobsIMCore/IMClient/IMClient+Settings.swift)及[安全接口](../Sources/JobsIMCore/IMClient/IMClient+AccountSecurity.swift)复用当前会话和实例校验。
- [正式导出](../Sources/JobsIMCore/IMClient/IMClient+PersonalExport.swift)核对请求号、任务号与时效。[云草稿](../Sources/JobsIMCore/IMClient/IMClient+CloudDrafts.swift)按原版本提交，结果未知时先核对原意图。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>我是有底线的➤点我回到首页</b></a>
