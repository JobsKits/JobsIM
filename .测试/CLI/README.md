# <span id="前言">JobsIM CLI 测试</span>

![JobsIM](../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、SQLite 与故障边界](#jobs-toc-heading-2)
  - [1.1、中文菜单与账号交互](#cli-interactive)
- [二、真实 HTTPS 联调](#jobs-toc-heading-4)
- [三、搜索协作专项](#collaboration)
- [四、访问／刷新家族与系统凭据](#auth-refresh)
- [五、权威同步本地回归](#authoritative-sync)
- [六、正文收讫本地闭环](#content-receipts)
- [七、完整附件收讫本地闭环](#object-receipts)
- [八、正式本人导出客户端](#personal-data-export)
- [九、本人主动改密客户端](#own-password-change)
- [本人注销](#jobs-toc-heading-12)
- [逐store合格收讫候选](#jobs-toc-heading-13)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：45（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、SQLite 与故障边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

```sh
node 运行测试.mjs/运行测试.mjs
```

使用 `GO_BINARY` 可指定本机的 [**Go**](https://go.dev/) 工具链。运行器从自身位置解析工程，通过临时 `overlay` 发现本目录全部普通 `*_test.go` 文件。测试代码留在本目录。

### 1.1、<span id="cli-interactive">中文菜单与账号交互</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[身份绑定测试](./contact_verification_test.go)覆盖区号列表与号码拼接、图形码换图、注册后跳过与帮助、短信体验任意输入与未验证结果、冷却、掩码匹配、客服和会话内改密。另验调试实例 4 字符找回与改密，线上实例、未知下限和管理员改密仍按 15 字符校验。[账号测试](./auth_interaction_test.go)区分明确拒绝和认证结果未知，核对恢复码与管理员重置凭据发往各自的接口。[选择与聊天测试](./interactive_test.go)覆盖中文别名、编号回退、取消、进入群聊及建群。验证 `chat` 在仅有好友时可以发起单聊，按成员 ID 去重，同群好友仍可单聊，已有会话或取消选择不提交创建请求。好友列表读取失败时核对提示与已有会话，`members` 仍只列群聊。[好友与资料测试](./social_test.go)核对申请、资料修改、取消和版本变化。现有英文交互脚本显式传 `--lang en`。

[交互终端回归](./interactive_chat_screen_test.go)覆盖 ↑／↓ 调取菜单命令、过滤私密输入、来信期间保留草稿、权威增量消息去重、隐藏不可用正文、发送成功静默、错误脱敏和管道回执兼容。[在线状态回归](./presence_test.go)覆盖在线上报、续期和退出。阻塞在添加好友、选择会话、聊天帮助和待发原消息 ID 输入时，由隔离服务返回 `ACCESS_EXPIRED`，验证刷新后恢复上报，并检查迟到的响应不会覆盖退出或切换后的身份。回归使用临时数据库与隔离服务，真机跨端联验另计。操作见[终端聊天](../../项目代码/大前端代码/CLI端代码/README.md#terminal-chat)。

[通话测试](./calls_test.go)检查设备检测未通过时禁止信令、回环地址与来源校验、一次性票据、单聊和媒体类型限制。默认回归无需麦克风或摄像头。浏览器连接、权限及物理设备需另验，操作见[单聊通话](../../项目代码/大前端代码/CLI端代码/README.md#cli-calls)。

[归零测试](./local_reset_test.go)使用隔离的默认配置目录，覆盖旧登录记录、跨地址的账号、多个实例共用的旧地址、真实 [**SQLite**](https://sqlite.org/) 身份信息和附属文件。另查活动锁、路径替换、错误断点和重试。另用隔离终端和本地 HTTPS 模拟服务验证归零后从 `help` 注册同名账号，只发起一次注册请求。退出客户端并切换地址后，再次归零能清空两类数据库。服务端联动见[双库归零测试](../部署/MacOS/README.md#数据库数据归零专项)。

跨版本验证使用同一临时数据目录和隔离 HTTPS 模拟服务。旧客户端登录收到 `401 INVALID_CREDENTIALS` 后退出，带菜单的修复前版本在同名注册时未发送请求。修复后在 `help` 选择注册可直接设置密码，只调用一次 `/api/auth/register`，编号与旧登录不同。自动化用例另查取消、用户名已占用、响应未知后沿原编号重试和已有会话的限制。

另用独立的真实调试后端、私有 CA 和空业务库验证。用旧客户端登录随机测试用户名，收到 `401` 后保留本地记录。重开客户端输入 `help`，选择「注册（账号保留，仅本次登录）」，先留空取消，再用同名注册并核对 `profile`。关闭客户端，启动全新进程，用同一账号登录并再次核对个人资料。两轮均通过，未要求另输 `yes`，非交互输入未获得临时会话。测试实例已清理。

先前版本本地运行 19 份文件，154 项通过，0 项失败。独立部署的认证协调测试和系统凭据库诊断需要专用环境，两项跳过。真实 [**fzf**](https://formulae.brew.sh/formula/fzf) 在 [**MacOS**](https://www.apple.com/macos/) 伪终端连接隔离 HTTPS 模拟服务，覆盖登录被拒后改选注册、两种密码重置、好友、修改昵称、单聊和群聊。敏感输入未回显。[**Windows**](https://www.microsoft.com/windows/) 和 [**Linux**](https://www.kernel.org/) 已交叉编译，原生终端待验。旧结果见[历史回归](../../.项目相关报告/测试/回归/20261118-全项目回归/README.md)。

**<span id="e2ee">端到端加密回归</span>**

[待发与收发](./outbox_test.go)使用各自的真实设备密钥、临时 SQLite 以及本机 HTTPS 模拟服务，验证单聊、三人群聊、新设备不能读旧消息、断线入队、原密文去重和名单变化后禁止重投。文件往返逐字节核验 256 KiB，拒绝空文件和超限文件。另查旧明文、转发、[云草稿原操作](./self_state_test.go)和个人迁移不会重新上传正文，[本机查找](./collaboration_test.go)不发送查询词。

另用临时 Go overlay 复用 [Web 测试桥接](../后端/接口/e2ee_web_test.go)，实际 CLI 与 Web 生产协议双向收发私聊文本、三人群聊 256 KiB 文件和说明，逐字节互解通过。该联调仅经本机进程管道，不计入以下自动测试。

基础版和标准版各运行 24 份 Go 测试文件，191 项通过，0 项失败。独立认证服务及系统凭据库诊断两项需专用环境，均未执行。测试验证 CLI 设备间的协议和存储行为，未验证与全部原生客户端的线上互通。

真实 SQLite／故障测试覆盖发送前持久事务、丢响应沿原ID、同ID异参拒绝、进程重开、账户／恢复代次隔离、旧队列冻结、正文与游标原子提交、大字符串ID、版本／游标防倒退，以及原JSONL显式整批迁入和源文件保护。搜索协作新增旧 map[string]string 摘要兼容、原 @所有人资格跨进程保留／缺能力只读／失效冻结、签名游标原样传回与查询／身份围栏、精确源重新鉴权、公告未知原操作／旧事实不回滚／拒绝正文持久化及 SQL 回滚。新增原发信资格跨进程重启不变、资格失效持久冻结、旧缺值不补齐及无能力声明服务不POST。新增治理原操作落盘后丢响应／重开沿原 ID、删除好友只冻对应 direct、原 payload 字节／hash 不变、退群前历史／游标撤回、注入 SQL 错误整事务回滚、原代际参数和 PATCH 未知结果不重放、schema1→2 保留旧行。治理本地冻结后显式对账只 GET，不因远端撤权请求未达而新建旧消息；既成退群结果确认不回填历史。网络故障由独立HTTP测试服务产生，不用返回本地成功代替。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、真实 HTTPS 联调 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

```sh
JOBSIM_CLI_BINARY=/your/jobsim JOBSIM_CA_FILE=/private/ca.pem node https-integration.cjs/https-integration.cjs
```

[联调入口](./https-integration.cjs/README.md)默认连接 `https://127.0.0.1:8443`，可用 `JOBSIM_SERVER_URL` 指定。真实创建两测试账户，验证私有CA和主机名、好友接受、发送、附件上传／消息／鉴权下载、已有文件不覆盖、进程重启后历史和草稿，以及同机另一账户缓存隔离。追加原操作跨进程保存、本人关系、删友／拉黑／解黑／reopen／新接受、原资格冻结、群改名／加踢／转让／离群，以及重入后旧离群代际不清新缓存或冻结新待发。测试使用不存在的媒体对象制造真实持久失败队列，不伪造本地已发送；SQL 故障与丢响应由前一节独立故障服务覆盖。退出撤销各自测试会话。

私有SQLite状态在临时目录，不保存密码／Token／恢复码；报告只保存断言、执行时间与二进制摘要。结构化结果及日志位于 `报告/`，本轮源码／二进制摘要和限定证据见[治理报告](../../.项目相关报告/测试/CLI/20261115-CLI治理/README.md)，局部通过不代表完整I或生产灾备验收。



[普通转发专项](../../.项目相关报告/测试/CLI/20261115-普通转发/README.md)：17组SQLite／故障及真实HTTPS转发通过。[转发运行器](./forward-https.cjs/forward-https.cjs)要求已有相应能力的真实后端和受管CLI；不启动假成功API。

## 三、<span id="collaboration">搜索协作专项</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[搜索协作报告](../../.项目相关报告/测试/CLI/20261115-搜索协作/README.md)分别保存当前 21 组 SQLite／故障和实际 HTTPS 51 条搜索／收藏分页、精确源、结构化提及、公告与角色门禁结果。[真实入口说明](./collaboration-https.cjs/README.md)要求匹配能力的隔离服务和本轮独立 binary；默认 28443，不覆盖此前普通转发基线产物。

`JOBSIM_CLI_REPORT_DIR` 可选择运行结果目录；全部路径从入口文件或调用者显式配置解析。跨轮数量不相加，完整 I／真机／生产灾备仍未验收。

## 四、<span id="auth-refresh">访问／刷新家族与系统凭据</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[刷新报告](../../.项目相关报告/测试/CLI/20261115-刷新家族/README.md)绑定本轮源码与产物。当前外置运行器新增[auth_test.go](./auth_test.go)及[auth_https_test.go](./auth_https_test.go)：31个顶层本机PASS，2个需显式环境的HTTPS／原生库默认跳过；不要用历史21加算当前数量。真实HTTPS协调器另通过原始CA、本人family SQL访问时钟、六并发单刷新及完整多层未知退休；系统库在该协调器测试中是有界内存替身，不能充当OS证据。

[原生终端入口](./auth-https.py/README.md)实测当前Mac系统库不可写时的明确TTY内存模式、实际刷新／唯一消息／对端读取与退出撤家族；非交互默认在认证HTTP前失败。Mac独立签名诊断如实记录DPK写不可用；Windows／Linux只完成amd64跨编译，目标系统安全服务仍未验。所有新增报告在独立目录，原治理／搜索／普通转发证据保留。

## 五、<span id="authoritative-sync">权威同步本地回归</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

本地 HTTP 夹具与 SQLite 覆盖 500、501、1,001、10,000、32,500 个增量位置，逐页检查落盘、发送暂停、64 页上限后的续拉、旧游标回环、断连、限流、事件流不完整和首个增量超限。35 条原队列按 32、3、32 次只读查询轮转，并检查历史顺序不受浮点精度影响。两期各通过 169 个顶层本地测试，真实 HTTPS 和系统凭据库两项需独立环境。

[sync_test.go](./sync_test.go)的 20 个顶层方法已加入运行器 overlay：独立 physical UUID 与原 Auth 32hex 分离、原登记／快照重开续跑、原 bytes digest／缺页／精确计数、末次分类／权限／迟到 guard、完整原路由／body 只读 proof 与 hash CAS、低版本 global 优先、普通副本资格 hash、能力消失不回退、事务回滚与跨 device 清理意图恢复、已注册库缺 UUID 拒绝。现有方法内另含错路由 global、缺 contentVersion／deleted、可用 forward 查单与旧服务无责任反例。

此前[低空间源码检查点](../../.项目相关报告/测试/CLI/20261116-权威同步/README.md)保持原样。资源恢复后，Go1.27.4／GOMAXPROCS=2／`-p=1` 的 MacOS arm64 构建及运行器[完整本地回归](../../.项目相关报告/测试/CLI/20261116-权威同步编译回归/20261116-113743-192d48/README.md)通过 45 个顶层方法（旧 31＋新 14），0 失败；真实 HTTPS 和 OS 安全库 2 项因没有显式环境而跳过。首轮 7 个旧夹具失败与 Node24 SIGKILL 原日志保留，最终用既有 Node18.20.1 运行正式入口通过。旧固定 binary／旧报告不更新。

当前运行器包括 auth_test.go、auth_https_test.go 与 sync_test.go；默认 Go 内部超时 120 秒，可用 `JOBSIM_CLI_TEST_TIMEOUT=180s` 等显式时长覆盖。真实 CA／服务 schema1 已由下述独立专项补充，OS 安全库、跨系统原生与生产部署仍须单独验证，不将本地 SQLite／注入 HTTP 视为真实服务验收。

[sync-https.py](./sync-https.py/README.md)随后在固定57／44443完成[10 项真实 HTTPS／PTY 检查](../../.项目相关报告/测试/CLI/20261116-权威同步HTTPS/20261116-120401-3cbd4e/README.md)，与 45 项本地集分别记数。只新账号、严格CA、process-only、新 profile／DataRoot，验证原体只读对账、peer 真同 CID 不 ACK 本人、global／撤权／旧 device 库清理；坏媒体实际 403 OBJECT_NOT_OWNED，退群精确云读实际 403 NOT_A_MEMBER。不把拒绝写为未知、不声称 CLI HTTP 零创建计数，OS 安全库正向仍未验；原首轮与旧证据均保留。

本候选[Linux／Windows amd64 交叉编译](../../.项目相关报告/测试/CLI/20261116-权威同步交叉编译/20261116-123709-093a23/README.md)也已分别通过，Go 输入同上述候选、CGO关闭，未改源码、未运行目标 binary／目标测试／安全库。旧刷新轮的跨编译不追认为本轮证据，本轮新报告单独保存产物 SHA 和文件格式。

## 六、<span id="content-receipts">正文收讫本地闭环</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[receipt_test.go](./receipt_test.go)新增12顶层组，当前完整运行器67 PASS／0 FAIL／2项HTTPS／OS库显式跳过，MacOS arm64新候选构建通过。真实SQLite检查同事务正文＋receipt_outbox且先于HTTP、故障回滚、重开后原nonce／原body、自动查单404零写、旧scope／device／epoch／physical UUID／guard／qualification／global及过期围栏；坏200不完成、部署声明GET不冒认原PUT及WAL／FULL／本地文件SHA不满足时拒绝。rc1由注入夹具生成，不能作为实际服务签名、后端批准或原生断电验证。

新轮证据见[20261116正文收讫](../../.项目相关报告/测试/CLI/20261116-正文收讫/README.md)。未调用E2或其它真实API／PG，未启停服务，未更新15a4旧候选或原55＋13报告；附件、转发、累计目标及云删除仍排除。每进程180秒／4GiB门禁、GOMAXPROCS2／`-p=1`及已有离线Go缓存的实际记录与源码SHA均独立保留。

## 七、<span id="object-receipts">完整附件收讫本地闭环</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[receipt_objects_test.go](./receipt_objects_test.go)新增12顶层组，最终完整79 PASS／0 FAIL／2项HTTPS／OS库跳过；MacOS arm64候选另存。真实SQLite和真实文件调用验证fsync先于同FULL事务描述／原意图，注入HTTP检查提交点；错误count／SHA、缺失／替换／symlink、仅正文旧合同与缺flag、父资格／身份、原nonce未知、坏成功／过期等反例。子进程实际`os.Exit(91)`绕过close后重开核原文件与SQLite；SQL触发器模拟文件耐久后SQL失败并保安全孤儿，不等于断电试验。retained／unknown文件保留；global清理意图提交后重开续删、冻结原pending，用户导入源文件不删。

[独立报告](../../.项目相关报告/测试/CLI/20261116-附件收讫/README.md)保首轮23定向PASS、全量78／1失败原始输入与修正夹具后79通过，不改旧67报告／候选。全部HTTP均本地替身，ro1仅HMAC形状与tuple注入；未调用实际附件收讫API／PG／E2或启停服务，未证明真实部署批准／签名、Windows／Linux运行、系统安全库或断电耐久。冻结targets／累计收讫／删除仍未完成。

preparation修订及第13对象组现已执行：实际子进程文件fsync到SQL前exit92，重开global清理及迟到文件／SQL拒绝；完整80 PASS／0FAIL／2环境跳过、Mac候选eb42a9e1，06／07与08冻结输入独立保存。原79／395和05-source-only不覆盖。



## 八、<span id="personal-data-export">正式本人导出客户端</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[data_export_test.go](./data_export_test.go)新增8组：实际SQLite原body先于HTTP、unknown及重开原单纯查／显式重试、cap撤回仍查取消、family／physical／epoch／hash拒绝、ZIP安全发布与RAM票据、坏流／撤权／晚family／目标竞争、offset和大代际、SQL失败零创建HTTP。全部网络为本地替身；未运行实际服务、后端签名／源证明或目标OS。原失败、完整回归与新候选见[本轮报告](../../.项目相关报告/测试/CLI/20261116-正式本人导出/README.md)，不借旧HTTPS通过。

## 九、<span id="own-password-change">本人主动改密客户端</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[password_change_test.go](./password_change_test.go)新增8顶层组，覆盖真实SQLite非秘密原责任、原family显式首建、匿名纯查及重开、后继family绝不附AT／不被旧结果清除、unknown交接restore gate、cap撤回／坏结果／SQL失败及OTP延迟换family／cap。证明以测试内存参数注入，vault为显式fake；没有真实TTY／HTTPS／OS库正向。

[最终原始证据](../../.项目相关报告/测试/CLI/20261116-本人主动改密/README.md)的注册源码99方法＝raw唯一97PASS＋2SKIP，无FAIL，Go退出0，候选71500985构建通过。旧行锚定计数遇提示粘行少报，原JSON不改；[逐名称集合](../../.项目相关报告/测试/CLI/20261116-本人主动改密/03-final-local/顶层方法集合.json)及计数复核为本轮准确依据。运行器仅修顶层结果解析、排除带slash子项，轻量文本复核通过；门禁后未重新Go执行该解析器，产品Go输入与实际已跑版本逐SHA相同。

历史[全项目回归的CLI本地范围](../../.项目相关报告/测试/回归/20261116-全项目回归/Web-CLI.md)当时重新Go执行97 PASS／0 FAIL／2环境SKIP，99个顶层方法逐名称对齐。此结果另存新目录，旧95计数原件及其更正依据不改；HTTPS和系统vault仍为明确跳过，不能计入通过。


## <span id="jobs-toc-heading-12" data-jobs-toc="v2">本人注销</span><!-- jobs-toc:heading-end -->

登录后`account-delete`确认申请；`account-deletions`、`deletion-reconcile REQUEST_ID`、`deletion-retry REQUEST_ID`、`deletion-query REQUEST_ID`、`deletion-cancel REQUEST_ID`和`deletion-cancel-retry REQUEST_ID`也可从启动参数进入本机原任务。口令／恢复码／OTP只经TTY读取，禁止秘密参数；原nonce／family／物理库／epoch和cancel版本公开责任WAL／FULL耐久。未知先查，明确续原单；受限proof只RAM，completed精确清原本人所有本机store及托管ReceiptObjects，其他profile／user和外部文件保留。

注销专项当时实跑全runner115通过／0失败／2环境跳过、注销11方法通过（含一次恢复码unknown取消），host二进制已构建；随后main.go将未保存默认URL改为9443，当时因4GiB磁盘门禁未重编。该历史限制不作为当前源码测试状态，当前回归见本页前文。详见[独立限定报告](../../.项目相关报告/实现进度/20261116-剩余能力闭环/CLI注销.md)，不把HTTP／vault适配当真实HTTPS／安全库或TTY操作通过。

## <span id="jobs-toc-heading-13" data-jobs-toc="v2">逐store合格收讫候选</span><!-- jobs-toc:heading-end -->

[receipt_negotiation_test.go](./receipt_negotiation_test.go)新增12个顶层方法，已随当前52输入候选编译并完整本地135 PASS／0 FAIL／2环境SKIP，普通迁移10方法包含在同一轮内。真实私有SQLite／本机文件操作与明确注入HTTP覆盖新context真值和旧transport false、原store／epoch／readiness、DG／manifest原pair及父对象、storage-results unknown不写、探针、policy原nonce／CAS与未资格不入队、raw同FULL保存／失败回滚／global清除、fresh cloud_only精确原Envelope／receipt及legacy原permission、旧build不阻新批准声明／纯查且旧资格不创建新ACK或after策略。初轮global夹具133／1／2与原binary保留，修正位置参数复用夹具后窄global过，再同binary完整回归；原生产stage/global与零残留断言未放松。实际输入、候选及原始日志见[逐store报告](../../.项目相关报告/实现进度/20261116-剩余能力闭环/逐store合格收讫.md)，不加入上方任何历史计数。后端3独立双PG／真实JetStream方法及59相关PG另记，HTTP夹具不冒充客户端真实服务资格、目标OS或断电证明。

<a id="🔚" href="#前言">回到首页</a>
