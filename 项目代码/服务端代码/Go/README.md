# JobsIM Go 后端

![Language Go](https://img.shields.io/badge/language-Go-0f766e) ![Type Backend](https://img.shields.io/badge/type-Backend-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、消息收讫、账号与媒体能力](#%E6%B6%88%E6%81%AF%E6%94%B6%E8%AE%AB%E3%80%81%E8%B4%A6%E5%8F%B7%E4%B8%8E%E5%AA%92%E4%BD%93%E8%83%BD%E5%8A%9B)
- [二、构建与运行](#run)
- [三、角色与数据所有权](#roles)
- [四、接口与当前范围](#interfaces)
- [五、备份与隔离恢复](#operations)
- [六、验证与剩余I缺口](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：104（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**单聊与群聊**　一期与二期统一要求新消息[端到端加密](./接口契约/README.md#e2ee-v1)。HTTPS／WSS 保护连接，发送端先加密，服务端核对签名、资格和收件名单。公钥和状态由[消息角色](./e2ee_devices.go)维护，私钥留在设备。升级需同步更新各客户端，旧版明文发信、编辑、转发、云草稿、聊天媒体写入和普通个人迁移新建均停止。旧记录与备份不会自动改写。客户端在本机搜索。

本工程是[现行需求](../../../.需求/IM需求明细表.md/IM需求明细表.md)的首批可执行实现。使用[**Go**](https://go.dev/)及真实[**PostgreSQL**](https://www.postgresql.org/)，没有内存或SQLite服务端替代。它提供独立角色启动和开发联调；当前未达到完整I验收或强保护生产准入。

**标准版首批**　[免费会员接口](./接口契约/README.md#standard-membership)由 control 持有，identity 验证管理员与用户，message 在搜索、收藏请求大页时实时查询上限。新表随 control 迁移创建，初始无分配，原分页可直接使用。见[单元、数据库和浏览器联测](../../../.测试/后端/README.md#standard-membership-tests)。

## 一、<span id="消息收讫、账号与媒体能力">消息收讫、账号与媒体能力</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[注册图形验证码](./registration_captcha.go)由后端生成，按开关校验并单次消费。注册后的[身份绑定与找回](./接口契约/README.md#contact-recovery)支持 JobsEmailVerification 和预留的短信通道，发码共用[服务端冷却记录](./contact_delivery_limits.go)。可选验证与[改删联系方式](./profile_contact_details.go)共享已验证条目，改密受原操作日志和会话撤销保护。

收讫链路当前区分正文描述和完整原件：[对象协议](./接口契约/README.md#durable-object-receipts)需新的文件耐久批准、同物理库既成正文事实及独立原件字节证明。实现／固定输入／待验证项见[中央检查点](../../../.项目相关报告/测试/后端/20261116-完整对象收讫/README.md)；发送时冻结目标、累计ACK、编辑代际与云清理worker已实现，启用值由实际物理库批准、JetStream和独立删除事实就绪派生；未满足时仍关闭。当前验证及边界见[收讫清理](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/收讫清理.md)及[媒体物理清理](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/媒体收讫清理.md)。旧件只读白名单不补造期限；既成global按原job/event独立事实清理。正式本人导出已有独立后端验证，五端入口仍须接线，不能与收讫能力合并宣称基础版完成。

[逐store合格协商](./接口契约/合格收讫/README.md)使用独立`receipt-context/profiles/targets`和声明原单`storage-results`，不再借永恒false的旧`after_receipt`开关阻断实际资格。运行保护核当前message／journal的真实PG system identifier、fsync／full_page_writes／同步提交、相同epoch和JetStream发布／消费连接；同PG两库不能冒充独立journal。正文与原件分别批准，策略仅当前actor原store与相应实时保护齐备才能新建，已成原nonce仍先查原结果。rc1／ro1及结果沿原DG／manifest绑定，旧传输接口保持兼容false。源码和当前验证边界见[新协商报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/逐store合格收讫.md)，不自动批准任何生产端。

本人[主动改密](./接口契约/README.md#own-password-change)后端已接两条入口、原责任恢复和全family撤销，4纯／12真实PG及生产构建通过；[实际边界](../../../.项目相关报告/测试/后端/20261116-本人主动改密/README.md)保留原Cookie反例失败及源冻结。五端产品入口、真实HTTPS与新改密独立恢复仍待验。

[稳定媒体上传](./接口契约/README.md#stable-media-upload)提供能力查询、固定nonce／原身份／真实SHA绑定、纯查原结果与明确重试，旧无nonce上传继续兼容。prepared原体、no-replace发布、owner有界擦除与恢复拒复活已接通；[本批验证](../../../.项目相关报告/测试/后端/20261117-稳定媒体上传/README.md)覆盖真实浏览器容器的实际分类与进程内上传、隔离数据库反例及双cmd构建，真实HTTPS与两端持久队列重启仍另验，不与前序注销数量累计。

## 二、<span id="run">构建与运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

构建采用Go 1.27.4；依赖锁在`go.mod`和`go.sum`，公共SDK与模块缓存放在项目外。5个直接模块的版本、许可原文和来源见[第三方依赖清单](./第三方依赖/README.md)；x/sys由Windows文件锁直接使用，nats.go用于自托管JetStream指针事件。依赖选取核验入口：[Go发行](https://go.dev/dl/)、[pgx v5.13.0](https://github.com/jackc/pgx/releases/tag/v5.13.0)、[x/crypto](https://pkg.go.dev/golang.org/x/crypto@v0.59.0)、[x/text](https://pkg.go.dev/golang.org/x/text@v0.44.0)、[nats.go v1.55.0](https://github.com/nats-io/nats.go/releases/tag/v1.55.0)。版本锁表示本次采用，不代表以后无需复检。

恢复与普通迁移构建均保留实例4GiB磁盘余量。[**MacOS**](https://www.apple.com/macos/)／[**Linux**](https://www.kernel.org/)容量探针使用系统`/bin/df`，不依赖`PATH`中可能同名的用户命令；Windows沿用系统磁盘接口查询。容量无法确认、预算为负、余量不足或请求取消时保持拒绝，不以探针失败放宽门禁。验证入口与限定范围见[本轮回归](../../../.项目相关报告/测试/回归/20261118-全项目回归/README.md)。

```shell
go build -o /选择的外置目录/jobsimd ./cmd/jobsimd
go build -o /选择的外置目录/jobsimops ./cmd/jobsimops
```

运行必须提供`JOBS_IM_DATABASE_URL`与`JOBS_IM_JOURNAL_DATABASE_URL`。后者必须是另一[**PostgreSQL**](https://www.postgresql.org/)集群；启动核对真实system_identifier，第二数据库或另一个schema不能冒充独立日志。检查fsync/full_page_writes并强制会话同步提交。连接串只经环境传入，不写源码、收据或正常日志。

```shell
jobsimd --service=all --addr 127.0.0.1:8443 \
  --state-dir /选择的外置私有数据目录 \
  --tls-cert /受控证书/server.pem --tls-key /受控证书/server.key \
  --web-dir /构建后的Web目录
```

`JOBS_IM_PUBLIC_URL`指定浏览器实际同源HTTPS入口，不能用API内部地址替代；Web静态产物只由gateway托管。`--web-dir`也可由`JOBS_IM_WEB_DIR`传入，支持SPA回退但不列目录、不开放隐藏文件／越界符号链接／未允许扩展；未知API保持JSON错误。网关本地调试须提供证书和私钥，内部角色继续监听回环 HTTP。受控本地 CA 须由客户端核对并单独信任。 [浏览器信任](../../../部署/README.md#local-browser-trust)


私聊通过 `video_calls` 和 `audio_calls` 发布视频与语音能力。发起请求 `POST /api/calls` 的 `mode` 默认为 `video`。`audio` 限定单路音频，双方的 SDP 均须符合模式。支持语音的客户端用 `GET /api/calls/active?audio=1` 接收两种邀请，旧端只见视频邀请。当前有效好友私聊中的两端通过 HTTPS 交换信令，接听端首次明确同意后才收到 SDP。麦克风由系统授权，只有视频需要摄像头，媒体由 [**WebRTC**](https://www.w3.org/TR/webrtc/) 加密传输。呼叫状态在 conversation 角色内存中维护，重启时结束。初始振铃 45 秒，接听后建立通话限时 30 秒，双方连线后每 10 秒上报心跳，一端 40 秒未报告即结束，单次最长 2 小时。结束时删除 SDP，不录制音视频。

普通私聊的[通话记录](./rtc_messages.go)由消息服务按发起人写入。邀请和聊天消息共用一次呼叫编号，保留 `jobsim-call:` 加小写 UUID 作为 `clientMsgId`。邀请重试复用原记录。接听应答后计时，结束时在原消息同步通话时长、取消、拒绝、未接听或中断。消息保留普通文本供旧端显示，客户端不能伪造保留编号或编辑结果。消息已撤回、已不可用或须删除时不补写。未完成记录在实例重启丢失信令后，经过振铃期限按中断收尾。

**<span id="ios-voip">[iOS 系统来电](../../../.需求/IM需求明细表.md/IM需求明细表.md#ios-system-incoming)</span>**　基础版与标准版共用可选的 [**APNs**](https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns) VoIP 通路。默认关闭，未配置时仍可在前台查询邀请。按[部署说明](../../../部署/README.md#voip-configuration)为当前实例准备独立证书。普通聊天、群聊及宿主语音不走这条通路。

[通话服务](./rtc_calls.go)在双方授权、邀请写入成功且首次返回 201 时，向身份服务发起最多 750 毫秒的本机交接。身份服务从[设备绑定](./voip_tokens.go)中筛选被叫当前有效的原生会话，按呼叫编号去重，再异步交给[推送客户端](./voip_apns.go)。最多并行 32 个请求，单次最多 4 秒且不越过振铃截止时间。饱和、超时或推送失败时不补发旧来电，原通话状态仍由服务端信令决定。[HTTP 接口与撤销规则](./接口契约/README.md#voip-wire) · [隔离验证及真机待验](../../../.测试/后端/README.md#voip-tests)

默认 ICE 服务列表为空，可在两端网络允许时直接通话。跨 NAT 或限制较多的网络可在同一主机单独运行 TURN，并向 `jobsimd --service=all` 或 conversation 角色提供以下环境变量。JobsIM 通过 HTTPS 提供信令，TURN 使用自己的监听端口和 UDP 中继端口范围。

- `JOBS_IM_RTC_ICE_URLS` 为逗号分隔的 STUN／TURN 地址，例如 `stun:rtc.example.com:3478,turn:rtc.example.com:3478?transport=udp,turns:rtc.example.com:5349?transport=tcp`。在防火墙开放实际启用的监听协议和端口，以及中继配置的 UDP 端口范围；服务在 NAT 后时还要设置中继的外部地址。TURN 与普通 HTTPS 网关分别配置监听端口和 TLS 证书。 [**coturn** 官方配置](https://github.com/coturn/coturn/blob/master/examples/etc/turnserver.conf)
- `JOBS_IM_RTC_TURN_SECRET_FILE` 为私有常规文件的路径，在 Unix 上权限设为 `0600`。文件中一行 32～256 字节的随机密钥与 [**coturn**](https://github.com/coturn/coturn) 的 `use-auth-secret`／`static-auth-secret` 配置匹配。每次只向当前有权参与该私聊的登录设备签发 2 小时 5 分钟有效的 TURN 派生凭据。共享密钥留在服务端。

普通用户的注册、密码登录、找回、重置和修改密码共用 [bootstrap](./接口契约/README.md) 发布的 `registrationPasswordMinimum`。服务端按 NFC 规范化后的 Unicode 码点计数，调试实例至少 4 个，临时 Tunnel 访问沿用该实例的规则。正式实例和默认配置至少 15 个。受控本地测试未指定部署模式时，可用 `--local-test-registration` 启用 4 个码点的下限，要求 HTTPS 发布地址与监听地址在同一个回环或私有本地地址和端口。管理员和宿主代注册老师更换或找回密码仍至少需要 15 个码点。

同步基础依赖是本机自托管[**NATS JetStream**](https://docs.nats.io/nats-concepts/jetstream)，采用[官方nats-server v2.15.3发行包](https://github.com/nats-io/nats-server/releases/tag/v2.15.3)及同版SHA256SUMS校验。先通过私有配置文件启动回环broker，持久store_dir放实例运行数据目录，不能放易清理Caches；Unix的server私有配置和后端tokenfile均0600且归当前用户；WindowsOS由真实owner／DACL限制为当前用户、SYSTEM及Administrators，不用FileMode假装权限。两份文件保存同一个随机token，不能把token写argv／URL／日志。后端读取`JOBS_IM_NATS_URL`与`JOBS_IM_NATS_TOKEN_FILE`，环境只传无秘密URL和文件路径。基本配置文件存储单副本、stream 7天／256MiB；worker精确核验既有配置，冲突拒绝不覆盖。`--service=all`增加独立sync角色；未配置总线时同步flags为false且接口503，不借HTTP补偿冒称已交付NATS。现三平台部署入口的预检／托管接入由部署模块单独验证。

```shell
nats-server -c /本实例私有目录/nats.conf
export JOBS_IM_NATS_URL=nats://127.0.0.1:4222
export JOBS_IM_NATS_TOKEN_FILE=/本实例私有目录/nats-token
```

## 三、<span id="roles">角色与数据所有权</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 角色 | 数据归属 | 默认内部端口 |
| --- | --- | --- |
| identity | auth：密码、设备、会话、恢复批次 | 8101 |
| directory | directory：展示资料、联系人、拉黑 | 8102 |
| conversation | conversation：会话、成员、历史资格 | 8103 |
| message | message：消息、事件序号及本批互动实现 | 8104 |
| media | media：私有文件字节及受控授权 | 8105 |
| control | control：真实能力查询、版本CAS及绑定强验证的管理写 | 8106 |
| journal | 独立集群journal：最小安全intent/result与恢复代际 | 8107 |
| governance | governance：最小举报；正式本人 ZIP、独立实验包及受控清理 | 8108 |
| sync | sync：设备库绑定、无正文来源事件、快照页及本人增量流 | 8109 |
| gateway | 无业务表；公开API代理与同源Web | `--addr` |

<span id="support-logs">**配置内部日志平台的数据视图**</span>

[日志查询](../../大前端代码/PC／Web端代码/Web/README.md#support-logs)使用身份服务所在的 [**PostgreSQL**](https://www.postgresql.org/) 库和既有会话。更新网关、业务服务及 Web 后，由身份服务在启动时建表。实例从未配置过视图时，管理员从「设置 → 内部日志平台」直接使用[内置视图](./support_log_views.go)查询下列八个服务的失败摘要。该视图按请求生成，不写库，不能授予技术客服。首次配置视图后，管理员仅可查本实例已配置的视图。删除最后一项也不会恢复内置视图，需重新配置后重试。企业运维使用同一版本的 [jobsimops](./cmd/jobsimops/main.go) 管理视图，技术客服无需接触工具或数据库。

在部署机使用上方构建的工具，先为当前受控进程提供 `JOBS_IM_STATE_DIR`（已存在的实例私有目录绝对路径）和 `JOBS_IM_DATABASE_URL`（身份业务库）。核实实例与用户 ID 后，按需分别操作。示例中的 `SUPPORT_USER_ID` 为在职客服的非管理员账号 UUID。每项变更新建唯一操作号，只有重试原操作才沿用原号。

```shell
jobsimops --mode set-log-view --view-id chat --view-name "消息与媒体" --services message,media,conversation --operation-id logs-chat-view-001
jobsimops --mode grant-log-view --view-id chat --user-id "$SUPPORT_USER_ID" --operation-id logs-chat-grant-001
```

- 视图标识以小写英文字母开头，最长 48 位，后续可用小写字母、数字、下划线和短横线。显示名最长 64 个字符。服务可选 `identity`、`directory`、`conversation`、`message`、`media`、`control`、`governance`、`sync`。多个服务用英文逗号隔开。操作号为 8～128 位字母数字或 `_.-`，首位为字母或数字。
- 只撤销一个账号时，用 `revoke-log-view` 替换授权命令中的模式并换新操作号。删除整项视图用 `delete-log-view`，仅传视图标识和新操作号。覆盖或删除视图会撤销原有全部授权，恢复代际或账号安全版本变化后须重新授权。变更记录在 `auth.support_log_changes`。
- [网关](./support_log_capture.go)异步采集业务接口 4xx／5xx。各角色需一起更新，身份服务启动时升级旧表，历史记录不会补写账号、客户端或服务调用。诊断数据沿用本实例身份库，恢复日志仍独立。用[服务探针](./monitor.go)核对采集故障。
- [查询](./support_logs.go)按场景、服务、时间、客户端和版本筛选。技术客服可在授权服务内读脱敏事件、查看本次请求的[时间线](./support_log_timeline.go)、建单和请求分析。只有管理员可以按账号查、查看关联账号 ID 和同一账号附近的异常。登录前的失败无法确认账号，不推测归属。
- [服务追踪](./support_log_trace.go)记录本次失败涉及的直接服务调用。收到排查码的客户端可补报耗时。未收到网关响应的请求使用独立的网络故障场景，按已登录账号上报。客户端自报不参与服务错误率判断。
- [工单和告警](./support_ops.go)在本实例内处理。管理员在当前视图设置每个服务五分钟内的 5xx 次数阈值，默认 0 关闭。替换或删除自定义视图会同时撤销原授权及该视图的告警设置。工单按服务授权可见，管理员可以解决工单或确认告警。
- [辅助分析](./support_ops_ai.go)默认提供规则建议。若需连接本机模型，仅对身份服务进程配置 `JOBS_IM_SUPPORT_AI_URL` 和 `JOBS_IM_SUPPORT_AI_MODEL`，按需通过私有环境提供 `JOBS_IM_SUPPORT_AI_KEY`。地址限回环 IP 上的 HTTP 或 HTTPS 路径 `/v1/chat/completions`，不使用系统代理和重定向。仅主动分析时向模型发送服务名、HTTP 状态、白名单诊断码和所选语言，超时或结果无效时回退到规则。
- 详见[接口与保留策略](./接口契约/README.md#support-logs)、[权限与分页](./support_logs_test.go)、[账号及跨服务回归](./support_log_trace_test.go)、[工单与告警回归](./support_ops_test.go)。运行 `go test -race -count=1 -run '^TestSupport' -v .` 时，除[原有两个空库](../../../.测试/后端/README.md)，另设 `JOBS_IM_TEST_SUPPORT_OPS_DATABASE_URL` 指向同机私有空库 `jobsim_ops_test_*`。未配置的数据库测试会跳过。

[总控工作台](../../../.需求/IM需求明细表.md/IM需求明细表.md#admin-workbench)通过 `GET /api/admin/monitor` 检查这十个角色，并按账号统计注册、在线和离线人数。受信宿主后端使用 `GET /api/host/monitor` 获取脱敏健康摘要。只读接入可在网关启动前设置 `JOBS_IM_MONITOR_TOKEN_FILE`，指向独立私有令牌文件。已有受信聊天宿主也可沿用服务端令牌。配置与阈值见[监控契约](./接口契约/README.md#service-monitor)，对应[探针实现](./monitor.go)和[接口测试](../../../.测试/后端/接口/monitor_test.go)。

可分别以`--service=identity`等运行独立进程；`all`是开发编排，启动多个独立HTTP角色和数据库池，不共享跨schema业务事务。内部调用使用受鉴权HTTP且仅监听回环；未声称跨机mTLS与每角色独立密钥隔离已验收。`--internal-base-port`调整整组9个内部端口。各业务角色可用`JOBS_IM_IDENTITY_DATABASE_URL`等覆盖其数据库连接，治理域对应`JOBS_IM_GOVERNANCE_DATABASE_URL`、同步域对应`JOBS_IM_SYNC_DATABASE_URL`；独立日志固定使用journal专属环境变量。实际验过的备份布局是一个业务DB的独占owner schema＋另一个真实PG集群的journal，多业务DB聚合备份尚未实现。开发默认同一业务数据库不等于已验证最小权限部署。互动暂归message实现切片，独立interaction运行角色仍未交付。

发送准入围栏要求全部角色在同一主机共用同一个规范化本地StateDir；启动验证回环角色地址及OS文件锁竞争能力，关键内部RPC校验同路径证明，错目录拒绝。发信持共享锁至PG事务提交和结果读取，关系／成员撤权及新授予持排他锁；该锁跨同机角色的不同PG连接／数据库生效，没有借用跨数据库不共享的advisory锁。单一全局锁的吞吐、Linux／Windows原生行为及跨主机分布部署尚未验收，不支持静默切换到远程角色或无共享状态目录。

## 四、<span id="interfaces">接口与当前范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

当前实例开屏图由 control 角色存储。公开 `GET /api/splash` 返回实例标识与完整图像，可用 `knownDigest` 跳过已下载的版本。管理员以 `PUT /api/admin/splash` 发布 JPEG／PNG，以 `DELETE /api/admin/splash` 撤下。校验文件通过后才替换原图。私有 HTTPS 调试实例另可显式启用在线归零接口。[部署选项与归零范围](../../../部署/README.md#app-debug-data-reset)

完整路由与对象见[HTTP契约](./接口契约/README.md)。本批已写本地用户名／Argon2id密码、私有会话摘要、短期AEAD凭据再交付、Cookie／CSRF／浏览器确认、恢复码、联系人接受／拒绝／拉黑、明确收件人控制的入站门禁重开、群成员及转让、消息原ID幂等、事件游标、编辑CAS、回复、撤回、反应、共享置顶／个人收藏、授权过滤搜索、私有附件与权威昵称聚合。接收者不会凭猜到objectId取得未提交附件；互动消息版本／序号与事件同事务推进，不能用旧版本覆盖增量状态。

有覆盖清单的权威快照与增量由独立sync owner实现。owner事务锁行clock／纯引用Outbox、真实JetStream PubAck后推进、消费落盘origin后Ack；HTTP只补偿持久原指针，冲突／中段缺行拒绝推进。快照跨owner双采集证明共同cut，分页只存引用密文及固定manifest，正文逐次当前ACL／版本重投影；原字节envelope分别校refs、事件和动态body。设备／本地库绑定、完整页检查、final validate、原边界衔接、权限ABA及恢复epoch均分开，不把GET或canInstall当本地存储证明。固定schema1覆盖外的read／云草稿／偏好／完整peer资料流、qualified ACK、导出／迁移／注销继续按实际切片追踪；安装端仍需真实原子事务及即时权限重验。具体流程和错误见[同步契约](./接口契约/README.md#authoritative-sync)，测试方式见[同步测试](../../../.测试/后端/接口/sync_snapshot.py/README.md)。

候选schema2增加本人read／稀疏观察／会话view和字号偏好，保持原device/store与S1独立stream；原body只读查单、真实message创建tuple和精确当前未读、独立manualUnread代际均有[20组PG验证](../../../.项目相关报告/测试/后端/2026-11-16-S2真PG定向/README.md)及[8组双PG／HTTPS／JetStream验证](../../../.项目相关报告/测试/后端/2026-11-16-S2双PG与真实同步/README.md)。实际125项JSON HTTP检查／334语义／17页，另3条零读取丢响应写及1条CAS预期冲突分列，不相加为产品项。69份生产源未因该验证改动；固定57和7ef域未升级，候选测试域已按精确身份停止，端侧schema2接入仍未验证。该8组证据当时尚未挂草稿；当前基础文本云草稿另按下一段与9.6的限定闭环验证，不将原候选解释为全I交付。字段见[9.5契约](./接口契约/README.md#sync-self-state)，复现见[S2测试](../../../.测试/后端/接口/self_state_sync.py/README.md)。

旧版文本云草稿保留读取与清空，停用新 PUT 及其查单。历史协议包含原完整 body 只读查单、独立CAS及加密prepared intent、无正文journal floor、message holder与源／成员／账号／forward后代清理worker，并纳入S2指针同步。源失效只撤reply，不误删本人独立text；未发布退休text经显式recovery，不自动改正式Outbox。真实[草稿验证](../../../.项目相关报告/测试/后端/20261116-云草稿/README.md)另含新加密backup／offline restore、旧clear／digest／reply floor拒复活和新epoch快照；final只比已验候选增加cloud_drafts能力标记，原矩阵与窄重验分列。字段见[9.6](./接口契约/README.md#cloud-text-drafts)，测试见[草稿测试](../../../.测试/后端/接口/cloud_drafts.py/README.md)。云附件上传队列、正式导出、注销、普通迁移、qualified ACK及全I仍未因此完成。

`GET /api/contacts/{peerId}/relationship`只返回本人的拉黑／好友／入站门禁与当前重开代际元数据，供界面从服务端恢复真实状态；不读取或返回对方私人策略，不改变资料／头像／通信授权，也不创建默认关系行。

旧服务端搜索已停用。收藏先从 conversation owner 取本人完整有效读取范围／群加入下界，在message owner过滤后分页；不会先取全库100条再删掉他人命中。本人收藏由独立`GET /api/favorites`读取当前可见源引用，空列表200，不借空搜索词。两者返回`items/cursor/hasMore`，签名游标绑定本人／epoch／条件；逐条返回前重验源ACL。`GET /api/conversations/{id}`与`GET /api/messages/{id}`支持精确定位较老来源并再次鉴权，不能从旧列表直接恢复已失权正文。当前为PostgreSQL子串搜索，全文索引、拼音与大容量性能未验。

群角色授权另持roleGeneration：群主转出再转回会推进两位参与者各自角色代际，sendAdmission绑定该原代际，不能借后来返回的owner资格首次发送旧@all。公告新请求也冻结原roleGeneration，缺失／旧值拒绝未建操作；已完成旧摘要先查事实，不补旧body。bootstrap只读role_admission用于区分旧send_admission-only服务；旧无字段队列只读查原结果，新写需新意图。见[角色专项证据](../../../.项目相关报告/测试/后端/角色准入代际实测.json)。

结构化提及仅来自已选成员ID，保存发送时目标资格代际，当前blocks抑制定向提醒而不删除共同群正文；群主@all有独立限频。群公告仅保存本群消息／内容版本／到期引用，当前源失效或失权时只回占位。`Message.contentVersion`独立于反应／置顶／个人收藏的展示版本，互动不会打掉群公告。bootstrap的mentions／announcements为只读实现标志，新发布仍复查父能力与群权限。冻结消息通过只读`POST .../message-results`核对原事实，未知404绝不首次创建；字段与默认配置见[接口契约](./接口契约/README.md)，实际范围见[提及公告报告](../../../.项目相关报告/测试/后端/提及与公告实测.json)。

升级前的普通转发采用纯引用分支，覆盖文本、图片／动图、音频、视频、文件及最多8层链；forwarding 当前关闭，旧text_forward保持false。Outbox冻结源读者proof＋contentVersion和目标原sendAdmission，未存／失效证明不借后来资格补齐；未知先查原body，用户明确重试才沿同ID／body重投。目标无需源群资格，服务端逐层核原转发者成员／安全／恢复代际，媒体经目标消息代理原字节而不下放源对象ID。编辑／撤回／源成员退出／账号安全撤权持久失效后代，message后台分批恢复pending，不能按超时租约假报排空完成。公共JSON及媒体流的共享围栏保持到响应结束，源内容写排他等待排空；同机范围与单全局锁吞吐限制不变。

forwardUnavailable是本次投影占位，临时依赖故障也可200返回；端侧清旧正文／sidecar但不永久锁存该boolean。恢复只能依据当前精确GET及本地版本／请求CAS，晚到历史或发送响应不能复活旧缓存。搜索／收藏未知整页503，确定失效则继续扫描；实验导出包含forward明确failed并清prefix，链级导出holder仍后置。完整字段、错误及恢复语义见[转发契约](./接口契约/README.md#普通引用式转发)，真实证据见[转发测试入口](../../../.测试/后端/接口/forward_refs.py/README.md)。

管理员通过受控`bootstrap-admin`初始化TOTP，登录及高危写分别验证，验证码时间步单次消费，step-up绑定目标／载荷／版本／设备／原操作／安全代际。封禁／墓碑先停止新准入并执行跨owner清理；恢复墓碑保留处罚，旧会话不复活。受控密码重置只发600秒单次凭证，不设共享密码、不代登录、不重置MFA。静态头像走独立profile prepared／媒体真实解码裁剪／CAS完成，原操作事实可查；最小举报目前只持用户选定目标与理由，不复制聊天正文作为治理后门。

平台部署使用 `jobsimd --ensure-deployment-admin-file` 初始化首位管理员并核对当前密码和已绑定的 TOTP。首次创建时生成随机六字符密码。升级时，仅能核对原部署身份、旧密码和 TOTP 且仍处初始凭据代际的管理员可迁移。改密通过原独立日志、会话撤销和恢复围栏完成，提交后原子更新私有凭据文件。`--verify-deployment-admin-file` 只读核对现有凭据，用于重新显示绑定二维码以及配合 `--admin-prefill-origin` 发行五分钟单次预填凭证。网关仅在已配置 HTTPS 来源和部署主机匹配时通过 `POST /api/admin/deployment-credentials` 兑换，响应禁止缓存，登录继续验证 TOTP 并限制尝试频率。[部署端用法](../../../部署/README.md#deployment-admin)

[部署归零](../../../部署/README.md#standalone)和[调试归零](./debug_data_reset_storage.go)在清理事务中保存各域的 `reset_revision`，将 `sync_publication` 推进到同一位置。同步只跳过明确归零的前缀，保留区缺号仍返回 `SYNC_OWNER_INCOMPLETE` 并回滚本页。升级旧库默认边界为 0，不能仅凭剩余首行推断历史归零。

业务数据库归零保留管理员私有回执与独立日志。遇到同一初始化操作的旧用户名保留记录时，部署命令以只读连接核对日志所属实例、原用户名及旧账号已从业务库移除。核对通过后，用当前待完成账号的标识续写独立日志并完成初始化。同一账号中断后沿原操作重试，旧审计和私有回执继续保留。

Web未登录register/login/recover使用同源Origin＋JSON＋`X-JobsIM-Client:web`，不先获取已登录CSRF，也未声称实现匿名挑战；成功SetCookie后先GET csrf再POST confirm。原生使用bearer无需浏览器确认。`GET /api/auth/context`提供真实设备ID和恢复代际；不返回token。`GET /api/me`保持flat User。

访问／刷新以只读auth_refresh标识新协议：AT默认15分钟，RT闲置30天、首次认证绝对90天。稳定family／session内单代原子消费，used摘要继续定位家族；重用只撤相应家族，独立设备不连坐。未知不重用旧RT，须本人重新验证关联撤旧；初始认证300秒交付单独实现，不用于refresh。旧7天单token迁移明确失效，不能被升级为RT。Web只有不透明BFF Cookie，上游凭据对密封在identity；access过期后通过受CSRF／Origin保护的refresh-context／refresh继续，浏览器JS不拿AT／RT。

Web已激活请求必须X-JobsIM-Auth-Family绑定原标签身份，Cookie被其他标签换账号时409 AUTH_CONTEXT_CHANGED，不能把另一账号资料写回旧库或误logout新家族。原生也按本地捕获的family／身份代次拒绝迟到刷新和业务重试。初始认证unknown使用previousRequestId关联本人原事实；多层未知在只读auth_retirement_chain下冻结previousRequestIds完整闭包，未建前序也先持久退休，迟到旧请求拒绝。退休日志独立重放，防旧快照复活未知认证链；identity后台清到期密文并恢复家族撤销责任，不按300秒删除非秘密映射。字段与错误详见[刷新合同](./接口契约/README.md#session-refresh-implementation)、[Web身份围栏](./接口契约/README.md#bff-refresh-implementation)，实际证据见[刷新测试](../../../.测试/后端/接口/session_refresh.py/README.md)。

恢复代际为十进制字符串。历史游标是`epoch:sequence`；旧代际或非零旧裸游标返回409 `RESTORE_EPOCH_CHANGED`。发送需记录创建Outbox时的`restoreEpoch`；仅初始epoch=1兼容缺省。服务端先核对原幂等结果，对不存在的旧epoch发送拒绝创建；客户端不得换ID重发。新消息ID由实例秘密、原sender／clientMsgId稳定派生，附件保留不会因重试改成另一个待提交消息ID。

新消息还必须冻结Conversation的本人sendAdmission；群退重入及direct删友／拉黑后重新接受都会使旧快照失效。先按当前读取ACL核既成原ID，缺失／失效快照的未建消息返回`SEND_ADMISSION_CHANGED`永久冻结，不用最新资格修补旧队列。bootstrap／capabilities只读`send_admission=true`是端侧必须核验的安全能力，不能被管理员关闭。旧服务没有该标志时，不向它POST旧缺快照队列。

新聊天附件单件上限为 256 KiB。以下是旧媒体和非聊天用途的处理要求。检查图片像素、GIF帧／时长／累计像素，MPEG4按真实音轨handler区分AAC/M4A与视频，不按扩展名或客户端MIME放行。头像当前仅静态标准JPEG/PNG≤2MiB／16MP，重编码512／128 JPEG并剥元数据，使用中头像不套聊天附件保留期；当前好友／共同有效会话可见且blocks优先拒绝，普通media接口不能旁路。消息 E2EE、收讫删除、群组通话、邮件、厂商推送及强保护不能被能力接口冒充开启。

正式本人数据导出后端已接`/api/me/data-exports`六条入口，最终候选`chat_export=true`：当前本人公开资料／设备元数据、静态头像、关系、获权会话／成员、本人view／read／已应用文本草稿／字号偏好、本人举报理由与公开状态及当前普通消息／附件；forward只出占位。服务端私有加密制品完整认证后经TLS交付可用ZIP，普通客户端不接收解密key；原完整body只读查单、源版本holder／独立journal、24小时／60秒期限、同步源排空与持久清理、恢复拒旧均有[独立真实证据](../../../.项目相关报告/测试/后端/20261116-正式本人导出/README.md)。具体DTO与范围见[正式导出契约](./接口契约/README.md#personal-data-export)。五端正式导出入口仍需接线，不能据后端切片宣称完整I。

`--experimental-exports`继续单独控制旧受控聊天包协议，默认不注册五条实验入口，不由`chat_export`代替。实验只支持普通获权聊天与附件，包含forward明确失败；正式包的forward占位不表示链级源正文导出已交付。正式与实验purpose、任务原nonce、key交付和下载入口互相隔离；关闭实验仍保留旧责任清理。

## 五、<span id="operations">备份与隔离恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`jobsimops`是显式授权的离线维护入口，使用维护权限；不能把其全库备份／分owner恢复权限授予普通运行角色。备份使用真实pg_dump一致性快照，登记owner覆盖、快照LSN及独立日志through／chain anchor，核对私有对象字节、实例秘密与TLS材料，输出分块AES-GCM认证加密归档；LSN是记录的快照信息，不冒充已交付PITR链。独立日志及恢复密钥不打回旧备份。TLS目录必须有server.pem／server.key，实例专用ca.pem／ca.key存在时才纳入，不要求持有公信CA私钥。恢复密钥必须另存，不进入备份目录。失败不覆盖既有成功集。

`StateDir/Admission/Pending/`是提交前fsync的原事务标记，包含原XID／原消息摘要／原目标库绑定；不可作为临时文件清理。正常提交确认后删除并同步目录；未知或进程崩溃保留，后续准入必须先证明PG原事务committed／aborted且原消息事实一致，in-progress／不可证明／错库均拒绝。备份和隔离恢复取得排他围栏且拒绝未决标记，不把它们丢弃后伪装成完整备份。可在原实例、原message数据库上显式运行`jobsimops --mode reconcile-admissions --state-dir /本实例State`，只核原结果不重发消息；独立message库使用`JOBS_IM_MESSAGE_DATABASE_URL`，否则取业务URL。改连接串／迁移前先在原连接完成核对；人工更换库、坏标记和无法证明的旧XID保持门禁，不能按TTL或手动删标记宣称恢复完成。

```shell
jobsimops --mode backup --pg-bin /已验证的PG工具目录 \
  --state-dir /本实例State --tls-dir /本实例TLS \
  --file /备份目录/本次.jimbackup --key-file /单独保管目录/recovery.key
```

首次恢复接受停掉源角色、无源／目标运行连接、另一个空目标数据库和空目标State；同一稳定operation-id可续本操作独占的目标，不能换备份／数据库／State，也不覆盖无归属的非空目录。先验证完整认证归档和逐文件清单，再以独立journal操作记录只分配一次恢复epoch；pg_restore单事务成功但响应丢失后可依据本操作独占的目标checkpoint继续。重放核对快照anchor和完整日志tail，缺最新密码标recovery_required；缺较新编辑正文以contentUnavailable占位，不退回旧文。所有旧会话／step-up／重置凭证及短期交付失效。短期派生导出不恢复ready/旧key，离线旧source与target前缀均按原操作取消清理后才激活；失败保留隔离诊断与门禁。没有自动HA、跨故障域RPO0、PITR链或全资产灾备承诺。目标连接通过`JOBS_IM_RESTORE_DATABASE_URL`传入。

```shell
jobsimops --mode restore --offline --operation-id 原稳定维护操作ID \
  --pg-bin /已验证的PG工具目录 --state-dir /源State \
  --target-state-dir /新的空State \
  --file /备份目录/本次.jimbackup --key-file /单独保管目录/recovery.key
```

## 六、<span id="verification">验证与剩余I缺口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

测试入口与证据见[后端测试](../../../.测试/后端/README.md)。已有真实HTTPS／PG核心55、管理员与群墓碑49、重置凭证20、头像／最小举报51、备份／恢复27项HTTP断言及外置Go安全／新库迁移／CLI测试；导出另有91项公开实验生命周期和21项私有协议／文件栅栏证据。各报告范围不同且包含重复，不能相加为产品验收数，不能据此宣称完整I或243主项通过。

发送准入另有52项真实HTTPS断言及外置Go锁／原事务标记测试：退群重入、direct两轮撤权、旧摘要兼容、PG阻塞提交与撤权并发、请求取消、真实子进程崩溃后锁释放与原事务恢复。基础55项HTTP已按冻结原快照重新通过；这些证据不扩大灾备或分布生产承诺。

引用式转发新增185项HTTP／104语义、慢公共JSON与持久续跑218项HTTP／12语义、隔离真实备份恢复33项HTTP／16语义；外置Go核5类JSON响应持锁／取消／伪造证明及200临时占位同version恢复。最终候选构建另复跑核心55、分页279、当前role／提及／公告77与实验导出明确拒绝11项HTTP，历史报告未覆盖写回。报告范围有重叠，不能累加成产品验收项；每份证据记录其源码／二进制快照，后续修改只可沿实际验证范围解释。

尚未完成完整I的独立interaction部署、细粒度服务身份／最小权限、全部账号数据域覆盖与设备耐久收讫、完整群角色／禁言与独立治理接管、陌生文本消息请求与完整隐私矩阵、举报证据／申诉、MFA登记轮换及受控MFA恢复、五端正式导出接线与普通迁移、五端注销接线／本地与离线副本清理、全文拼音搜索、转发链级导出holder及全媒体跨引用物理清理。固定schema1同步覆盖不含read／云草稿／偏好及完整peer资料流；候选S2只补上述本人状态后端切片，五端接线、真实S2恢复、原子安装与存储资格仍须实际验证。消息收藏暂借共享展示版本，细分个人同步版本仍需补；跨owner旧准入工作的全量排空／精确历史重放及全部离线副本／备份覆盖也须继续验。当前不标生产准入完成，`safe_restore`／`strong_protection`继续关闭。


本人完整注销新增独立 `account_deletion*.go`：7天默认／0～30天配置的Governance冷静期，当前本人密码＋原nonce发起、匿名原体只查、5分钟用途绑定的受限密码／单次恢复码／管理员审计证明，取消与processing的同一行仲裁，以及message／media／directory／conversation／sync／governance最终清理。取消不解封、不恢复旧family；独立journal重放后仍不复活已完成注销或媒体字节。完整字段见[本人注销契约](./接口契约/README.md#own-account-deletion)。最终10项真实PG方法全过，含33源消息／33头像分页与恢复字节重清，RPC为进程内生产handler，journal在隔离PG独立schema；五端入口、真实HTTPS／设备、本地与离线副本另验，不能借此段认定全I交付。

<a id="🔚" href="#前言">返回首页</a>

原生八域CMS协调恢复提供 `deployment-restore-plan/deployment-restore`，保持current ledger一次epoch交接、原source拒普通启动与原单续作。隔离八域及最新事实恢复、目标规范Mac入口真实启动／原CA严格HTTPS、旧凭据／旧epoch拒绝、原媒体字节及停止保留已完成一轮主路径验证；不外推断点恢复、真实第二跳或Linux／Windows原生验证，详[恢复与精确证据](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/服务端恢复.md)。

普通个人端侧迁移使用独立 `sync_migration*.go/message_migration.go/migration_identity.go/migration_interest.go/migration_invalidation.go`：同scope/user/personal的源目标原device/store配对、服务端核原历史及原件、AES-GCM包与独立HTTPS重新认证取钥、目标整批validate和安装报告，源保留、无新消息／无Outbox／无资格继承。独立owner失效队列接源撤交付、媒体清理与恢复退休；迁移13＋注销／改密／媒体关联共26方法同轮全过，原parent冻结退派生转发包另1方法通过。poison仍503保原责任，但公平批次已证明后续合法holder可清理。字段见[普通迁移合同](./接口契约/普通迁移/README.md)，精确输入／已验／候验分列[普通迁移报告](../../../.项目相关报告/实现进度/20261116-剩余能力闭环/普通端侧迁移.md)，不借后端测试证明五端本地耐久或全I完成。
