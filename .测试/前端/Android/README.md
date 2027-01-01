# <span id="前言">Android 原生测试</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、入口与模式](#jobs-toc-heading-2)
- [二、测试来源](#jobs-toc-heading-3)
- [三、当前证据](#jobs-toc-heading-4)
- [四、本地 HTTPS 与截图](#jobs-toc-heading-5)
- [群治理当前候选](#jobs-toc-heading-6)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：53（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**两期端到端加密**　从各期 Android 工程执行 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1 ./gradlew --offline :app:testDebugUnitTest :app:assembleDebug :app:assembleDebugAndroidTest`。两期分别通过 78 项 JVM 测试，含[协议与明文拦截测试](./Unit/E2EEProtocolTest.kt)的单聊、群聊、密钥重载、签名与上下文校验、设备批准、文件上下限及旧请求拒绝。两期调试 APK 和测试 APK 均已编译，另用独立临时密钥验证 Web 与 Android JVM 代码双向收发文本、群聊和带说明的文件。本轮未安装到模拟器或真机。下文旧版云草稿、转发和迁移结果仅作历史记录。

**账户身份绑定与注册图形码**　两版分别通过 71 项 JVM 测试，应用及测试 APK 离线构建通过。[联系方式测试](./Unit/ContactSecurityTest.kt)覆盖绑定开关组合、图形码前导零、60 秒边界、短信试用码、脱敏匹配与密码校验。区号测试逐项回填 245 条记录，核对同号地区、搜索、无系统地区时的默认值与完整号码粘贴。两版在独立的 Android 37 模拟器上各通过 14 项账户、会话与改密仪器测试。[注册会话测试](./Instrumentation/MobileAccountTest.kt)核对图形码请求、注册后询问和换号清理。另用本地 HTTPS 模拟接口点测登录按钮置灰、应用内咨询及回复、退后台暂停轮询、注册换图、注册后询问、仅开启手机时的绑定页和带箭头的帮助浮窗。短信试用中，重复点击未再次发起请求，提交字母后显示号码已保存、尚未验证。随后通过单元测试复核短信绑定和找回分开判断的逻辑。仍待真机和真实服务验收，未投递邮件或短信。

**2026-12-25 连续同步**　全套 65 项 JVM 测试通过，含循环游标和前进时重用游标的反例。[同步测试](./Unit/SyncWireTest.kt)覆盖单次唤醒连续推进 501、1,001、10,000 个位置、调度让出、取消与限流、跨代倒时和超过 2⁵³ 的排序。主机 SQLite 按 [Room 9 定义](../../../项目代码/大前端代码/移动端代码/Android/app/schemas/com.jobs.im.ChatDatabase/9.json)建表并执行实际升级 SQL，样本原 33 列保持不变，新增两列为空字符串，与 [Room 10](../../../项目代码/大前端代码/移动端代码/Android/app/schemas/com.jobs.im.ChatDatabase/10.json) 列定义一致。[连续提交与无进展](./Instrumentation/AuthoritativeSyncTest.kt)和 [V8 起点迁移](./Instrumentation/Migration8To9Test.kt)仪器用例已编译，未在设备执行。真实 HTTPS、万条正文积压与时延指标仍待验证。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、入口与模式 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[当前全项目回归](../../../.项目相关报告/测试/回归/20261116-全项目回归/Android-HarmonyOS.md)在原生导出十语文案调整后，离线执行16 JVM（0失败／错误／跳过）及应用／测试APK构建。新应用3e72d039、测试76826edf及XML只归档到本轮回归目录，旧e295／5774与原报告保持各自范围；没有ADB目标，本轮没有仪器、系统保存或真实HTTPS执行。

从仓库根运行：

```sh
.测试/前端/Android/运行测试.command/运行测试.command unit
.测试/前端/Android/运行测试.command/运行测试.command emulator
.测试/前端/Android/运行测试.command/运行测试.command device
```

`check` 检查 Java/Gradle 与 SDK；`unit`／`build` 编译 APK 并运行 JVM 测试。`emulator`／`device` 只使用已经启动／连接且 adb 已授权的对应目标，安装并运行仪器测试，不下载镜像或改其它设备。交互时使用 fzf 选择目标；列表始终提供「刷新设备」，用 Esc 取消。无交互可用 `ANDROID_SERIAL` 指定已枚举的目标。真机须开发者模式和 USB 调试，并在设备确认授权；模拟器由 Android Studio Device Manager 启动。Ctrl+C 终止本次测试，不卸载用户其他应用。

Gradle connected 测试可能安装后清理本测试包；执行只使用独立测试实例，不在个人正式账户上测试。日志与截图生成在工程根 `.项目相关报告/测试/前端/Android/`，失败保留非零退出码；APK另导出到工程 `Dist/`。报告不包含账号密码、令牌或消息秘密。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、测试来源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

- [OwnPasswordRulesTest](./Unit/OwnPasswordRulesTest.kt)：4项JVM覆盖NFC／码点／边界、拒绝复用、未知／changed家族门禁、秘密诊断脱敏及十语键；[OwnPasswordLifecycleTest](./Instrumentation/OwnPasswordLifecycleTest.kt)另有4项真实Room适配源码，覆盖重建、原责任无秘密、只读查单、错误证明、原家族／新家族隔离与迟到回包。仪器方法本轮仅编译，不写成设备已执行；[独立报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS改密.md)保留实际命令与当前包。

- [语言与主题](./Unit/IsolationTest.kt)核对语言回退和系统明暗。[账户界面](./Instrumentation/MobileAccountTest.kt)核对语言切换后的账户提示，编译与设备执行分开记录。
- [Unit/IsolationTest.kt](./Unit/IsolationTest.kt)：不同可信连接档案隔离、演示禁止正式发送、拒绝不安全／带秘密URL、十语词条完整，以及恢复代际变化不重发旧Outbox，以及证书输入在整文件分配前受大小限制。
- [Instrumentation/DatabaseIsolationTest.kt](./Instrumentation/DatabaseIsolationTest.kt)：在实际 Android RDB环境验证 Room 正式与演示分库、pending保持，并检查 SQLite synchronous=FULL。它不等于断电、清云或灾备资格验证。

Gradle通过 `sourceSets.*.kotlin.directories` 引用以上唯一外置源，不在业务目录复制。

可选 `live-emulator`／`live-device` 另执行真实HTTPS双账户业务，必须显式提供 `JOBS_IM_TEST_URL`、`JOBS_IM_DEPLOYMENT_ID`、`JOBS_IM_CA_FILE`，仅用于隔离测试服务器；会创建带android前缀的测试账户和会话。默认设备模式的LiveApiTest没有服务参数时跳过，不能记为联调通过。

- [LiveApiTest.kt](./Instrumentation/LiveApiTest.kt)：已核对CA／主机／部署的原生HTTPS、默认不信测试CA应拒绝、注册／好友／私聊幂等／编辑／反应／置顶／收藏／上传／撤回与退出。

  使用 `adb shell am instrument` 定向运行 `LiveApiTest` 时，可附加 `-e verifyLiveWake true`，检查已登记原生设备协商 `jobsim-sync-v1`、收取实时提醒和经 HTTPS 读取消息。附加 `-e verifyOfflineSend true` 会在模型传输层模拟断网，核对待发持久化、只读查单及按原发送 ID 明确重试。两个开关均需配合隔离 HTTPS 实例的 `liveUrl`、`deploymentId` 与 `caBase64` 参数。

- [VideoCallPageTest.kt](./Instrumentation/VideoCallPageTest.kt) 使用隔离私有 CA 和发布构建的 Web 页面，检查 Android WebView 的通话入口和同源桥接。定向运行时指定 `liveUrl` 与 `caBase64`，该实例需提供 `/rtc-call/` 及对应静态资源。

- [StorageLifecycleTest.kt](./Instrumentation/StorageLifecycleTest.kt)：当前目标schema2→9升级保留原payload／ID／epoch（本轮未执行此类，历史2→8证据独立），消息／游标事务失败回滚、超大数字字符串、待发对账、新草稿保护、未读去重及隔离数据库关闭重开；匿名重新连接也冻结原 profile／deployment／旧 epoch 的所有账号待发。
- [ModelClosureTest.kt](./Instrumentation/ModelClosureTest.kt)：真实 HTTPS 的原生 ViewModel，收件箱／本人关系、群成员资格代际、只读门禁、消息／头像／举报丢响应后原操作重试、current=false 当前资料、附件鉴权下载、设备撤销和 ViewModel 重建后的 Keystore 恢复；并发轮询／打开会话去重及发送期间新草稿保留。
- [NotificationPrivacyTest.kt](./Instrumentation/NotificationPrivacyTest.kt)：实际系统通知的命名空间隔离与正文隐藏，测试完恢复自己的通知设置。
- [NativeUiTest.kt](./Instrumentation/NativeUiTest.kt)：真实 Activity 的冷启动、聊天／群成员／设置、原生明暗／跟随系统截图；仅测试自己的隔离账号。

- [AdmissionFenceTest.kt](./Instrumentation/AdmissionFenceTest.kt)：原生持久待发在错过退出／重入并冷恢复后，仍用原 sendAdmission／clientMsgId 对账并永久冻结；旧行不补新资格，旧服务缺强制能力时不 POST，对当前新意图和同 ID 改 token 冲突作真实验证。
- [DiscoveryLifecycleTest.kt](./Instrumentation/DiscoveryLifecycleTest.kt)：真实 51 条搜索／收藏的 50＋1 分页，不透明游标、精确源编辑读回、目录遗漏会话、退出重入旧原文拒绝及账号切换晚回包隔离；目录遗漏由测试传输层过滤，不冒充真实创建 101 会话。
- [CollaborationLifecycleTest.kt](./Instrumentation/CollaborationLifecycleTest.kt)：提及草稿重建、原消息丢响应同 payload 重试、成员提及与 @所有人权限、contentVersion 公告源、原公告 current=false 不回滚及编辑失效。
- [RoleAdmissionLifecycleTest.kt](./Instrumentation/RoleAdmissionLifecycleTest.kt)：真实 owner→member→owner 原角色资格永久失效，旧 @所有人及公告不补新资格；无能力／旧缺角色记录只读原结果，不 PUT／DELETE。
- [DiscoveryCollaborationUiTest.kt](./Instrumentation/DiscoveryCollaborationUiTest.kt)：原生收藏与搜索、精确原文／提及显示、点击成员选择发送、公告发布／清除及持久主题设置；以服务端事实断言操作结果，截图范围见对应报告。
- [ForwardLifecycleTest.kt](./Instrumentation/ForwardLifecycleTest.kt)：真实引用转发原 body 先落盘、HTTP 前离线／真实提交后丢响应、只读核对与明确原发送重试、来源编辑重选、源成员重入旧资格永久冻结、缺能力禁止创建、暂时同版本未知投影去正文及文件来源撤回后禁止下载。
- [ForwardUiTest.kt](./Instrumentation/ForwardUiTest.kt)／[NativeForwardActions.kt](./Instrumentation/NativeForwardActions.kt)：实际原生目标选择、未知结果核对与显式原 ID 重试，服务端事实断言及深色截图；操作器只按可见原生节点点击，不调用业务方法代替点击。
- [ApiFixtures.kt](./Instrumentation/ApiFixtures.kt)：只为隔离测试的新意图读取当前 Conversation 快照，不供业务代码调用。

- [NativeSessionLifecycleTest.kt](./Instrumentation/NativeSessionLifecycleTest.kt)：真实 Keystore／AtomicFile及Room关闭重开，12协程单航班、保存失败与unknown不重用旧RT、已存安全回执续交接、旧设备Outbox及晚入队冻结、原认证链不可回填、旧401不能借新family；网络部分明确为受控传输夹具。
- [NativeSessionHttpsTest.kt](./Instrumentation/NativeSessionHttpsTest.kt)：独立新CA真实401期限夹具刷新、真实提交后丢响应与本人重新验证、R0已成／R1未POST／R2完整闭包退休、原生明暗按钮与安全库冷恢复。只能通过[原生刷新定向入口](./native_refresh.py/README.md)或等效受控host协调器运行；普通live参数不会自动启用它。


- [Migration8To9Test.kt](./Instrumentation/Migration8To9Test.kt)：使用 [V8原件](./InstrumentationAssets/JobsIM-schema8.json)及[三方来源](./InstrumentationAssets/Schema8来源.json)，只在独立UUID库按原createSql／索引／setupQueries建V8；真实BundledSQLite走既有8→9。四表原列及所有TEXT逐字节比较，原历史／草稿／pending forward原体／frozen／原操作／native_scope保留；received forward按既定策略遮蔽；新sync表空、无原资格继承，显式新登记仍未ready。schema8只在testAPK，不进入产品资源。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、当前证据 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

正式本人导出新增[5个JVM文件／ZIP反例](./Unit/PersonalExportFileTest.kt)已过；当前全部16 JVM／0失败／0跳过（6旧Isolation＋5旧SyncWire＋5新导出），主包1588c450与test76826edf构建通过。[5个Room／模型原生注入方法](./Instrumentation/PersonalExportLifecycleTest.kt)仅编译，未安装／执行，独立输入及首轮编译FAIL见[本轮报告](../../../.项目相关报告/测试/前端/Android/20261116-正式本人导出/README.md)。不借旧5774的11／23／3追认；源码含CreateDocument入口，实际选择／取消、URI保存、文件／目录fsync及HTTPS均须另约原生窗口，本轮不启动AVD或自动连服务。

S2 本人状态／云草稿已完成[限定同源验证](../../../.项目相关报告/测试/前端/Android/20261116-S2本人状态/README.md)：JVM11、同包原生23（原10＋SelfState13）及新E2真实HTTPS／UI3分别通过、0失败／跳过，不跨轮累加。产品5774／测试7067安装读回一致；真实6family均明确关闭。5张截图已实看，其中3张过渡帧不作稳定终态视觉证明；旧失败均保留。下述旧10项报告仍指978原候选，不追认本轮新包。

当前权威同步应用／测试APK已构建，JVM10项（新增4＋原6）与仪器10项（8同步＋1旧Api身份＋1V8迁移）分别通过、无失败／跳过。新增 [SyncWireTest.kt](./Unit/SyncWireTest.kt) 的4个JVM反例和 [AuthoritativeSyncTest.kt](./Instrumentation/AuthoritativeSyncTest.kt) 的8个原生注入方法，另在 NativeSessionLifecycleTest 增加旧 Api 对象不能借新 family 的1个反例；另有 [Migration8To9Test.kt](./Instrumentation/Migration8To9Test.kt) 的1项真实迁移。原9与新增1在最终同包整组10项重跑，不相加旧轮计数。覆盖原始 bytes SHA／UTF8、opaque client ID、缺页／原 nonce 重启、原 body＋route proof CAS、持久 restriction、跨device／retained global终态、forward占位，以及辅助查单503／网络未知／不完整200不阻塞已验同步，以及commit后中断、Room重开、空增量续清与自有媒体删除失败重试，以及精确GET／业务回执的deleted在sync事件前保护所有holder。所有 API 都是进程内注入，不声称实际 HTTPS／NATS 通过。

StorageLifecycleTest 当前源码已改为 history 同 clientID 不自动清 Outbox，迁移目标为 schema10；下列历史报告的 schema2→8、6＋10等原结果仍只证明其原输入／原APK。[权威同步检查点](../../../.项目相关报告/测试/前端/Android/20261116-权威同步/README.md)保存旧认证输入、失败原raw与最终同包证据；新增有界[构建入口](./sync_build.py/README.md)及[定向仪器入口](./sync_instrument.py/README.md)，执行前须协调磁盘与既有原生工具窗口；不要覆盖 canonical e295 包来冒充本轮结果。

访问／刷新家族及新CA定向结果见 [访问刷新限定报告](../../../.项目相关报告/测试/前端/Android/20261115-访问刷新/README.md)；该认证历史包6 JVM＋10仪器通过，原始失败与中间轮保留，不与旧轮相加。引用式转发与当前受影响回归见 [引用转发限定证据](../../../.项目相关报告/测试/前端/Android/20261115-引用转发/README.md)。此前搜索协作和角色资格的定向证据见 [搜索协作限定证据](../../../.项目相关报告/测试/前端/Android/20261115-搜索协作/README.md)。原生功能的 6 JVM／8 仪器基线与限定截图保存在 [20261115 基础闭环](../../../.项目相关报告/测试/前端/Android/20261115-基础闭环/README.md)；此前发送准入围栏源码／APK 的实际结果见 [发送准入限定证据](../../../.项目相关报告/测试/前端/Android/20261115-发送准入围栏/README.md)。旧报告保持当时范围，不把跳过的 live 测试计作通过。未真机验收，尚未证明全部页面、十语／主题／字体组合、断电／灾备或完整 I 业务通过。

[被测工程](../../../项目代码/大前端代码/移动端代码/Android/README.md)。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、本地 HTTPS 与截图 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

Android 模拟器中的 127.0.0.1 属于设备本身。若隔离服务只监听宿主回环地址，须对已确认的专用目标显式设置 `adb -s <serial> reverse tcp:8443 tcp:8443`，再使用证书 SAN 覆盖的地址；测试不改系统信任或全局代理。该路径不证明手机局域网／公网可达。

手动 Gradle 运行并需保留本测试包／截图时，可加 `-Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true`；不要在个人正式账号设备上执行。NativeUiTest 图片位于本测试应用专属外部文件目录 `UiEvidence/`；搜索协作原生截图为 `DiscoveryUiEvidence/`，转发为 `ForwardUiEvidence/`，与对应测试 XML／APK 指纹一起保存。



本轮追加能力撤回与恢复代际反例：旧原单允许匿名纯查询；全部续跑必须重新通过能力门禁，404 未建立原单须由原家族 AT 创建。更新验证为鸿蒙15项主机通过、两端应用与测试包重新编译；Android新增第5项 Room 反例仅已编译，未执行设备测试。


当前新增`Unit/OwnDeletionRulesTest.kt`4项和改密第5项规则反例，全部JVM合计25项通过。`Instrumentation/OwnDeletionLifecycleTest.kt`新增5项实际Room／缓存清理反例，改密instrumentation增至6项并改正`JobsIM-test-`专用DB名；11个新增方法均在test APK DEX核到，尚未设备执行。原始日志和包见[两端注销报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS注销.md)。


## <span id="jobs-toc-heading-6" data-jobs-toc="v2">群治理当前候选</span><!-- jobs-toc:heading-end -->

[GroupRulesTest](./Unit/GroupRulesTest.kt)新增3项JVM（精确正整数／邀请诊断脱敏／十语完整），当前全量28项通过、无失败／错误／跳过。[GroupLifecycleTest](./Instrumentation/GroupLifecycleTest.kt)7项真实Room适配源码覆盖转让确认后不重基、未知邀请纯查／token不落盘、冷启动同码同nonce、迟到身份、角色撤回清RAM；这7项仅编译，未运行设备。应用／test APK和原始日志、源码映射归档到[群控限定报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS群控.md)；旧Dist不改，不能由编译推断UI、RDB生命周期或真实HTTPS通过。


2026-11-17后增取消门禁源码：unknown取消先纯查询，同原cancelVersion才允许用新证明明确续同nonce；旧缺版本记录与查询新版都保持只读，不静默补资格。十语新增先查／冻结说明。新增Harmony4主机反例（目标16）、Android4 Room方法（目标9）及Hypium3方法（目标57）未运行／未编译，受低于4GiB磁盘门禁限制；旧APK/HAP及先前12主机结果不追认该增量。见`.项目相关报告/实现进度/20261116-剩余能力闭环/注销证据/取消原版本新增源码待验.json`。

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>


2026-11-17普通个人历史迁移已新增源码入口、原请求耐久、配对／发送／只查／接收／撤包、独立可读历史与原件保存；40键×10语言沿现有三主题。当前新增UI及文件／global清理尚未编译或设备运行；Android首次33 JVM只覆盖其归档的前期草稿和录音5项，新迁移6 JVM／Harmony13 host均待执行。原APK/HAP不追认新源码。协议、文件位置及分层验证见[两端普通迁移报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS普通迁移.md)。

取消增量另有[Harmony16项实际host](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/注销证据/HarmonyHost-fMtui1/结果.json)；该轮输入冻结不包含后续迁移表清理增量，Android9 Room／Hypium57仍未在新包执行。


当前迁移／逐store收讫最终：Android150输入、54 JVM通过，双APK9660aa38／7b3f14b4构建并设备读回一致；105仪器逐项核齐，本地102为86通过／16明确Assume跳过，同包另3真实HTTPS通过（S2／草稿／UI），0失败。迁移3、注销9和Receipt真实Room／文件4亦独立16／16通过。Harmony迁移22／receipt23／sync36 host，70输入双HAP5ecddaa4／7f71c4d5成功，63 Hypium仅编译。修复可信OS root别名、同physical probe与迟到global，移动端按本次bytes＋64MiB reserve判断；宿主4GiB门禁保持。默认不开自动收讫、不授生产资格，未知只查原单；真实迁移／receipt HTTPS、管理员矩阵、物理断电及Harmony设备另验。详见[逐store限定报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/Android-HarmonyOS逐store收讫.md)。
