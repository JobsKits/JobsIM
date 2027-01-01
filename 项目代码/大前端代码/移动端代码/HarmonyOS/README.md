# JobsIM [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 原生工程

![Platform HarmonyOS](https://img.shields.io/badge/platform-HarmonyOS-2563eb) ![Language ArkTS](https://img.shields.io/badge/language-ArkTS-0f766e)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [当前实现](#jobs-toc-heading-2)
- [好友验证九宫格](#jobs-toc-heading-3)
- [构建与运行](#jobs-toc-heading-4)
- [信任与数据边界](#jobs-toc-heading-5)
- [权威同步schema1](#jobs-toc-heading-6)
  - [schema2本人状态](#jobs-toc-heading-7)
- [认证刷新与未知结果](#jobs-toc-heading-8)
- [正式本人导出](#jobs-toc-heading-9)
- [尚未验收与剩余I边界](#jobs-toc-heading-10)
- [群治理与邀请](#jobs-toc-heading-11)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：93（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**<span id="harmony-e2ee">单聊和群聊加密</span>**　[会话和设置](./entry/src/main/ets/pages/Index.ets)可查看本机和对方设备指纹。首台设备自动登记，已有授权设备核对完整指纹后可批准新设备或撤销另一台设备。初次通信信任所见名单，后续变更暂停发信并要求复核。仅凭账号登录无法解开先前消息。退出登录不会抹除密钥。

[加密模块](./entry/src/main/ets/Data/ChatEncryption.ets)将签名和解密私钥分开保存到设备解锁后可用、禁止同步的 AssetStore。正文和小附件在写入待发前加密，RDB 保存原密文，重试先核对本机签名、账号、原消息和会话。HTTPS／WSS 继续保护连接。服务器能看到投递信息，无法直接解开新消息正文。旧历史不追溯加密，当前静态设备密钥无前向保密。未通过验签的内容显示锁定。

文本上限为 16 KiB。文件、录音和所选视频原件每条最多 256 KiB，在本机解密后由用户选择保存位置。超限时停止，不改走旧上传。草稿保留在本机，旧原文编辑、转发、云草稿写入、普通迁移新建和明文重试均已停用。以下旧上传和迁移记录仅供对照。详见[主机及构建验收](../../../../.测试/前端/HarmonyOS/README.md#harmony-e2ee-check)。

**连续同步与消息顺序**　[同步引擎](./entry/src/main/ets/Data/SyncEngine.ets)合并同会话的唤醒，快照切换和普通增量共用续页流程。每页先提交 [RDB 事务](./entry/src/main/ets/Data/SyncStore.ets)，再按已保存的游标续取。每 8 页或 2 秒让出 50 毫秒。取消、换号、无进展或限流都会停止本轮，积压未清时暂停发送。前进时不得重用本轮游标，只在末页轮转核查最多 32 笔原单。正式与本地保留历史共用[排序规则](./entry/src/main/ets/Data/Models.ets)，未知旧记录在前，权威消息按十进制创建代际、创建序号及 ID 排列，待发和冻结记录在后。见[本轮测试边界](../../../../.测试/前端/HarmonyOS/README.md)。

**JobsMobileDB 隔离验证**　[应用依赖](./entry/oh-package.json5)通过 `jobs_mobile_db` 引入[本地库](./JobsByHarmonyPackages/JobsMobileDB/README.md)。[隔离用例](../../../../.测试/前端/HarmonyOS/OhosTest/ets/test/JobsMobileDB.test.ets)以随机缓存目录存放模拟数据，验证离线写入、重开、重复确认和账号隔离，结束后清理本次目录。真实聊天数据仍由原有存储管理。[测试脚本](../../../../.测试/前端/HarmonyOS/运行测试.command/运行测试.command)的 `build` 与 `test-build` 均编译通过，未签名，设备执行待验。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">当前实现</span><!-- jobs-toc:heading-end -->

[登录与注册](./entry/src/main/ets/pages/Index.ets)的输入框为空时显示图标。账户或密码为空时登录按钮置灰。确认密码获焦时先检查第一栏。若后台开启注册图形验证码，确认栏下显示五位数字验证码，可点图换一张。注册成功后，仅在邮箱或手机绑定至少开启一项时询问是否继续，取消绑定不影响已创建的账户。

[账户身份绑定](./entry/src/main/ets/Data/ContactVerification.ets)按开关提供邮箱、手机两种方式，也可在「个人中心 → 我的档案 → 联系方式」补绑、修改或删除。邮箱分两栏输入。发送成功后显示验证码输入框，重发需等待 60 秒。开启手机绑定后可通过短信体验流程输入任意非空文本，提交后只保存未验证号码。真实短信验证码须为六位数字。

[手机号输入框](./entry/src/main/ets/pages/Index.ets)左侧可单独选择国家或地区。点开后按名称、两字母地区代码或国家号搜索[245 条离线记录](./entry/src/main/ets/Data/PhoneDirectory.ets)，列表显示旗帜、地区名和区号。首次输入默认采用系统地区，无法匹配时用中国 +86。绑定、档案编辑和短信找回均支持粘贴以 `+` 或 `00` 开头的完整号码。多地共用区号时优先保留当前地区，否则使用同号首项。切换地区会清除旧验证码，保留重发倒计时。提交时号码采用 E.164 格式。

普通用户注册、登录、找回和修改密码共用实例的密码下限。调试实例至少 4 个字符，线上或声明缺失、异常时至少 15 个。管理员改密仍至少 15 个字符。找回密码时根据脱敏提示补全已验证的联系方式。短信找回要求同时具备 `sms_otp` 和 `sms_recovery`。邮箱关闭且无法用短信找回时，无须先输入用户名。没有找回渠道或查无可用绑定时，直接进入[应用内一对一客服](./entry/src/main/ets/Data/Api.ets)，对话使用当前实例独立的访客会话，关闭后清除本地访客凭据。登录后改密只填新密码和确认密码，管理员另验动态码。

[登录和注册的纸飞机标志](./entry/src/main/ets/components/AuthLogo.ets)在进入或切换到这两个页面时向右上方飞起，0.85 秒内归位。输入文字不会重播，找回密码和关闭系统动画时显示静态标志。

打开[消息页](./entry/src/main/ets/pages/Index.ets)里的聊天后，该会话的本机未读、提及计数和底栏角标同步更新。停留在聊天里收到新消息也会更新。「全部已读」按账号在本机消除消息标签和会话行的现有未读提示，包括已手动标记的提示，保留提及，不生成云端回执。新来信或再次手动标记可重新提示。隐藏或归档的群聊同时从默认消息列表和联系人群聊目录移除，群仍保留。发送时间单独成行。点按「☆ 收藏」或「★ 收藏」独立更新按钮，消息和媒体保留原来的列表标识。

从「联系人」或「消息」进入聊天，从左缘向右拖动，短拖松手可返回。保持触摸并拖过屏宽的 80%，聊天收进悬浮按钮。按钮可拖动，松手后吸附到较近的屏幕侧边。点按可直接恢复唯一会话，多项时右上角红圈白字显示数量，点按展开带头像的列表。恢复会话、左滑列表行或点「×」只移除对应的挂起项。剧烈摇动手机清空全部挂起项，聊天记录保留。挂起和摇动清空按系统设置提供振动反馈。[挂起状态](./entry/src/main/ets/Data/ChatSuspension.ets)仅在当前登录会话内存中，切换账号、退出或进程结束后清空。有挂起项时仅在前台监听线性加速度，传感器不可用时可用列表操作。

群设置和群治理使用联系人头像组件。群主和管理员的头像右上角显示红色身份文字，普通成员不显示。角色变更经服务端确认后刷新成员和权限，[成员行](./entry/src/main/ets/Data/GroupTools.ets)随角色及其版本更新。[群治理宿主测试](../../../../.测试/前端/HarmonyOS/Unit/Group.test.cjs/Group.test.cjs)21 项通过，含十语标识、升降级和角色版本变化。

[宿主测试](../../../../.测试/前端/HarmonyOS/Unit/Sync.test.cjs)共 41 项通过，覆盖未读隔离与消除、手动未读再次提示、收藏标志、拖动吸附、挂起去重和甩动识别。未签名 HAP 已在隔离的 SDK 26 环境编译，真机的边缘手势、振动、甩动、消息联调及媒体连续播放待验。

ArkTS／ArkUI Stage＋系统RDB原生客户端，保持暖白、墨黑和松绿；设置包含十语、白天／黑夜／跟随系统与持久字号。群治理的成员列表标题与缺资料占位均使用十语资源。当前应用与63方法测试HAP已真实编译，认证、同步、导出、改密、注销、群治理、迁移和收讫主机检查分别执行；源码、结果与构建摘要见[当前回归证据](../../../../.项目相关报告/测试/回归/20261118-全项目回归/Web鸿蒙/summary.json)。HDC无已连接目标，测试HAP未签名；设备Hypium与真实鸿蒙HTTPS仍未验证，不等于完整I验收。

- 联系人：本人pending入站申请与当前requester资料；缺资料显示不可用，不沿用旧响应。接受／拒绝、搜索／建聊、删除、拉黑／解黑、本人显式reopen；原未决请求ID持久保留，解黑不复活旧申请。屏蔽列表明确只是本机操作记录，服务端仍最终判定双向门禁。
- 群：成员UUID分页与资格代际、改名、添加／移除、治理入口转让、退出；可从联系人／成员选择，保留ID入口。移除重试只使用原membershipGeneration；只读群不新发送或提交普通治理写，危险动作核对目标后确认。
- 消息：加密文字和小文件，回复／撤回、反应、置顶／收藏；内容不可用占位。正式消息接权威快照／连续增量，当前能力支持时自动schema2，否则无S2责任时保schema1，前台每5秒拉取一页；原history游标与旧副本保留但不再作为正式安装入口。普通聊天徽标仍为本机观察，S2另显示本人服务端读取进度和独立手动未读，不是对方公开已读或收讫资格证明。
- 提及：从当前群成员原生列表选择，群主可选全体；仅文字`@昵称`不取得提及资格。草稿与原Outbox持久mentionedUserIds／mentionAll，发送重试不换ID／原资格。RDB提及回执按原消息ID去重，与权威投影和连续cursor同事务；首次基线先标为已观察，不因旧编辑重新提醒。打开会话清除本机提及未读；后续投影mentionedMe=false／失权／global清理，解黑不复活已观察提醒。不是对方公开已读或qualified ACK。
- 群公告：本群消息可作为来源，当前群主选择无期／1小时／1天／7天，确认前捕获原contentVersion／公告CAS／本人成员代际。完整原请求先持久，再GET原operation，缺失才按原PUT／DELETE body续跑；完成后重新GET当前公告，current=false不回滚。待办仅存消息ID／版本／到期引用，不存来源正文或附件；失效／过期不显示旧正文。明确拒绝的原操作可确认放弃，超时／503等未知结果保持待核。新入口需当前实例mentions／announcements明确支持。
- 搜索在本机已同步且可读的记录中进行。收藏保留独立分页接口及原样签名游标；打开来源重取当前会话与消息，支持公共会话前100条以外的单项定位。冻结队列可调用只读message-results核对既成事实；404保留原记录且绝不转向创建型POST messages。
- 未登录时可打开「连接服务器」。已有地址优先，其次使用构建收据地址。两者均缺失时初始留空，聚焦提供可编辑的 `http://`。可手填、从验证成功的近期地址回填，或选择「导入部署地址」读取本轮 `connection.json`。提交时按严格的 HTTPS origin 验证。导入和右侧「清除」只操作当前草稿，取消或无效文件保留原输入，重新打开表单读取已有保存地址。用户提交并通过部署 ID、CA 指纹和协议核验后保存连接。
- 账号：严格区分登录OTP与账号恢复码；完整AT／RT凭据对绑定可信连接、实例、本人、personal来源、设备和restoreEpoch，仅进单个AssetStore SECRET。冷启动先校验已核对CA与实时auth_refresh，再恢复安全库／RDB交接点并校验auth/context；设备会话列表／撤销及原ID恢复码生成保留。冷启动须在线核验后才能恢复正式身份。已登录账号遇到断网时继续保留正式缓存。
- 头像：本人原JPEG／PNG文件先写私有文件并fsync，持久SHA256、requestId及profileVersion；未知结果先查原操作，不重选文件／新ID；current=false以当前me为准，不恢复旧头像。服务端负责静态格式、2MiB／16MP与转换限制。
- 举报：消息／用户／会话入口、目标理由、原操作持久重试与本人列表。当前后端列表最多100项，没有虚构分页或聊天正文证据接口。
- 旧附件每次打开前重新通过当前会话鉴权下载，私有缓存文件使用本地生成名称。显式调用系统外部预览，格式不支持时显示失败，不声称应用内安全播放器或已交出内容可回收。
- 本地通知：用户主动授权／开启，只发JobsIM与十语通用“新消息”，无发送人或正文。仅依赖前台同步时发现的新消息；退后台停止轮询，不冒充远程厂商推送。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">好友验证九宫格</span><!-- jobs-toc:heading-end -->

从「联系人 → 添加好友」选择搜索结果，进入验证编辑页。验证文案最多 500 字，附件最多九项。系统相机和相册支持加入照片、动图与视频。长按触发反馈并进入拖动，可以排序或拖至垃圾桶删除。收到带验证文案或附件的申请时，点申请进入确认页；点按或长按媒体可打开全屏浏览，视频默认静音。编辑草稿保留在当前页面，已提交到本地操作队列的相同申请沿用原请求 ID 和存储顺序。确认页中的图片临时存入私有缓存，视频按当前浏览页鉴权下载，离开确认页或切换身份后清理。 [九宫格 HAR](./JobsByHarmonyPackages/jobs_media_grid/Index.ets)

本轮复用正式构建入口生成未签名 HAP。当前 HDC 无在线目标，真机震动、系统选取器和认证好友请求的端到端操作待验。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">构建与运行</span><!-- jobs-toc:heading-end -->

在本期部署终端看到移动端资料就绪后，当前中文路径请手动使用下方 `build` 入口，在临时英文路径构建。工具链支持工程路径时，也可自行在 DevEco Studio 运行 Debug。部署脚本不会启动、安装应用或打开模拟器。两种构建方式均由 [Hvigor 插件](./entry/hvigorfile.ts)读取本期根目录 `.jobsim-local/mobile/`，将 `部署地址.json` 与指纹匹配的 `信任证书.crt` 合并成 HAP 内的连接资料。已有连接优先，新连接仍需核对指纹和实例。正式部署只带 HTTPS 地址和部署身份，Release 拒绝调试收据。

可用 `JOBS_IM_DEPLOY_STATE` 指定实例目录，或用 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 显式指定 `frontend-build.json`，调试时可另设 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE`，不混用默认资料。无显式收据时，独立开发和测试可设 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1` 跳过本地部署。见[校验逻辑](./entry/Deployment.cjs)与[主机测试](../../../../.测试/前端/HarmonyOS/Unit/Deployment.test.cjs)。

使用用户指定[libsdl镜像工具链](./工具链/README.md)：CLT6.1.1.280、SDK6.1.1.125／API24、Hvigor6.24.2、Node18.20.1；最低兼容API12。源码只保留配置与锁，SDK、Node、缓存均在工程外，不修改系统全局环境、CA或代理。健康已有缓存复用，不切回官网／其它registry间接补工具。

```sh
../../../../.测试/前端/HarmonyOS/运行测试.command/运行测试.command check
node --test ../../../../.测试/前端/HarmonyOS/Unit/Deployment.test.cjs
../../../../.测试/前端/HarmonyOS/运行测试.command/运行测试.command build
../../../../.测试/前端/HarmonyOS/运行测试.command/运行测试.command test-build
../../../../.测试/前端/HarmonyOS/【MacOS】运行规则测试.command/【MacOS】运行规则测试.command
```

官方构建器拒绝中文路径，入口在用户缓存ASCII快照构建，保留源码／暂存SHA256清单；外置测试仍唯一位于`.测试/前端/HarmonyOS/OhosTest`，只在快照调整相对引用和镜像内置测试依赖元数据。应用／测试HAP导出`Dist/`，当前均unsigned。签名材料、目标授权及设备执行单独准备，不因更换下载源而豁免。

认证纯规则另有入口，使用同镜像已有Node／TypeScript，不安装依赖：

```sh
"$HOME/Library/Application Support/JobsIM/Toolchains/HarmonyMirror/ArkTS-6.1.1.280/command-line-tools/tool/node/bin/node" ../../../../.测试/前端/HarmonyOS/Unit/RunAuth.mjs
```

[测试入口与最新证据](../../../../.测试/前端/HarmonyOS/README.md)区分实际主机规则、HAP构建和未执行的设备用例。没有目标设备结果时，不宣称ArkUI、RDB、AssetStore或通知已实机通过。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">信任与数据边界</span><!-- jobs-toc:heading-end -->

输入的待核服务地址与当前可信地址分离，编辑表单不会携带旧bearer请求新地址。新连接先核对可信部署终端给出的deploymentId及CA指纹；只在当前实例RCP会话使用系统信任或核对后的私有CA，仍校验主机名／有效期，显式禁止自动重定向，不安装全局根证书。冷启动重新核对已存CA字节与指纹后才读取令牌。

`JobsIM-live.db` 中的正式消息、草稿和游标按可信连接档案、实例、账户、来源、设备和 epoch 隔离。成功refresh保留原family、设备和空间；重新本人验证取得新设备时，先在RDB事务冻结旧设备待发，再发布新身份，不自动搬运或提交旧队列。待发持久原clientMsgId和创建时epoch／准入快照，恢复变化冻结原队列，不换ID自动重发。目录资格消失或同步未知时关闭云正文入口，合法普通本地副本隔离保留；只有明确global分类永久清理所有已核同来源持有者。未知不等于cloud_only或全局删除。账号级头像／举报／关系操作另按同可信档案、本人账户和epoch持久，重新认证后可核对原操作，不复用旧会话秘密。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">权威同步schema1</span><!-- jobs-toc:heading-end -->

默认仍为`personal`来源。每个正式RDB另持久独立UUID作为物理storeGeneration，不复用认证设备或旧namespace；注册原requestId在HTTP前写入。当前可信实例必须同时明确`authoritative_sync`和`sync_jetstream`，已有责任后能力消失不会退回旧history轮询。

全部manifest页的原referenceEnvelope／bodyEnvelope／eventEnvelope先核原字节SHA256，再核外层结构、完整页数、精确十进制计数及连续位置。快照最后validate的分类水位不得低于原水位，首次changes权限确认后才在同一RDB事务安装正文、去重事实和连续游标；页面只暂存引用，不暂存正文。当前单轮快照正文设64MiB内存上限，超出明确拒装并保留原意图，没有声称已完成全量容量验收。

| 入口 | 默认与持久化 | 生命周期／边界 |
| --- | --- | --- |
| 前台／刷新／打开会话 | Index→SyncEngine；单轮一页、5秒定时，同轮single-flight | 页面隐藏或Ability退后台取消当前轮并推进本地guard；迟到身份、设备、epoch或guard不发布 |
| 快照及增量 | SyncStore复用LocalStore写串行；同RDB事务保存投影、事件事实、游标 | 原nonce与快照ID可续；缺页、未知投影、权限ABA和原始摘要矛盾均拒装 |
| 待发／核对原结果 | 原route＋完整原body＋SHA独立持久；仅只读message-results | 同clientMsgId从不确认；完整200与当前原体CAS一致才销队列，404／409／坏200／辅助503均零证明；自动同步绝不创建消息 |
| 本地历史 | “本地历史”显式入口；仅同可信身份／来源／epoch已登记合法普通副本 | 标明已离群／本地只读、禁止发送及云媒体；身份或恢复待核保持隔离，转发只存无正文占位 |
| 全局清理 | scope终态账本和缓存／通知清理意图同事务持久 | 跨已核同账户设备／epoch清正文、保留副本和索引；失败保意图，下次启动／同步drain；未知旧结构隔离不提升资格 |
| 搜索／公告／媒体 | 搜索和公告来源只在当前RAM，公告持久投影剔除来源message；附件私有路径 | 精确GET与下载绑定原guard，global不被迟到回调复活；用户已显式交出给系统的文件不声称远程回收 |

[S1独立证据](../../../../.项目相关报告/测试/前端/HarmonyOS/20261116-权威同步/README.md)保留原24／41、32方法HAP及失败；后续第25项确认owner引用revision独立于Message.version。该兼容修复现已纳入下述S2新HAP，旧包不追认。主机Store用实际SQLite适配器，不是Harmony RDB NAPI；设备及真实鸿蒙HTTPS未验，qualifiedACK与after_receipt仍未实现。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">schema2本人状态</span><!-- jobs-toc:heading-end -->

普通同步实时检查`sync_self_state`后自动安全选择schema2；S1控制记录、引用、事件和页暂存按旧stream在同RDB事务归档，新流先全快照，原认证namespace／设备与每库物理UUID／Outbox／终态／清理意图不迁移或重发。已有S2不能因能力消失降级。协议schema2与RDB的SecurityLevel.S2不是同一个概念。

| 入口 | 默认／持久化／生命周期 | 代码与当前验证 |
| --- | --- | --- |
| 设置→本人同步状态、云字号 | small／standard／large云偏好；默认standard，local slider仍是本机临时可读性设置。只在新云版本时应用，按本人来源隔离 | Index／SelfState.font；35主机及应用HAP编译，设备未验 |
| 会话→本人设置 | 当前CAS／manualUnreadGeneration；置顶排序、隐藏／归档、“显示全部”恢复入口，静音只影响本机新通知 | SelfProtocol／SelfState.changeView；原body先入同RDB，不以隐藏删消息 |
| “将已显示消息标为已读” | 仅当前前台可见≥50%的有效对端消息ID，用户明确提交≤200个及原成员代际；history／同步不自动观察 | onVisibleAreaChange→observe；精确字符串读点／计数，仅本人元数据，不是对方回执或ACK |
| 本人云草稿／所选回复 | 本人独立文本≤16384 UTF-8字节；当前da1，回复精确GET取dr1并核所见contentVersion，原nonce／CAS／proof入self_operations | SelfState.saveDraft；普通消息／投影不持久临时许可，绝不复制quote正文 |
| 采纳云文本／恢复文本 | 云更新不覆盖输入；明确采纳先核所见云版本／恢复op，重比整个本地draft与生命周期后同RDB事务换文本 | SelfState.adopt；clear仅清云端，原正式消息Outbox不改 |
| 待完成操作／继续原操作 | requestId与read／draft独立server operationId分开；先原body纯查，明确动作才原样续；prepared待核、retired冻结，已完成也纯查current | SelfState／self_operations；404／坏200不造成功，不换ID／proof |
| 旧会话本人草稿列表 | 只有本人metadata，缺当前会话时以明确只读个人条目打开；可查看／清旧文本，不取得聊天历史／附件／发送权 | Index.openOwnDraft；没有伪造有效member或云会话记录 |

[本轮S2证据](../../../../.项目相关报告/测试/前端/HarmonyOS/20261116-S2本人状态/README.md)分别封存35／35主机（25基础＋10 S2）、41／41旧规则和37项仅编译Hypium。新HAP包含S1引用版本修复；HDC、真实RDB／AssetStore／可见性回调、十语／主题实际渲染与鸿蒙HTTPS均未设备验证，不能用其它端的真服务结果补算。

RDB设置synchronous=FULL只是配置，设备断电和完整收讫／清云资格仍待验证。原生AssetStore使用DEVICE_UNLOCKED与SYNC_TYPE.NEVER，不设置卸载后保留；完整凭据对紧凑编码并限制UTF-8小于1024字节，单次OVERWRITE替换同一alias，失败不拆分成两个秘密条目、不先删旧值。只有明确未命中返回空，服务错误不静默覆盖。令牌不进RDB、普通偏好或日志；单次调用不等于已证明设备断电原子性或AssetStore与RDB跨库事务。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">认证刷新与未知结果</span><!-- jobs-toc:heading-end -->

设置现提供“修改本人密码”及本机原请求列表，未登录时仍可进入设置重输原密码对核对旧单。`PasswordChange／PasswordStore／PasswordText`持久原nonce及非秘密实例／本人／设备／family／epoch，只在RAM组装密码对／OTP，不保存密码摘要；首次确认后纯查再创建，未知只查，明确同单重试不借新family凭据。原RDB事务同时更新责任与family暂停marker，冷启动和业务／refresh均拒绝旧未知家族，changed旧家族也保持阻断。成功仅清匹配原family，重新输入新密码登录；不会清后来登录的凭据或自动发送旧Outbox。十语22键、三主题、20项逐页本机列表与空态／重载均已接线，页面离开／后台清敏感输入。[实现与限定验证](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS改密.md)与旧认证／导出结果分列。

服务端合同为AT15分钟、RT空闲30天、首次认证起绝对90天；客户端保存并验证服务端UTC期限，不用本地计时器自行延长。JSON、文件上传、下载和头像使用同一AuthCoordinator：只有明确ACCESS_EXPIRED协调一次refresh，当前family并发请求共用同一刷新任务。成功的新凭据对先写安全库，再完成RDB公开交接记录，之后才对业务可见；scope／原AT检查防止晚401、冷启动context或退出结果清除新设备。

refresh超时、响应丢失或安全库写失败后，持久非秘密family／原generation／requestId与unknown门禁，停止自动业务和旧RT重用。用户可用当前密码／OTP明确本人验证，沿已保存previousFamilyId及完整previousRequestIds闭包建立新认证；实时auth_retirement_chain缺失时拒绝新关联恢复。初始login／register／reauth在HTTP之前保存非秘密原意图；普通重试保持原ID与原字段，证明只在内存，不能重建旧证明时由用户明确选择新关联认证。未知register且账号未确认存在时坚持原register，不凭本地超时改为造号型reauth。

旧单AT安全条目不视作RT；原空间保留并冻结，新凭据按personal来源新空间落地。安全库已写、RDB交接未完成时，冷启动只能从匹配原requestId／family／代际的完整凭据恢复交接，不再消费旧RT。设备上的锁屏、进程崩溃／断电和AssetStore服务故障仍待签名设备测试。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">正式本人导出 <span id="harmony-personal-export"></span></span><!-- jobs-toc:heading-end -->

设置内已接原生导出页／本设备任务记录、十语三主题及完整Logo空态／重载。`ExportProtocol／ExportService／ExportStore`以当前namespace／family和已有RDB物理UUID持久原create／cancel完整body、hash与nonce，先纯查原单，明确fresh404后由用户显式同体重试；cap撤回仍能核对和取消，不新建或下载。原正式消息Outbox及聊天正文不复制到本模块，票／ATRT／制品key不进RDB。

`Api.dataExport／ExportFiles`接同源鉴权流→私有文件→有界ZIP／服务端安全文件名／长度／SHA→文件与父目录fsync→系统DocumentViewPicker.save。保存前重取当前ready与新RAM短票，目标写失败不报成功；取消选择明确未保存，跨身份／page晚响应拒绝，退出清私有暂存。上限1GiB／目录32MiB是本端限制，不虚称其它端可绕过。

[原正式导出报告](../../../../.项目相关报告/测试/前端/HarmonyOS/20261116-正式本人导出/README.md)保留原15主机与4GiB门禁记录。当前[全项目回归](../../../../.项目相关报告/测试/回归/20261116-全项目回归/Android-HarmonyOS.md)实际18／18主机反例通过，应用ceb9df45／42方法测试9c5eec59 HAP均编译通过，原生编译首次失败日志保留；旧37方法Dist未覆盖。真实RDB／文件NAPI／系统选择器、鸿蒙HTTPS、安装及Hypium执行仍未验。

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">尚未验收与剩余I边界</span><!-- jobs-toc:heading-end -->

本轮没有签名、模拟器／真机执行或真实鸿蒙后端联调。[访问刷新限定证据](../../../../.项目相关报告/测试/前端/HarmonyOS/20261115-访问刷新/README.md)区分41项实际纯主机测试、应用／测试HAP构建和未执行的设备用例，保留各旧切片原计数与原件。仍需设备核对生命周期、CA拒绝路径、所有语言／字号／三主题、通知、媒体打开／播放、AssetStore、RDB耐久和原结果丢响应／恢复竞态。完整本人数据导出／受控导入迁移、资格ACK与清云、全部I容量及无障碍等仍未完成，不能把更多源码和HAP算成全I或243项验收。

正式本人导出已有上述原生源码、18主机反例及应用／42方法测试HAP编译证据，仍待设备／真实网络与系统保存。本人主动改密现有独立原生入口及原责任服务，不借旧42方法HAP证明新源；账号注销、受控导入迁移、完整群治理、资格ACK与清云仍继续实施。厂商远程推送、多人会议、地图、支付、产品SDK和E2EE按后续标段接入。

前台同步优先使用 WSS 提示，接通及恢复后沿 RDB 游标走 HTTPS 补拉。已有发送准入的会话可离线入队，待发消息菜单提供查单和原 ID 重试。直接私聊的底部工具面板提供一对一视频通话，ArkWeb 以已登记 CA 获取专用通话页面，并将系统授权后的媒体交给 WebRTC。当前已构建未签名 HAP，鸿蒙设备的 WSS、媒体采集与通话运行仍待核验。[单机资产盘点](../../../../.项目相关报告/资产盘点/README.md#single-node-sync-webrtc-assets)

[后端契约](../../../服务端代码/Go/接口契约/README.md) · [最新限定证据](../../../../.项目相关报告/测试/前端/HarmonyOS/20261115-提及公告与分页/README.md) · [产品记录](./PRODUCT.md) · [设计记录](./DESIGN.md)。

消息原发信资格绑定及旧记录保护见[专项证据](../../../../.项目相关报告/测试/前端/HarmonyOS/20261115-原发信资格/README.md)。原资格失效冻结原记录；媒体上传不改用后来会话资格，旧服务不接收POST。设备上的RDB／HTTP组合仍待验证。

[原角色资格专项](../../../../.项目相关报告/测试/前端/HarmonyOS/20261115-原角色资格/README.md)：23项主机规则执行、应用及23用例测试HAP编译通过；设备与真实鸿蒙HTTP未验。

普通转发已接原生源版本重选、原始引用入队、未知结果纯查／明确重投、转发投影清理与固定消息附件代理；[本轮25规则／HAP证据](../../../../.项目相关报告/测试/前端/HarmonyOS/20261115-普通转发/README.md)不代表鸿蒙设备运行。


本轮追加能力撤回与恢复代际反例：旧原单允许匿名纯查询；全部续跑必须重新通过能力门禁，404 未建立原单须由原家族 AT 创建。更新验证为鸿蒙15项主机通过、两端应用与测试包重新编译；Android新增第5项 Room 反例仅已编译，未执行设备测试。


本人注销设置入口已接当前服务端优先的真实申请／原单查询、5分钟用途证明与冷静期取消；原nonce／身份与取消nonce只存非秘密RDB，秘密／proof仅内存，离页／后台失效上下文；认证冷启动先查暂停marker。completed后只清本人RDB空间与已登记的私有文件，导出暂存按namespace隔离。注销12项、改密16项、认证45项host通过；应用及50方法test HAP已编译，unsigned／Hypium未执行。见[注销报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS注销.md)。


## <span id="jobs-toc-heading-11" data-jobs-toc="v2">群治理与邀请</span><!-- jobs-toc:heading-end -->

群成员页→“群治理与邀请”，设置→“通过分享码入群”。`GroupTools／GroupStore／GroupText`与Index原生页接群禁言、普通成员发言间隔、人数上限、管理员角色、个人禁言、群主转让／解散、独立治理恢复、邀请码创建／撤销／复制、审批和三类50项UUID分页。群主／管理员不受普通成员全员禁言与发言间隔限制；恢复只在服务端`canRecover=true`显示并使用RAM OTP／step-up。危险操作确认时冻结所见版本及actor、target原MG／RG，冲突由用户重新加载后新建，重试不默默重基。

公开原责任保存到RDB的`group_action_intents`，按本人／部署隔离；原nonce结果GET先查，只有明确404且用户显式重试才发原body。原namespace／device／family精确匹配才可续，旧行缺family不补原资格；旧restoreEpoch只能查原结果；未知写入先标unknown，不把依赖403当未创建。统一分享码`JobsIM-Invite-1:<标准Base64 UTF8 JSON>`绑定部署，token只留RAM与用户明确复制的剪贴板，原入群仅存nonce+inviteId；重启后重输同码续原单，pending申请明确显示待审批。页面离开／后台、重载发现角色撤回清内存邀请，迟到身份不发布。十语37键、三主题、完整空态／重载沿用原生控件及按本人命名空间的注销清理。

[群控限定报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS群控.md)记录20项Harmony服务／SQLite桥反例、28项Android JVM与两端原生编译；新增7个Android群控Room方法和54方法Hypium均只编译，未执行设备或真实本端HTTPS。旧包和历史结果不追认当前源码。

2026-11-17后增取消门禁源码：unknown取消先纯查询，同原cancelVersion才允许用新证明明确续同nonce；旧缺版本记录与查询新版都保持只读，不静默补资格。十语新增先查／冻结说明。新增Harmony4主机反例（目标16）、Android4 Room方法（目标9）及Hypium3方法（目标57）未运行／未编译，受低于4GiB磁盘门禁限制；旧APK/HAP及先前12主机结果不追认该增量。见`.项目相关报告/实现进度/20261116-剩余能力闭环/注销证据/取消原版本新增源码待验.json`。


2026-11-17普通个人历史迁移已新增源码入口、原请求耐久、配对／发送／只查／接收／撤包、独立可读历史与原件保存；40键×10语言沿现有三主题。当前新增UI及文件／global清理尚未编译或设备运行；Android首次33 JVM只覆盖其归档的前期草稿和录音5项，新迁移6 JVM／Harmony13 host均待执行。原APK/HAP不追认新源码。协议、文件位置及分层验证见[两端普通迁移报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS普通迁移.md)。

取消增量另有[Harmony16项实际host](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/注销证据/HarmonyHost-fMtui1/结果.json)；该轮输入冻结不包含后续迁移表清理增量，Android9 Room／Hypium57仍未在新包执行。


当前迁移／逐store收讫最终：Android150输入、54 JVM通过，双APK9660aa38／7b3f14b4构建并设备读回一致；105仪器逐项核齐，本地102为86通过／16明确Assume跳过，同包另3真实HTTPS通过（S2／草稿／UI），0失败。迁移3、注销9和Receipt真实Room／文件4亦独立16／16通过。Harmony迁移22／receipt23／sync36 host，70输入双HAP5ecddaa4／7f71c4d5成功，63 Hypium仅编译。修复可信OS root别名、同physical probe与迟到global，移动端按本次bytes＋64MiB reserve判断；宿主4GiB门禁保持。默认不开自动收讫、不授生产资格，未知只查原单；真实迁移／receipt HTTPS、管理员矩阵、物理断电及Harmony设备另验。详见[逐store限定报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS逐store收讫.md)。
