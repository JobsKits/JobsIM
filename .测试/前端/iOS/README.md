# JobsIM iOS 原生测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
  - [从登录页验证加密聊天和自动已读](#encrypted-phone-flow)
- [一、可执行测试](#native-tests)
  - [1.1、部署地址文件选择器夹具](#deployment-address-import-fixture)
  - [1.2、头像相册夹具](#avatar-photo-library-fixture)
- [二、证据与边界](#native-results)
- [三、当前纵向闭环验证](#jobs-toc-heading-7)
- [四、头像、文件选择器与普通本地副本](#native-completion-round)
- [五、原始发送准入与冻结](#send-admission-regression)
- [六、搜索收藏、结构化提及与群公告](#native-search-interactions)
- [七、普通转发与实例围栏](#native-forwarding)
- [八、认证刷新与家族隔离](#native-auth-refresh-build)
- [九、权威快照与增量验证检查点](#native-authoritative-sync-build)
- [十、本人状态原生界面续写](#personal-state-native)
- [十一、正式本人数据导出源码](#jobs-toc-heading-15)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：131（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 宿主测试源码外置，测试 target 由[原生工程生成器](../../../项目代码/大前端代码/移动端代码/iOS/Scripts/GenerateProject.rb)挂载。组件测试随各自的本地 Pod 维护。不改模板或第三方测试，不以局部通过代表243项全量验收。

[端到端加密实现](../../../项目代码/大前端代码/移动端代码/iOS/README.md#sealed-chat)与 [MacOS 离线验证](../MacOS/README.md#offline)共用协议代码。[真机验收](#encrypted-phone-flow)已覆盖本机重启、私聊文件和本机搜索。换机审批、撤销及群聊附件仍需分项实测。检查旧原单为纯文本或仅带 `JIM1.` 前缀时，请求不得离开设备。旧上传、云草稿、转发引用和普通迁移测试记录属于切换加密之前的版本。

### <span id="encrypted-phone-flow">从登录页验证加密聊天和自动已读</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

**2026 年 12 月 31 日验收**　iPhone 13、iOS 27.4，本期实际登录后完成私聊、三人群、2,084 字节私聊附件、重启后读历史、本机搜索和退出。本人已读提交 7/7 成功，两个会话的已读操作和游标均已落库。原生定向测试 114/114，界面流程 1/1，均无跳过。新群创建后首条消息、公告本机预览由原生测试核验。未单独点击公告弹窗，未测试群聊附件、换机或生产环境。项目本地报告位于 `.项目相关报告/测试/前端/iOS/20261231-加密会话/`。

另在一期 iOS 27.0 模拟器完成同一登录和文件收发流程。重新启动独立的 iOS 27.3 模拟器并在本次模拟器本机文件目录准备测试文件后，该流程通过。此前曾遇到点击会话或文件夹后界面不响应。以上模拟器结果单独列出。

1. 使用[本期网关](./真机联调/gateway.py/README.md#run)创建独立的测试实例、两个 Web 协议对端和一个专用登录账号。手机和模拟器分开建实例。正式账号、生产数据、常用手机上的已有 App 数据均不参与。准备专用小文件 `JobsIMProbe.txt`，让网关从 `IOS_FILE` 读取同一份文件。
2. 在独立工程副本构建 Debug。将 `ready.json` 中的 `url`、`deploymentId` 与 `mode=debug` 写入本地构建收据，用 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 和 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE` 指向收据与公开 CA。私钥只供本次网关使用。将测试文件复制到测试 App 的 `Documents` 目录。
3. 使用 [PhoneFlow](./UI/IMUITests.swift) 运行 `JobsIMUITests/PhoneFlow/testEncryptedRoundTrip`，模拟器使用 `testSimulatorEncryptedRoundTrip`。只给测试运行器的私有测试配置设置 `JOBS_IM_PHONE_READY`，值为 `ready.json` 的内容。不要给被测 App 传入登录态，不要把口令放进命令行、工程、截图或共享测试结果。没有隔离配置时跳过此项。
4. 确认登录成功，收到私聊和群聊初始消息，分别发出消息并看到对端解密后返回的回复。用系统文件选择器发送指定文件，收到 `FileOK` 后重启 App，检查历史、本机搜索与退出。核对[网关记录](./真机联调/gateway.py/README.md#verify)中的签名、密文、文件名和摘要，以及两条初始消息的已读操作和游标。界面没有显示重试按钮只能作为其中一项证据。
5. 按[清理步骤](./真机联调/gateway.py/README.md#cleanup)退出，删除临时登录文件、测试配置和含凭据的原始日志。仅保留脱敏记录与专用测试会话截图。

**原生回归**　[已读并发测试](./IMPersonalStateTests.swift)覆盖空同步、权限与成员变化、快照、其他写入和事务中的版本复核。[发送准入](./IMSendAdmissionTests.swift)与[消息列表](./IMMessageListTests.swift)中的联网用例要求网关设置 `IOS_TEST_REGISTRATION=1`，测试宿主设置 `JOBS_IM_NATIVE_SEALED_TESTS=1`。不要设置 `JOBS_IM_SYNC_INJECTED_TESTS=1`。缺少服务、部署身份不一致或密钥验证失败都应报错。独立模式通过真实会话和对端核对服务端结果，旧库升级与跨进程界面验证仍需分别运行对应的准备和核验步骤。

## 一、<span id="native-tests">可执行测试</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[语言资源测试](./IMCompletionTests.swift)逐项核对十种语言的键、非空文案和格式参数。[界面测试](./UI/IMUITests.swift)从登录或个人中心进入设置，切换十语和系统偏好，检查重启恢复、切换语言后仍在设置、悬浮球与原聊天可用。

[找回与改密测试](./IMCompletionTests.swift)的 `testRecoveryAndPasswordChangeUseInstanceMinimum` 核对 NFC 规范化后的 3、4 个字符边界及默认 15 个字符的限制。[登录与注册](./UI/IMUITests.swift)的 `testRegistrationGatesSubmissionAndShowsInlineMismatch` 验证登录按钮禁用条件、注册卡片和密码错误反馈。在无已保存连接的独立模拟器上，用无配置包和随包调试地址及公开 CA 分别运行 `testRegistrationPreviewBeforeConnecting`，核对 15 与 4 的输入下限及切换地址后的隔离。`testRegistrationRechecksShortDebugPasswordBeforeSending` 让回环服务先声明 4，检查 3 个字符提示错误、4 个字符及一致的确认密码允许提交，再切换到 15，检查两栏报错、按钮禁用且服务未收到注册请求。[凭据用例](./IMAuthCredentialTests.swift)验证五位图形码保留前导零，出现 `CAPTCHA_INVALID` 后可提交新挑战。[控件用例](./IMCompletionTests.swift)检查两种绑定的开关组合、占位图标、重发计时及已验证状态。在没有部署或登录记录的专用模拟器上，`testRecoveryAndRegistrationStayInOwnerWindow` 通过本机回环地址验证客服在应用内打开、关闭后返回登录，并模拟注册成功后窗口切换和绑定提示。`testSimulatedSMSKeepsBindingWithoutUnavailableNotice` 检查手机绑定开关启用后，输入框能接收非数字字符，完成后提示已保存且未验证。[区号选择与国际号码](./IMCompletionTests.swift)检查 245 项地区数据、系统默认与回退、同区号地区、跨语言筛选和粘贴拆分。专用模拟器上的 `testDemoProfileBirthdayAndSeparateEmailFields` 检查档案手机号区号选择和增删。上述用例不发送邮件或短信。

[注册图形码](./UI/IMUITests.swift)使用模拟器内的回环 HTTP 服务和 Go 渲染的三张 176 × 60 PNG 样本，无须配置实例或账户。执行 `testRegistrationCaptchaRendersRefreshesAndClearsExpiredInput` 检查首次提交空字符串 `previousId`，点击及到期换图提交上一题 ID，兼容微秒与整秒 UTC 时间。第二题将有效期缩短到 12 秒。逐题比对截图与样本中的深色像素，检查前导零、旧输入清空、页面不显示“过期”和两条新占位文字。结果包保留首显、手动换图、到期换图及密码按钮截图。

`testRegistrationCaptchaRetriesAndRefreshesOnForeground` 首次返回 503，点击重试后将应用切到后台，确认到期后回前台再换图。[紧凑布局测试](./IMCompletionTests.swift)的 `testCompactRegistrationHintsAndPasswordButtons` 在测试进程内临时切换默认字号和最大字号（`fontScale=4`），结束后恢复。按 320 pt 屏宽下的 184 pt 确认密码框和 102 pt 验证码框分别测量含图标的中文占位文字，并核对清除与显隐按钮各自至少 44 × 44 pt 的独立触控区域。

<span id="ios-duo-layout">**[iPhone Duo 折展](../../../.需求/IM功能验收表.md/IM功能验收表.md#ios-duo-layout)**</span>　[气泡单测](./IMMessageListTests.swift) `testChatTextUsesAvailableWidthAfterResizeAndReuse` 覆盖宽窄切换、时间行、手动换行与复用。[界面测试](./UI/IMMessageListUITests.swift)检查导航留白、悬浮按钮吸边、字母索引避让及键盘弹起时的短句行数，另测[长按消息和表情发送](./UI/IMUITests.swift)。消息行变宽与设备实际折展[分别记录](../../../.项目相关报告/资产盘点/README.md#ios-duo-layout)。

当前工作树的[跨端回归](../../../.项目相关报告/测试/回归/20261116-全项目回归/iOS/README.md)在独立 iOS 27.2 模拟器完成 65 项本地原生测试和 1 项演示 UI，同轮 0 失败／跳过。`IMSessionTests` 增加有效明暗 trait 下的文字／背景与白字实心底对比度反例；原 64 项与首轮 UI 原件另存，不相加。当前切片无真实服务／系统保存／真机验证，后续各节保留其原历史范围。

<span id="pod-stability">**本地 Pod 稳定性测试**</span>　完成[依赖安装](../../../项目代码/大前端代码/移动端代码/iOS/README.md#pod-groups)后，在 [**Xcode**](https://developer.apple.com/xcode/) 中打开 `JobsIM.xcworkspace`，选择下列 Scheme 和模拟器，按 ⌘U 分别运行。每组只测试所属组件，无需登录或连接服务。运行宿主 `JobsIM` Scheme 时需另行选择组件测试。

| Scheme | 验证范围 |
| --- | --- |
| [JobsIMCore-Unit-Stability](../../../项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsIMCore/Tests/JobsIMCoreStabilityTests/JobsIMCoreStabilityTests.swift) | 超大游标比较、恢复代次隔离与非法前导零 |
| [JobsIMStorage-Unit-Stability](../../../项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsIMStorage/Tests/JobsIMStorageStabilityTests/JobsIMStorageStabilityTests.swift) | 临时库重开后重试同一条待发消息，拒绝同编号不同内容，测试结束清理 |
| [JobsIMTransport-Unit-Stability](../../../项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsIMTransport/Tests/JobsIMTransportStabilityTests/JobsIMTransportStabilityTests.swift) | 拒绝不安全的实例地址和指纹匹配的无效证书 |

**宿主测试**

<span id="message-recovery-tests">**消息可靠性回归**</span>　在独立模拟器中打开 JobsIM 工作区，选择 JobsIM 方案，设置 `JOBS_IM_SYNC_INJECTED_TESTS=1`，以本地合成数据执行下列测试。对照[窗口开关](../../../项目代码/大前端代码/移动端代码/iOS/README.md#message-recovery)和[实测范围](../../../.项目相关报告/测试/回归/20261225-消息可靠性/README.md)。

| 测试 | 重点 |
| --- | --- |
| [存储](./IMStorageTests.swift) | 旧库重开，原始正文、创建顺序、窗口接缝、可见已读及 2,000 行回放 |
| [权威同步](./IMAuthoritativeSyncTests.swift) | 首次快照和 20 个连续页、无进展、限流后断点、换号、读写分离与第 33 笔查单 |
| [待发和媒体](./IMDurableSendTests.swift) | 事务失败、重开、容量、上传原单、视频生命周期、预览订阅和内存回收 |
| [聊天列表](./IMMessageListTests.swift) | 在 300 行里向上阅读，追加 20 行并前插旧页，核对同一气泡与偏移。分别使用默认值、`--im-full-history`、`--im-full-reload` 运行 `testChatWindowAppendsWithoutRebindingAndKeepsReadingOffset` 并检查绑定次数 |

[真实附件恢复](./IMMediaTests.swift)单独运行。使用新建的回环 HTTPS 实例，向隔离模拟器测试包的 `SelfStatePublic.json` 注入本次地址、公开 CA 和指纹。测试进程设置 `JOBS_IM_NATIVE_MEDIA_FIXTURE=1`、`JOBS_IM_SYNC_INJECTED_TESTS=0`，运行 `testRealDurableAttachmentRestoresReceiptBeforeExplicitPublication`。核对查单后服务端仍无消息，显式重试后恰好一条并绑定原附件。用每页一个位置追平并重开核对。另运行 `testRealChatVideoResumesAndDeliversPosterAndLargeOriginal` 检查分片断点、首帧及原件。两期均通过，保留产品工程原夹具和用户实例配置。

<span id="system-call-tests">[系统来电检查](./IMLifecycleTests.swift)</span>。2026-12-25 在独立 Debug 模拟器使用无实例配置运行 `testVoIPRegistrationIsBoundToSignedApp`、`testVoIPInvitationIsBoundAndExpires`、`testVoIPAnswerRequiresCurrentRingingCall`，连同通话模式和权限回归共 5 项通过。核对沙盒环境、包名及令牌编码，拒绝未启用或环境不匹配的注册。覆盖实例、账号、设备、会话家族、代际、过期及接听时的服务端状态。模拟器不注册真实推送。个人团队签名回归另跑以上 5 项及消息状态、通话气泡、联系人刷新 3 项，合计 8 项通过。已核对禁用时不生成注册请求体，使用指定环境分别验证开发和生产的令牌编码。

按[接入说明](../../../项目代码/大前端代码/移动端代码/iOS/README.md#system-calls)分别检查 Debug 和 Release。当前个人团队的 iPhone 包须通过 `codesign --verify --deep --strict`，签名不含 `aps-environment`，成品 Info.plist 的 `JobsAPNSEnabled` 为 `NO`。用 `xcodebuild -showBuildSettings` 对照其他团队与手动开关。开启时须指向 `Dependencies/JobsIM.entitlements`，关闭时真机权限路径为空。模拟器始终使用原钥匙串权限。真机分别验证未配置回退、静音和权限中断。前台、后台、锁屏、系统回收后冷启动、用户强退分别记录。两台被叫设备抢答，另测重复、过期、对端取消、登出再登录和跨实例。逐次对齐服务端邀请、APNs 响应、系统上报、接听次数、双向音视频、退出与音频释放。仅记录脱敏结果，不能以推送服务受理判定接听通过。

[私聊与通话联调](./IMLifecycleTests.swift)只在未登录的独立模拟器上运行。Debug 构建应使用隔离服务的收据和证书，地址主机为 `127.0.0.1`。测试进程设置 `JOBS_IM_RTC_FIXTURE=1` 后，执行 `testDirectChatSendsOnceAndOffersBothCallModes` 和 `testCallPageLoadsWithIsolatedInstanceCA`。用例在该服务注册临时账号，通过聊天按钮验证发送、双端同步去重及两个相邻入口，验证当前好友在线指示、深浅色背景及连续拨号时拒绝设备权限后的关闭操作。来电测试从另一临时账号真实提交测试信令，接收端依次停留在联系人、消息列表和已暂停同步的聊天页，核对全屏转场、对方身份、接听前隐藏媒体描述、拒接结果与原页面恢复。运行结束后按隔离环境生命周期回收测试数据。

模拟器另测 `testMacCaptureThroughSimulatorWebKit`。使用同一隔离环境和临时账号，通过 Mac 助手的测试通道注入 400 Hz 样本与蓝色画面。检查预览画面像素、本地视频无音轨和全页仅一个远端音频播放器，并核对另一端收到邀请。不使用麦克风或摄像头，普通拨号和接听没有选择测试通道的入口。

`testCallPermissionsUseSystemStateOncePerInput` 注入系统授权状态，检查两次语音、两次视频、拒绝及撤销只按需请求。隔离的 `testConnectedVoiceSurvivesBackgroundAndRemoteHangup` 使用合成音源和第二个真实 WebRTC 连接，隐藏页面停止网页心跳，用临时账号维持对端。等待 48 秒，核对音频接收能量增加、通话未过期、对端挂断后关闭页面及采集。要核对操作系统实际切后台，可在出现 `JobsIM test voice connected in background` 后将这个独立模拟器切入「设置」，43 秒后切回 JobsIM。双方均为临时账号，测试不调用真实设备。

同一回环配置可执行 `testTerminalGETClosesVoiceWithoutWebTimers`、`testCallRecordSyncUpdatesOneBubbleForBothUsers` 和 `testGroupDirectoryShowsVisibleMessageAndItsTime`。分别检查网页定时器暂停后原生关闭、同一邀请重试和拒接后两端更新一条记录，以及群目录的消息时间、隐藏、入群资格变化和本地清空。`IMSessionTests.testCallBubblesPreserveDirectionOutcomeAndReuse` 检查来去电图标、普通文字与单元格复用。

仅经设备使用者明确同意后，可以在未登录的独立模拟器上单独运行 `testOptInMacDeviceInputLocally`。构建继续用回环收据，移除 `JOBS_IM_RTC_FIXTURE`，只对本次测试设置 `JOBS_IM_MAC_DEVICE_SELF_TEST=1`。允许系统权限后统计约 3 秒的音频包、峰值范围和可解码视频帧，不拨号、不保存或输出音画。默认跳过。

| 测试 | 实际验证 |
| --- | --- |
| [IMMobileDBProbeTests](./IMMobileDBProbeTests.swift) | 调试构建通过 [JobsMobileDB 本地组件](../../../项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsMobileDB@Pods/README.md) 在临时目录写入、关闭、重开及重投。核对回执和唯一记录，退出清理，不读取聊天库。2026-12-15 主应用隔离验证 1 项与原存储测试 11 项通过，组件在调试与发布配置各 2 项通过 |
| [IMStorageTests](./IMStorageTests.swift) | 账户／实例／恢复代次／演示隔离；同clientMsgId重复和异参；未知结果保留；接受确认与Outbox原子收口；SQLite重开；消息页与游标原子提交／版本及撤回防倒退；空列表替换与大ID字符串往返 |
| [IMMediaTests](./IMMediaTests.swift) | 真正原生AVAudioRecorder生成AAC/M4A；真实HTTPS上传、audio绑定、原ID重POST对账、鉴权下载SHA256一致、AVAudioPlayer播放状态 |
| [IMLifecycleTests](./IMLifecycleTests.swift) | 联系人接受／拒绝／删好友／拉黑／解黑／reopen与旧请求拒绝；群权限、代际移除、转让退出；头像操作对账／私有下载、举报去重；CA主机名／有效期／指纹／同源与无系统root拒绝 |
| [IMNotificationTests](./IMNotificationTests.swift) | 真实系统本地通知送达、默认隐藏正文、跨namespace拒绝；须先通过通知授权UI |
| [IMSessionTests](./IMSessionTests.swift) | 只读不入队、不消耗草稿；Outbox已提交才触发输入清空回调 |
| [IMMigrationServiceTests](./IMMigrationServiceTests.swift)／[IMMigrationTests](./IMMigrationTests.swift) | 普通迁移非秘密原责任先耐久、未知只查／明确原体重试、family／CV／秘密字段门禁；原manifest／message字节SHA、AES-GCM、整批对象与FULL档案事务。HTTP为注入，SQLite／CryptoKit为真实原生执行，当前轮次见[迁移报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS普通迁移.md) |
| [IMReceiptStorageTests](./IMReceiptStorageTests.swift)／[IMReceiptServiceTests](./IMReceiptServiceTests.swift) | 当前物理SQLite FULL／原bytes、完整原件fsync／目录及跨介质失败／global清理、明确本测与部署批准分离、原nonce只查／family门禁、自动正文协调及代码集合摘要。最终122方法全部通过，Storage8＋Service14在内；首轮111／11、合同修正轮112／10及所有失败原件保留。HTTP／前后台为明确夹具，真实SQLite／文件probe执行，真实HTTPS／系统UI另验，详[收讫报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/iOS逐存储收讫.md) |
| [IMSendAdmissionTests](./IMSendAdmissionTests.swift) | 原始载荷不变的旧SQLite升级、缺快照冻结、原ID／原快照重试、冻结UI不冒充接受、群与direct资格变化和旧无字段已提交事实兼容；新合同单独定向执行 |
| [IMMessageListTests](./IMMessageListTests.swift)／[IMMessageListUITests](./UI/IMMessageListUITests.swift) | 本人收藏／搜索分页、精确来源ACL、冻结原结果纯查询；结构化提及与全体提及、公告丢响应／重启查原操作、引用内容版本与原生交互 |
| [IMForwardTests](./IMForwardTests.swift) | 原引用Outbox、丢成功响应及首请求未到达、明确原ID重试、源版本重选／退重入、转发附件鉴权和离线清理、本地导出去敏、实例ID失配；与原生UI及真实对端确认分轮执行 |
| [IMCompletionTests](./IMCompletionTests.swift) | 真实设备撤销／恢复码单次消费；图片／视频／文件鉴权往返与陌生人拒绝；媒体不可达端点副本和401／删除门禁；头像复用／省略／换账户清图；本地导出去敏及实例隔离；一项真实API UI准备场景 |
| [IMUITests](./UI/IMUITests.swift) | 真正启动原生App、进入演示、输入发送和重启持久性；从设置切换黑夜／英文；本地HTTPS实例验证、随机测试账户注册／Keychain重启恢复、正式消息接受与真实历史回读；真实收件箱接受／删好友／群重命名／转让退出；系统通知授权及默认隐私 |

从仓库根运行。先把 `SIMULATOR_ID` 设为目标模拟器标识。只复测数据库时，使用第一条命令。第二条运行完整测试，需先准备下文的实例和夹具。

```sh
ruby 项目代码/大前端代码/移动端代码/iOS/Scripts/Build.rb --test "$SIMULATOR_ID" --only=JobsIMTests/IMMobileDBProbeTests --only=JobsIMTests/IMStorageTests
ruby 项目代码/大前端代码/移动端代码/iOS/Scripts/Build.rb --test "$SIMULATOR_ID"
```

账号切换回归使用独立的本地 HTTPS 实例和模拟器。[会话测试](./IMAuthRefreshIntegrationTests.swift)在两份会话间切换并验证目标撤销后留在现有账号。[界面测试](./UI/IMUITests.swift)检查仅登录卡片能返回原个人中心、注册与找回密码回到登录、认证页脚和后台状态隐藏、直接切换、非当前账号移除，以及多个账号和最后一个账号时左滑当前行共用退出确认。界面用例从 `JOBS_IM_ACCOUNT_SWITCH_UI_PROFILE` 指定的测试档案加载实例地址和公开 CA，`JOBS_IM_ACCOUNT_SWITCH_UI_ACTORS` 只提供本轮两个临时测试账号。档案位于测试 App 的 `Documents/NativeSelfStateEvidence/<UUID>-ui.plist`，匹配现有 `--ui-test-profile` 格式。只在一次性测试实例中运行，清理临时账号和会话后再归档验证材料。

基础旧证据使用JobsIM Native；当前严格信任测试使用全新的JobsIM Instance Trust模拟器，不能预装测试CA到设备系统信任。真实HTTPS测试需要本轮Go实例在`https://127.0.0.1:8443`就绪，其公开CA／server证书位于[Fixtures](./Fixtures)，固定指纹来源于受控实例。原生测试显式导入应用内实例配置；普通系统信任客户端必须拒绝该本地CA，不关闭TLS、不安装设备或Mac全局CA。更新测试实例CA须同步公开fixture和指纹断言，不复制私钥。测试用户名／密码运行时随机生成，不放入启动参数、源码常量或日志。UI测试通过Debug专用非秘密标记让App内部生成密码，避免XCTest的typeText活动回显；仍走真实注册及Keychain。系统“保存密码”浮窗正常关闭后重启App验证凭据恢复，首次注册后即时可访问性不据此判为通过。

### 1.1、<span id="deployment-address-import-fixture">部署地址文件选择器夹具</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

> 在隔离模拟器安装 JobsIM 测试构建并启动一次。用 `xcrun simctl get_app_container <模拟器UUID> com.jobs.im data` 找到应用数据容器，在其 `Documents/JobsIM-LAN-TEST1234/` 下放入以下文件。运行测试前在模拟器「文件 → 我的 iPhone → JobsIM」确认可选。

| 文件 | 内容 |
| --- | --- |
| `部署地址.json` | `{"url":"https://192.0.2.11:9443"}` |
| `信任证书.crt` | 一份测试用公开 CA 证书，可复用隔离环境的 CA 公开证书 |
| `Nested/JobsIM-Address-Invalid.json` | `{"url":"http://192.0.2.99:9443"}` |
| `Nested/JobsIM-Address-Second.json` | `{"url":"https://192.0.2.12:10443"}` |

运行 [IMUITests](./UI/IMUITests.swift) 的 `testDeploymentAddressImportReadsEachReceiptAndPreservesBinding`。测试检查两个只读路径的部署预填、子目录选取、回填后返回才应用、外部 CA 的独立验证提示、非法地址保留草稿和持久化选择。夹具使用合成地址。

### 1.2、<span id="avatar-photo-library-fixture">头像相册夹具</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

从仓库根向隔离模拟器导入带固定时间的 [JobsIM AppIcon](../../../项目代码/大前端代码/移动端代码/iOS/JobsIM/Resource/Assets.xcassets/AppIcon.appiconset/AppIcon.png)。测试通过拍摄时间与模拟器内置图片区分，并且只选中唯一符合的图片。

```sh
fixture_dir="$(mktemp -d)"
cp 项目代码/大前端代码/移动端代码/iOS/JobsIM/Resource/Assets.xcassets/AppIcon.appiconset/AppIcon.png "$fixture_dir/JobsIM-Avatar-Picker.png"
xcrun SetFile -d '09/24/2024 12:34:00' -m '09/24/2024 12:34:00' "$fixture_dir/JobsIM-Avatar-Picker.png"
xcrun simctl addmedia <模拟器UUID> "$fixture_dir/JobsIM-Avatar-Picker.png"
```

[头像相册测试](./UI/IMUITests.swift)的 `testDemoAvatarPhotoLibraryPermissionAndSelection` 使用首次授权状态，覆盖从个人中心头像进入设置、相册权限、原生照片选择和返回个人中心。`testAvatarPickerAuthenticatedListsAndCurrentDeviceRevocation` 使用同一相册夹具，另需已登录的 HTTPS 测试档案，以验证头像发布。

## 二、<span id="native-results">证据与边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

2026-11-15，Xcode 27.2／iOS 27.2 独立JobsIM Native模拟器完成完整测试：7项SQLite／游标测试、1项真实M4A HTTPS测试、2项原生UI测试，共10项通过。完整结果为`项目代码/大前端代码/移动端代码/iOS/build/DerivedData/Logs/Test/Test-JobsIM-2026.11.15_00-02-41-+0800.xcresult`。随后将演示发送文案改为每轮唯一串并断言isHittable，修正发送后滚至最新，单独复核发送可见性、重启持久化和外观语言切换仍通过，排除旧气泡／不可见节点匹配造成假阳性；复核结果为`Test-JobsIM-2026.11.15_00-09-10-+0800.xcresult`。系统构造审计39个自有Swift文件，调用方issues=0；十语各79个文案键一致，Pods两份Ruby引用各唯一且类型正确。

结构化证据：[测试摘要](../../../.项目相关报告/测试/前端/iOS/测试摘要.json)及[SHA256校验](../../../.项目相关报告/测试/前端/iOS/SHA256SUMS)随源码跟踪；大体积xcresult留在本机构建目录，摘要同时记录结果位置和Info.plist摘要。

实际截图：[正式HTTPS消息](../../../.项目相关报告/测试/前端/iOS/JobsIM-Native-Formal-HTTPS.png)、[白天中文聊天](../../../.项目相关报告/测试/前端/iOS/JobsIM-Native-Chat-Light-Chinese.png)、[黑夜英文会话](../../../.项目相关报告/测试/前端/iOS/JobsIM-Native-Conversations-Dark-English.png)。已实际查看，正式图同时显示在线上下文和服务器接受状态。演示数据仍使用中文人名与用户正文，切换语言不改写这些业务内容。

原始日志与xcresult位于`项目代码/大前端代码/移动端代码/iOS/build`。UI测试通过XCTest保存实际模拟器截图；正式发送必须出现服务器接受结果，单纯画出待发气泡不能通过该断言。

本组不证明真机麦克风／相机、厂商推送、端侧云清理资格ACK、全量同步／备份恢复、全部I能力或全十语设备组合通过。执行结果以实际日志为准，未执行或失败项如实保留。已保留AVAudioSession同步激活的主线程性能诊断，后续应改为兼容目标系统的异步激活流程；模拟器媒体测试不据此证明真机性能。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">三、当前纵向闭环验证</span><!-- jobs-toc:heading-end -->

2026-11-15，新建JobsIM Instance Trust（iOS 27.2）且不安装系统root，完整18/18通过；随后补发送清空顺序与只读保护，定向4/4通过，其中2项新增，因此覆盖20个不同测试，不是同一轮20项运行。前一轮10/10及唯一消息证据完整保留。

- [当前结构化摘要与精确运行路径](../../../.项目相关报告/测试/前端/iOS/2026-11-15-基础闭环/测试摘要.json)、[SHA256SUMS](../../../.项目相关报告/测试/前端/iOS/2026-11-15-基础闭环/SHA256SUMS)。
- [群主已转让的实际UI](../../../.项目相关报告/测试/前端/iOS/2026-11-15-基础闭环/群主转让-原生UI.png)、[通知授权和默认正文隐藏](../../../.项目相关报告/测试/前端/iOS/2026-11-15-基础闭环/通知授权与默认隐私-原生UI.png)、[正式HTTPS发送](../../../.项目相关报告/测试/前端/iOS/2026-11-15-基础闭环/正式HTTPS消息-原生UI.png)。
- 头像使用标准PNG原始字节；fixture按.data资源复制并断言SHA256，避免Xcode CopyPNG重编码造成非标准PNG。服务端格式校验没有放宽。
- [第三方许可清单](../../../项目代码/大前端代码/移动端代码/iOS/Dependencies/ThirdPartyLicenses.json)保留上游来源及许可，区分直接声明与传递依赖。

通知API验证使用明确的端侧通知fixture，验证OS投递与隐私隔离；不能据此冒充APNs或真机锁屏／勿扰全组合验收。静态头像、举报和严格信任机制经原生HTTPS验证；该轮头像／CA文件选择器全流程尚未覆盖；下面的新一轮已在iOS26.5补验。未知结果的全部UI组合、真机媒体、完整同步与删除资格、受控迁移／备份恢复仍待继续。全I与243项不据此判为完成。


## 四、<span id="native-completion-round">头像、文件选择器与普通本地副本</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

2026-11-15新增实际闭环，仍只代表模拟器和本轮受控HTTPS实例。此前10项、18＋4次运行／20个不同测试的证据保留。

- 联系人、群成员、单聊会话与消息发送人使用鉴权异步头像；本地Logo取自本仓Jobs本人Web素材。省略资料、ACL拒绝、复用或换账户先清旧图，测试同时验证无权限陌生人不能取得头像。
- 设备列表使用服务端实际`name/deviceId`，当前设备由`auth/context.deviceId`核对；原生UI撤销当前设备后退出，重启不复活登录。账户恢复码仅生成当次返回，改密、旧设备撤销、重复码拒绝和恢复不自动登录均经真实API验证；已确认401回认证入口，保留普通缓存草稿，旧身份的迟到401不能退出新身份；不打印恢复码或密码。
- 原始PNG、真正含H.264视频／AAC音轨的MP4及UTF-8文本实际上传、绑定消息、鉴权下载，逐字SHA256一致；图片可解码、视频存在真实视频轨、陌生账户下载被拒绝。`NativeVideo.data`由ffmpeg本地生成128×128／0.4秒媒体测试样本，SHA256为`e3355ce3469b47930b6d83694f911c05360bbbc5d432018c68a3756f598af63a`，不作为真实相机或播放器UI验收。
- 媒体先鉴权下载到消息独有副本，测试以匹配实例专用证书策略的不可达本机端点触发连接失败，仅传输失败可回读；401／403／404不能冒充离线成功，已知删除／不可取正文阻止旧行再读并清理对应消息副本。此处不补造云清理资格、global删除协议或完整同步ACK。
- 本地历史JSON按账户／可信连接档案／epoch导出普通副本，排除秘密及待发队列，删除／不可取正文去掉文本和附件入口；明确不含媒体字节、不支持导入，不等同端侧迁移或服务端备份。草稿和未读另经SQLite重开及原生App重启验证，未发已读回执。

原生文件选择器在iOS27.2的远程Files层多轮出现AX可读但点击／搜索无输入效果，失败结果`Test-JobsIM-2026.11.15_09-38-53-+0800.xcresult`保留，未通过更改供应商或注入选取结果绕过。只读确认本机已有健康iOS26.5运行时后，新建本任务专用`JobsIM Picker iOS26.5`（无系统root安装）；实际点选PNG→上传→当前头像、点选公开CA→独立指纹确认→连接成功均通过。随后进一步验证移除应用内CA后连接拒绝、再由原生选择器导入后成功；不是关闭TLS或安装设备全局CA。27.2选择器兼容和真机仍待复核。

Debug测试选择参数`--ui-test-profile picker|governance`只选择测试先前经真实API建立并将凭据存入Keychain的隔离档案，避免两套UI准备场景互相覆盖；不绕过服务端鉴权，也不进入Release。全套在全新模拟器首次运行前应先跑真实注册和通知授权UI，否则本地通知API场景会明确skip。当前完整30/30通过（24项数据／API＋6条原生UI，0跳过），结果包为`项目代码/大前端代码/移动端代码/iOS/build/Results/Test-JobsIM-2026.11.15_10-02-58-+0800.xcresult`。最终缓存fixture改为证书策略匹配的不可达端点后，4/4定向复核通过；再以1/1存储用例实跑验证独立结果路径。构建包含在实际test动作中，未跑真机。

[本轮摘要](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/测试摘要.json)与[SHA256SUMS](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/SHA256SUMS)；实际截图：[群成员鉴权头像](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/群成员鉴权头像-原生UI.png)、[鉴权图片及重启草稿](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/鉴权图片与草稿恢复-原生UI.png)、[头像发布完成](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/头像发布完成-原生UI.png)、[实例指纹确认](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/实例指纹确认-原生UI.png)、[原生导出分享面板](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/本地历史导出分享-原生UI.png)。另存[iOS27选择器受阻时画面](../../../.项目相关报告/测试/前端/iOS/2026-11-15-头像与本地闭环/iOS27-文件选择器受阻-观测.png)，画面本身不证明点击失败，交互诊断来自当时实际XCTest执行。

原始结果保留纠正：Xcode默认`Logs/Test`仅轮换保留最近三个xcresult；本轮重复测试时更早原包（含原18＋4及iOS27选择器失败）已自动淘汰，历史路径现在不代表文件仍可读取。以前导出的外置PNG、JSON、SHA及build/Screenshots保持原样，未执行手动清理；不虚构恢复原包。现已把剩余30项／4项通过及最近一次导出UI选择器修正前失败包另存`build/Results`，脚本每次测试都用唯一显式`resultBundlePath`，并已实际验证不进入默认轮换目录。


## 五、<span id="send-admission-regression">原始发送准入与冻结</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

此前完整30项、4项定向与1项结果路径验证是前一基线，不将它们当作发送准入增量后的全量回归。本轮只执行针对新合同的测试，旧外置报告及SHA不改。

- Conversation原样保存本人`membershipGeneration`与`sendAdmission`；后者只按字符串使用，不自制、不从其他成员／账号取得，也不解析其内部版本。
- 创建消息意图时持久冻结原`sendAdmission`、`restoreEpoch`及`clientMsgId`；文件选定后在上传前取原准入，上传期间的新资格不会覆盖它。后续刷新缓存可以更新会话DTO，不能改旧Outbox。
- 升级真实旧SQLite结构时冻结缺快照记录，并保留Outbox原始BLOB逐字不变；自动pending只取queued。永久冻结的同ID不能靠重复enqueue或填新token复活；已提交权威结果仍可原子收口。
- 正式发送先重新确认`features.send_admission=true`；本轮后续已将冻结记录的显式“核对原结果”改为只读`message-results`，不再调用发送接口。服务器409 `SEND_ADMISSION_CHANGED`冻结，既有事实优先按原摘要和当前read ACL核验；无事实只读404不创建消息。
- UI把冻结显示为“发送已暂停／请核对原结果”，不会显示已接受；只提供原结果核对，不自动创建新ID或用最新token替换。暂停附件不预加载，普通历史导出不混入冻结的未确认意图。

升级前隔离测试账号已在8443旧binary实际提交1条无新字段的消息，原body／已提交ID进入测试fixture，bearer仅Keychain；升级后用它证明旧摘要兼容，而不是新服务下伪造旧记录。本轮1/1真实旧格式准备、7/7存储／状态定向（含2项原Outbox回归）、3/3新服务真实HTTPS定向全部通过；共11次用例执行、9个新增方法含1项准备，未重跑原30／4。新消息断言包括群未观察退重入、direct删除与拉黑新接受两轮，以及无新发送许可时已提交事实仍按read ACL回放。旧无字段已提交消息来自升版前真实服务，升版后原body对账成功；缺字段无既成ID返回SEND_ADMISSION_CHANGED且服务端历史零新增。

[本轮精确结果与源码摘要](../../../.项目相关报告/测试/前端/iOS/2026-11-15-发送准入闭环/测试摘要.json)、[SHA256SUMS](../../../.项目相关报告/测试/前端/iOS/2026-11-15-发送准入闭环/SHA256SUMS)。结果包均位于唯一的build/Results路径，未再进入默认轮换目录；本轮没有新手势UI或真机证据。十语现各121键，旧报告的119键保持其原基线含义。

## 六、<span id="native-search-interactions">搜索收藏、结构化提及与群公告</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在无系统CA的iOS26.5专用iPhone 17 Pro模拟器，以应用内实例CA严格访问隔离20443服务。搜索收藏5/5通过（4项数据／真实API＋1条原生UI）；随后群互动5/5及真实对端结果确认1/1通过。各轮使用独立xcresult，未重跑旧30／4，也未覆盖旧报告。

- 收藏实际构造55条，两页50＋5；来源会话在101个新会话之后，仍通过单会话／精确消息GET定位。服务端搜索有关键词，空收藏页使用`favorites`。源撤回或失权会重验并清除旧正文。
- 本地冻结而服务端准入仍有效的未知ID，通过`message-results`只读查询返回404，历史保持零新增；已有原ID可按当前read ACL核对并原子收口。
- 结构化选员和全体提及先冻结原名单，真实对端确认`mentionedMe`；纯文字`@all`不触发结构化提醒。角色失权拒绝后原行保持冻结，转回角色不自动重放。
- 公告PUT提交后故意丢响应，原操作已先持久化；重启只GET原operation，未重复PUT。收藏互动不令引用失效，正文编辑才使引用不可用；原生UI明确发布与清除均经真实服务端及对端版本确认。
- 十语当前各137键（旧121全部保留），9个具体页面控制器保持；系统构造审计自有64个Swift文件、调用方问题0。链式审计另有启发式命中，含业务字段同名误报及既有未迁移赋值，不把它写成零问题。xcresult摘要运行警告数组为空；console导出不可用，不据此声称完整运行日志无告警。

[搜索收藏摘要](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/搜索收藏测试摘要.json)、[群互动摘要](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/群互动测试摘要.json)、[SHA256SUMS](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/SHA256SUMS)。实际截图：[收藏定位](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/收藏分页与精确来源-原生UI.png)、[服务端搜索](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/服务端搜索与来源复验-原生UI.png)、[公告重启核对](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/群公告重启查原操作-原生UI.png)、[结构化提及](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/结构化成员与全员提及-原生UI.png)、[清除确认](../../../.项目相关报告/测试/前端/iOS/2026-11-15-搜索收藏与群互动/群公告清除确认-原生UI.png)，均已实际查看。

本轮不证明真机、iPad、全主题／字体／十语组合或全部I通过。公告请求首次未到达服务端时，只读查询404会继续保留待核实操作，尚无显式原body重新提交入口；不把它显示为成功。完整角色矩阵、全量同步和后端部署保护档仍依原台账。

## 七、<span id="native-forwarding">普通转发与实例围栏</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

新增独立28443实例，保持应用内专用CA验证，使用新deployment及独立账户／档案，未混用旧20443 namespace。服务端公共JSON和媒体响应均带外层权限围栏后，7项数据／API＋1条原生UI共8/8通过；随后真实对端确认1/1通过，0跳过。未重跑旧30／4，也不将探索中的失败运行计为通过。

- Outbox在HTTP前落盘原source ID／contentVersion／reader proof和目标原sendAdmission，不含正文、附件或提及副本。服务端已提交而响应丢失时只读查询收口；首请求未发送时查询404不创建，用户明确重试后仍是原ID／原body且只产生一条。
- 源编辑后须重新查看并选择；旧proof及内容版本不自动换新。退群重入后的旧源资格403／409永久冻结，不因新成员期恢复原意图。目标接收者可读转发投影，但不能因此读取源会话。
- 真实UTF-8文件经源消息绑定、固定转发代理下载，SHA256一致，无源attachmentId暴露；断网不回读转发副本，正文／URL／sidecar被清除，恢复后重新投影；源成员撤权后再次清理。转发本地导出只有占位元数据，排除临时proof和投影正文。
- 原生UI明确选择目标并显示服务端接受和Forwarded；本人仍能Recall message，隐藏Edit。真实对端确认目标只有一条已撤回转发，源原文保持。
- 已绑定实例ID失配时，原结果核查也不能向错误实例送原proof；退出本地认证，旧namespace原载荷逐字保留。普通媒体离线／撤权、头像复用、会话撤销、direct资格循环四方法在一轮通过，群退重入旧测试的查询期待码修为现行只读404后另1/1通过；该首轮4过1失败的原包保留，不能写作单轮5/5。

[本轮精确摘要与源码SHA](../../../.项目相关报告/测试/前端/iOS/2026-11-15-普通转发与实例围栏/测试摘要.json)、[SHA256SUMS](../../../.项目相关报告/测试/前端/iOS/2026-11-15-普通转发与实例围栏/SHA256SUMS)、[实际正式转发画面](../../../.项目相关报告/测试/前端/iOS/2026-11-15-普通转发与实例围栏/正式转发当前投影-原生UI.png)，截图已实际查看。当前十语142键集合完全一致，旧121键全部保留，9个具体页面控制器；65份自有Swift构造审计问题0，静态UI检测无命中，链式审计启发式待整理项仍保留，不把它写成全部零问题。

本轮只证明iOS26.5模拟器、文本及真实文件转发链；不外推真机／iPad／音视频转发播放／全主题字体语言矩阵。全量同步、收讫资格／global删除、受控迁移和账号注销等仍依原台账。旧失败包中另有测试fixture将成员代际误放body、撤回按钮误定位为Delete，已按现行query及Recall message修正；没有更改服务端门禁来通过。

随后单独补做转发投影并发回归，最终3/3通过，不替换前面的8＋1记录。SQLite保存本地投影代际，503读失败或200不可用投影建立新围栏；普通历史、POST／原结果确认只能收口已提交事实，不能解除占位。精确GET在发起前捕获本地代际，提交时以同事务CAS和服务端version单调检查；旧GET不能越过后来清理，之后新GET仍可恢复同version的临时不可用。`forwardUnavailable`不是客户端永久锁存标志，永久失效由服务端ref状态与版本裁决；原转发意图因403／409冻结仍不可复活。验证包含SQLite重开、真实HTTPS成功响应的可控延迟、读层503及200占位注入、真实历史／原结果载荷、同版本恢复和附件清理复核。故障注入发生在客户端投影读层，不冒充实际关闭了后端。两次探索运行在首注册出现严格TLS／传输失败，后续严格CA健康、重新定向及最终3项均通过；失败包保留，未放宽TLS或增加业务盲重试。[独立并发摘要](../../../.项目相关报告/测试/前端/iOS/2026-11-15-普通转发与实例围栏/并发投影补充摘要.json)及[独立SHA](../../../.项目相关报告/测试/前端/iOS/2026-11-15-普通转发与实例围栏/并发投影补充SHA256SUMS)保留精确轮次，原8＋1摘要／SHA字节保持。

## 八、<span id="native-auth-refresh-build">认证刷新与家族隔离</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

新增[整对凭据测试](./IMAuthCredentialTests.swift)、[认证协调测试](./IMAuthCoordinatorTests.swift)和[新环境HTTPS测试](./IMAuthRefreshIntegrationTests.swift)。本轮恢复后使用幸存Xcode 27.2／SDK 27.2完成完整`build-for-testing`，在新建iOS27.2专用模拟器分别执行本机12/12与新服务真实HTTPS4/4，均0失败／跳过。两轮有独立结果包，不重跑旧30项，不覆盖旧报告。

本机协调用例覆盖同设备并发refresh只消费一次、安全库存失败不发布、未知刷新持久禁止复用、初始未知原ID续作与本人关联重新验证、设备切换旧队列原字节与冻结、本地安全对已存后的重启交接、旧family迟到回调隔离及未知注册不得另起认证。受控响应／安全库失败通过注入实现，报告与真正HTTPS区分；同进程改输密码／OTP不能静默覆盖未知原请求。完整旧→新链仅用于明确新后继，旧body不补vector，无能力flag不发。

整个用户Caches已被清理，旧集成域CA／私密种子／PG状态不再存在，不能重新运行旧端点并声称同域续测。新运行根为`~/Library/Application Support/JobsIM`，本轮编译输出位于其`Build/iOS/DerivedData`，最终通过日志为`Build/iOS/auth-refresh-incremental-build.log`。原外置截图、JSON、SHA及幸存仓库构建结果不覆盖。新服务公开CA／部署fixture已独立存入Fixtures/AuthRefreshPublic.json，不包含私密seed或钥；四条真实HTTPS测试源码覆盖并发轮换、媒体共用family、RT提交后丢响应与独立family、初始原body重交付及完整未知后继链。四项已在严格实例CA下实测通过；两次`ACCESS_EXPIRED`是客户端业务层注入，实际refresh、media与后续GET均为真实HTTPS；不据此声称自然15分钟到期经过。Keychain整对写入使用真实安全库，注入写失败另在本机用例验证；本地重开不是进程崩溃。

[本轮摘要与精确方法](../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/测试摘要.json)、[本机12项xcresult摘要](../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/本机12项-xcresult摘要.json)、[HTTPS4项xcresult摘要](../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/HTTPS4项-xcresult摘要.json)、[SHA256](../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/SHA256SUMS)与[认证入口截图](../../../.项目相关报告/测试/前端/iOS/2026-11-15-认证刷新与家族隔离/认证入口-原生UI.png)。冷依赖构建和旧模拟器启动曾受宿主内存压力达到有界取消；缓存保留、与Android串行后最终完整编译通过。首次过早截图的空白启动帧另留，只有绘制完成后的入口图作实际界面记录。未跑管理员OTP GUI、真机、iPad、全主题／语言矩阵或原旧全套，不把16次方法执行写成全I通过。

## 九、<span id="native-authoritative-sync-build">权威快照与增量验证检查点</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[IMAuthoritativeSyncTests](./IMAuthoritativeSyncTests.swift)当前18项在真实iOS Simulator／GRDB通过，arm64应用和测试包已编译；协议HTTP由fixture注入，DEBUG共享会话隔离旧账户恢复，实际请求走注入闭包（并非IMAPIClient全局HTTP拦截）。首轮6过／12失败的引用原字节不稳定夹具已修正，原始fail／source SHA保留，生产摘要校验未放宽。69份自有Swift构造审计0问题；全manifest／缺页、权限与guard、origin、原队列pure proof、global与retained资格、opaque32hex和公告只存引用分别由本轮断言核对。新真实HTTPS、UI及真机仍未验。

原认证67份源码及App独立封存，原报告和原Products逐字节核对未变；一次实际driver发现后置`-j10`受控停止，随后外置包装真实末尾`-j1`的冷依赖构建达240秒停止，再续跑触发低于4GiB硬门禁。没有启动新测试／连接44443，不把这些尝试算编译通过。未来注入轮须显式以DEBUG进程环境`JOBS_IM_SYNC_INJECTED_TESTS=1`禁真实HTTP并使用内存host store，不能恢复原36443账户／Keychain；真正HTTPS轮不带门禁。旧认证及转发通过轮次全部保留原义。

[当前检查点、边界和源码SHA](../../../.项目相关报告/测试/前端/iOS/2026-11-16-权威快照与增量/README.md)。不可归属旧namespace和无法与global可靠关联的原Outbox仍未完成清理验收；qualifiedACK／after_receipt保持关闭，不宣称消息同步等于收讫。


## 十、<span id="personal-state-native">本人状态原生界面续写</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

新增[本人状态反例](./IMPersonalStateTests.swift)，原9项随21同步共30本地已通过；当前另加公开UI档案跨进程交接反例，新增后的31项目标已随10导出共41同轮本地通过。真实业务2项已通过，完整UI失败和六家族收尾分别保留，见[分轮证据](../../../.项目相关报告/测试/前端/iOS/20261116-S2原生界面/README.md)。不修改原S2报告或第三方，不以旧包证明新源。

## <span id="jobs-toc-heading-15" data-jobs-toc="v2">十一、正式本人数据导出源码</span><!-- jobs-toc:heading-end -->

[IMDataExportTests](./IMDataExportTests.swift)10项覆盖原体摘要、SQLite CAS／新连接、未知只查／明确同体重试、能力撤回、迟到身份、短票、完整ZIP／ZIP64及坏目录。已随App89e02736／test94a1cbb8完整build-for-testing通过，31原S2＋10导出共41方法已原生本地执行通过、0失败／跳过，仅使用既有自有sim，结束已正常关闭。123输入／包归档SHA核齐，Swift6隔离首fail保留。本轮使用同一[包装器](./personal_state.py/README.md)按已封Build精确执行，未重编或覆盖旧Products，新原始结果单独归[中央报告](../../../.项目相关报告/测试/前端/iOS/20261116-正式本人导出/README.md)。本轮无API／新账号，不重用旧包追认。

<a id="🔚" href="#前言">返回前言</a>
