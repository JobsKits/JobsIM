# <span id="前言">JobsIM [**Android**](https://developer.android.com/) 原生工程</span>

![Platform Android](https://img.shields.io/badge/platform-Android-2563eb)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [JobsMobileDB 隔离验证](#jobs-mobile-db-isolation)
- [好友申请附件](#jobs-toc-heading-3)
- [聊天工具面板](#jobs-toc-heading-4)
- [一、当前能力](#jobs-toc-heading-5)
- [二、构建与运行](#jobs-toc-heading-6)
- [三、服务与数据](#jobs-toc-heading-7)
  - [3.1、权威同步限定验证](#jobs-toc-heading-8)
- [四、验证边界](#jobs-toc-heading-9)
- [五、本人状态与旧版云草稿（云草稿已停用）](#self-state)
- [六、正式本人导出（本轮候选）](#personal-export)
- [群治理与邀请](#jobs-toc-heading-12)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：89（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**<span id="android-e2ee">端到端加密</span>**　正式单聊、群聊和个人会话默认强制端到端加密。HTTPS／WSS 保护设备与服务器之间的连接，单独使用时服务器可读取正文。现在发送设备先加密、签名，再用安全连接提交密文。接收设备先验签，核对发送人、会话和消息标识后在本机解密。云端仍能看到成员、消息时间、大小和部分操作信息。旧明文记录保留提示，无法验证的消息显示锁定。

首次使用时注册本机公钥，首次见到对方设备时记住指纹。换设备时，先在原设备点锁图标，通过独立可信渠道核对完整指纹再批准。指纹列表变化会阻止发送。任一成员没有已批准设备时，整条消息暂停发送。新设备只接收加入后发给它的消息，撤销设备不能抹去它已经保存的内容。保护好原设备，已解锁终端或浏览器被控制时，端到端加密无法阻止读取。

[本机加密模块](./app/src/main/java/com/jobs/im/E2EEProtocol.kt)分开使用签名与解密密钥。[设备管理](./app/src/main/java/com/jobs/im/EncryptedChat.kt)以实例和账号隔离密钥及指纹记录，通过 [**Android Keystore**](https://developer.android.com/privacy-and-security/keystore) 中独立的 AES 密钥封装后保存在不备份目录。Room 中的新消息正文和待发都保存原密文。清除应用数据、卸载或丢失密钥后，密码登录无法恢复这些历史。见[协议测试](../../../../.测试/前端/Android/Unit/E2EEProtocolTest.kt)。

每条文本最多 16 KiB。文件、录音和相册视频以加密文件发送，每个原件为 1 字节至 256 KiB，超限直接拒绝。草稿仅存本机。聊天全文搜索仅匹配本机已同步且可读取的内容，关键词不发给服务器。暂停编辑、引用式转发、云草稿、旧式聊天上传与旧迁移新建，旧明文待发不能重试。通知、账号资料、好友申请、访客咨询和通话不在此消息协议的保护范围内。

**连续同步与消息顺序**　[同步引擎](./app/src/main/java/com/jobs/im/SyncEngine.kt)在快照切换或普通增量后按 `hasMore` 自动续取，每页先提交 [Room 事务](./app/src/main/java/com/jobs/im/SyncStore.kt)。每 8 页或 2 秒让出 50 毫秒，期间复核会话和落盘位置。积压未清时暂停发送，位置前进时拒绝重用本轮游标。只在末页轮转核查最多 32 笔待发原单。取消、换号、无进展或限流都会停止本轮。Room 9→10 为[本地消息](./app/src/main/java/com/jobs/im/Store.kt)增加两个文本字段。未知旧记录在前，有序消息按创建代际、创建序号及 ID 排列，待发和冻结记录在后。见[本轮测试边界](../../../../.测试/前端/Android/README.md)。

本页记录 JobsIM 安卓客户端的功能接入和验证范围。

[登录与注册](./app/src/main/java/com/jobs/im/MainActivity.kt)的输入框为空时显示图标。账户或密码为空时登录按钮置灰。确认密码获焦时先检查第一栏。若后台开启注册图形验证码，确认栏下显示五位数字验证码，可点图换一张。注册成功后，仅在邮箱或手机绑定至少开启一项时询问是否继续，取消绑定不影响已创建的账户。

[账户身份绑定](./app/src/main/java/com/jobs/im/ContactSecurity.kt)按开关提供邮箱、手机两种方式，也可在「个人中心 → 我的档案 → 联系方式」补绑、修改或删除。邮箱分两栏输入。发送成功后显示验证码输入框，重发需等待 60 秒。开启手机绑定后可通过短信体验流程输入任意非空文本，提交后只保存未验证号码。真实短信验证码须为六位数字。

[手机号输入框](./app/src/main/java/com/jobs/im/PhoneContactField.kt)左侧可单独选择国家或地区。点开后按名称、两字母地区代码或国家号搜索[245 条离线记录](./app/src/main/java/com/jobs/im/PhoneDirectory.kt)，列表显示旗帜、地区名和区号。首次输入默认采用系统地区，无法匹配时用中国 +86。绑定、档案编辑和短信找回均支持粘贴以 `+` 或 `00` 开头的完整号码。多地共用区号时优先保留当前地区，否则使用同号首项。切换地区会清除旧验证码，保留重发倒计时。提交时号码采用 E.164 格式。

普通用户注册、登录、找回和修改密码共用实例的密码下限。调试实例至少 4 个字符，线上或声明缺失、异常时至少 15 个。管理员改密仍至少 15 个字符。找回密码时根据脱敏提示补全已验证的联系方式。短信找回要求同时具备 `sms_otp` 和 `sms_recovery`。邮箱关闭且无法用短信找回时，无须先输入用户名。没有找回渠道或查无可用绑定时，直接进入[应用内一对一客服](./app/src/main/java/com/jobs/im/VisitorConversation.kt)，对话使用当前实例独立的访客会话，关闭后清除本地访客凭据。登录后改密只填新密码和确认密码，管理员另验动态码。

[登录和注册的纸飞机标志](./app/src/main/java/com/jobs/im/MainActivity.kt)在进入或切换到这两个页面时向右上方飞起，0.85 秒内归位。输入文字不会重播，找回密码和关闭系统动画时显示静态标志。

从「联系人」或「消息」进入聊天，手指从左缘向右拖至屏宽的 80%，页面收缩为[悬浮按钮](./app/src/main/java/com/jobs/im/ChatParking.kt)。提前松手时，达到 25% 正常返回，否则回弹。按钮可拖动，松手后吸附到较近的屏幕侧边。点按可直接恢复唯一会话，多项时右上角红圈白字显示数量，点按展开带头像的列表。左滑只移除该行，剧烈摇动清空全部挂起项，聊天记录保留。挂起和摇动清空按系统设置提供触感反馈。挂起项只在当前账号的内存中保留。

聊天页首次定位最新消息，退出聊天不会中断已显示消息的已读确认。发送时间单独成行，收藏只更新对应消息。「全部已读」按账号在本机消除消息标签和会话行的现有未读提示，包括已手动标记的提示，保留提及，不生成云端回执。新来信或再次手动标记可重新提示。隐藏或归档的群聊同时从默认消息列表和联系人群聊目录移除，群仍保留。本轮 60 项 JVM 测试和 API 36 模拟器 25 项测试通过，涵盖[手势与已读筛选规则](../../../../.测试/前端/Android/Unit/ChatParkingRulesTest.kt)、[双入口挂起及拖动吸附](../../../../.测试/前端/Android/Instrumentation/NativeChatParkingTest.kt)和[未读提示](../../../../.测试/前端/Android/Instrumentation/MobileInboxRegressionTest.kt)。真机触感与摇动待验。

[群设置](./app/src/main/java/com/jobs/im/ManagementScreens.kt)和[群治理](./app/src/main/java/com/jobs/im/GroupScreen.kt)共用成员头像。群主和管理员的头像右上角显示红色身份文字，普通成员不显示。角色变更经服务端确认后刷新成员和权限，返回群设置时重新读取角色。[角色回归](../../../../.测试/前端/Android/Instrumentation/GroupLifecycleTest.kt)覆盖同一成员升为管理员和恢复普通成员后的标识及角色版本。

## <span id="jobs-mobile-db-isolation">JobsMobileDB 隔离验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**JobsMobileDB 隔离验证**　[工程配置](./settings.gradle.kts)通过 `:jobsmobiledb` 引入同仓[本地库](../../../项目依赖/JobsMobileDB/项目代码/Packages/Android/README.md)。[设备测试](../../../../.测试/前端/Android/Instrumentation/JobsMobileDBIsolationTest.kt)通过 [**Kotlin**](https://kotlinlang.org/) 在随机缓存目录创建临时库，写入一条待发，关闭再打开，用相同操作标识确认两次，检查只保留一条已发送消息。结束时删除该测试目录。真实聊天数据仍由原有存储管理。本机 55 项单元测试和 `API 36` 模拟器上的这项隔离测试通过。

已安装调试包和测试包时，可单独运行以下命令。

```sh
adb shell am instrument -w -e class com.jobs.im.JobsMobileDBIsolationTest \
  com.jobs.im.test/androidx.test.runner.AndroidJUnitRunner
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">好友申请附件</span><!-- jobs-toc:heading-end -->

联系人搜索结果的「添加好友」打开留言和编辑九宫格。可从相册选图片或视频、用相机拍照并加入草稿。最多保留九个附件，添加格留在末尾，长按可换位或拖入删除区。提交时才上传材料并保留原请求 ID 供重试。已排队的原申请需先明确重试，避免用旧材料代替当前编辑内容。

联系人列表的入站申请卡显示服务端允许读取的留言和有序附件。只读网格点按或长按查看当前项，左右切换，视频默认静音。收阅使用专用授权端点，切页或离开时清理临时预览文件。共享原生组件位于 [jobsmediagrid](./jobsmediagrid/)。Debug APK、测试 APK 与 55 项 JVM 测试已通过；真机手势及新媒体 Instrumentation 待设备验证。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">聊天工具面板</span><!-- jobs-toc:heading-end -->

进入聊天时准备工具面板。输入为空时用加号展开或收起，输入栏与聊天记录区域一起调整。收起后面板不占高度，工具不接收点按或辅助功能操作。获准上传文件的单聊和群聊都可打开系统文件选择器。

Debug APK、测试 APK 及 55 项 JVM 测试通过。API 36 模拟器验证工具关闭时不可访问、展开时输入栏上移、收起后复位，以及关闭通话功能的群聊仍可调用文件选择器。 [原生回归](../../../../.测试/前端/Android/Instrumentation/NativeChatToolsPanelTest.kt)

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">一、当前能力 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[**Kotlin**](https://kotlinlang.org/)、[**Jetpack Compose**](https://developer.android.com/compose) 与 [**Room**](https://developer.android.com/training/data-storage/room) 原生客户端，采用暖白／墨黑和松绿。连接已核验服务器后使用正式账户，设置提供十语、白天／黑夜／跟随系统和三档字号。

2026-11-17最新完整整合候选已按[145份输入及SHA](../../../../.项目相关报告/实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/输入SHA256.json)在工程外离线验证：**46项JVM通过，0失败／错误／跳过，应用与androidTest双APK编译成功；98个仪器方法只编译，未运行。** 包含当前录音／耐久语音队列、Receipt及普通迁移源码，不把编译等同于文件故障、收讫资格、cold-target、麦克风或HTTPS实测。可安装调试产物：[应用APK](../../../../.项目相关报告/实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/app-debug.apk)（`c035189d580f806c8e9bb89bc05d4d596ba822f87c346feeb145124401b18ffb`）、[测试APK](../../../../.项目相关报告/实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/app-debug-androidTest.apk)（`841c540cbc254693d2063e040f973db555ed71fb253cb178ab598cbc2b7fcdb2`）；[结果／资源门禁](../../../../.项目相关报告/实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/结果.json)与旧Dist基线分开保存。源码与工程入口在本目录；构建后仅更新说明文档，见[文档收口SHA](../../../../.项目相关报告/实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/构建后文档收口SHA.json)；以下历史轮次均只证明各自冻结输入。

| 入口 | 当前操作与结果 |
| --- | --- |
| 连接与账号 | 未登录时可打开「连接服务器」。优先显示已存地址，其次使用构建收据地址。两者均缺失时初始为空，聚焦提供可编辑的 `http://`。用户可手动输入或用「导入部署地址」读取本轮 `connection.json`。近期验证成功的地址去重后供回填，提交时按严格的 HTTPS origin 验证。导入和右侧「清除」只作用于当前草稿，取消或文件无效时保留输入。用户主动连接时核对部署 ID、实例 CA／指纹，再注册／登录、处理 MFA 或恢复密码。AT／RT 整对原子密封与单航班刷新，未知认证可恢复原请求或显式重新验证，冷启动重新核验实例及设备空间 |
| 本人主动改密 | 设置→“修改本人密码”，首次重新核当前家族与功能，按实例规则校验，NFC 规范化后最多 128 个码点和 512 字节；确认后服务端撤全部旧会话。原请求列表、只读结果核对、显式原单重试和新密码重新登录；密码对／OTP只留RAM，原责任和白名单结果入Room，unknown／pending暂停旧家族业务 |
| 联系人 | 搜索、添加；只展示本人收到的 pending 申请，显示当前申请人并接受／拒绝；本人关系详情支持删除、拉黑／解黑及显式重新开放本人入站申请，解黑不会自动重开 |
| 会话与群 | 单聊／建群、成员UUID分页、群名、加人、按原 membershipGeneration 移除／退群；转让统一走新治理入口，冻结actor与target两套代际，不调用旧ownerId PATCH；只读群禁新写，权限仍由后端重验 |
| 消息与历史 | 加密文本、小文件、回复、撤回、反应、置顶和收藏。搜索本机可读消息，选择结果重新鉴权会话和原消息并定位 |
| 引用式转发 | 暂停新写与旧请求重发。已存在的旧消息仍受来源权限约束 |
| 群协作 | 群内选择当前成员提及，群主可明确 @所有人；提及草稿持久化。群公告引用实时消息正文，支持不过期／一天／七天、发布／清除与未知结果原操作核对；正文变更后不显示旧公告内容 |
| 本地状态与本人同步 | Room 原子保存消息／游标／未读与待发，原 clientMsgId 重试；每会话持久草稿。S2仅观察实际可见 ID、独立手动未读／会话显示／字号见[本人状态](#self-state)，云草稿已停用；旧S1仅本机读数。刷新不回滚较新消息或新输入 |
| 头像与举报 | 静态 PNG／JPEG 头像先保存原文件、原 requestId 和版本，再发布／按原操作查询重试；历史结果 current=false 时重新取本人资料；消息／用户／会话举报及本人报告列表 |
| 附件与设备 | 解密后点下载，在系统文件选择器中另存。聊天页锁图标可查看指纹、批准或撤销加密设备。账号登录会话单独管理 |
| 原生语音 | 聊天区麦克风需显式授权，停止后可试听。确认发送时检查 256 KiB 限制，加入密文待发队列 |
| 正式本人导出 | 设置→独立任务页，原创建／取消body耐久、纯查单与明确重试、RAM短票及私有ZIP→系统CreateDocument；已纳入本次完整构建，5原生方法仅编译，系统保存／HTTPS待验；历史16 JVM证据仍绑定原输入 |
| 通知 | 默认关闭，可经系统权限授权开启进程内本地通知；通知固定隐藏会话名和消息正文，不依赖第三方推送 |

这是第一阶段的端侧实现切片，不代表完整 I 五端或 243 项验收。[聊天附件](#android-e2ee)原件上限 256 KiB。以下是旧语音队列的历史验收记录。[原生录音与耐久队列报告](../../../../.项目相关报告/实现进度/20261117-Android原生录音/README.md)说明十语三主题、明确发送前的cache预览与发送后noBackup唯一原件责任。离开／后台／原身份变化停止录制并清暂存，已耐久任务保留原件并冻结资格；对象ID先耐久再同clientMsgId进入原Room Outbox。账号completed与已验证global的永久floor阻止旧进程晚写，映射冲突保外层清理责任。当前145完整候选已覆盖这些源码编译和7项纯规则，18项文件／API及3项真实录音仪器仅编译；初始131输入／33 JVM／旧双APK保持历史范围。已发送消息的本产品续点／倍速、录像、服务器消息事件推送、后台远程通知、RTC、地图、支付、产品SDK与E2EE仍分别按现行需求实现与验收。

此前[全项目回归](../../../../.项目相关报告/测试/回归/20261116-全项目回归/Android-HarmonyOS.md)的3e72d039应用／76826edf测试与16 JVM保持原输入范围，不替代后续新增功能验证。当前本人主动改密已经源接设置与未登录时可达的原任务页，证据独立见[改密报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS改密.md)；账号注销与完整群治理现已分别落盘，限定验证见[注销报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS注销.md)和[群控报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS群控.md)；普通端迁移继续按独立合同实现。系统保存／真实HTTPS的旧未验边界保持。

改密的非秘密 `OwnPasswordIntent` 保存原nonce、实例／本人／设备／family／epoch及状态；不写密码、OTP、请求密码摘要或AT。首次只在当前family下准备，匿名纯查原结果后才允许原POST；unknown／pending恢复只能重输原密码对查询，明确点击才重试同nonce，不借后来登录的AT。完成结果先保存公开回执，仅清匹配旧family的安全凭据并退出，changed旧family在重启时继续被阻止；不自动登录、不改消息Outbox或迁移旧待发。页面离开／后台清输入，普通业务捕获的旧owner也受暂停围栏。十语、三主题、空态／重载及20项逐页列表沿用原生控件。

已登录的会话在前台连接 WSS，收到提示后用 Room 的持久游标通过 HTTPS 补拉。断开后回到有界轮询，后台退出时释放连接。普通消息可用缓存准入离线入队，待发消息的检查与重试共用原消息 ID。私聊底部工具面板有一对一 WebRTC 视频通话入口，通话页资源经已验证的实例 CA 获取。API 37 模拟器已验证 WSS、离线原单流程及私有 CA 下的通话页桥接。实际移动设备音视频见专项验收。[资产盘点](../../../../.项目相关报告/资产盘点/README.md#single-node-sync-webrtc-assets)

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">二、构建与运行 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

看到[部署就绪提示](../../../../.需求/IM需求明细表.md/IM需求明细表.md#mobile-build-handoff)后，在 [**Android Studio**](https://developer.android.com/studio) 手动运行 Debug。部署脚本不启动客户端。[Gradle 构建](./app/build.gradle.kts)默认从本期 `../../../../.jobsim-local/mobile/` 读取 `部署地址.json` 和 `信任证书.crt`，核对地址、部署身份、证书有效期和 SHA256 指纹后写入 `BuildConfig`。已有连接优先，首次信任仍需在应用内核对确认。正式部署只有地址和身份。Release 不嵌入调试地址或调试 CA。

其他部署主机可显式传入 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 指向公开 `frontend-build.json`，Debug 可配合 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE` 指定公开 CA。也可用 `JOBS_IM_DEPLOY_STATE` 指定实例目录。显式收据优先。无有效收据时正常构建停止，独立开发和隔离测试可用 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1` 跳过自动读取。

源码锁使用 AGP `9.3.1`、Gradle `9.5.0`、Kotlin Compose Compiler `2.4.20`、Compose BOM `2026.09.00`、Room `2.8.5` 与 sqlite-bundled `2.7.1`，minSdk26／target37。当前机器复用了用户级 Android SDK/API37、JDK21 和 Gradle；源码与安装包不包含 SDK。此构建锁与需求内后续目标 AGP9.4／Gradle9.6分别记录，不能称已验同版。

```sh
./gradlew :app:assembleDebug :app:testDebugUnitTest
```

Android Studio 打开本目录，选择已准备的 API26+ 设备或模拟器。SDK 从 `ANDROID_HOME`／`ANDROID_SDK_ROOT` 或 IDE 的本机配置取得；不要把本机路径提交至源码。Gradle 下载缓存位于用户级目录，`.gradle/` 是工具必要的本工程元数据，`app/build/` 为可再生产物；测试入口会把 APK 导出到 `Dist/JobsIM-debug.apk`。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">三、服务与数据 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

先从可信部署终端取得 HTTPS 地址、部署 ID 与证书／CA 信息，点击“连接服务器”核对身份后注册或登录。禁止 HTTP、userinfo、秘密查询参数和跨域重定向。局域网本地 CA 可通过系统文件选择器导入，再与可信部署终端比对展示的 SHA256 指纹并明确确认；信任只影响当前实例的 `SSLContext`，仍校验主机名、SAN 和到期时间，不修改系统信任。

会话令牌不进入 Room、普通偏好或日志，使用 Android Keystore AES-GCM 密封到排除备份的私有目录；冷启动先验证原部署 ID／restoreEpoch，再以 /auth/context 和 /me 恢复本人身份；验证失败不会进入另一账号。`JobsIM-live.db` 按可信连接档案、部署及账户隔离正式数据。正式写入先落 pending，并持久绑定创建时 restoreEpoch、本人 membershipGeneration 和不透明 sendAdmission，再用原 clientMsgId／原完整 payload 提交；超时保留待发。新意图仅取可信 Conversation 快照，旧待发绝不补最新资格；先验证 bootstrap.send_admission=true，避免向旧服务提交缺快照队列。SEND_ADMISSION_CHANGED 永久冻结原行，不换 ID 或 token 自动重发；已提交原 ID 只按服务端当前读取资格对账。bootstrap恢复代际改变时冻结旧待发、隔离旧缓存并要求重新认证，不换ID补发。已验认证 APK 为 Room schema8；当前同步源码为 schema10（历史 V8→9 已有设备验证，本轮 9→10 已核主机 SQLite，设备迁移待验）。原迁移链：1→2 添加原 epoch，2→3 添加字符串序号／不可用占位、会话状态与原操作表，3→4 添加草稿修订号，4→5 添加原成员代际／sendAdmission（旧行留空），5→6 添加结构化提及／提及草稿和独立正文版本（旧正文版本留空兼容读取），6→7 添加引用式转发及原完整意图字段（旧行不补凭据），7→8 添加 native_scopes 原子设备空间交接及晚到旧写入冻结；新源码8→9添加同步记录、消息持久guard、按对象ID清理索引并遮蔽旧received forward正文，不改原pending／frozen payload；不使用破坏性迁移。真实 schema2→8 升级、数据库关闭重开、超大字符串游标／版本、原消息回执对账及未读去重已有独立模拟器验证；完整灾备恢复仍须专项演练。Room 使用 bundled SQLite、WAL 与 `synchronous=FULL`；这是实现配置，断电、完整设备收讫与清云资格仍须专项验收。


原生刷新须服务端 `auth_refresh=true`。完整 AT／RT／family／字符串代际／期限／来源／设备／实例绑定以 Keystore AES-GCM 密封并通过 AtomicFile 同步、原子替换；仅安全库和 Room 设备空间交接都完成后发布凭据。普通偏好只持非秘密原认证 requestId／用户名／前序链，以及刷新 unknown／提交回执，不存密码、OTP或秘密摘要。只有业务401 `ACCESS_EXPIRED`触发同档案单航班刷新；原业务完整 body／操作ID不改。刷新丢响应、503／解析未知或安全保存失败为持久 unknown，不自动重用旧RT。显式重新验证输入当前证明，新的关联意图冻结完整 `previousRequestIds`；多层退休须实时 `auth_retirement_chain=true`，已发原body不补字段，不凭本机经过300秒改nonce。

新协议空间绑定 profile／部署／user／personal来源／epoch／device(session)。刷新保持同device空间；新认证或重新验证换device，事务冻结旧Outbox，晚到旧空间enqueue也只能冻结并保留原payload及草稿，不自动搬移或发送。安全库已存但数据库交接未完可在重启后凭提交回执续接。旧单AT不升级成RT；无刷新能力的旧服务只保留原AT只读／显式退出及登录，已有新协议未知意图不能降级为旧登录绕过。新信任实例必须重新核对自己的CA／部署身份，不复用已清理环境的凭据。

旧版转发（现已停用新写）须实时 `forwarding=true` 及 `send_admission=true`；旧缺原 body／proof 的记录冻结，不补最新资格。明确成员／历史读取拒绝、源／资格版本变化永久冻结；503 保留未知。打开会话、刷新和重回前台时精确重投影缓存的转发消息，暂时无法核验也清正文／URL，不能只依赖消息事件；不可用来源的本机缓存附件一并清理。媒体只从当前实例同主机／端口的固定 `/api/messages/{forwardMsgId}/attachment` 鉴权路径读取，不暴露源 attachmentId。正式本人导出入口见[本轮候选](#personal-export)，forward只出占位，不提供临时source proof导出；当前构建不代表真实交付已验。

本机搜索与收藏结果绑定原账户、epoch 和会话条件；切换条件清空旧分页，晚到回包不能串入新账户。结果选择走精确 GET，不依赖会话目录前 100 条；退出后重入只能看到新资格允许的原文，拒绝时清除对应旧预览。群公告只保存原 requestId／原版本／成员与角色代际再写入；角色反复转让不会给旧待发补新资格，QUALIFICATION_CHANGED 永久冻结。@所有人和公告新写须实时 role_admission=true；旧服务或旧缺角色快照只能只读核对原结果。

网络故障时显示离线提示并保留当前账号的正式历史和 Outbox。恢复连接后重新同步服务端数据。切换实例会隔离上下文；后台权限始终由服务端判定，客户端动作失败不会先伪改正式状态。

接口唯一来源：[后端契约](../../../服务端代码/Go/接口契约/README.md)。测试源码与运行入口：[Android 测试](../../../../.测试/前端/Android/README.md)。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">3.1、权威同步限定验证</span><!-- jobs-toc:heading-end -->

2026-11-16权威同步检查点使用schema9与原生snapshot／changes消费；该轮独立产品包SHA为978b9f9c54e4fa22b8adbc92211610f10cb8238bf297c83bfa4517de922f7d08，仅归档在中央构建子项，不代表本页首屏最新145输入。下方canonical e295认证APK保持原字节。页面进入、刷新及原有五秒轮询，在实时 `authoritative_sync=true` 或本空间已持有同步责任时走新协议；缺能力、缺页、未知投影或身份变化不会回到旧 history 轮询。未完成首次安装前隐藏 cloud 视图，用户可用原刷新入口重试。真正无同步责任的旧服务保留既有只读路径。

Room 的 `sync_records` 按 profile／部署／本人／personal来源／epoch／server device 隔离登记原 storeGeneration、登记 requestId、原 snapshot request、完整 manifest、页引用与原始 envelope／SHA、origin 去重、连续 cursor、分类水位和持久 guard。分页完整核验、final validate 及首批 changes 当前权限确认后，当前消息、对象投影、未读、原 Outbox 查单证明与 cursor 在同一 Room 事务提交。后续增量每轮至多500条连续事件，再沿原 cursor 继续；这不是合格设备 ACK，`qualifiedAck`／`after_receipt` 仍关闭。

未知保留原 requestId、暂存引用及隔离区旧普通正文，不把缺项当删除；stage 不存正文，受控 forward 正文与 proof 只在 RAM 精确 GET 后展示。schema8→9 同时遮蔽旧 received forward 正文，保留原待发 payload。明确 global 在本 profile／部署／本人下遍历当前、旧 device／epoch 与 retained holder 清正文／附件缓存，并永久拒绝可用回包复活；临时不可用仅为占位。普通发送的成功响应和只读原完整 body＋route `message-results` 才可提供 ACK 证明，Room 提交时再比原意图；同步见到相同 opaque clientMsgId（UTF8 8–128字节，非 UUID）不能消队列。辅助查单503／网络未知／不完整200为零证明，不阻塞已验证 global 提交，也不创建消息。global另在同事务持久排队清理，启动及后续空增量仍续清本机媒体／通知；文件删除失败保留意图，retained映回原缓存路径。未知Outbox的原始body不因无关联的global被改写或虚称擦除。

本轮应用／测试APK构建通过，JVM10项（新增4＋原6）通过；仪器10项（8同步＋1旧Api身份＋1可靠原schema8迁移）通过，均无失败／跳过。V8原件三方SHA一致，使用独立UUID数据库验证原列／原payload逐字保留、received forward遮蔽及无同步资格假继承。自有事务统一由同协程BundledSQLite IMMEDIATE writer承载，不回退系统driver。完整真实HTTPS、高容量、UI及平台组合仍待验证。[本轮检查点与原认证输入归档](../../../../.项目相关报告/测试/前端/Android/20261116-权威同步/README.md)单独记录，不将旧6＋10结果套用到新源码。服务端 read／cloud drafts／偏好、合格 ACK、正式导出／账号注销／端迁移仍为 I 阶段未闭环项。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">四、验证边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`Dist/JobsIM-debug.apk`继续保留访问刷新历史基线，独立副本为`Dist/Baselines/20261115-native-auth-refresh-debug.apk`，SHA256 `e295688485e0caa73932670e48da227eae804108416625b62fba5b0e01cee8b3`；它没有被本次145完整候选覆盖。访问刷新当时安装读回相同；权威同步历史另在专用模拟器安装978中间包，两包与各自报告逐字节匹配。认证历史为6 JVM＋10仪器，旧转发／搜索等报告各对应自己的独立基线，计数不跨轮相加。访问／刷新家族证据见[访问刷新限定报告](../../../../.项目相关报告/测试/前端/Android/20261115-访问刷新/README.md)，转发见[引用转发限定证据](../../../../.项目相关报告/测试/前端/Android/20261115-引用转发/README.md)，搜索／收藏／提及／公告见[搜索协作限定证据](../../../../.项目相关报告/测试/前端/Android/20261115-搜索协作/README.md)，发送准入见[发送准入限定证据](../../../../.项目相关报告/测试/前端/Android/20261115-发送准入围栏/README.md)，更早功能及截图见[基础闭环基线](../../../../.项目相关报告/测试/前端/Android/20261115-基础闭环/README.md)。最新145输入的46 JVM与双APK仅为本次编译／规则验证，未安装、未设备仪器、未签名发布；完整账号删除／派生源生命周期、合格设备ACK、清云、受控迁移／导出及安全恢复仍须专项验收。原生录音专用stable-upload-v1已源接并编译，真实HTTPS丢响应对账待验；普通选文件上传仍走旧入口，不冒充已获本片耐久责任。本地缓存不等同权威备份，后台进程退出后轮询与本地通知停止。

官方依据：[AGP9.3 支持矩阵](https://developer.android.com/build/releases/agp-9-3-0-release-notes)、[Room](https://developer.android.com/jetpack/androidx/releases/room)。设计采用记录见 [PRODUCT](./PRODUCT.md) 与 [DESIGN](./DESIGN.md)。

## 五、<span id="self-state">本人状态与旧版云草稿（云草稿已停用）</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

S2 继续使用 Room 9 引入的 `sync_records`。Room 10 仅向消息表添加排序字段。S2 需要实时 `sync_self_state=true`，登记明确携带 `schemaVersion:'2'`，响应、coverage、manifest 与 sync owner 水位逐项核验；同一个物理 storeGeneration 不变，原 S1 control 独立归档，S2 使用独立登记 nonce／stream／cursor。已有 S2 责任后能力缺失会限制云视图，不退回 S1 或旧 poll。没有该标识的旧服务保持 S1，不向固定旧实例探测登记 S2。

| 原生入口 | 默认与行为 | 持久化／生命周期及源码 |
| --- | --- | --- |
| 会话“我的同步状态” | 仅本人阅读进度、服务端精确未读及本机缓存计数，明确分开；旧成员读点显示为保留 metadata | `SelfState.kt` 严格字符串 counter／principal／来源／epoch；投影和连续 cursor 同 Room writer 事务 |
| 屏幕真实可见消息 | 停留后仅提交当前可读真实 ID，不以最大序号宣告整段已读；未见洞和手动未读不被清除 | `MainActivity.kt` 可见列表观察；`SelfStateModel.kt` 按成员 generation 冻结原观察，原结果确认后只移除相应本机未读 ID |
| 会话显示操作与列表筛选 | 手动未读单独 generation；置顶／一天静音／归档／隐藏；列表保留显示归档和隐藏会话入口 | view CAS 原请求入 `self-intent`；静音实际抑制本地通知；隐藏／归档不改变正文权限 |
| 设置字号 | 小／标准／大接本人偏好；主题／语言仍本机，不宣称云同步 | 活跃 S2 用当前 GET／CAS；失联保原意图；未认证及旧服务沿用本机偏好，不自动上传旧值 |
| 云草稿面板（旧版） | 另需 `cloud_drafts=true`；显式保存、载入、清除及独立文字恢复，不自动覆盖编辑框／自动发送 | 原独立文字、CAS、da1 与 dr1 原许可入原意图；草稿投影仅引用，不存 quote／临时许可。载入时精确核原消息，输入修订变化拒迟到替换；正式消息 Outbox 不改 |
| 待确认操作 | 首次先耐久保存原 route／method／body／nonce；未知先原 body 只读 `*-results` | 404 不当成功，只有用户明确操作且查无结果才同 ID／原体重试；CAS／资格拒绝冻结原记录；`current=false` 不覆盖当前值，之后精确 GET 当前。reset／切账号／实例／成员／epoch 有围栏 |

本轮实现与验证记录见[独立 S2 报告](../../../../.项目相关报告/测试/前端/Android/20261116-S2本人状态/README.md)。本轮产品5774已编译，JVM11／同包原生23／新E2真实HTTPS与UI3分别通过，六个新family明确关闭。5张原帧已查看，过渡帧不作为稳定终态视觉证明；物理设备、全部语言／主题组合、完整 I 及 qualified ACK 仍未验收。严格支持RFC3339数值时区但不改原body字符串；旧认证／S1报告不追认新源码。

## 六、<span id="personal-export">正式本人导出（本轮候选）</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

设置页增加原生“导出本人数据”入口和独立任务页面，继承十语、三主题、字号及系统返回。列表明确只展示本机这份Room空间记录；完整空态与重载始终可达，不用本地JSON或演示ZIP替代正式包。创建前实时核实例／epoch／`chat_export`，原create与独立cancel body／nonce／SHA先入 `sync_records`，绑定当前family／device／已有物理storeGeneration。未知只读原完整body查单；只有用户明确重试且查无结果才原ID同体提交，不改正式消息Outbox。能力撤回仍可核对与取消原任务，禁止新建／下载。

`SessionApi`与`SyncGuardApi`的新增流式下载保持原认证／身份围栏，AT／RT与下载票不进Room，票只走RAM header。ZIP写入排除系统备份的私有临时目录，最多1GiB、目录最多32MiB；完整目录校验及文件／父目录fsync后才调用系统CreateDocument。保存前再次重验当前权限、私有文件长度／SHA与完整ZIP，再写所选描述符并同步。取消选择明确“未保存”，失败尝试删除本轮新文档并提示检查不完整文件，不冒充外部存储或断电验收。外部已保存ZIP不受后续服务器清理控制。

关闭页面／切换身份会中止流和清本轮私有文件；进程重启只清本模块自有命名的孤儿暂存，不删除用户外部文件，当前活跃文件受进程内登记保护。本轮主／测试包构建及16 JVM（含5新导出反例）通过，5原生注入方法仅编译；App1588c450与test76826edf只在[独立报告](../../../../.项目相关报告/测试/前端/Android/20261116-正式本人导出/README.md)归档，未替换e295／5774旧证据。未安装或启动AVD，系统保存／目录fsync及真实HTTPS仍待验，完整I与243项状态未改。



本轮追加能力撤回与恢复代际反例：旧原单允许匿名纯查询；全部续跑必须重新通过能力门禁，404 未建立原单须由原家族 AT 创建。更新验证为鸿蒙15项主机通过、两端应用与测试包重新编译；Android新增第5项 Room 反例仅已编译，未执行设备测试。


本人注销入口在设置中，退出后仍可查原责任／重新验密码或恢复码取得受限查询／取消证明。原nonce、family／device／epoch及取消nonce仅持久非秘密元数据；unknown先暂停普通API／RT，禁止借后继family创建原单，prepared后依赖403不解闸。completed后按原本人前缀清Room各epoch数据与有归属索引的私有附件／导出暂存，不删其他账号或用户外部文件。25项JVM通过，app／test APK编译；新增注销5项、改密6项Room方法仅编译，未执行设备。见[注销报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS注销.md)。


## <span id="jobs-toc-heading-12" data-jobs-toc="v2">群治理与邀请</span><!-- jobs-toc:heading-end -->

群成员页→“群治理与邀请”，设置→“通过分享码入群”。`GroupTools／GroupScreen／GroupText`接群禁言、普通成员发言间隔、人数上限、管理员角色、个人禁言、群主转让／解散、独立治理恢复、邀请码创建／撤销／复制、审批和三类50项UUID分页。群主／管理员不受普通成员全员禁言与发言间隔限制；恢复只在服务端`canRecover=true`显示并使用RAM OTP／step-up。危险操作确认时冻结所见版本及actor、target原MG／RG，冲突由用户重新加载后新建，重试不默默重基。

公开原责任保存到Room的`sync_records/group-operation`，按本人／部署隔离；原nonce结果GET先查，只有明确404且用户显式重试才发原body。原namespace／device／family精确匹配才可续，旧行缺family不补原资格；旧restoreEpoch只能查原结果；未知写入先标unknown，不把依赖403当未创建。统一分享码`JobsIM-Invite-1:<标准Base64 UTF8 JSON>`绑定部署，token只留RAM与用户明确复制的剪贴板，原入群仅存nonce+inviteId；重启后重输同码续原单，pending申请明确显示待审批。页面离开／后台、角色撤回清内存邀请，迟到身份不发布。十语37键、三主题、完整空态／重载沿用原生控件。

[群控限定报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS群控.md)记录20项Harmony服务／SQLite桥反例、28项Android JVM与两端原生编译；新增7个Android群控Room方法和54方法Hypium均只编译，未执行设备或真实本端HTTPS。旧包和历史结果不追认当前源码。


2026-11-17后增取消门禁源码：unknown取消先纯查询，同原cancelVersion才允许用新证明明确续同nonce；旧缺版本记录与查询新版都保持只读，不静默补资格。十语新增先查／冻结说明。当时新增Harmony4主机反例（目标16）、Android4 Room方法（目标9）及Hypium3方法（目标57）受低于4GiB磁盘门禁限制尚未编译／运行；本次Android完整候选已纳入全部9个注销Room方法编译，仍未设备执行，Harmony结果另按该端报告。旧APK/HAP及先前12主机结果不追认增量。见`.项目相关报告/实现进度/20261116-剩余能力闭环/注销证据/取消原版本新增源码待验.json`。

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>


2026-11-17普通个人历史迁移已新增源码入口、原请求耐久、配对／发送／只查／接收／撤包、独立可读历史与原件保存；40键×10语言沿现有三主题。前期UI及文件／global清理未编译记录保留在[两端普通迁移报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS普通迁移.md)；本次Android145完整候选已编译当前Migration与Receipt全部源并执行6项MigrationRules，通过不等于qualified／cold-target协议或设备文件实测。[整合源码范围核对](../../../../.项目相关报告/实现进度/20261117-Android原生录音/完整候选验证-20261117-132316-e249461a/整合源码范围核对.json)列出精确源位置／SHA与测试范围；普通迁移、收讫及Harmony的运行验收仍分别记录。

取消增量另有[Harmony16项实际host](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/注销证据/HarmonyHost-fMtui1/结果.json)；该轮输入冻结不包含后续迁移表清理增量，Android9 Room／Hypium57仍未在新包执行。


旧版迁移／逐store收讫记录（现已暂停迁移新建）　Android150输入、54 JVM通过，双APK9660aa38／7b3f14b4构建并设备读回一致；105仪器逐项核齐，本地102为86通过／16明确Assume跳过，同包另3真实HTTPS通过（S2／草稿／UI），0失败。迁移3、注销9和Receipt真实Room／文件4亦独立16／16通过。Harmony迁移22／receipt23／sync36 host，70输入双HAP5ecddaa4／7f71c4d5成功，63 Hypium仅编译。修复可信OS root别名、同physical probe与迟到global，移动端按本次bytes＋64MiB reserve判断；宿主4GiB门禁保持。默认不开自动收讫、不授生产资格，未知只查原单；真实迁移／receipt HTTPS、管理员矩阵、物理断电及Harmony设备另验。详见[逐store限定报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS逐store收讫.md)。
