# JobsIM · iOS 原生客户端

![Platform iOS](https://img.shields.io/badge/platform-iOS-2563eb)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行](#native-run)
  - [消息顺序、追平与本机待发](#message-recovery)
  - [系统来电与前台回退](#system-calls)
- [二、当前操作](#native-actions)
- [三、项目配置支持](#native-project-support)
- [四、验证边界](#native-validation)
- [五、Access／Refresh接入与恢复边界](#native-auth-refresh)
- [六、权威快照与增量（验证检查点）](#native-authoritative-sync)
- [七、本人状态与旧云草稿入口（云草稿已停用）](#personal-state-ui)
- [八、正式本人数据导出（源码检查点）](#personal-data-export)
- [九、当前源码回归与主题可读性](#current-regression)
- [十、普通聊天迁移](#personal-migration)
- [十一、逐物理库收讫](#receipt-durability)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：142（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<span id="component-sites"></span>**[组件官网目录](./JobsByPods/README.md)**　1 个本地组件及 34 个共享路径组件可按名称查看环境要求、接入示例、架构图、关键流程和百分制评分。

<u>[**Swift**](https://www.swift.org/)</u>／UIKit 独立工程。联系人、消息与当前账户个人中心构成三Tab，正式账户和明确进入的演示空间隔离；当前实现切片不代表基础全部需求通过。产品需求在仓库的 `.需求/`，本目录记录真实运行方式。

<span id="sealed-chat">**一对一与群聊默认强制端到端加密**</span>　仅用 HTTPS／WSS 时，服务器在连接终点能读取收到的正文。现在[发送设备](./JobsIM/Services/IMSealedChat/IMSealedChat.swift)先加密正文和附件，再把密文交给受保护的连接。每条消息使用独立的内容密钥，只为当前成员的已激活设备封装。接收端核对发送设备签名、会话和消息 ID 后解密。服务器仍可见会话成员、发送时间和消息大小等信息。

- 私钥按实例和账号保存在本机[钥匙串](https://developer.apple.com/documentation/security/keychain-services)，不上传。首台设备登记后可用。新设备需要已激活的设备在「设备」页核对完整指纹并批准。首次通信按收到的设备列表建立信任，设备变化时请通过另一条可信渠道核对指纹。发现陌生设备时同时撤销其登录和加密设备资格。
- 成员缺少可用密钥或设备变动待核对时暂停发送。文字最多 16 KiB，单附件最多 256 KiB。重试复用原密文和原 ID，禁止改用明文。旧版云草稿、原地编辑和聊天文件直传已停用。
- 云端保存新消息密文，已列入收件名单的设备可以同步解密。新设备批准后可接收后续消息，不能自动解开此前历史。[全文搜索](./JobsIM/Services/IMSealedProjection/IMSealedProjection.swift)在本机匹配当前账号已同步且有权查看的消息，不上传搜索词。升级前的普通记录不会自动加密。设备被控制、私钥泄漏、对方另存或转发的副本仍有风险，当前版本没有前向保密。
- [自动已读](./JobsIM/Services/IMSession/IMSession.swift)只提交实际看到的对方消息。首次提交直接写入，结果未知的旧操作先按原请求号查询。同步进度变化时，[完成前复核](./JobsIM/Services/IMPersonalStateService/IMPersonalStateService.swift)会检查实例、身份、权限、会话成员资格和消息范围。收到确认前保留原请求。向对方分享已读仍由独立的开关控制。[联调与证据要求](../../../../.测试/前端/iOS/README.md#encrypted-phone-flow)。

正式聊天的图片、语音、视频等小文件按加密附件处理，点按后可分享文件数据。超限请缩小后重新选择。旧转发引用、视频分块上传和旧格式迁移创建已停用。头像、好友验证资料和主动提交的举报证据仍由各自的服务处理，通话媒体另行核验。后文中旧上传、迁移和云草稿的测试记录仅说明当时版本。

## <span id="native-run">一、运行</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

<span id="ios-duo-layout">**[iPhone Duo 折展](../../../../.需求/IM需求明细表.md/IM需求明细表.md#ios-duo-layout)**</span>　侧栏不再挤高导航。各机型的文字气泡随可用空间自然排版，短句尽量单行，发送时间和回执在正文下方同行显示。折展与普通手机的验证范围见[资产盘点](../../../../.项目相关报告/资产盘点/README.md#ios-duo-layout)。

消息列表和聊天页采用 Jobs 自有 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) Demo 的布局。正式账号渲染真实会话、消息和用户资料，头像支持经服务端授权的静态图片与 GIF，减少动态效果时显示首帧。构建及交互验证见[消息 UI 与头像资产盘点](../../../../.项目相关报告/资产盘点/README.md#ios-oc-jobsim-layout)。

聊天时间线为空时显示共用占位按钮，可点按重新加载，也可继续使用输入栏。时间线出现消息时自动隐藏占位。[移动端聊天资产盘点](../../../../.项目相关报告/资产盘点/README.md#mobile-profile-chat-polish-assets-20261129)

**独立数据库验证**　主应用在[依赖清单](./Podfile.deps)中通过 [**CocoaPods**](https://cocoapods.org/) 引入 [JobsMobileDB](./JobsByPods/JobsMobileDB@Pods/README.md)。组件随工程放在 `JobsByPods/JobsMobileDB@Pods`。安装后打开 [JobsIM 工作区](./JobsIM.xcworkspace)，用 `import JobsMobileDBKit` 访问连接。调试构建的[隔离探针](./JobsIM/Services/IMMobileDBProbe/IMMobileDBProbe.swift)仅由[测试](../../../../.测试/前端/iOS/IMMobileDBProbeTests.swift)触发。每次新建随机临时目录，写一条模拟消息，关库重开后用同一操作编号重试并核对只剩一条，退出即清理。聊天、账号及待发队列继续使用现有存储。2026-12-15 已在 [**iOS**](https://developer.apple.com/ios/) 27.2 模拟器通过。

```sh
ruby Scripts/Build.rb --test "$SIMULATOR_ID" --only=JobsIMTests/IMMobileDBProbeTests
```

需要 [**Xcode**](https://developer.apple.com/xcode) 27.1 或更高版本（Duo 侧栏需要 iOS 27.1 SDK，模拟器实测 27.3）、iOS 16+ 部署目标、Ruby／CocoaPods，以及同级 `JobsBaseConfig/JobsBaseConfig@JobsSwiftBaseConfigDemo` 中的 `JobsModules`，旧模板兼容 `JobsByPods`。模板无需预装第三方库。模板位置可通过 `JOBS_SWIFT_TEMPLATE` 显式指定；运行产物不依赖开发机绝对路径。

个人中心的「切换账号」直接接续通过验证的已登录账号。账号行从右往左拖到阈值弹出带该账号头像的删除确认，只移除本机切换列表条目。凭据失效时留在个人中心提示，可主动选「登录其他账号」。

个人中心头像历史使用 <u>[**Swift**](https://www.swift.org/)</u> 模板中的 `JobsModules/JobsAvatarHistory@Pods`，模板工作树需要包含该 Pod。历史头像由已连接的 JobsIM 服务验权并提供，个人中心在进入或展开时重新读取。

冷启动使用 <u>[**Swift**](https://www.swift.org/)</u> 模板中的 `JobsSwiftSplash`，右上角倒计时按钮隐藏，两秒后自动结束。[包内朝阳山景](./JobsIM/Resource/Assets.xcassets/LaunchSunrise.imageset/Sunrise.jpg)取自 Unsplash 的 [Sunrise/Sunset 作品集](https://unsplash.com/collections/9032056/sunrise%2Fsunset)，[原始分发图](https://images.unsplash.com/photo-1689188961432-61a715e59b23)按 [Unsplash 许可](https://unsplash.com/license)随包提供。后台上传图经过完整校验并缓存后用于下一次冷启动。后台无配置时回到包内图。远程图按当前实例与信任隔离。

iOS Debug 的「设置 → 调试 → 数据归零」通过私有 HTTPS 实例的所有者授权清理服务端数据、该实例在本机的登录后数据，随后退回登录页。[启用与确认方式](../../../../部署/README.md#app-debug-data-reset)

[登录和注册](./JobsIM/UI/IMAuthVC/README.md)使用实例下发的开关。普通用户注册、登录、找回和修改密码在调试实例至少 4 个字符，线上或规则未知时至少 15 个。管理员改密仍至少 15 个字符。开启注册图形码后，在「密码二次确认」下方输入验证码。点击图片可立即换题，到期自动刷新，不弹过期提示。注册完成后可选绑定邮箱或手机，也可日后到「个人中心 → 我的档案 → 联系方式」办理。[区号按钮](./JobsIM/UI/IMAuthVC/IMDialingControl.swift)默认跟随系统地区，支持按国家或地区名和区号筛选，也可直接粘贴完整国际号码。模拟短信仅保存号码，不能作为找回凭证。找回密码缺少可用的已验证联系方式时，直接在应用内打开当前实例的客服会话。

开屏退出后，可信服务器验证成功便停在登录、注册和找回密码页。未配置或连接失败时才自动打开登录设置，返回仍显示认证页。联系人图文标题默认居中。列表搜索条移出后，放大镜显示在添加按钮旁，完整标题向左避让。列表搜索条重新可见时，放大镜消失，标题回到居中。联系人和消息的搜索进入各自二级页，使用 <u>[**Swift**](https://www.swift.org/)</u> 模板中的 `JobsModules/JobsSwiftSearcher@Pods` 提供账户范围内的模糊匹配、高亮和会话定位。消息连接失败时可点标题下的提示重试。

好友申请的发送按钮在上传附件时显示环形上升箭头，确认发送成功后显示绿勾 Tips。接收申请和下拉头像轮播优先加载视频首帧，原件异步下载。好友申请的旧视频在没有独立首帧时走低优先级下载，照片和动图的缩略图独立加载。[资产盘点](../../../../.项目相关报告/资产盘点/README.md#ios-startup-contact-video-feedback)

好友私聊点「＋」，可选相邻的「视频通话」和「语音通话」。接听方在前台的联系人、消息列表和聊天页均可收到邀请。通话从底部全屏弹出，挂断后返回原页面。首次语音只请求系统麦克风权限，首次视频另需摄像头权限。已授权的可信通话页面不再逐次询问，拒绝后可到系统设置调整。通话页面沿用当前实例的 HTTPS 证书验证。[通话、在线与背景验证](../../../../.项目相关报告/资产盘点/README.md#ios-foreground-calls-20261217)

视频小窗可以拖动，轻点与大画面交换，再点恢复。左上角不显示「取消」。加载超过两秒仍未出现通话控件时，底部提供「关闭」。

已接通的语音可以切到其他 App，返回后继续操作。视频和普通页面内尚未接通的邀请在进入后台时结束。系统来电由下述接听流程管理。强制关闭、系统终止、撤权、长时间断网、服务端超时仍会导致通话结束。[后台语音与音频验证](../../../../.项目相关报告/资产盘点/README.md#ios-voice-background-20261217)

### <span id="message-recovery">消息顺序、追平与本机待发</span>

[存储层](./JobsByPods/JobsIMStorage/Core/IMLocalStore/IMLocalStore.swift)升级时每批重建 128 条排序键，保留原始正文。会话以创建代际、创建序号、消息 ID 排序。缺少创建顺序的旧消息排在前面，本机待发和冻结项排在后面。显示时间、编辑版本和同步位置均不充当创建序号。

[同步驱动](./JobsIM/Services/IMAuthoritativeSync/IMAuthoritativeSync.swift)在快照校验与首个增量页同事务安装后继续补页。每次提交保存游标和是否还有余页。每 8 页或 2 秒让出 50 毫秒。连接建立只触发拉取，页面显示「正在同步消息」时先保留本地输入。权限变化时收紧投影。已提交的连续页可从本机恢复。

[会话服务](./JobsIM/Services/IMSession/IMSession.swift)在入队前核对收件设备并生成密文，发送后仅清除同一版草稿。每个发送空间最多 1,000 笔、共 16 MiB 原单。图片、文件和语音从[本机原件](./JobsIM/Services/IMSession/IMDurableAttachment.swift)生成加密附件，与消息一起入队。旧明文和分块上传记录留在本机，不能自动补传。

[聊天列表](./JobsIM/UI/IMChatVC/IMChatVC.swift)初次读取最近 120 行。阅读中保留锚点，向上翻页扩大窗口，回底收回。仅在前缀不变且展示条件一致时增量插行。启动参数 `--im-full-history` 恢复全量历史，`--im-full-reload` 关闭增量插行，两项独立且默认均不传。两者都不删除持久历史。预览[按权限与版本合并](./JobsIM/Services/IMMediaLoader/IMMediaLoader.swift)，至多 3 个并发，最后一个预览离屏时取消。原件下载和播放分开处理。见[验证步骤](../../../../.测试/前端/iOS/README.md#message-recovery-tests)。

### <span id="system-calls">系统来电与前台回退</span>

[JobsCallKit](./Podfile.deps) 统一管理 [**CallKit**](https://developer.apple.com/documentation/callkit) 的上报、接听、拒接、结束、静音、音频回调和 [**PushKit**](https://developer.apple.com/documentation/pushkit) 的 VoIP 注册。真机启动时由 [AppDelegate](./JobsIM/App/AppDelegate/AppDelegate.swift) 挂接[来电协调器](./JobsIM/Services/IMSystemCalls/IMSystemCalls.swift)。前台轮询与 VoIP 来电共用一个通话 ID。模拟器沿用应用内接听。主动拨号仍从私聊进入 WebRTC。

1. 当前 Personal Team 在 Debug 和 Release 下都可直接用自动签名。主应用按 `DEVELOPMENT_TEAM` 解析 `JOBS_APNS_ENABLED`，当前团队和模拟器默认关闭，跳过[推送权限文件](./Dependencies/JobsIM.entitlements)和 PushKit 令牌注册。前台来电、本地通知、聊天与音频[后台模式](./JobsIM/Resource/Info.plist)保留。其他团队默认开启。换用另一个个人团队时，在 JobsIM 的 Build Settings 将 `JOBS_APNS_ENABLED` 设为 `NO`。原团队开通推送后可改为 `YES`，使用带 Push Notifications 权限的 App ID 和描述文件。核对签名中的 [`aps-environment`](https://developer.apple.com/documentation/bundleresources/entitlements/aps-environment) 与 `JOBS_APNS_ENVIRONMENT` 一致，Debug 默认 development，Release 默认 production。
2. [服务端](../../../服务端代码/Go/README.md#ios-voip)默认关闭远程唤醒。按[部署说明](../../../../部署/README.md#voip-configuration)区分进程权限。显式配置 `JOBS_IM_APNS_VOIP_ENVIRONMENT`（sandbox 或 production）、`JOBS_IM_APNS_VOIP_BUNDLE_ID`（不带 .voip）、`JOBS_IM_APNS_VOIP_CERT_FILE` 和 `JOBS_IM_APNS_VOIP_KEY_FILE`。证书和私钥仅部署在后端。登录后核对实例就绪、环境和包名再登记。换号、退出及令牌失效会撤销旧绑定。未启用时前台仍查邀请。
3. 按[系统时限](https://developer.apple.com/documentation/pushkit/responding-to-voip-notifications-from-pushkit)处理来电，锁屏显示 JobsIM。接听时向原实例复查被叫、邀请状态及模式。只有匹配本次 ID 的[通话页](./JobsIM/UI/IMChatVC/IMVideoCallVC.swift)可沿用这次接听。系统激活音频后，后台语音仍须已有麦克风权限。重复、过期、对端取消或异机接听需结束本机流程。普通消息不使用本通道。

[验收范围](../../../../.测试/前端/iOS/README.md#system-call-tests)包括锁屏、冷启动、已强退、勿扰、并发来电、双向媒体和换号隔离。真实推送投递和锁屏接通待签名设备验证。官网只做本地交互演示。

在 iOS 模拟器里，首次拨号或接听时请在 Mac 上允许「JobsIM 通话」（JobsIMCapture）使用麦克风，视频还需允许摄像头。拒绝后可在「系统设置 → 隐私与安全性」中重新授权。语音使用 Mac 麦克风，视频优先内置摄像头，排除连续互通的 iPhone。无设备、无权限或中断时停止通话，不切换到测试音画。静音和关闭画面会停止向对方发送对应内容，设备在挂断时释放。

手动构建带部署收据的模拟器版本时，[模拟器构建脚本](./Scripts/SimulatorCapture/Build.rb)准备并打开 Mac 助手。助手退出时可从本目录执行 `ruby Scripts/SimulatorCapture/Build.rb`。助手待命不采集，媒体只在内存中处理。详见[模拟器通话验证](../../../../.项目相关报告/资产盘点/README.md#ios-mac-capture-20261217)。

录制的语音气泡发送后即可显示总时长。可见的旧语音会优先使用本地缓存，需要时再读取获权音频。聊天输入栏保留表情，有有效文字时使用「发送」替代加号。工具面板进入聊天时完成布局，展开或收起时，消息列表与输入栏同步调整。无提示时消息列表紧接导航栏底边。群内通过输入 `@` 选择提及对象。确认发送位置后立即显示气泡，网络失败可从气泡右下角重发同一原单。个人中心下拉到头像轮播高度后停住，向上滑动恢复资料页。[聊天交互](./JobsIM/UI/IMChatVC/README.md#chat-components)

在聊天工具面板确认分享位置后，地图链接按当前会话权限发送。相册视频选中后先显示首帧，圆形进度可暂停和继续，未完成且已中断时保留首帧和感叹号。[聊天媒体与验证](../../../../.项目相关报告/资产盘点/README.md#ios-contact-inbox-and-chat-media-20261212)

添加朋友搜索排除本人，验证留言和附件均为选填。点击留言框外可收起软键盘。附件可拖动换位，发送和预览沿用调整后的顺序。「新的朋友」与底部联系人角标按待处理的不同发起人计数，每条申请仍可独立展开、接受或拒绝。待办归零后入口图标淡化，右上角仍可打开近期已接受记录。星标在本人上方展开或收起，群聊按实际群数量显示。「我的档案」分区加编辑、名片及电话图标。[联系人资产盘点](../../../../.项目相关报告/资产盘点/README.md#ios-contact-inbox-and-chat-media-20261212)

消息首页通过 [JXSegmentedView 1.4.1](https://github.com/pujiaxin33/JXSegmentedView/tree/1.4.1) 显示「全部、未读、群组」。上下文菜单、名片和聊天室多选方式见[当前需求](../../../../.需求/IM需求明细表.md/IM需求明细表.md#ios-avatar-chat-sharing-20261128)。

在本目录运行：

```sh
ruby Scripts/PrepareDependencies.rb
ruby Scripts/Build.rb <模拟器UUID>
```

<span id="relocate-pods">**迁移工作区后**</span>　移动或重命名分期目录、改变模板位置、增删移动本地 Pod 源文件后，在每一期的 iOS 目录分别运行 `ruby Scripts/PrepareDependencies.rb`，再打开 [JobsIM.xcworkspace](./JobsIM.xcworkspace) 构建。出现 `Unable to open base configuration reference file` 时先看路径是否仍指向旧目录。两份锁文件相同也可能残留旧引用。安装时会核对各 Pods target 的 Debug、Release 配置是否落在本工作区的 `Pods/Target Support Files/`，请勿跨期复制 Pods。[移动端构建回归](../../../../.项目相关报告/资产盘点/README.md#mobile-build-regression-assets-20261128)

看到[部署就绪提示](../../../../.需求/IM需求明细表.md/IM需求明细表.md#mobile-build-handoff)后，用 [**Xcode**](https://developer.apple.com/xcode) 打开 `JobsIM.xcworkspace`，选择 JobsIM Scheme 手动运行。部署脚本不安装或启动 App。构建默认读取本期 `../../../../.jobsim-local/mobile/` 的 `部署地址.json` 和局域网 Debug 专用的 `信任证书.crt`。正式部署只带地址和实例身份。成功连通且身份吻合后才建立连接。其他实例或旧版收据见[工程脚本](./Scripts/README.md#examples)。

已配对实体 iPhone 安装支持自动联调的 Debug 后，MacOS 同网部署可通过配对开发通道交付本轮地址和公开 CA。App 进入前台及前台运行期间检查新交付。当前未配置服务器或正在使用局域网调试地址时，App 在严格核对 HTTPS 和部署身份后同步更新生效地址及实例信任。同一实例原有信任及恢复代际匹配时，局域网 IP 变化可沿用当前登录。需要时也可从「服务器连接」手动导入。 [MacOS 真机部署说明](../../../../部署/MacOS/README.md#wifi-device-debug)

登录页右上角齿轮进入全局「设置」。基本设置包含主题、语言和字体。登录后切换语言会留在设置页，当前账号和登录会话的[挂起聊天与停靠位置](./JobsIM/UI/IMRootVC/IMParkedConversations.swift)一并保留。启动时缺少服务器地址或严格 HTTPS 预检失败会打开设置并显示「登录设置」。点服务器地址可编辑并回填本机验证过的历史。服务器设置支持选择公开证书文件，或通过临时 HTTPS 证书地址下载并输入完整 SHA256 指纹核对后确认。六位联调校验码适用于符合条件的 iOS Debug 局域网本地证书导入。SecTrust 按实际地址校验主机名、有效期及证书链。移除当前实例的信任会结束该凭据并重新检测连通性。注册密码按服务端现行 NFC 规则在输入时显示本地化反馈。

产品认证使用实际部署。旧演示实例作为当前连接时，升级会恢复先前保存的有效服务器地址并等待重新登录。调试构建内的自动化夹具通过测试启动参数选择，发行包排除模拟数据和演示主机配置。有关升级边界见[登录设置](./JobsIM/UI/IMAuthSettingsVC/README.md#demo)。

应用的语义颜色统一在 [IMUI+ThemeColors.swift](./JobsIM/UI/IMUI/IMUI+ThemeColors.swift) 中维护。`IMUI.green`、`IMAuthAppearance.input` 等原有入口直接读取动态色。主题模式由 [IMThemePreference](./JobsIM/App/IMThemePreference/IMThemePreference.swift) 应用到窗口；进程内通知复用 JobsByUIKit 的发送、订阅及移除接口。

真机在 [**Xcode**](https://developer.apple.com/xcode) 选择已连接 iPhone 后运行。App 与测试 target 使用现有团队 `K5692KLW75` 和 Automatic 签名，Bundle ID 保持 `com.jobs.im`；需当前 Mac 的有效开发身份及包含该设备的匹配描述文件。仅模拟器使用 `-` 临时签名和 `Simulator.entitlements`，不能将模拟器免身份配置套到 `iphoneos`，也不能用 unsigned App 安装真机。`Scripts/Build.rb` 当前明确用于模拟器，不改变 [**Xcode**](https://developer.apple.com/xcode) 真机签名默认。

旧工作副本里可能留有 `Resource/DemoHost/demo-host.json`。当前工程按文件名将它排除在 Debug 和 Release 包外。调试用的 `--demo` 夹具由自动化测试独立启动。正式网络失败时保留真实缓存、草稿和原 ID 待发消息。

历史 UI 构建与测试记录见[统一原生证据](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/README.md)。冻结build-31的[118项隔离单元](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/unit-tests-5.log)和[同候选4项模拟器UI](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/ui-tests-20.log)均0失败，涵盖当前认证卡片禁手滑／44pt触控／注册Next键盘定位／独立设置、退出后注册换边、PHPicker私有副本与实际预览画布／关闭移除提交、真实Mac开关／预填／普通认证／小林单聊／隐藏Tab／单浮标退出。[build-22十项UI](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/ui-tests-16.log)保留其三Tab、关系、档案、主题、空态与草稿等冻结范围，不累加为当前同候选十四项。[最新device-build-9成品](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/device-build-9-product.json)已构建并严格验签，[安装尝试](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/device-build-9-install.json)因手机断连报CoreDevice 4016，尚未装入新包。手机仍为[device-build-7成品](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/device-build-7-product.json)已严格验签、[安装](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/device-build-7-install.json)及[无演示参数启动](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/device-build-7-launch.json)，[60.284秒进程复核](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Shared/device-build-7-stability.json)PID一致。UI11～19和旧构建失败保留；完整iPhone业务、动态头像上传／播放、视频实播／后台生命周期、真实管理员MFA及未决改密／注销重新验证UI未由此验收。AppIcon来自打包Logo，未认证仍进入AppDoor门。



登录背景为随包的[AuthBackground.jpg](./JobsIM/Resource/AuthMedia/AuthBackground.jpg)，作者James Wheeler，原始[Pexels照片417074](https://www.pexels.com/photo/lake-and-mountain-417074/)于2017年发布，采用[Wikimedia Commons的CC0存档与许可记录](https://commons.wikimedia.org/wiki/File:Pexels-james-wheeler-417074.jpg)。先查iconfont未找到适用整幅背景后选择该可追溯来源；原JPEG为4226×2847，SHA1 `68404a772e167a8232dfa6489760206b9b3dfcf1`。运行时本地缩采样，不请求图片外链；源码可配置打包的静音循环视频并保留静态海报，当前交付默认图片，视频实播尚待单独验证。

## <span id="native-actions">二、当前操作</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

认证卡片标题居中，18／14／12pt正文层级，实色侧栏文字18pt；登录、注册和找回密码在主按钮下共用居中页脚，连通后显示「Jobs荣誉出品」，未连接时显示「请先连接你的服务器」，输入框带背景／描边，双密码眼睛及记住圆形图标视觉18～20pt但触控至少44×44pt，中间表单半透明毛玻璃。卡片不响应用户上下拖动／惯性滚动／回弹，保留键盘程序避让；“重新验证身份”在登录设置，卡片没有技术恢复／帮助展开或OTP自选，OTP输入由服务端策略／明确挑战决定，认证／改密／注销的原证明可用时内部核对，证明缺失时经设置中的重新验证自然提示补充；保留原绑定／nonce，404不自动新建。密码下左记住／右找回；记住默认关闭，仅勾选且真实登录成功后按profile／UID／username写本机解锁后Keychain，取消立即删除，不自动提交；completed注销按UID清本人历史用户名密码，旧无UID记录仅沿原注销单已核用户名兼容，保留其它账户。资料页至少显示只读UID／实际注册时间、邮箱／手机号真实绑定或隐私状态，昵称／签名可改，保存位于最末。全局动态列表复用JobsEmptyAuto的图片／主标题／副标题竖排UIButton，点击重载；导航四态和cell选中态随三主题一致。

- 登录／注册／账号恢复、固定实例验证、Keychain凭据、退出、独立原生设备页、设备分组可伸缩，当前设备主动退出、其他设备可撤销、账户恢复码生成和单次用途说明。新access／refresh接入范围与实测状态见第五节。正式请求确认撤权401后回认证入口，保留旧命名空间草稿／历史；旧令牌的迟到401不能退出新账户。
- 联系人第一 Tab、消息第二 Tab，个人中心 Tab 未选中时显示当前用户名和头像，选中时只显示「我」。收藏和设置在个人中心内。联系人搜索随列表滚动，滑出视区后导航栏显示同一搜索入口。列表复用本地 `JobsContactIndex` Pod，🌟、A～Z 和 # 索引紧凑居中，拖动时显示主题色尖头气泡。圆形头像缺图时显示姓名首个完整字符，分割线从姓名起点绘制。点头像显示姓名提示，点行其余区域进入隐藏 Tab 的一对一聊天。长按好友可星标、聊天、删除或建群。侧滑、长按与设置页删除均确认，保留合法聊天历史。删除确认左侧为红色「删除」，右侧为「手滑」取消。拉黑保留好友，双方新私信被拒，解黑按新代际恢复好友关系。未拉黑可通过已有流程开启新好友申请轮次，继续使用频控。单聊、建群、成员管理以服务器结果为准。
- 收到的好友申请在留言下展示三列方形附件，点任一项进入全屏分页预览。空聊天只保留聊天背景和输入栏。好友单聊在消息和联系人列表显示在线或离线，本人联系人行显示「当前用户」。无预览的单聊副标题留空。个人中心切换已登录账号成功后交接当前设备的在线状态，并显示「切换账户成功」和蓝绿色动画勾。[交互与验证](../../../../.项目相关报告/资产盘点/README.md#ios-incoming-media-and-presence-assets)
- 好友申请附件和头像使用与基础工程图文草稿编辑一致的 `JobsPhotoSourceSheet`。好友申请显示照片或视频的拍摄说明。取消只关闭来源面板。相机和相册继续交给各自入口处理权限、类型与数量。
- 从好友菜单建群会打开与联系人首页共用目录的多选页。本人固定选中，菜单来源好友可取消。选满两位其他好友后可提交，成功直接进入新群，并在「联系人 → 群聊」显示实际加入的群。进入群设置按权限改名、增减成员和解散，移除成员可只剩群主。成员退出前须确认，群主可先转让群主或直接解散。解散后联系人群聊页及计数移除该群，合法本地聊天记录按原权限保留。[基础版需求](../../../../.需求/IM需求明细表.md/IM需求明细表.md#ios-contact-actions-and-groups)
- 收藏使用本人独立分页接口；聊天正文搜索在本机解密后按关键词匹配和分页。选择结果后重新鉴权读取单个会话及精确消息，可定位会话列表前100条之外的来源，已撤回／失权内容不回退旧搜索正文。
- 文本和小文件使用端到端加密。旧媒体沿用授权下载、图片预览和 QuickLook。已鉴权普通媒体副本按账户／实例／epoch／消息隔离，只有传输失败可以回读；401／403／404和已知删除／不可取正文不回退，已见删除清理对应消息的媒体副本。回复、反应、收藏和置顶调用真实API；本人文本编辑先按所见ID／版本撤回成功，再回填原文。输入非空先选覆盖／保存，保留的原草稿可恢复；失败保输入。长按头像打开用户资料，本人可修改；空白点击收键盘。
- 旧版转发现已停用。原流程仅在实例明确公开`forwarding=true`时提供。先GET重验所见内容版本和本人源proof，变化后须重新明确选择；目标再GET当前会话资格。Outbox只存原引用及两个原授权快照，不复制正文／附件／提及。未知结果先只读查原事实；仅用户明确“重试原转发”才可在404后沿原ID／原body提交，失效原proof不补新值。转发不可编辑，本人仍可撤回。
- 个人中心点当前头像直接打开相册／相机／取消，选来源后由 JobsByPods 申请系统权限。支持 JPEG／PNG、GIF 和头像视频。可选择 1 分钟以内的视频，共享版本静音，本人轮播可下载并播放获权的有声版本。原片没有客户端字节限制，上传沿用通用媒体容量。上滑收起历史时，将当时可见的历史项设为当前头像。发布沿用原操作查询，成功后从服务端重取本人资料。本人聊天头像进入的档案包含更换头像行。消息／用户／会话举报及本人记录仅附选中的图片／视频和最多 50 条聊天引用，最多 10 份文件，图片 20 MiB、视频 64 MiB。材料独立稳定上传，未知结果查原单，后台按举报／被举报用户查材料。
- GRDB＋系统SQLite保存账户／实例／恢复代次／演示隔离的历史和草稿；消息增量正文及cursor同事务，旧版本不覆盖新版本／撤回。草稿只在Outbox提交成功后清空；核验设备并加密后先写入 Outbox 再提交消息，创建时冻结本人Conversation的原sendAdmission，未知结果沿原clientMsgId／restoreEpoch／sendAdmission重试或核对，不从刷新后的资格补写原载荷；代次变化归档旧空间并重新认证，不生成已读或合格删除ACK。
- 群聊可从当前成员中选择结构化提及；全体提及只向当前群主开放，并在发送前核验`role_admission`。提及名单在上传前及入队时冻结，文字中的`@`不自行变为提醒；提醒标记仅取服务端`mentionedMe`。群公告引用原消息`contentVersion`，群主发布／清除前冻结成员及角色代际和原requestId；丢响应只查询原操作，重启不自动重发。
- 简繁藏英日法西德俄韩共十语、白天／黑夜／跟随系统和小／标准／大字号。动态空态显示 JobsIM Logo，按原列表刷新策略重新加载；联系人始终保留本人；演示数据不进入真实队列。

前台持续分页拉取与本地未读落盘；进入会话只清本机未读，不发送已读或云清理资格ACK。系统本地通知须用户授权，默认隐藏正文，转发通知始终不含投影正文；通知与点击按当前账户／实例档案校验；后台停止主动轮询，不冒充APNs远程推送。只读会话禁止新入队并保留草稿；恢复后contentUnavailable显示独立占位，作者仍可依法向服务端请求撤回。转发缓存每次展示前GET当前投影，未知／失权时清正文、入口及媒体副本；附件仅接受同源固定转发路由，逐次验权且没有离线副本回退。本地JSON导出排除凭据／恢复码／Outbox和临时许可；转发只导出占位元数据，不携带投影正文或附件入口。不含媒体文件字节，不支持导入，不冒充服务端备份或受控迁移。共享面板结束后移除临时导出文件。

API使用统一 `/api` 契约；交互请求超时4秒，媒体120秒。当前会话列表5秒、消息3秒轮询，尚未实现完整长连接同步；消息cursor保留`restoreEpoch:sequence`原串并按十进制位数／字典序比较序号。业务页经 JobsIMTransport 使用本人封装的 JobsNetworking，HTTP 由 Alamofire 5.12.2 执行，普通 HTTPS 使用 JobsDefaultAgent，实例 CA 由 IMInstanceAgent 校验。关闭网络日志，秘密只进平台Keychain，不进SQLite／UserDefaults／URL。头像统一先显示打包Logo，再异步鉴权加载当前授权URL；省略资料／下载失败／复用／切换账户立即回退Logo，旧图不会留在新行。SF Symbols来源及iconfont检查见 [DESIGN.md](./DESIGN.md)。

## <span id="native-project-support">三、项目配置支持</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 入口 | 时机与行为 | 产物及失败边界 |
| --- | --- | --- |
| [ScriptsByPods](./Scripts/ScriptsByPods/README.md) · [**Xcode**](https://developer.apple.com/xcode) 当前工程 Pod Install／Update | 从 Behaviors 菜单手动启动，以工作区相对路径 `Scripts/ScriptsByPods/` 定位入口。终端列出 Podfile 路径与两种模式的差异，等你选择时只提示一次按键。直接回车执行基础安装或更新，输入大写 `YES` 执行完整流程，其他输入、EOF 或 `Ctrl+C` 取消 | 彩色终端用红色加粗显示确认提示，用绿色加粗标记成功的步骤。最终结论按失败、跳过、成功的顺序判定，分别显示红色 `[ERROR]`、黄色 `[SKIP]`、绿色 `[OK]`，保留命令退出码。终端用绿色下划线标出下载源和代理地址，警告与错误行也保留这个标记。「下载出口」后紧跟的地址使用蓝色下划线。手动终端、Xcode、Sourcetree 与 Finder 的显示和纯文本日志规则见[终端输出说明](./Scripts/ScriptsByPods/jobs_pod_output.rb/README.md)。两个独立入口随工程携带，确认后可更新 Pods、锁文件与工作区，纯文本日志在系统临时目录，不安装全局工具。JobsIM 的内联 post_install 在两种模式均执行。当前工作区和迁移副本只读定位通过，真实 [**Xcode**](https://developer.apple.com/xcode) 菜单在隔离工作区通过入口验证 |
| [Podfile](./Podfile) · [官方 CDN 下载重试](./Scripts/ScriptsByPods/README.md#trunk-retry) | `pod install` 和 `pod update` 在解析依赖前同步加载 <u>[**Swift**](https://www.swift.org/)</u> 模板中 `Scripts/ScriptsByPods/【MacOS】🌐CocoaPods源自动选择.command/jobs_cocoapods_source.rb/jobs_cocoapods_source.rb`。仅注册官方 trunk 的请求重试，保留固定 CDN。基础和完整模式都生效 | HTTP/2 帧或流错误时，同一地址后续重试使用 HTTP/1.1。沿用原重试次数和缓存。提示随命令输出，模块缺失或不兼容时告警并继续原下载流程，最终失败仍由 CocoaPods 返回 |
| [PrepareDependencies.rb](./Scripts/PrepareDependencies.rb) | 手动准备或刷新依赖。先定位本人模板，工程缺失时运行生成器，再从本目录执行 `pod install` | 更新 `Pods/`、工作区及锁文件。模板不可用、生成或安装失败时停止，错误随终端输出。已有 `Vendor/` 不参与安装 |
| `Scripts/GenerateProject.rb` | 首次生成；已有工程时原位维护同步目录及签名，保留 target UUID、Pod 集成、测试引用和既有共享 Scheme | 主 `JobsIM` 使用 [**Xcode**](https://developer.apple.com/xcode) 16+ 文件系统同步组；重复运行幂等，不在每次构建自动覆盖，也不执行 pod install |
| `Podfile`／`Podfile.deps` | 逐行声明依赖。`post_install` 为 JobsMobileDB 和组件测试保留 <u>[**Swift**](https://www.swift.org/)</u> 6，排除模板组件根目录中的 `Package.swift`，并维护两份 Ruby 文件的唯一引用，核对 `PBXProject` 根 UUID 以及各 target 的 [xcconfig 路径](#relocate-pods)。`post_integrate` 将资源脚本的宿主扫描目录限定在 `JobsIM/`，每次构建合并 App 图集和 Pods 声明的图集 | Pods 工作区使用 <u>[**Swift**](https://www.swift.org/)</u> 基座 DSL 与 Block 的 `Core`，业务网络使用 `JobsNetworking/Core` 和 `Async`。安装时由 [**CocoaPods**](https://cocoapods.org/) 重建编译清单，数据库从本工程的 `JobsByPods` 加载 |
| `Scripts/Build.rb` | 手动build，`--test`运行原生数据／UI测试，支持重复`--only=<测试标识>`定向筛选；build默认JobsIM Native，test默认无系统root的JobsIM Instance Trust，或显式UUID | `build/DerivedData`及build/test.log；test使用`build/Results`唯一显式结果路径避免[**Xcode**](https://developer.apple.com/xcode)默认轮换，失败返回真实退出码，不清理其他项目或删除历史产物 |
| [EmbedDeployment.rb](./Scripts/EmbedDeployment.rb) | 主目标「JobsIM Deployment Input」在编译源码前通过系统 Ruby 和 OpenSSL 校验收据。优先使用显式收据或目录，再按[本期移动端和旧版实例规则](./Scripts/README.md#examples)核对部署身份 | 覆盖包内 `部署地址.json`，局域网 Debug 写入 `信任证书.crt`，正式构建移除旧 CA。旧版双目录冲突或资料无效时停止构建，日志见 Xcode 构建报告。无显式输入的隔离模拟器测试可清除这两项并跳过 |

复用的 JobsByPods 保持本人 <u>[**Swift**](https://www.swift.org/)</u> 基座目录结构。领域、存储与传输模块分别是 JobsIMCore、JobsIMStorage 和 JobsIMTransport。`JobsSwiftDSL`、`JobsSwiftBlock` 的 CocoaPods 和 SwiftPM 清单均移除了 AFNetworking 与 YTKNetwork 兼容入口。联系人和选人建群共用 <u>[**Swift**](https://www.swift.org/)</u> 字母索引，头像缩写与配色由 `JobsAvatarInitials` 提供。Debug 崩溃诊断的 POSIX 信号捕获使用 C。

<span id="pod-groups">**依赖分组**</span>　打开 [JobsIM 工作区](./JobsIM.xcworkspace)，展开左侧的 `Pods` 工程。分组由[依赖声明](./Podfile.deps)的来源决定，每次安装都会重新生成。

| 分组 | 来源与核对方法 |
| --- | --- |
| `Development Pods` | 仅包含 Jobs 自研或封装的组件。共享组件（含 `BRPickerViewSwift`）指向模板的 `JobsByPods`，本工程的四个组件指向[本地目录](./JobsByPods)。`JobsIMCore`、`JobsIMStorage`、`JobsIMTransport` 和 `JobsMobileDB` 均声明了 `Stability`。三个 IM 组件可按[测试说明](../../../../.测试/前端/iOS/README.md#pod-stability)选择对应 Scheme。 |
| `Pods` | [**Moya**](https://github.com/Moya/Moya)、Alamofire 等公开依赖按[锁文件](./Podfile.lock)安装。GRDB.swift 7.11.1 使用[官方归档和 SHA-256](./Dependencies/GRDB.source.json)。首次安装或缓存缺失时需能访问公开源和上游仓库。 |

[第三方许可清单](./Dependencies/ThirdPartyLicenses.json)覆盖直接依赖及传递引入的 `NSObject+Rx`。安装后可按 `licenseSource` 打开原始许可。

<u>[**Swift**](https://www.swift.org/)</u> 导入按系统框架、第三方依赖、Jobs 自维护模块紧凑排列。同组按模块名从短到长。第三方及 Jobs 模块在对齐的行尾写中文用途说明。

工程导航中的 `JobsIM` 是蓝色文件系统同步目录，直接对应磁盘 `JobsIM/`；`App`、`Resource`、`Services`、`UI` 及下级目录随物理文件增删变化，不再将全部 <u>[**Swift**](https://www.swift.org/)</u> 文件平铺在虚拟组里。App 源码、Assets 和十语 `.lproj` 由同步组自动发现；`Resource/Info.plist` 与 `Resource/Simulator.entitlements` 仍可见，但排除自动 target 成员资格，分别由构建设置使用，避免错误复制为资源。仓外测试源码与夹具继续使用原测试 target，Pods／Frameworks 不纳入 App 同步目录。

聊天内的输入、录音、名片和转发组件在 `JobsIM/UI/IMChatVC/View/` 按类型的同名目录管理。App target 通过文件系统同步组收集这些源码。语音波形来自 `JobsVoicePlayback` 中的 `JobsVoiceWaveformView`。[聊天源码入口](./JobsIM/UI/IMChatVC/README.md#chat-components)

## <span id="native-validation">四、验证边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```sh
ruby Scripts/Build.rb --test <模拟器UUID>
```

旧版原生数据测试位于仓库 `.测试/前端/iOS`，覆盖命名空间及恢复代次隔离、稳定Outbox身份、同ID异参拒绝、确认事务、游标原子提交与版本防倒退、重开持久化与大ID。媒体测试使用实际AVAudioRecorder编码M4A，经HTTPS上传、消息绑定、原ID对账、下载哈希及AVAudioPlayer播放验证；具体结果见[测试说明](../../../../.测试/前端/iOS/README.md)。

2026-11-18 [目录与真机签名验收](../../../../.项目相关报告/测试/前端/iOS/20261118-目录与真机签名/summary.json)：现有工程和隔离新工程生成器重复运行均幂等，原 target UUID、Pods 阶段、测试源码／资源及 xcconfig 保留。真机编译覆盖磁盘全部78份业务 <u>[**Swift**](https://www.swift.org/)</u>（另含 [**Xcode**](https://developer.apple.com/xcode) 生成的 Assets 符号），十语词库与 Assets 均进入成品；Info.plist 正常处理，模拟器 entitlements 未复制为资源。现有身份签名及严格验证通过，iPhone 13／iOS 27.2.1 安装成功；设备首次拒绝未信任的描述文件，用户信任后同一已安装成品启动成功并读到运行进程，未重装或清数据。目录层级通过工程模型、物理树和编译文件表核对，当前未取得可访问的 [**Xcode**](https://developer.apple.com/xcode) 窗口，不冒称界面目视通过。本次未重跑 XCTest 或完整真机业务操作。

前轮完整18项及随后4项定向／20个不同测试的外置证据保留。上一轮iOS26.5专用模拟器完整30/30通过（24项数据／API＋6条UI，0跳过），最终4项定向复核及1项独立结果路径验证也通过。原始旧xcresult曾被[**Xcode**](https://developer.apple.com/xcode)默认轮换，现在改为build/Results唯一结果路径；历史外置截图、摘要和SHA未改。实际分轮结果与截图见[外置测试记录](../../../../.测试/前端/iOS/README.md)，不写成单次20项运行。

发送准入增量：正式POST前须重新确认`bootstrap.features.send_admission=true`；全体提及另核验`role_admission=true`。GRDB的`send-admission-freeze`迁移增加冻结原因列，保留旧Outbox原始字节，缺快照记录永久排除自动待发；服务器`SEND_ADMISSION_CHANGED`及确定的角色／提及资格拒绝同样冻结。暂停气泡只通过`message-results`纯查询核对原结果，不向发送接口探测未知ID；未建事实返回404也不创建消息。原快照及ID不变，已提交事实经当前read ACL核对后收口。新建会话缓存本人DTO，附件在加密前捕获原准入。以下为旧版验证记录。搜索收藏5/5、群互动5/5和对端确认1/1通过；随后普通转发／实例围栏8/8＋对端确认1/1通过，见外置测试最新章节，不以旧30项结果冒充新合同全量回归。当前十语各147键（新增认证文案已静态核对，尚未运行），9个具体页面控制器保持原结构。

认证后的请求还核对已绑定的`deploymentId`与恢复epoch；实例身份失配时退出本地认证、保留旧namespace和Outbox原字节，须重新验真实例，不能把原proof送入新实例。普通媒体离线副本、头像、设备撤销、群退重入及direct资格循环5个受影响旧方法已分轮定向复核，不写成一次全量运行。

转发投影另有本地持久代际：临时503或200不可用投影清理后，晚到的发送确认、原结果与历史不能恢复正文／sidecar；只有之后发起且代际匹配、version不倒退的精确GET可恢复。200 `forwardUnavailable`允许后续重新验权，不将它永久锁存。该增量另3/3定向通过，旧8＋1证据不覆盖。

仍待继续落实：账号注销闭环、完整同步协议／收讫资格／global删除与恢复日志联动、媒体断点续传与耐久回执、完整群角色／禁言等治理、受控端侧迁移及服务端备份恢复、扫码描述、真机与十语全部设备／主题／可访问性组合。联系人、群成员、单聊会话和消息发送人头像已统一鉴权异步渲染；服务端没有群独立头像接口时显示本地Logo。头像与CA原生文件选择器完整链路已在iOS26.5专用模拟器通过；iOS27.2远程Files层输入无效的失败证据保留，不据旧运行时通过推断27.2已修复。未知响应的全部UI组合仍须继续。当前收件箱展示后端当前授权的可选申请人昵称／用户名；服务端省略时以ID回退，不自行取陌生头像；通知只覆盖本机已同步消息。当前不发云清理资格ACK，不启用RTC／支付／地图／E2EE／SDK专项；243主项保持原台账未验收。

## 五、<span id="native-auth-refresh">Access／Refresh接入与恢复边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

本轮恢复后的[**Xcode**](https://developer.apple.com/xcode) 27.2／SDK 27.2完整`build-for-testing`通过。新建无系统CA的iOS27.2专用模拟器后，本机12/12和新服务真实HTTPS4/4分别通过，0失败／跳过；没有重跑旧30项或把旧转发证据算作本轮。`IMAuthCoordinator`已进入App target，外置新增测试也进入原生test target；仅`build-for-testing`不表示测试执行。

- 实例明确公开`auth_refresh=true`后，初始认证读取15分钟AT、30天滑动／首次90天绝对上限的RT家族字段；服务端裁决期限。旧七天bearer不能当RT。曾接入新协议的可信档案持久记录能力，恢复epoch变化也不能静默退回旧认证协议。
- 整对AT／RT、family、generation、期限及实例／账户／设备绑定序列化进同一个`WhenUnlockedThisDeviceOnly` Keychain条目。只有完整响应校验、安全库成功、本地绑定成功后才发布给业务；普通SQLite和UserDefaults不保存密码、OTP、RT或其离线猜测摘要。
- 同设备并发401只对`ACCESS_EXPIRED`合并一次refresh，刷新接口不带AT。其他撤权错误不自动刷新；媒体上传／下载也使用同一协调入口。成功后保持原family／device及namespace，结果返回前重验原上下文。
- RT未知响应或安全库失败先留非秘密family／request状态，停止业务和旧RT重试。本人重新输入密码与管理员当前OTP，通过`reauthenticate`关联旧family；服务器撤旧family后建立新设备。旧Outbox原字节保留并冻结，不自动搬迁或发送。
- 初始register／login／reauth在HTTP前先保存非秘密原意图。未知结果继续原requestId及原body，密码／OTP由用户重新输入；不因本地计时或输入变化自动换认证ID。明确重新验证使用新ID，并在实时`auth_retirement_chain=true`时携`previousRequestIds`旧→新完整未收口链（最多64、去重、不含本次ID）及末尾`previousRequestId`；不要求先等交付过期。旧请求不补vector，旧OTP不可重建时使用用户当前本人证明建立关联后继。未知注册没有账号已成证据时仍只能续原注册。已安全存妥但SQLite交接未完成的本地检查点可在重启续作，不能先flush业务。
- 当前登录设置提供唯一“重新验证身份”入口，管理员验证器输入仅在服务端明确挑战时出现，认证卡片不提供可选验证开关；原冻结轮的认证证据不等于当前UI组合已验。旧认证的晚到响应不能覆盖后来选择的新认证；新设备空间包含profile／deployment／user／sourceContext／epoch／device，刷新不会切空间。

用户清理整个`~/Library/Caches`后，旧集成域的运行数据、CA、私密env、工具链与备份已丢失；原报告只保留历史验证含义。幸存iOS源码／Pods与仓库内结果不等于旧服务恢复。新服务使用`~/Library/Application Support/JobsIM`，备份使用`~/Documents/JobsIMBackups`；客户端须按新CA和新实例重新建立档案，不能套用旧namespace／proof。当前只用幸存模拟器作为编译目标，不重建旧缓存或停止旧残留服务。

上一认证轮编译命令直接指定持久输出目录；下面的`OTHER_SWIFT_FLAGS`会被[**Xcode**](https://developer.apple.com/xcode)后置的`-j`覆盖时，不能据此认定实际driver并发为2。原轮结果与原始报告保留，不追认未核实的并发上限：

```sh
xcodebuild -workspace JobsIM.xcworkspace -scheme JobsIM \
  -destination 'platform=iOS Simulator,id=<可用模拟器UUID>' \
  -derivedDataPath "$HOME/Library/Application Support/JobsIM/Build/iOS/DerivedData" \
  -jobs 1 ONLY_ACTIVE_ARCH=YES ARCHS=arm64 \
  OTHER_SWIFT_FLAGS='$(inherited) -j2' CODE_SIGN_IDENTITY=- build-for-testing
```

本轮以独立36443实例、独立账户和应用内专用CA完成真实refresh／本人重新验证／完整未知后继链，以及实际文件上传、消息绑定和鉴权下载。业务`ACCESS_EXPIRED`由客户端闭包受控注入；不声称在原生端实际等待15分钟、30天或90天，也未做管理员OTP UI、真机或全语言主题矩阵。安全库失败是本机测试注入；SQLite重开是新本地会话／连接，不冒充进程断电演练。首张启动过渡空白帧另存且不作验收，后续已实际查看的认证入口截图只有空字段，不含凭据。

[本轮独立测试摘要](../../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/测试摘要.json)、[SHA256清单](../../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/SHA256SUMS)及[实际认证入口](../../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/认证入口-原生UI.png)。旧证据未覆盖。

## <span id="native-authoritative-sync">六、权威快照与增量（验证检查点）</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

正式消息同步改用[权威协议](../../../服务端代码/Go/接口契约/README.md#authoritative-sync)。`IMAuthoritativeSync`先核实时能力及实例身份，再以GRDB内已提交的登记nonce／物理`storeGeneration`注册当前服务端设备。每页校验原`referenceEnvelope`／`bodyEnvelope`字节SHA、引用和正文结构、恢复代际与版本；完整manifest／每页阶段元数据保留，阶段表不写正文。最终validate与首次当前权限changes都成功后，正文、origin／redacted元数据、连续游标、global终态及Outbox只读证明在同一GRDB事务安装。迟到账号／权限／本地guard不能越过CAS。未知续原请求及snapshot；明确过期或失效才废弃该快照意图。

后台仅对能够证明未发出的原单重验准入并续跑。可能已提交的原单先核验本机签名，仅通过后沿原会话路由及完整原密文调用 `message-results`；仅200事实加事务内原体相等才能收口。同步碰到同clientMsgId、redacted区间、404／409或网络未知都不能确认原待发。能力消失收紧云视图，不退回旧历史轮询，也不切演示。`qualifiedACK`／`after_receipt`仍关闭；服务端已读、云草稿／偏好和正式迁移仍未交付。

消息页提供“本地历史（只读）”。只有当前已核身份、同profile／实例／本人／personal／恢复代际／设备下，曾完整安装并具有匹配正文hash的普通副本才可见；旧未核缓存、替换数据库、其他来源／代际和待核备份继续隔离。此入口禁发消息、群写和云附件获取，不把保留副本当云权限。global永久清理跨已登记旧设备及retained／收藏／未读等持有者，清媒体sidecar／通知／可见预览；forward正文及临时proof不写持久历史，展示须精确GET当前投影。

本切片当前arm64应用和测试包已真实编译，18条注入XCTest在自有iOS Simulator／GRDB全部通过（0失败／跳过）；仍未连接44443作新同步HTTPS或完整UI验收。公告只存引用，既知global不复活，原Outbox须原body纯查及事务再核。构造审计69份<u>[**Swift**](https://www.swift.org/)</u>为0问题；冷构建中断、静态save限定错误及首18项6过／12失败的原始证据保留。夹具现保存同一页原refs字节，另验同结构异字节不能越过原摘要；未削弱生产校验。原认证App／67源码和旧报告继续封存。当前精确范围与源SHA见[权威同步报告](../../../../.项目相关报告/测试/前端/iOS/2026-11-16-权威快照与增量/README.md)。


## 七、<span id="personal-state-ui">本人状态与旧云草稿入口（云草稿已停用）</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

本次接续现有S2消费，入口是聊天页“我的同步状态”、会话列表“会话显示”及设置页同名状态入口。默认列表不展示归档／隐藏；恢复筛选分别查看，置顶按服务端原rank排序。手动未读与可见消息阅读观察分开，静音只控制本人通知，不改变云消息资格。字号／真实可见ID观察沿用原实现。

旧版云草稿每次打开／重载均精确 GET。保存／清除先冻结原CAS／nonce／epoch／family／da1；回复另精确GET核原contentVersion和dr1，不存quote。prepared仍待确认、retired保独立文字而不冒充保存；未知仅查完整原body结果，明确重试才允许404后沿原体收尾。current=false只保原事实，重新GET当前状态。空草稿没有清空编辑框的采纳入口；载入／恢复必须明确确认，且编辑器文字／回复／@快照仍相等，不能覆盖期间的新输入，也不发送或改正式Outbox。

| 位置 | 默认与持久化 | 生命周期／差异 | 当前证据 |
| --- | --- | --- | --- |
| [本人状态服务](./JobsIM/Services/IMPersonalStateService/IMPersonalStateService.swift) | 同GRDB self-state-operations保存原意图；临时proof只随原待核body，结果仅元数据 | 实例／本人／epoch／device／family绑定；恢复捕当前本地guard，原body不补新proof；旧结果不写回当前投影 | 历史30保留；当前31本人状态／同步本地与10导出同轮通过 |
| [草稿页](./JobsIM/UI/IMCloudDraftsVC/IMCloudDraftsVC.swift)与[个人状态服务](./JobsIM/Services/IMPersonalStateService/IMPersonalStateService.swift) | view动作、草稿保存／清除／明确采纳、原操作核对／重试／明确归档拒绝记录 | 页面离开取消任务；回执前核原上下文；原始ID／许可不作为主要用户文案 | 2真实业务已过，完整UI未过，不套用旧21＋12 |
| [聊天接线](./JobsIM/UI/IMChatVC/IMChatVC.swift)／[列表](./JobsIM/UI/IMListVC/IMListVC.swift)／[设置](./JobsIM/UI/IMSettingsVC/IMSettingsVC.swift) | 十语言、现有三主题；本机草稿仍独立；默认筛选All | 受实时S2／cloud_drafts门禁，失效不退演示；恢复列表不授回历史资格 | 本轮独立[报告](../../../../.项目相关报告/测试/前端/iOS/20261116-S2原生界面/README.md) |

S2界面的冻结包已实际30项本地和2项真实业务通过，完整原生UI仍未通过。最新DEBUG夹具改为Documents原子公开档案交接，凭据继续原Keychain／GRDB；该修补已随正式导出完整编译，新增后的31项本地与10导出共41同轮实际通过，不追认旧包。真实字号选择与完整UI待空间门禁恢复后复验，六个本轮测试家族已逐项关闭；分轮原失败、公开journal与撤销补证见上述报告。

本轮编译／原生注入／真实HTTPS／界面／真机分别记录；旧S1与原S2产品、输入SHA和失败保持历史范围，完整I仍未完成。

## 八、<span id="personal-data-export">正式本人数据导出（源码检查点）</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置新增“本人数据导出”，原JSON备份保持独立。原生列表只列本机原请求，进入／重载均查实际状态；创建、明确同体重试、取消分别保存原nonce／UTF8 body／SHA，GRDB FULL事务与原record CAS不覆盖并发取消。能力撤回仍可核对、取消旧任务，新建和下载需实时chat_export；断网显示未确认与重载，不伪造制品。

下载前重新查ready／published／epoch和短票，票及bearer不进普通库。严格实例信任、固定同源路由、不跟随重定向，ZIP流写自有临时文件；完整EOCD／ZIP64／中央目录与安全路径校验后交原生Files复制保存，结束清临时文件。外部已存ZIP不声称可远程抹除。三主题与十语209键静态核齐；源码捕原namespace／family及页面生命周期，迟到结果不交付其他身份。本轮App89e02736／test94a1cbb8完整build-for-testing通过；31原S2＋10导出共41已原生本地通过、0失败／跳过，既有自有sim已正常关闭；未连接API／执行真实系统保存／真机。123输入与完整包逐字节核齐，首轮Swift6隔离错误与旧Products保留，见[独立编译报告](../../../../.项目相关报告/测试/前端/iOS/20261116-正式本人导出/README.md)。

## 九、<span id="current-regression">当前源码回归与主题可读性</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[跨端回归中的 iOS 证据](../../../../.项目相关报告/测试/回归/20261116-全项目回归/iOS/README.md)以当前工作树在独立 iOS 27.2 模拟器完整编译，最终 65 项原生本地测试和 1 项演示 UI 同轮通过，0 失败／跳过；消息发送可见、重启保留、真实设置入口切黑夜／英文均已验证，十语各 209 键核齐。黑夜文字／图标强调色与承载白字的实心底色分离，页面／面板上的文字及白字实心底分别通过实际 trait 解析的 4.5:1 对比度检查；未新增持久化字段，随现有主题和控件生命周期更新。两份 Pod Behavior 自包含入口的只读定位／迁移检查通过，真实 pod 未执行。

上述证据没有连接真实 API，不替代当前候选的正式导出系统保存、跨进程本人状态 UI、完整群治理、真机或全部十语主题矩阵。主动改密、注销和普通端迁移入口仍未交付，完整收讫与清云资格继续保持关闭；当前版本不作完整 I 封版。

<a id="🔚" href="#前言">返回前言</a>

当前新增[本人主动改密](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS改密.md)：设置新改密／认证页恢复原单，GRDB只存非秘密责任、专用无Cookie严格HTTPS、原family门禁及迟到隔离。71原生测试零失败／零跳过，包含原规范部署入口实际HTTPS改密；新增表单UI、管理员TOTP与真机仍待验。后续群治理和注销的候选另行记录，不追认此轮摘要为最终全项目。

本轮新增[本人注销与精确本机清理](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS注销.md)、[群治理与历史原单](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS群治理.md)。最新应用／测试包真实编译及78项模拟器方法通过；源码、网络与UI边界按报告分列，十语各277键，主题沿用现有三选项。

## 十、<span id="personal-migration">普通聊天迁移</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

原普通迁移的创建已停用。旧版提供目标配对、源已确认内容选择／原件模式、加密文件队列、原请求只查／明确原体重试及独立本机历史。源／目标限定同本人同实例personal、当前epoch下不同device及真实registered store。当前密码／管理员OTP、mp1证明、key与installToken仅RAM，后台／离开取消并清输入；非秘密原nonce、family／device／store／选择与普通内容摘要先GRDB FULL CAS，不给旧family／store补新资格。

目标按原manifest与message JSON片段SHA、AES-GCM及所有原件长度／SHA整批核验，密文暂存由同步guard／global专用事务保护。独立HTTPS重新验密取钥，5秒target-bound验证后不再await，立即本地FULL事务发布。global优先、保留较新本地CV，不改cursor／Outbox／qualified ACK，不自动清源。installed_reported只读原事实，不重复取key／capsule；服务端报告不证明本机实际durability。转发历史读取实时GET核当前来源，失败调用独立archive正文清除并显示占位。

十语每种保留原277键并新增41键，沿现有三主题和字号；选择、原单、档案及内容列表提供空态／重载／更多入口。最终真实原生122项全部通过，0失败／跳过，包含迁移协议／Store12、Service10、global迟到竞争、Go fraction expiry及两条qualified cloud_only来源反例；前两轮111／11、112／10失败原件保留。HTTP夹具与真实SQLite／CryptoKit边界、UI／系统文件和真实双端HTTPS待核项分别见[独立记录](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS普通迁移.md)。

本地基础Pod从Podfile实际位置逐级发现 `JobsBaseConfig/JobsBaseConfig@JobsSwiftBaseConfigDemo`，多候选须指定 `JOBS_SWIFT_TEMPLATE`。整树迁至JobsProds后已实际 `pod install --no-repo-update` 并确认46依赖版本／校验和不变，更新相对路径后完整编译通过；两个[**Xcode**](https://developer.apple.com/xcode) Behaviors已实际菜单启动至本工程脚本并在确认前取消，[搬迁证据](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/工作树搬迁/README.md)。

## 十一、<span id="receipt-durability">逐物理库收讫</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置→本机收讫资格提供实际App代码集合测量、真实当前SQLite／原件probe、精确部署批准匹配及用户明确声明；server ready、旧SyncContext顶层false、本端耐久与每条已成事实分别显示，默认cloud_history。原正文bytes＋原意图同FULL，完整原件SHA与文件／目录fsync后才可ACK；原nonce未知先纯查，旧family不能写原单。密码、OTP与认证凭据不进入收讫记录，原proof随同体回执意图保存。后台清RAM验证；退出／换库／epoch不继承验证。

默认关闭的自动正文协调器仅在用户明确启用后的本进程原family运行，有界补查已有本库冻结target，未知原单只查不自动重POST，完整原件仍需明确下载。正常sync推进不使同build／物理库／epoch的真实报告失效，每次阶段事务仍比较最新完整guard；global与账号清理使用可恢复的精确文件清理责任。十语当前每种360键，原前缀保留，沿现有三主题、空态／重载／分页。

最终真实原生122项通过，0失败／0跳过，47秒，126输入及应用／测试产物零SHA变化。收讫Storage8与Service14实际执行，包括代码集合摘要、声明旧7／新9兼容、原责任／自动协调及异permission零stage／ACK。首轮111／11与合同修正112／10原件保留；前者修生产guard计数校验，后者补夹具checkpoint，不放宽Store身份门禁。真实HTTPS新收讫、系统UI／后台、真机与断电能力分别待核，不宣称已具备完整云清理验收。源码、结果和边界见[独立收讫记录](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS逐存储收讫.md)。

同一最终应用另有1项实际演示UI通过：发送→重启持久化→白天／黑夜→中英切换，2张截图已核；不是收讫设置／真实账号UI验证。当前可运行的是专用模拟器App，110文件、126源码与codesign verify exit0的成品映射见[最终iOS源码与可运行成品](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS收讫证据/最终iOS源码与可运行成品.json)，不代表物理iPhone签名安装版。
