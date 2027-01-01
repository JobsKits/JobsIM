# JobsIM 基础 HTTP 实现契约

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
  - [单聊和群聊强制端到端加密](#e2ee-v1)
- [一、公共对象](#jobs-toc-heading-3)
- [二、身份与会话](#jobs-toc-heading-4)
  - [注册绑定与访客找回](#contact-recovery)
  - [2.1、访问／刷新家族与未知结果](#session-refresh-implementation)
  - [2.2、Web BFF 与多标签身份围栏](#bff-refresh-implementation)
  - [2.3、本人主动改密](#own-password-change)
  - [2.4、本人注销与受限数据权利](#own-account-deletion)
  - [2.5、宿主聊天服务接口](#host-chat-implementation)
  - [2.6、官网独立咨询](#website-contact-implementation)
  - [2.7、iOS 一对一系统来电](#voip-wire)
- [三、会话与消息](#jobs-toc-heading-13)
  - [普通引用式转发](#jobs-toc-heading-14)
  - [结构化提及与群公告](#jobs-toc-heading-15)
- [四、联系人、媒体与运维](#jobs-toc-heading-16)
- [五、独立角色](#jobs-toc-heading-17)
- [六、管理员强验证与凭据重置](#jobs-toc-heading-18)
- [七、头像与举报治理](#jobs-toc-heading-19)
- [八、受控导出实验](#jobs-toc-heading-20)
- [九、权威快照与增量同步底座](#authoritative-sync)
  - [9.1、设备与流绑定](#sync-registration)
  - [9.2、完整页清单与安装顺序](#sync-snapshot)
  - [9.3、增量、重放与删除分类](#sync-increments)
  - [9.4、持久事件与总线边界](#sync-transport)
  - [9.5、schema2本人读进度、会话视图与字号偏好](#sync-self-state)
  - [9.6、旧版文本云草稿与回复引用](#cloud-text-drafts)
- [十、存储批准与独立正文收讫](#durable-content-receipts)
  - [10.1、独立完整对象收讫](#durable-object-receipts)
- [十一、正式本人数据导出](#personal-data-export)
- [十一、普通个人端侧迁移](#jobs-toc-heading-31)
- [十二、本人资料二维码与群成员确认](#jobs-toc-heading-32)
- [十三、本人联系方式绑定](#verified-contact-bindings)
- [十四、本人填写的邮箱和电话](#profile-contact-details)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：397（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

当前代码切片的接口，全部使用 `/api`。单一现行需求仍是产品目标；本文只记录已实现或本轮正在实现的接口，不能据此宣称全量验收。ID、序号、游标均为字符串；时间为UTC RFC3339。

**<span id="standard-membership">标准版免费会员 · II-04</span>**　启动配置 `features.membership_policy` 标识支持该接口。会员与收费、客户端版本分开。所有操作沿用现有登录与 Web 写入保护。

| 请求 | 访问与结果 |
| --- | --- |
| `GET /api/me/membership` | 仅本人。返回 `version,level,name,search,favorites`。未分配或到期为 0 级，未发布为版本 "0"。停用功能的有效上限为 0 |
| `GET /api/admin/membership?version=…` | 管理员。不传版本取当前策略，指定版本读取本恢复代际的快照。返回 `version,maxLevel,levels,assignments,enabled,history`，附最近 50 次发布的版本、操作者与时间 |
| `POST /api/admin/membership/preview` | 管理员提交 `expectedVersion,maxLevel,levels,assignments`。返回逐级有效上限 `effective`、受影响的显式分配数 `affectedUsers` 和 10 分钟内有效的 `previewId`。0 级变更还会影响未分配用户 |
| `PUT /api/admin/membership` | 使用相同草案及 `previewId,requestId,stepUpId`。先对动作 `membership.publish` 和对象 `membership` 取得强验证授权。成功返回新 `version`，同一原单重试返回原版本。按历史回填等级时保留现行用户分配，重新预览并发布新版本 |

- `maxLevel` 默认 3，范围 1～100。`levels` 按 0 至 N 完整提交，每级有 1～40 字符的 `name` 和 `search,favorites`。0 表示继承，基础上限 100，显式上限 101～200，不得低于已继承值。停用的功能保留原值。
- `assignments` 逐项提供小写 UUID `userId`、明确的 `level` 和可空的 `expiresAt`。降低 N 须逐人选定去向，显式 0 级撤回分配。缺少旧分配去向返回 409 `MEMBERSHIP_MIGRATION_REQUIRED`。管理请求体上限 1 MiB。
- 版本冲突、预览无效或原单内容不一致分别返回 409 `VERSION_CONFLICT`、`MEMBERSHIP_PREVIEW_REQUIRED`、`IDEMPOTENCY_CONFLICT`。搜索／收藏请求超出本人有效上限返回 403 `MEMBERSHIP_LIMIT`，超过 200 返回 400 `INVALID_LIMIT`。仅 message 可经内部鉴权请求 `POST /internal/membership`。

### <span id="e2ee-v1">单聊和群聊强制端到端加密</span>

基础版和标准版固定返回 `features.e2ee=true`、`e2ee_jim1=true`。没有普通聊天开关。HTTPS 与 WSS 继续保护登录凭据和连接。单独使用传输加密时，服务器终止连接后可读正文。现在客户端在提交前完成加密和签名，接收设备验签后本地解密。服务器负责身份、权限、成员和设备名单、签名、存储与投递。下文旧版普通请求只供识别历史数据，新增聊天一律遵守本节。

**设备登记与变更**

| 请求 | 约束和结果 |
| --- | --- |
| `POST /api/e2ee/devices` | 登录后提交 `{encryptionKey,signingKey,proof}`。密钥为两组独立的 RSA 2048、指数 65537 的公钥，使用 SPKI DER。返回 `{userId,kid,encryptionKey,signingKey,proof,status}`。同一设备重复注册不改变状态。每账号最多 32 台未撤销设备。 |
| `GET /api/e2ee/devices` | 本人设备及状态。首台登记为 `active`，之后为 `pending`。通过可信渠道核对完整指纹后，由已授权设备签名批准。 |
| `POST /api/e2ee/authorize` | `{kid,target,action,proof}`。仅允许本人另一台活跃设备批准或撤销，操作为 `approve` 或 `revoke`，撤销后不得重启用原密钥。撤销登录会话与撤销加密设备需分别处理。 |
| `GET /api/conversations/{id}/e2ee` | 仅当前成员可读。返回 `{items,missing}`，包含所有成员的已授权设备及无可用设备的成员 ID。客户端对照会话成员、验证公钥和登记签名，名单变动后须重新核对。 |
| `GET /api/e2ee/keys/{kid}` | 已登录用户凭指纹查询历史发送公钥，撤销后仍能验旧签名。不会返回私钥或消息密钥。 |

二进制均用不带填充的 Base64URL 编码，`kid` 为签名公钥 DER 的 SHA-256 摘要。证明用 RS256 签名。下列字段用单个 LF 依次连接后转为 UTF-8，末尾不加换行。

- 登记签名依次使用 `JobsIM-device-v1`、`userId`、`encryptionKey`、`signingKey`。该证明绑定设备的两把公钥。
- 授权签名依次使用 `JobsIM-authorize-v1`、`userId`、操作设备 `kid`、目标设备 `kid`、`action`、目标设备 `encryptionKey`。

**消息格式与失败处理**

1. 客户端保留发送准入和原消息 ID。每条消息随机生成 32 字节内容密钥和 12 字节 IV，以 AES-256-GCM 加密正文，认证标签 16 字节。每台接收设备用 RSA-OAEP-256 独立封装同一内容密钥，OAEP 和 MGF1 都用 SHA-256，标签为空。发送账号自己的活跃设备也在名单内。
2. 使用 [JWE 通用 JSON 格式](https://www.rfc-editor.org/rfc/rfc7516.html#section-7.2.1)，字段为 `protected,recipients,iv,ciphertext,tag`。将 `{"alg":"RSA-OAEP-256","enc":"A256GCM"}` 的 UTF-8 字节编码得到 `protected`，以该编码的 ASCII 字节为附加认证数据。每个设备对应一项 `{header:{kid},encrypted_key}`。
3. 外层使用 [JWS 紧凑格式](https://www.rfc-editor.org/rfc/rfc7515.html#section-7.1)，头为 `{alg:"RS256",typ:"JIM1",kid,cid,uid,mid}`。分别绑定发送设备、会话、发送账号和原 clientMsgId。载荷是上一步的 JSON。签名覆盖已编码的头、点和已编码的载荷。外加 `JIM1.` 作为版本前缀。原发送和查单均用 `type:"text"`，在 `text` 中提交完整密文，重试不得换密文或收件名单。
4. 文本按 UTF-8 最多 16 KiB。附件以单个 NUL、`JIMFILE1.` 和 `{name,mime,data,caption}` 的 JSON 组成加密前内容，原文件最多 256 KiB。加密后的内容字段解码后最多 384 KiB，包含全部设备的完整信封最多 900 KiB，请求最多 1 MiB。设备数较多时也受总长限制。
5. 服务器按当前发信资格和成员关系，核对发送设备及全部接收设备，拒绝明文、错误签名、额外或遗漏设备和重复收件人。缺少密钥和名单过期分别返回 409 `E2EE_KEYS_MISSING`、`E2EE_ROSTER_CHANGED`，签名无效返回 403 `E2EE_SIGNATURE_INVALID`，普通聊天载荷返回 422 `E2EE_REQUIRED`。客户端保留待处理内容，禁止明文降级。接收端验证签名、上下文和 GCM 标签，失败时显示不可读状态。
6. 云端历史只保存新聊天密文。查找在本机已获得、可解密的记录上执行。云草稿写入、旧式编辑和转发、明文附件及视频分片、旧个人迁移新建、宿主代发明文均暂停。头像、用户主动提交的举报证据及官网访客咨询有独立接口。

**保护边界**　首次登记和首次联络依赖账号安全与服务端目录，设备指纹要通过独立渠道核实。静态设备密钥没有前向保密或泄露后的自动恢复。服务器仍可见会话、时间、长度、引用、提及、反应与呼叫状态。此机制不覆盖实时通话、终端失陷、收件人另存、旧记录或加密密钥备份。后加入设备不会自动取得之前的内容密钥。已投递的副本不能靠撤销远程抹除。协议尚未经过独立安全审计。

实现见[设备目录](../e2ee_devices.go)、[签名和信封校验](../e2ee.go)、[消息写入](../message.go)及[数据库回归](../../../../.测试/后端/接口/e2ee_test.go)。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、公共对象</span><!-- jobs-toc:heading-end -->

`User={id,username,displayName,avatarURL?,avatarThumbnailURL?,profileVersion?,state?}`；会话内本人对象还含deviceId／restoreEpoch。头像URL须当前鉴权下载；没有头像不生成公开对象地址。群成员额外含role、membershipGeneration及roleGeneration。

`Conversation={id,kind,title,ownerId,memberIds:[],updatedAt,cursor,state,readOnly,membershipGeneration,roleGeneration,sendAdmission}`；kind为direct/group/self。membershipGeneration是本人当前成员资格的十进制字符串；roleGeneration是本人当前角色授权代际的十进制字符串，所有kind均返回。群主转让只推进原／新owner的roleGeneration，membershipGeneration和joinedAt不变；同owner转让及改名不推进。sendAdmission是本人当前发信准入的不透明快照（当前实现为47字符`sa1.`标识串），没有当前发信资格时为空。不得解析其中私人策略或将其他成员的快照借用给本人。当前目录cursor保留`0`，权威消息水位从history.cursor获取。owner_unavailable群可读既有获权历史，不能恢复普通群治理写。

`Message={id,conversationId,senderId,clientMsgId,type,text,replyToId?,attachmentId?,createdAt,updatedAt,version,contentVersion,sequence,creationEpoch,creationSequence,deleted,contentUnavailable?,reactions:[],pinned,favorite,mentionedUserIds?,mentionAll?,mentionedMe,forwarded?,forwardUnavailable?,forwardAdmission?,attachmentURL?}`。回复保持原消息ID；撤回保留占位。`sequence`为消息事件序号；编辑／撤回／反应／置顶／收藏的展示版本与事件同事务推进，增量返回当前权威消息状态并按ID去重，cursor只按返回水位推进。恢复缺少较新编辑正文时，独立content floor拒绝旧文，返回contentUnavailable=true且正文空，客户端显示内容不可用占位。

错误为`{error:{code,message},requestId}`，HTTP 400/401/403/404/409/410/413/429/503区分参数、身份、权限、缺失、冲突、大小、限速和依赖失败。不存在或未授权的对象不泄漏正文。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、身份与会话</span><!-- jobs-toc:heading-end -->

### <span id="contact-recovery">注册绑定与访客找回</span>

`GET /api/bootstrap` 的 `features` 公开三个独立开关。`email_otp` 为邮箱绑定，`sms_otp` 为手机短信验证码绑定，`registration_captcha` 为注册图形验证码，默认均关闭。只读能力 `sms_recovery` 在短信开关开启且已配置短信通道时为真，仅有短信演示时直接转客服，无需先填用户名。管理员通过 `PUT /api/capabilities/{key}` 更新，沿用版本校验与二次授权。注册后任一绑定开启才询问是否继续。未开启或没有可投递的已验证联系方式时，访客进入[一对一客服](#website-contact-implementation)。管理员账户沿用独立的恢复流程。普通用户持有的验证凭据不能用于管理其他人。

以下均为 JSON POST。浏览器通过同源请求发送 `X-JobsIM-Client: web`。真实邮件与短信验证码是六位字符串，图形码是五位字符串，均保留前导零。客户端只在内存中保存短时证明，切换账号、编辑目标或离开对应页面即丢弃。页面不预填完整邮箱。

| 路径 | 请求 | 成功结果及约束 |
| --- | --- | --- |
| `/api/auth/captcha` | `{}` 或 `{previousId}` | 注册和图形码均开启时返回 201 与 `{captchaId,imageBase64,expiresAt}`。`imageBase64` 为 PNG 标准 Base64，不含 URL 前缀。点击换图传旧编号使其失效。每来源每分钟限 20 次，图形码三分钟有效 |
| `/api/auth/contact/options` | `{username}` | `{email:[],phone:[]}`，只返回掩码。邮箱保留首字符和域名，每个被隐藏字符显示一个星号。仅一字符的前缀全部隐藏 |
| `/api/auth/contact/send` | `{username,purpose,kind,value}` | `register` 仅兼容未启用图形码时的旧客户端邮箱流程，`recover` 只接受该账号已验证的邮箱或电话。完整值不匹配不投递。成功返回 201 和 `{challengeId,expiresAt}` |
| `/api/auth/contact/verify` | `{challengeId,code}` | 挑战最长五分钟，最多尝试五次。成功返回一次性 `{proof}`，五分钟内用于对应操作 |
| `/api/auth/register` | 图形码开启时附加 `captchaId,captchaCode` | 由[身份服务](../registration_captcha.go)核验。答错也消费该图，缺失、错误、过期或重复使用返回 400 `CAPTCHA_INVALID`，应换图。已成功的同一请求可幂等重试。旧字段 `emailProof` 保持兼容，新版在注册成功后调用[本人绑定接口](#verified-contact-bindings) |
| `/api/auth/contact/reset` | `{proof,newPassword}` | 重查绑定、账户状态、安全版本和恢复代际。原子领取找回证明，沿用受保护的改密及旧会话撤销流程，成功返回 `{status:"changed"}`，需重新登录 |

[发码间隔](../contact_delivery_limits.go)由数据库时钟控制。按渠道、账号及规范化目标分别检查，绑定与找回共用，旧版注册也受目标限制。任一维度未满 60 秒则拒绝再次投递，冷却命中返回 429 和 `Retry-After` 秒数。接口另有限流。投递结果不明时保留冷却记录。

[验证服务适配器](../contact_jev.go)仅由身份服务调用。绑定、注册和恢复分别使用 `jobsim_bind`、`jobsim_register`、`jobsim_recover`。依次调用 `send`、`verify` 和 `consume`。只接受同一用途、请求编号和目标的结果。投递受限返回 429，未配置或通道故障返回 503。配置方式见[部署说明](../../../../部署/README.md#contact-verification)。

- `GET /api/bootstrap` → `{deploymentId,name,features,protocolVersion,restoreEpoch,registrationPasswordMinimum}`。`restoreEpoch` 为十进制字符串。`registrationPasswordMinimum` 沿用原字段名，统一适用于普通用户注册、密码登录、验证码找回（`contact/reset`）、恢复码找回（`recover`）、重置凭据（`reset-password`）及[本人主动改密](#own-password-change)。调试实例和显式开启的受控本地测试返回数字 4，临时 Tunnel 沿用同一实例策略。正式实例返回数字 15。客户端验证实例后使用该值，缺失或无效时按 15。管理员、宿主代注册老师找回或更换密码仍至少需要 15 个码点。
- bootstrap和capabilities的只读`features.send_admission=true`表示服务端执行严格原准入快照校验，管理员不能关闭。旧服务没有该标志时，客户端停止新发送及旧缺快照队列的POST对账，避免旧服务首次创建旧意图。
- `POST /api/auth/register|login`，JSON `{username,password,requestId,deviceName,otp?}` → 下述AuthResult。正式管理员登录需要当前 TOTP，调试管理员可用密码登录。客户端持稳定requestId；相同ID异参409。用户名使用 3～32 个 ASCII 字母、数字或下划线，注册、登录、恢复及更名按原大小写匹配和保存。系统保留名忽略大小写检查。完全相同的用户名重复注册时返回 409 和 `USERNAME_TAKEN`。注册密码先 NFC。下限由服务端的 `registrationPasswordMinimum` 决定，最多 128 个码点、512 个 UTF-8 字节，使用 Argon2id 存储。密码登录采用同一实例下限，再核对已保存的凭据。
  - 原生客户端在 `POST /api/auth/login` 带 `X-JobsIM-Auth-Feedback: fields-v1` 时，401 `USERNAME_NOT_FOUND` 表示未找到完全匹配的用户名，401 `INCORRECT_PASSWORD` 表示可登录账户的密码校验或验证失败。此模式先按现有限速核对用户名，短密码等不合规输入也使用对应字段错误。该请求头只控制反馈，成功的原请求重放仍按同一请求体核验。旧客户端、Web 和重新验证身份沿用既有错误。状态受限账户继续按通用 401 `INVALID_CREDENTIALS` 拒绝登录。触发 IP 或用户名限速时返回 429 `RATE_LIMITED`。
- 调试后台的同源 `POST /api/admin/deployment-credentials` 接收 `{token}` 兑换一次性凭证。部署机直连当前已验证的本机局域网或回环 HTTPS 可提交 `{}`。网关验证来源并请身份服务核对当前受管管理员后，返回 `{username,password}`，响应禁用缓存。固定调试值只在具备同机直连证明的调试 Web 登录与重新验证中有效，其他访问入口使用实例凭据。
- 正式实例的第一位管理员仅可由持有本机短时初始化凭证的部署者创建。Web 同源 `POST /api/auth/administrator-setup/status` 核对初始化凭证，`POST /api/auth/administrator-setup/email` 发送邮箱验证码并返回 `challengeId`，再以 `POST /api/auth/administrator-setup` 提交账号、密码及确认、同一邮箱和验证码以及当前 TOTP。完成后返回 204，Web 走普通认证与会话确认流程登录。
- 原生和CLI使用`Authorization: Bearer <token>`。Web发送`X-JobsIM-Client:web`并使用`credentials:include`；返回HttpOnly Cookie，JSON不含bearer。
- 未登录register/login/recover不先取CSRF；Web要求同源Origin、application/json及X-JobsIM-Client:web，不开放跨源CORS。当前未实现匿名前置挑战，不把它写成已交付。
- 登录SetCookie后 `GET /api/auth/csrf` → `{csrfToken}`；Web所有写请求发送`X-CSRF-Token`，并检查同源Origin；跨源不自动开放。之后`POST /api/auth/confirm {}`带CSRF，确认前Cookie不能访问聊天。
- `POST /api/auth/logout`；`GET /api/me`返回flat User；`GET /api/auth/context`返回`{user,deviceId,restoreEpoch,familyId,refreshGeneration,accessExpiresAt,idleExpiresAt,absoluteExpiresAt,sourceContextId}`供客户端恢复真实命名空间，不返回token／refreshToken。登录响应user也包含restoreEpoch；客户端Outbox冻结原epoch，不因重连或刷新重写。
- `GET /api/auth/sessions` → `{currentDeviceId,items:[{deviceId,name,createdAt,expiresAt}]}`。列表限当前账户的有效登录设备，当前设备排在首位。`DELETE /api/auth/sessions/{deviceId}` 撤销该账户目标设备的访问及刷新会话。iOS 对当前设备只展示会话资料，从设置页调用退出登录。
- `PATCH /api/me` `{displayName}` → flat `User`。昵称由directory域权威保存，用户搜索／联系人／会话成员通过受鉴权域RPC读取当前昵称。
- `PATCH /api/me/username` `{username,expectedUsername,requestId}` → `{user:User,current,username,requestId}`。username 与 expectedUsername 按精确大小写比较并原样保存，原requestId为8～128字符；当前正常本人／原家族授权不因改名变更，待恢复／安全变更／注销仍拒绝。锁原userId并核expectedUsername，受控唯一占名、原子预留新旧名，旧名不再登录且不能被其他人占用；不换userId/device/family/epoch，不撤既有合法会话。重试同原ID异参409 `IDEMPOTENCY_CONFLICT`，预期旧名已变409 `USERNAME_CHANGED`，重名409 `USERNAME_TAKEN`。响应username是原操作目标，user是当前权威资料，后来再次改名则旧原操作current=false；端侧读回GET /me后仅更新当前匹配pair的用户名，不改未知旧请求／Outbox命名空间。 日常成功改名后旧名保留占用且不再作当前登录名；灾备恢复按已确认资料RPO／业务快照可能恢复旧资料名及对应登录名，userId保持不变、占名保护仍在，恢复后须在当前epoch重新认证。现有reserve_username日志只保护占名，不能宣称最新登录名永不回退；隔离恢复专项待验。
- `POST /api/auth/recovery-codes` `{password,requestId}` → `{codes,batchId}`，只当次生成返回原码；重复查询只返脱敏状态。`POST /api/auth/recover` `{username,code,password,requestId}` → `{status}`，单次消费、改密和撤旧会话；恢复不自动登录。

### 2.1、<span id="session-refresh-implementation">访问／刷新家族与未知结果</span>

只读内建`features.auth_refresh=true`标识本协议。AuthResult为`{token?,refreshToken?,user,deviceId,restoreEpoch,familyId,refreshGeneration,accessExpiresAt,idleExpiresAt,absoluteExpiresAt,sourceContextId}`；原生token就是访问凭据，默认15分钟，refresh闲置30天、首次认证绝对90天，期限为UTC RFC3339字符串，generation为精确十进制字符串。旋转保持session／family／device，闲置与access均不超过原绝对截止。新认证另建家族；普通刷新不改变账号securityVersion或已发转发引用的账号资格。当前只实现personal来源，服务端冻结其source_generation，未接入II宿主来源／grant。

显式调试部署的 Web 管理员使用浏览器会话 Cookie，免于通用访问、闲置和绝对期限导致的自动退出。设备同步快照按 UTC 编码这三项调试截止时间，避免东半球时区换算后超出 RFC 3339 的四位年份范围。续期凭据留在 BFF。主动退出、清除浏览器 Cookie、服务端撤权、安全或恢复代际变化、切换正式模式仍会结束会话。普通用户、原生客户端和正式模式沿用通用期限。

- 原生／CLI `POST /api/auth/refresh` `{refreshToken,requestId,familyId,refreshGeneration}`，不依赖旧AT有效；成功返回完整新AuthResult。RT随机摘要只用于定位；事务固定先锁user再锁session，原历史标used、新代active、当前摘要／代际／期限同事务推进，每session唯一active。旧access在旋转后也不再是当前摘要，客户端只能在原账户／family的同一协调操作内切换凭据。
- 每个原refresh只消费一次，**没有重交付窗口**。已消费旧摘要再现401 `REFRESH_REUSE_DETECTED`，原子撤其family及当前AT；其他独立family不误注销。未知token401 `REFRESH_INVALID`；闲置／绝对到期401 `REFRESH_EXPIRED`；撤权、安全／恢复／来源代际失效401 `REFRESH_REAUTH_REQUIRED`。只有业务401 `ACCESS_EXPIRED`可以触发一次协调刷新；其他401不盲目续登。503／传输失败／无法解析／新凭据对安全存储失败保留unknown，禁止自动重用旧RT。
- 刷新前持久非秘密family／原操作unknown标记，成功新AT／RT对按平台安全库原子保存后再发布。请求和401重试绑定调用捕获的账号／family／实例代次；换账号后不能借新账号的凭据重试旧业务。原恢复epoch与原Outbox body保持不变。RT、密码、OTP不入普通消息DB／日志／URL；旧摘要保留映射，当前没有自动删除这些安全责任记录的GC。

`POST /api/auth/reauthenticate` `{username,password,otp?,previousFamilyId?,previousRequestId?,previousRequestIds?,requestId,deviceName}`是新的本人验证，至少携原family或前序请求。先验当前密码及管理员MFA，再在同user锁下核同实例／personal owner：known previousFamily仅撤本人的该家族；previousRequest定位原login／registration／reauthentication记录直接绑定的session／family，不能凭ID冒认或取得凭据。其他owner 403 `PREVIOUS_FAMILY_INVALID`／`PREVIOUS_AUTHENTICATION_INVALID`；映射不能证明503 `PREVIOUS_AUTHENTICATION_UNRESOLVED`。原请求映射、旧摘要及退休fence不随300秒密文清理而删除。

多层未知由只读`features.auth_retirement_chain=true`标识完整退休闭包实现。新显式恢复意图的`previousRequestIds`为旧→新、最多64项的完整非秘密前序链，键长8～128字节，不重复、不包含本次requestId；scalar previousRequestId可重复列表末项，未在列表中则追加末尾。例R0已成但响应丢、R1关联R0却从未到达，R2必须冻结`[R0,R1]`，原子退休未建R1并撤R0既成family。已退休边R0→R1要求闭包同时覆盖后方R1，否则409 `PREVIOUS_AUTHENTICATION_SUPERSEDED`；保留原边，不改写独立日志事实。只撤闭包内同owner原family及显式previousFamily，合法独立设备不受影响。旧auth_refresh但没有chain标志的服务不能承担多层闭包；不得给已发body补列表，须保留原意图沿原ID／原body继续，或等受控恢复。

初始认证自身仍有独立300秒AEAD交付，摘要包含规范化password／OTP、Web/native用途和原previous字段；同ID必须原body，不换OTP后冒充重交付。超过窗口401 `DELIVERY_EXPIRED`，旋转／撤权使旧交付失效；初始密文到期、Web确认或刷新后清空。若秘密不再在内存、需要新有效OTP或原初始结果未知，则用户重新输入证明，以新关联reauth意图携完整未知前序链，先受控撤旧再发新认证，不无关联换ID建会话。本人证明有效且闭包完整时无需先等待DELIVERY_EXPIRED；客户端也可采用只在服务器明确该错误后才新建后继的保守流程。普通400／401不能证明同requestId从未在先前未知尝试中建family，非秘密未知责任不能据此自动丢弃。

previousRequest尚未创建时，已验证的**现有账号**也可先持久退休自己的旧意图再建关联后继。原认证新建前同时核业务表与独立journal退休事实，迟到未建旧请求401 `AUTHENTICATION_RETIRED`，不能首建孤立family；旧前序已由另一后继取代409 `PREVIOUS_AUTHENTICATION_SUPERSEDED`，沿客户端保存的后继意图续，不分叉。退休最小user／requestKey／replacementKey记独立日志并恢复重放，无密码／token；日志intent已成而业务事务回滚也拒旧。原register完全未达且账号不存在时，不能自称密码reauth造号，仍须原register ID重试；本地经过300秒不能证明服务器已建账号。

旧schema只有7天单token的session迁移时明确撤销并清旧交付，不续长、不中途升级成RT，须重新认证。账号恢复／安全撤权拒全部原账号凭据；logout／选定设备／旧RT重用只撤相应逻辑设备家族。identity后台保留到期／撤销清理责任及独立日志，普通family关闭不撤销已经发送的独立转发引用。实现借鉴[刷新旋转与重用检测原则](https://www.rfc-editor.org/rfc/rfc9700.html#section-4.14.2)，本项目是本地账号协议，不据此宣称完整OAuth服务或全部DBC-05已验收。

### 2.2、<span id="bff-refresh-implementation">Web BFF 与多标签身份围栏</span>

浏览器只有`__Host-jobsim_session`不透明`Secure; HttpOnly; SameSite=Lax; Path=/`、无Domain Cookie。它不是上游AT／RT；identity的auth.bff_sessions密封保存上游凭据对，并绑定family／generation／安全／恢复／来源及原截止。Web AuthResult剔除token／refreshToken，JS／LocalStorage／IndexedDB不持上游凭据。首次登录仍awaiting浏览器确认：GET `/api/auth/csrf`，POST `/api/auth/confirm {}`带CSRF＋精确Origin；仅初始CSRF／confirm允许握手缺family，logout不享这个例外。

激活后的所有Web业务GET／写、context／CSRF／媒体／头像／下载都带调用捕获的`X-JobsIM-Auth-Family:<familyId>`，后端对当前Cookie再验。跨标签Cookie换成Bob而旧页仍是Alice时，缺失／不符返回409 `AUTH_CONTEXT_CHANGED`，不清Cookie、不撤新Bob家族，不用Bob响应写Alice缓存或以Bob重试Alice请求。资源须经带此header的鉴权fetch，再显示受控Blob，不把凭据塞URL或开放资源例外。该header不是认证材料，Cookie／CSRF／Origin仍必需。仅首次没有本地已激活／unknown上下文时，可GET context或refresh-context带`X-JobsIM-Context-Learn:1`学习；旧上下文错误后不能自动去掉family再学习新Cookie。

- `GET /api/auth/refresh-context` 发送`X-JobsIM-Client:web`及原family header，AT过期但BFF仍有效时返回非秘密`{familyId,refreshGeneration,accessExpiresAt,idleExpiresAt,absoluteExpiresAt,sourceContextId,restoreEpoch,csrfToken}`。它不清unknown、不返回User或上游凭据；旧页不能因为看见新generation就恢复。
- Web `POST /api/auth/refresh` 仅`{requestId,familyId,refreshGeneration}`＋Cookie／CSRF／精确Origin／原family header；传refreshToken反而400 `BROWSER_REFRESH_SECRET_REJECTED`。BFF所用原generation、RT消费、新密文同事务，旧标签命令不借最新密文再旋转。不同family先409 AUTH_CONTEXT_CHANGED，不误撤新登录；同family旧generation或重复refresh ID则409 REFRESH_REAUTH_REQUIRED，撤该family并清密文，要求重新验证。
- BFF重启只能读取原密封状态，不签新凭据或续绝对截止；未确认401 BROWSER_CONFIRMATION_REQUIRED，到期／撤权／恢复等401 REFRESH_REAUTH_REQUIRED。响应未知、JS侧持久意图或凭据处理失败时停止自动刷新／业务，经本人验证关联撤旧；普通refresh不能套初始300秒交付。多标签只协调一个刷新；其他页等待该原协调结果，不能用旧RT或过期generation再发。

### 2.3、<span id="own-password-change">本人主动改密</span>

只读内建`features.own_password_change=true`表示后端提供本协议，客户端接线与实际验证分别登记。首次`POST /api/auth/password-change`提交`{requestId,username,deviceId,restoreEpoch,currentPassword?,newPassword,otp?}`，须当前已登录本人、原设备及当前恢复代际。新流程省略旧密码，服务端在写入时再检查当前个人会话。旧客户端提供旧密码时继续校验，Web仍需原family／CSRF／同源Origin。新密码先做 NFC 规范化，普通用户下限取 `registrationPasswordMinimum`，上限为 128 个码点、512 个 UTF-8 字节。原单查询沿用同一规则。拒绝复用当前密码。管理员另消费当前有效 TOTP，不更换或清除 MFA。

返回`{requestId,status,restoreEpoch,credentialGeneration,securityVersion,current,requiresNewLogin}`，代际均十进制字符串。`status=pending|changed|retired`；已完成历史结果的`current`只有在当前账号／安全代际／业务和独立日志epoch均核齐时为true，日志不可核或恢复门禁未开返回503。安全提交后必须重新登录，不发AT／RT或自动代登录。

`POST /api/auth/password-change-results`接受原请求的新密码及原请求实际提供的旧密码、原nonce／用户名／设备／epoch，仅查原单：未知404 `PASSWORD_CHANGE_OPERATION_NOT_FOUND`，原证明不匹配403 `PASSWORD_CHANGE_REJECTED`；不首建、不重投、不恢复后台责任、不追加journal或改会话，仅更新每IP每分钟20次的限流计数。原操作`POST password-change`每IP20次／分钟，新建每本人5次／分钟；过限429。已成原单可在旧会话已撤销后凭原证明查询或显式同单重试，原OTP仅授权首次创建，不进入持久业务意图，查单不要求重放过期验证码。两条入口均保持JSON／同源Web标识要求，不以新登录的凭据续投旧意图；历史回放不清后来登录的Cookie。

identity先持久`prepared`原责任及绑定实例／本人／设备／epoch的AEAD密封替换Argon2id哈希，再写独立最小`auth.invalidate_user` intent、跨owner源排空，最后在本域事务中推进凭据／安全代际、撤销全部旧family、RT、BFF与初始凭据交付，停用旧恢复码批次及重置凭证；不解封或记录原密码。提交后清除替换密文，journal result／导出清理完成才标`completed`。后台按有界批次续原责任，不要求再持有密码；旧epoch／已被其他安全操作取代则退休原责任，不能安装旧哈希、解除封禁或降低安全floor。客户端只持久非秘密原nonce与身份上下文，密码对／OTP留内存，重启后由本人重新输入原证明；不得持久无钥密码摘要或把unknown当失败换ID。

源码与4组纯规则／真实PG专项的实际范围见[改密检查点](../../../../.项目相关报告/测试/后端/20261116-本人主动改密/README.md)。各端产品入口、真实HTTPS、独立双集群恢复另验，不能借当前后端切片称全部账号功能完成。

普通认证及恢复路径还要求`deletion_state='none'`；requested／processing／completed都不能新发登录、旋转RT、解析BFF、恢复密码或授正式导出principal。已准备未提交的主动改密在注销状态出现后退休，已完成原单仍可核历史但current=false。原[门禁增量](../../../../.项目相关报告/测试/后端/20261116-注销普通准入门禁/README.md)仅证明普通准入；后续完整注销协议见[本人注销与受限数据权利](#own-account-deletion)，实际端侧和执行证据单独登记。

### 2.4、<span id="own-account-deletion">本人注销与受限数据权利</span>

只读内建 `features.own_account_deletion=true` 表示实现本协议，不能代替五端接线／真实设备验收。全部公开入口归 Identity，Web JSON、原family／CSRF／同源 Origin 要求沿现有认证约定。原申请／结果／受限证明／查询／取消各自每IP每分钟15次限流；管理员审计证明另需当前管理员会话及MFA。

- 首次 `POST /api/auth/deletion-requests` 体为 `{requestId,username,deviceId,restoreEpoch,password,otp?}`：原nonce为8～128字符，当前本人AT／原设备／epoch＋当前可信密码；管理员需TOTP。密码NFC规范化，只在内存验证，持久原单仅存有钥摘要，OTP不进入业务摘要。先持久原责任和普通访问围栏，Governance保存数据库绝对冷静截止，独立journal请求intent保护后跨owner撤导出／转发，Identity本域标requested、递增security_version、撤全部family／RT／BFF／短期交付。返回已确认请求需要重新登录时，注销状态本身继续拒绝普通登录。
- `POST /api/auth/deletion-results` 接受同一原体，可省OTP；匿名只查原申请，不创建、不续跑、不改变会话。未知404 `ACCOUNT_DELETION_NOT_FOUND`，原证明不匹配403 `DATA_RIGHTS_REJECTED`。原创建提交未知时保留同nonce／body责任，只有用户明确重试才再POST原申请；新家族AT不能借给原单。已存在原单允许匿名同体续跑，历史回复不清后来登录Cookie。
- 公共结果为 `{deletionId,requestId,status,requestVersion,restoreEpoch,cancelUntil,cancelRequestId,requiresNewLogin:true}`；版本与epoch均十进制字符串。状态为 `pending/requested/cancel_pending/processing/completed/cancelled/retired`；原责任尚未获冷静截止或旧未保护代际退休时cancelUntil为null，否则为原ISO绝对时刻。默认冷静期7天，`--account-deletion-cooldown-days`／`JOBS_IM_ACCOUNT_DELETION_COOLDOWN_DAYS`允许0～30天，0表示立即取得清理资格，不表示先跳过撤权或journal。
- 无普通会话时，`POST /api/auth/data-rights/proofs` 体 `{username,deletionId,requestVersion,purpose,password?,recoveryCode?,otp?}`，purpose严格为`query`或`cancel`，密码／恢复码二选一。密码须当前正常可信凭据，管理员密码证明另需MFA；恢复码只消费当前有效批次，消费写独立journal避免旧备份复用。响应 `{proof,deletionId,requestVersion,purpose,expiresAt,restoreEpoch}`，5分钟不透明proof只在内存，绑定实例／本人／原申请／版本／用途／当前安全与恢复代际。proof不能用于聊天、refresh、解封或恢复墓碑。
- `POST /api/auth/data-rights/query {proof}` 仅接受query用途；`POST /api/auth/data-rights/cancel {proof,requestId}`仅接受cancel用途，requestId是持久非秘密原取消nonce。Governance同一行锁／row_version仲裁：仅requested且DBnow<cancelUntil→cancel_pending；worker仅截止后requested→processing。任一方获资格，另一方不能跨越；processing/completed不可取消。取消未知保持cancel_pending，沿原nonce查原申请结果里的cancelRequestId，不换操作假报成功。旧proof仅可重查同一个已经成立的取消，不能借安全版本变化取消新责任。
- Identity只在原deletion_request_id且仍requested时清该注销门禁，递增security_version；保留banned／tombstoned、recovery_state及其他撤权／期限。旧session始终无效；journal result、跨owner排空和确认完成后Governance才显示cancelled。取消后正常使用须重新登录并满足其余权限。
- 受控管理员核验入口 `POST /api/admin/users/{id}/data-rights-proofs {requestId,deletionId,requestVersion,purpose,reason,otp}` 要求当前管理员、有效MFA与10～512字节审计理由，持久操作者／目标／原申请／用途／理由；它只发同一受限proof，不签普通会话、解封或重设密码。注销completed且原密码／恢复凭据已清除后，独立正常管理员仍可按原申请和当前精确版本审计签发5分钟query证明，过期须重新MFA和独立审计；completed签cancel返回409 `DELETION_CANCEL_CLOSED`。被注销本人旧密码／恢复码不能据此重新取得证明。
- processing后各owner只凭Governance当前原版本与已到数据库截止执行：message复用持久global擦除队列、源／转发／草稿／导出排空与删除引用；media按精确owner及原UUID对象删除附件、未提交上传和头像字节并fsync；directory清资料与私人偏好、移除联系人；conversation退出成员，失效群主转owner_unavailable只读而不阻塞本人注销；sync清本人快照／流／本地库注册／view／read／草稿；governance仅保最小审计事实。全部owner确认后再清当前密码／MFA秘密和短期交付，保用户名占用键及最小安全记录。
- 请求、取消结果和owner擦除均有typed最小journal事实；取消intent不能降闸，completed不能恢复。Identity／Governance后台按持久last_attempt_at公平选择有界续跑批次，永久失败的早期责任保留原deadline／状态并让出后续批次，不阻塞其它申请。隔离恢复先重放门禁／内容floor，再删除已保护owner的精确恢复媒体文件、退休旧群治理grant，最后才开放新epoch。客户端仍须分别执行本地数据与global回归，服务端完成不代表已擦除关机设备或历史离线备份。

源码为 `account_deletion*.go`，外置真实PG用例为 `.测试/后端/接口/account_deletion_pg_test.go`；最终10项真实隔离PG方法全部通过，含33消息／33头像分页、恢复字节重清及未知责任续跑；RPC为进程内生产handler，journal在隔离测试PG独立schema，不称真实HTTPS或独立双集群恢复。证据见[注销后端报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/注销后端.md)。

2026-11-17追加[公平续跑与完成回执回归](../../../../.项目相关报告/测试/后端/20261117-注销续跑公平性/README.md)：新增3反例修前全部失败，冻结修后输入19项注销相关方法全部通过／无跳过，包含准入、原PG用例、末页拒读及新增反例；不与前序轮次累计。独立新PG已停止，未连接用户实例；角色间RPC仍是进程内生产handler。

### 2.5、<span id="host-chat-implementation">宿主聊天服务接口</span>

独立 JobsIM 实例中先以常规注册流程准备专用非管理员账号。为获准对接的双方完成 JobsIM 联系人申请与同意。将稳定宿主账号 ID 映射至对应 JobsIM 用户 ID 和登录凭据。通过 `JOBS_IM_HOST_CHAT_CONFIG` 指定 `0600` 私有 JSON 文件，包含 `bearer` 与 `accounts`。`Bearer` 使用至少 32 字符的随机秘密。每个 `accounts` 成员以宿主账号 ID 为键，包含 `user_id`、`username`、`password`。使用独立 JobsIM 实例管理这些专用账号。凭据更新后替换私有配置并重启 JobsIM 网关，旧专用账号会话按 JobsIM 设备管理流程撤销。

启用时，宿主后端通过 HTTPS 向 `POST /api/host-chat` 发送 `Authorization: Bearer <配置中的秘密>`，无浏览器 Origin。显式的本机测试实例可使用回环 HTTP。宿主后端先验证操作者及其当前业务权限，从权威数据解析 `actor_id`、`peer_id`、已绑定会话，并且只将接口所需字段转发给 JobsIM。

| `action` | 附加字段 | 返回 |
| --- | --- | --- |
| `health` | 无。只校验当前服务端接入凭据 | 204 |
| `lookup` | 通过已映射的 `peer_id` 核对对方账号，无须创建会话 | `{peer_username,peer_user_id}`，代注册老师还返回字符串 `initial_password_required` |
| `register_teacher` | 受信宿主管理员发起，`peer_id` 为老师的新宿主 UUID，`client_id` 为稳定注册请求 UUID | 账号、状态和仅首次返回的 `initial_password` |
| `verify_teacher` | 宿主管理员服务端提供代注册老师的 `peer_id`、`username` 和 `password` | 返回账号、状态，无会话凭据 |
| `open` | 可选 `conversation_id`。为空时打开或复用双方的一对一会话。隔离调试中非客服双方首次配对需由受信后端显式传 `assigned_pair: true` | `{conversation_id,peer_username,peer_user_id}` |
| `messages` | `conversation_id` | `{items}`，由近期 100 条会话事件投影出可见文本与图片 |
| `send_text` | `conversation_id`、稳定 UUID `client_id`、`text` | 已提交 `{id}` |
| `send_image` | `conversation_id`、稳定 UUID `client_id`、`data_base64`，可选 `filename`、`content_type`、`text`。附文去除首尾空白后最多 16 KiB。实际字节按 JobsIM 媒体规则识别 | 图片和附文共用一个 `{id}` |
| `image` | `conversation_id`、`message_id` | 获权图片原始字节，不缓存 |
| `verify` | `conversation_id`、`message_id` | 204 表示该操作者发出的图片属于对应会话，且媒体仍可读。归属或图片不符返回 404 |
| `voice_poll` | 查询来电和状态，已应用 SDP 应答后附 `call_id` 作为心跳 | 语音状态、剩余毫秒，空闲及来电时可包含 `iceServers` |
| `voice_offer` | `sdp` 仅允许一路音频 | 返回 `ringing` 与通话 `id`，同时占用双方 |
| `voice_accept` | `call_id` | 接听设备独占来电并获得 `offer` |
| `voice_answer` | `call_id`、仅音频的 `sdp` | 返回 `connected`，主叫轮询获得 `answer` |
| `voice_end` | `call_id` | 拒绝来电或挂断 |

语音请求共同携带 `conversation_id` 和当前面板生成的稳定 UUID `client_id`。宿主后端在鉴权后为每个请求补入 `voice_scope`（同一业务授权不变，至多 128 字节）与 `voice_seconds`（整数 1 至 86400 秒）。拒绝透传浏览器给出的授权或时长。网关逐次核验双方发送资格。响应包含 `state`、`remaining_ms`，有通话时还包含 `id` 和 `direction`。剩余时间耗尽返回 `expired`，再次呼叫无法刷新该授权。默认不授予任何语音额度。

单机网关在实例状态目录的 `HostVoice/` 下按会话与授权标识的摘要保存首次有效应答时间，重启或挂断不重置。新授权使用独立标识。SDP 只保存在当前进程的通话表内。45 秒无人应答、30 秒协商超时、40 秒缺少任一端心跳均回收信令，Web 组件会在信令失败或 10 秒收不到通话状态时主动释放麦克风。[Web 接入](../../../项目依赖/JobsIMKits/README.md#host-voice)

图文消息只调用一次 `send_image`，重试时复用原 `client_id`、图片和附文。`messages` 的同一条记录中包含 `image: true` 和可选 `text`，可直接用该记录的 `id` 调用 `image` 加载图片。`own` 表示当前操作者是否为发送人，`senderName` 来自实际发送方的 JobsIM 专用账号。宿主应根据已授权的会话双方映射业务用户名和客服称谓，避免显示调试账号名。

第一次接入采用专用账号及现有 JobsIM 登录与媒体鉴权。JobsIM 源资料、聊天和媒体仍由独立实例管理。宿主负责订单与会话绑定、付款和核验动作。相同两人可能共享同一 JobsIM 私聊，宿主按自己的订单域持久化业务授权与证据关系。图片的原上传绑定原会话家族，网关重启或账号撤权后原上传资格可能失效，用户先从会话核对原消息结果。公开 SDK 和通用宿主换票仍按 II-06 既有需求评审。 [宿主组件](../../../大前端代码/PC／Web端代码/Web/README.md#web-host-chat)

<span id="host-teacher"></span>**代注册老师账号**　启用注册功能并在宿主配置中映射 `admin` 对应的协调员专用账号。宿主先校验后台管理员身份，再从后端携带 `actor_id=admin` 请求注册或验密。普通登录及已有手动映射继续使用原流程。代注册的账号按宿主 UUID 绑定，用户名为 `jt_` 加 24 个十六进制字符，绑定后不可改名。重试必须使用相同的宿主 UUID 和请求 UUID，改用冲突的值返回 409。数据库只保存密码哈希。首次注册成功以外的查询和重试均不返回密码。

首次登录时，`/api/auth/login` 在核对初始密码后以 403 `INITIAL_PASSWORD_REQUIRED` 中止，不签发会话。JobsIM 网页要求老师输入两次 15～128 字符的新密码，带上 `initialNewPassword` 和原始登录证明。身份服务在同一事务内替换密码、更新认证代际并签发会话。账号已启用后，旧密码失效。未改密时禁止宿主登录和会话授权。`verify_teacher` 仅验证已绑定的代注册账号，用初始密码返回 403，错误密码返回 401，限频返回 429。成功时，宿主还应核对 `peer_user_id`、`peer_username` 和字符串 `initial_password_required` 为 `"false"`。

首次发起聊天时，已激活的代注册老师可以与宿主协调员配对。师生聊天要求宿主先核对订单与分配关系，再在后端提供 `assigned_pair: true`。网关按绑定身份向内部服务申请会话，凭据仅供 JobsIM 服务内部使用。账号与初始密码不要写入日志。首个注册响应丢失或初始密码遗失时，须另建账号。

### 2.6、<span id="website-contact-implementation">官网独立咨询</span>

访客仅通过同源 HTTPS 官网访问咨询。网关核对写入来源、向 Control 角色提供服务端鉴别信息。Control 归属的 PostgreSQL 表保存实例及恢复代际绑定、访客会话摘要、加密咨询文字及分块加密附件。来源凭据为 `Secure`、`HttpOnly`、`SameSite=Strict` 的实例专用 Cookie。访客路径仅从 Cookie 确定会话，管理员路径复用现有管理员登录及浏览器 CSRF 认证。

| 接口 | 请求与结果 |
| --- | --- |
| `POST /api/website-contact` | 同源官网提交空 JSON 对象，返回 `{id}`，恢复浏览器当前会话或新建会话 |
| `GET /api/website-contact/history` | 当前访客的咨询记录 `{items}`。访客自己发送的消息附带 `clientId` 以核对原发送，消息可带 `attachments: [{id,name,size}]` |
| `POST /api/website-contact/messages` | 写入 `{clientId,text,attachments?}`，附件为已完成上传的文件 ID 数组。已提交原请求返回同一消息 `{id}` |
| `GET /api/admin/website-contact` | 管理员独立接收队列。返回 `{items,nextCursor?}`，下一页使用 `before` |
| `GET /api/admin/website-contact/{id}/history` | 管理员读取相应访客的咨询记录 |
| `POST /api/admin/website-contact/{id}/reply` | 已认证管理员提交 `{clientId,text,attachments?}` 回复 |
| `PUT /api/website-contact/attachments/{file}/chunks/{index}?name=…&size=…` | 按从 0 开始的序号上传 `application/octet-stream` 文件块，固定 1 MiB，尾块按实际长度发送。同一序号可原样重试，返回 `{id,uploadedBytes}` |
| `GET /api/website-contact/attachments/{file}` | 下载属于当前会话且已绑定到消息的附件，强制作为文件下载 |
| `DELETE /api/website-contact/attachments/{file}` | 丢弃本方尚未提交的附件。后台在 `/api/admin/website-contact/{id}/attachments` 提供等价接口，沿用管理员登录及写权限 |

一条消息最多 2000 个字符、9 个文件。附件提交和消息写入处于同一事务，相同请求 ID 对应不同内容时返回冲突。每个网关验证的来源累计最多使用 1 GB（1,000,000,000 字节），同时计入已发、暂存及待过期清理的文件。访客文件以首次成功上传的数据块来源计入额度，后续块复用该预留。后台文件计入会话创建时的来源。超额返回 `413 WEBSITE_CONTACT_ATTACHMENT_QUOTA`。IP 依据网关直连地址的 IPv4 或 IPv6 /64，不信任来访者提交的转发头；无可信访客来源的代理连接按可见对端共享额度。每次成功发消息将会话有效期推进 7 天，两方均适用。过期后立即拒绝读取和下载，后台任务删除会话并级联清理消息和附件。未提交的附件闲置 1 小时后清理。恢复代际变化会撤下之前的访客会话。普通账户、好友和群聊不使用这组接口。[官网咨询需求](../../../../.需求/IM需求明细表.md/IM需求明细表.md#website-contact-kits)

### 2.7、<span id="voip-wire">iOS 一对一系统来电</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

下列接口仅接受当前原生会话的 `Authorization: Bearer …`。客户端先查[本实例配置](../../../../部署/README.md#voip-configuration)，仅在环境和签名应用标识都匹配时提交 [**PushKit**](https://developer.apple.com/documentation/pushkit/responding-to-voip-notifications-from-pushkit) 的 VoIP 令牌。

| 方法与路径 | 请求 | 成功响应及边界 |
| --- | --- | --- |
| `GET /api/me/voip-token` | 无请求体 | 未配置或证书已到期返回 `{"enabled":false}`。可用时返回 `{"enabled":true,"environment":"sandbox","bundleId":"com.jobs.im"}`，仅表示本地配置就绪 |
| `POST /api/me/voip-token` | `token` 包含 32～512 个小写十六进制字符，长度须为偶数，另传 `environment` 和 `bundleId` | `{"registered":true}`。无有效原生会话返回 401，参数不符返回 400，未启用注册返回 503 |
| `POST /api/me/voip-token/revoke` | 与注册相同，传原令牌和原环境 | `{"registered":false}`。只删除当前会话下匹配的旧绑定。重复调用不影响新令牌，停用推送后仍可撤销 |

[身份服务](../voip_tokens.go)按会话和认证家族写入 `auth.voip_tokens`，保存实例密钥生成的摘要和密文。每个会话一条绑定，同一环境和应用的同一令牌转交给新账号后，原账号不再接收。刷新访问令牌保留绑定，家族撤销时删除。发送时核对账号状态、设备归属、身份来源、有效期与恢复代际。收到 [**APNs** 失效响应](https://developer.apple.com/documentation/usernotifications/handling-notification-responses-from-apns)只按原绑定编号清理，早于当前登记时间的 `Unregistered` 不生效。

[新呼叫](../rtc_calls.go)首次进入 `ringing` 时才触发。服务端向被叫发送 `aps={}`、`callId`、`mode`、`calleeId`、`deviceId`、`familyId`、`deploymentId`、`restoreEpoch` 和 `expiresAt`。最后一项为 Unix 秒整数，振铃窗口 45 秒。载荷不含正文、主叫资料、凭据或 SDP。系统回调按 [**CallKit**](https://developer.apple.com/documentation/callkit) 要求上报后，用 `GET /api/calls/{id}` 复核被叫、方向、模式和振铃状态。同一呼叫仅接受一次有效接听，过期、撤权或异机接听时收回来电。推送受理不代表已接听。

## <span id="jobs-toc-heading-13" data-jobs-toc="v2">三、会话与消息</span><!-- jobs-toc:heading-end -->

- `GET /api/conversations` → `{items:[Conversation]}`。
- `GET /api/conversations/groups?limit=100&after=<群会话 ID>` → `{items:[Conversation],nextCursor}`。只返回本人当前已加入且未解散的群，按稳定会话 ID 分页，末页的 `nextCursor` 为空字符串。联系人群目录在消息同步重建时可独立读取，消息正文继续由原会话权限判断。
- `GET /api/conversations/{id}` → Conversation；本人当前有效成员读取，支持定位列表前100条以外的合法来源，不凭旧搜索结果恢复资格。
- `POST /api/conversations` `{kind,title,memberIds,requestId?}` → Conversation。
- `GET /api/conversations/{id}/members` → `{items:[User+{role,membershipGeneration,roleGeneration}]}`；墓碑成员仅返回稳定身份占位／state，不能回填正常展示资料。
- `POST /api/conversations/{id}/members` `{userId}`；`DELETE .../members/{userId}?membershipGeneration=<原代际>`；`PATCH /api/conversations/{id}`只接`{title}`，旧`ownerId`转让入口400拒绝。退群／踢出必须保留原资格代际，缺值400、跨重入代际409。转让、角色、禁言、策略、解散及独立恢复使用[群治理原单协议](./群治理/README.md)，不借后来的owner资格补旧操作。群主须转让后退出；owner_unavailable不会因账号恢复自动解除，恢复需独立operator grant、当前管理员及绑定原操作的step-up。
- 群会话额外返回 `memberCount`（当前有效成员总数）和布尔值 `usesDefaultTitle`。新建群省略 `title` 时随人数显示「群聊（n）」。启动时一次性将旧版存为「群聊」的默认标题迁入新规则，并按会话同步到客户端。升级后显式改名保留自定义标题，含同字样自定义名。待接受的邀请不计入有效人数。
- 群主可移除其他成员，当前有效管理员可移除普通成员。退出仍使用本人成员代际。改名默认开放给当前群成员，权限可收紧至群主与管理员或群主。群主可设置邀请范围。变更权限、授予管理员、转让群主沿用群治理的版本与原单围栏。iOS 群内日期和提及搜索只读取本机受权消息。

- `GET /api/conversations/{id}/messages?after=<cursor>&limit=100` → `{items:[Message],cursor}`。history.cursor的精确格式为`epoch:sequence`，两个分量均为十进制字符串；仅首次从头请求可传`0`，不得把整个游标解析成UInt64或只持久sequence。旧epoch返回HTTP409、`error.code=RESTORE_EPOCH_CHANGED`，客户端冻结旧Outbox并重新核对身份与服务端历史。
- `POST /api/conversations/{id}/messages` 接收 `{clientMsgId,type:"text",text,restoreEpoch,sendAdmission,replyToId?,mentionedUserIds?,mentionAll?}`，text 仅允许[签名密文](#e2ee-v1)，返回 Message。客户端在新意图入本地事务时冻结原sendAdmission／本人membershipGeneration，发送、重启及未知结果核对均保持原ID／原载荷，不能给旧队列补新快照。服务端先验当前读取ACL，再沿原sender＋clientMsgId核对完整原摘要；已成功事实仍受当前读取ACL，群重入可能不能读原成员期正文。同ID变更快照也属于`IDEMPOTENCY_CONFLICT`。未建原ID缺快照或快照失效返回HTTP409 `SEND_ADMISSION_CHANGED`，该意图永久冻结，重新获权不自动重发。旧无字段的既成消息保持原摘要兼容，缺字段未建消息严格拒绝。不存在的旧restoreEpoch仍返回RESTORE_EPOCH_CHANGED，不可换ID自动重发。

- `POST /api/conversations/{id}/message-results` 接收发送时完整原JSON，返回已提交的当前Message；沿当前readACL与本人sender／原clientMsgId／原conversationId／完整摘要核对。未知ID为404 `MESSAGE_RESULT_NOT_FOUND`，异参409 `IDEMPOTENCY_CONFLICT`，此接口绝不创建消息。冻结／主动取消／撤权前后待核对队列使用这个只读路由；不能把创建型POST messages当成通用查询，因为本地先冻结但撤权尚未到服务端时，原准入仍可能有效。旧服务404也不能降级到创建型路由。只读核对无需把缺失的旧sendAdmission补成新值。

当前围栏限定同一主机、同一个规范化本地StateDir内的独立角色进程：发信持操作系统共享锁直到真实PG提交完成；删友／拉黑／接受／入退群及群只读状态变更持排他锁。目录发信授权代际独立于私密入站申请gate，撤权和新接受推进，unblock／reopen本身不授予发信。消息提交前fsync原事务标记；未知、取消或崩溃遗留先核PG原事务状态和原消息摘要，未证实则503 `ADMISSION_RECOVERY_REQUIRED`，不按超时清理。角色启动验证回环地址及OS锁能力，关键内部RPC校验规范化StateDir证明，错目录503拒绝；不把此实现当成跨主机分布锁或吞吐达标。
- `PATCH /api/messages/{id}` 返回 422。加密版本尚未定义编辑签名和历史成员权限。
- `GET /api/messages/{id}` → Message；重新核当前源读取ACL，撤回返回既有删除占位；群退出／重入的旧成员期历史按既有规则拒绝。搜索／收藏定位前重新读会话与原消息，不直接回显旧列表快照。
- 旧个人名片只供原有授权成员读取。拒绝新提交 `contactCardDetails`。
- `GET /api/messages/{id}/contact-card` 只接受原名片消息 ID，核对当前会话与原消息可见性、群历史和双向拉黑状态。返回快照中有值的资料，过期二维码从返回值省略。撤回、内容期限或恢复代际变化使旧快照不可读，快照随原消息正文清理。
- `DELETE /api/messages/{id}` → Message。仅作者或有权群治理者，撤回留占位。服务端在持有消息锁后检查创建时间，新撤回在发送满五分钟时返回 409 `RECALL_WINDOW_EXPIRED`。已冻结的同一撤回可继续执行，已撤回结果可重放。可选体 `{expectedVersion,requestId}` 的两字段须同时有效，未撤回且消息版本与所见版本不同则返回 409 `VERSION_CONFLICT`。空体旧调用继续适用同一权限及时限。
- `POST /api/messages/{id}/reactions` `{emoji}`；`DELETE .../reactions/{emoji}`。
- `PUT|DELETE /api/messages/{id}/pin?scope=self|shared` → 当前 Message。缺省作用域是旧客户端兼容的 `shared`。个人置顶按本人和消息独立保存，其他成员读不到，个人操作不改变消息版本或产生会话公开事件。共享置顶沿现有消息版本和增量事件，私聊要求当前关系可通信，群聊由当前群主写入。两个作用域分别取消。`pinnedSelf`、`pinnedShared` 明确两种状态，旧 `pinned` 字段继续表示共享置顶。
- `GET /api/conversations/{id}/pins` → `{items:[Message]}`。按当前成员与源消息可见性查询本人及共享置顶，同一原消息只回一条，按最近置顶时间倒序。旧共享记录无置顶时间时按源消息时间排列。客户端清除本机聊天时间线不写此列表。源撤回、期限或权限裁剪照常执行。
- `GET|PUT /api/conversations/{id}/activity` → `{kind:'typing'|'uploading'|''}`，PUT 提交相同结构。`''` 清除本设备状态。只接受当前可发言成员发布，当前有效会话内的其他账户可查询，上传优先于输入；本人其他设备不显示为对方。状态保存在进程内，最长八秒，随服务重启清除。成员或私聊授权变动会使旧活动不可见。
- `PUT|DELETE /api/messages/{id}/favorite`。
- `GET /api/search` 返回 422 `E2EE_LOCAL_SEARCH`，关键词留在本机。`GET /api/favorites?conversationId?&cursor?&limit?` 只返回本人仍有权查看的收藏引用，客户端对密文验签解密。
- 两种列表均默认 limit=50，基础范围 1～100，[会员策略](#standard-membership)可将对应列表的上限提高到 101～200，初次cursor省略或`0`，后续原样回传不透明签名游标；按源createdAt／ID降序，cursor绑定本人、恢复代际、列表类型、q及conversationId，跨账户／条件／坏签名400 INVALID_CURSOR，旧恢复代际409 RESTORE_EPOCH_CHANGED。先从conversation owner获取本人完整有效读取范围和各群加入下界，再在message owner按该范围过滤后LIMIT，不用公共会话列表前100条或全库前100命中充当授权范围；每条返回前仍重验当前源ACL。并发编辑／撤权导致不再匹配或失权时继续扫描补足页面，接口不是固定时间快照，新增内容从首屏刷新可见。hasMore=false表示本次当前范围已扫描完，不承诺跨请求权限或数据不变。

`features.role_admission=true`为只读内建角色围栏标志，表示sendAdmission同时绑定本人roleGeneration；角色名称不是代际。owner→member→owner不能恢复旧token，普通未建旧意图也保守返回SEND_ADMISSION_CHANGED；当前readACL下已提交原ID不受新写资格检查阻断。旧send_admission-only服务尚无该保护，客户端@all新发送与原未成重放须明确检查role_admission；普通消息／单独成员提及仍按既有send_admission门禁。只读message-results与公告原operation查询不要求角色写能力，也绝不降级为创建型发送。

### <span id="jobs-toc-heading-14" data-jobs-toc="v2">普通引用式转发</span><!-- jobs-toc:heading-end -->

> 旧协议留档。当前 `features.forwarding=false`，普通转发请求会被拒绝。以下字段用于解释升级前的记录。

旧版 `features.forwarding=true` 是只读内建实现标志，旧`text_forward`保持false。支持普通text／image／audio／video／file及最多8层转发，新增写仍复查messages／media父能力和目标发信资格。旧服务缺forwarding时不提交这个新分支。消息读取给当前读者可用的`forwardAdmission`，为不透明`fa1.`证明，绑定本人、源消息／contentVersion、源会话原成员代际、本人securityVersion及restoreEpoch；不含正文，也不授予目标收件人源会话权限。

转发新意图先持久原JSON：`{clientMsgId,type:'forward',forwardOfId,forwardSourceVersion,forwardAdmission,restoreEpoch,sendAdmission}`。forwardSourceVersion取原选择消息的contentVersion；禁止夹带text／attachmentId／replyToId／mentionedUserIds／mentionAll复制正文或提醒资格。不得为旧意图补最新证明／版本／目标token。未知先用message-results查原完整body；404表示没有已提交事实，只有用户明确重试原发送才可沿相同ID和原body重投创建型POST，仍重新验证原证明。冻结、取消或已明确资格失败的队列仅只读核对，不自动重发。新分支字段以omitempty追加，普通旧发送摘要兼容。

服务端message行仅存type=forward、空正文／空attachmentId；独立forward_refs保存原source ID／contentVersion、转发者原成员代际／securityVersion／epoch及链深度／状态。每次读取先验目标当前readACL，再逐层重验原转发者及来源当前资格；目标收件人不必加入源群。有效响应`forwarded=true`，type为最终text／image／audio／video／file，正文仅当前投影；媒体原attachmentId不下放目标。任何层失效时`forwardUnavailable=true`且text／attachmentId／attachmentURL／forwardAdmission均空。源编辑／撤回、原转发者退出源成员期或账号安全撤权会永久失效受影响引用，重入／重新获权／旧备份恢复不会使旧引用复活；普通logout或单设备撤销本身不撤销已发引用。

`forwardUnavailable`只表示**本次当前投影不可用**，可由临时依赖未知产生，不能作为端侧永久锁存标志。精确GET、history、已成发送及message-results可200返回空占位且不推进内容版本；依赖恢复后精确GET可在同一version恢复投影。客户端应清正文／附件／派生缓存，按单调version及本地请求次序／CAS接收结果，不能让晚到历史或发送响应覆盖较新占位，也不能凭同version普通历史解除本地未知；只在当前精确GET权威重投影后恢复。永久失效由服务端持久ref状态及内容版本／事件保证，不能把新发送的403／409资格拒绝与已成引用的投影boolean混同。搜索／收藏有分页要求，遇到未能证明的转发资格整页503；已确定失效引用则继续扫描，不让旧正文命中或挤掉合法结果。

- `GET /api/messages/{id}/attachment`（含HEAD／Range）只接受目标消息当前鉴权及完整有效链。经受鉴权内部media协议核原sourceMessage／chat_attachment purpose／storage ID后代理原字节，不复制对象、不暴露原对象授权。返回Content-Type、文件名、长度／Range、ETag及`X-Content-SHA256`／`X-Content-Size`；依赖未知503、确定不可用404 `FORWARD_ATTACHMENT_UNAVAILABLE`，不得回退旧本地文件。
- 包含Message的公开JSON和转发媒体流，由gateway从资格判断一直持同机共享围栏到响应写完／客户端取消；内容改写持排他围栏。外来内部证明header一律清除，只有gateway在实际持锁后签发method／path／模式绑定证明，内部角色复核以免重复嵌套持锁。内部media读取也核相同规范化StateDir证明。慢客户端可阻塞本机内容撤权，取消后排空；这不是端侧耐久ACK或跨主机分布式锁。
- 清理先提交owner pending，持久登记直系及后代invalidating任务，再排空源及派生holder，分批推进unavailable／version／contentVersion／事件。超过单次100条或排空未完503 `FORWARD_CLEANUP_PENDING`，原源动作不能假报完成；message后台恢复未决任务和owner pending，操作者沿原源操作续跑。当前公开edit／recall／退出源群／账号安全路径已接；独立可信revoke-source钩子不等于新增公开云历史清空功能。

新意图错误：400 `INVALID_FORWARD`／`FORWARD_PROTOCOL_REQUIRED`／`FORWARD_DEPTH_LIMIT`；409 `FORWARD_ADMISSION_CHANGED`／`FORWARD_SOURCE_CHANGED`／`FORWARD_SOURCE_UNAVAILABLE`；源成员期明确403 `NOT_A_MEMBER`／`HISTORY_NOT_ALLOWED`；临时不可证明503 `FORWARD_QUALIFICATION_UNAVAILABLE`。明确原证明／资格失败保留原body并冻结，503保留未知，不换ID或证明。真实范围见[普通转发测试](../../../../.测试/后端/接口/forward_refs.py/README.md)。

### <span id="jobs-toc-heading-15" data-jobs-toc="v2">结构化提及与群公告</span><!-- jobs-toc:heading-end -->

bootstrap／capabilities的`features.mentions=true`及`features.announcements=true`为只读内建实现标志，不能经管理员切换。新结构化提及仍检查groups及消息发送的messages父能力，公告新发布检查groups／messages；既有获权读取、原结果核对和清除引用不因关闭新能力而旁路身份／群权限，也不阻止必要清理。

`mentionedUserIds`是选定的当前群成员ID列表，不能重复、不能指向非成员；不能与`mentionAll=true`同时提交。普通文本中的`@昵称`没有提醒资格。两字段以omitempty加入原发送摘要，省略时保持旧摘要兼容；修改提及也属于同ID异参。服务端在发送事务中保存每个目标当时的membershipGeneration，@all只允许当前active群owner，不能由客户端伪造成员列表。`Message.mentionedMe`逐次按当前收件人／当前成员代际／双向blocks投影；发送者不提醒自己，撤回或contentUnavailable不返回有效提及。群重入不能继承离开前资格；共同群正文仍按已有ACL可读，拉黑仅抑制针对性提醒。编辑保留原消息身份与原提及资格，不新增mention记录；前台／本地通知按原messageId去重，不能把新version当作新提及提醒。

频控是当前工程默认：显式提及最多20人，每发送者／群60秒最多20条带显式提及消息；@all独立60秒最多2条。原ID已提交重试不重复计数，失败事务不消费次数。部署环境可分别设置`JOBS_IM_MENTION_MAX_TARGETS`（1～200）、`JOBS_IM_MENTION_WINDOW_SECONDS`（1～86400）、`JOBS_IM_MENTION_MEMBER_LIMIT`及`JOBS_IM_MENTION_ALL_LIMIT`（各1～10000），各角色保持相同实例配置；非法值拒绝提及处理503，不静默忽略。不把默认值写成用户自行选定的群策略；当前未提供群级策略管理UI。

- `GET /api/conversations/{id}/announcement` → `{conversationId,version,state,messageId?,sourceVersion?,expiresAt?,updatedAt?,canManage,message?}`，初始version=`"0"`、state=empty；state取empty／active／unavailable／expired。只有active包含经当前资格与精确来源版本重验的Message；其他状态没有正文或附件对象。owner_unavailable仍按已有获权范围读，但canManage=false。
- `PUT /api/conversations/{id}/announcement` `{messageId,sourceVersion,expiresAt?,expectedVersion,membershipGeneration,requestId,roleGeneration}`；`DELETE`同路径只传`{expectedVersion,membershipGeneration,requestId,roleGeneration}`。只允许当前active群owner；新操作核原本人成员／角色代际与公告CAS版本，旧代际409 `MEMBERSHIP_GENERATION_CHANGED`、旧公告409 `ANNOUNCEMENT_VERSION_CONFLICT`，只读群409 `GROUP_OWNER_UNAVAILABLE`。新未建请求缺失／过期roleGeneration均409 `QUALIFICATION_CHANGED`。roleGeneration以omitempty追加到原摘要，已完成旧无字段请求先按当前readACL与完整原摘要返回事实；不能给旧pending补最新值。新公告写及原未成重放还须核role_admission，只有原操作查询不要求该写flag。expiresAt为未来RFC3339时间，省略表示不设到期。
- 写响应及`GET /api/conversations/{id}/announcement/operations/{requestId}`均为`{operationId,status:'applied',result,current}`。result是原提交公告元数据，不存来源正文；其state／canManage为提交时事实，不能当作最新可见性或治理资格。丢响应沿原requestId及原完整payload查询／重试，不改expectedVersion／membershipGeneration后冒充同一操作；原ID异参409。后续公告更新后，原事实保留但current=false，不回滚后来引用。完成后重新GET当前公告；原操作查询仍要求当前群读取ACL。

公告只保存本群源messageId／sourceVersion／到期引用，不复制聊天正文。每次GET校验当前群加入下界、源当前精确contentVersion、未撤回、正文可用及来源未冻结；源变化只回占位，需群主新操作明确刷新引用。公告sourceVersion绑定Message.contentVersion（十进制字符串，旧行初始1），仅正文编辑／撤回／正文不可用等内容变化递增；反应／置顶／个人收藏只推进Message.version，不使公告失效。客户端兼容旧服务取source.contentVersion存在时优先使用，旧版没有该字段时才用source.version；新服务只校验contentVersion。公告父群行锁内的源RPC不回调持锁群；发布／清除、成员／关系变更及消息内容写由同主机OS围栏串行，公告读取持共享围栏，不宣称跨主机原子或完整strong-profile公告灾备已验收。

## <span id="jobs-toc-heading-16" data-jobs-toc="v2">四、联系人、媒体与运维</span><!-- jobs-toc:heading-end -->

基础版私聊市县标签由目录服务处理。`GET /api/me/location` 查看开启状态和本人标签；`PUT /api/me/location` 需要 `region`、`latitudeTenths`、`longitudeTenths`，整数每单位 0.1 度；`DELETE /api/me/location` 清除已存值。`GET /api/conversations/{id}/location` 仅面向权限有效的私聊双方，返回 `enabled` 和可读时的 `region`。关闭、拉黑和失权时省略标签。接口禁止缓存，响应省略坐标和历史值。

- <span id="contact-presence">基础版在线状态</span>。已验证客户端用 `PATCH /api/me/presence` 提交 `{online: boolean}`，成功返回 204。前台续租按当前认证会话保持 90 秒，`false` 只释放该会话，任一其他有效会话续租时仍在线。身份失效、会话过期或恢复代际变化后旧租约立即失去可见性。
- `POST /api/contacts/presence` 接收 `{userIds:[UUID]}`，最多 100 项。返回 `{items:[{userId,online}]}`，仅投影本人及双方状态均为好友、相互未拉黑的有效账户。被省略的账户含未接受好友申请、单方失权及互相阻断的账户。响应禁止缓存，仅返回布尔状态，不带会话、设备和时间字段。Cookie 请求遵循现行同源、CSRF 与认证家族校验。

- `GET /api/users?q=` → `{items:[User]}`；`GET /api/contacts` → `{items:[User],requests:[{id,requesterId,recipientId,state,requester?:User}]}`。申请人资料从identity／directory当前权威资料批量聚合；仅当前有效入站申请、当前好友或本人可返回，blocks／墓碑／失效资格不回填正常旧资料。requester缺失时显示不可用占位，不能保留上一响应里的旧资料；头像仍遵守既有好友／共同有效会话可见权限，不因陌生申请自动放宽。收件箱只把pending且recipientId为当前本人的项作为可接受申请。
- `GET /api/contacts/{peerId}/relationship` → `{peerId,blockedByMe,friend,inboundGate:'open'|'denied',generation,inboundReopened}`。仅查询已鉴权用户自己对peer的持久关系／入站策略，不返回对方的blocks或私人门禁，不含资料、头像地址、正文或MFA材料，也不扩大现有读取／通信权限。generation为十进制字符串；`'0'`表示尚无本人持久gate行、入站采用默认open，GET不创建行。inboundReopened仅当本人当前open代际确有对应的成功reopen操作才为true，不把默认open或旧操作成功当成当前已重开。合法但未知peer UUID返回同样的本人默认状态，不通过此接口探测账号存在性；缺身份401，无效／本人peer ID为400。现有写接口参数保持原样，写入仍各自重新鉴权。
- `POST /api/contacts/requests` `{userId,requestId?}` → `{id,state}`；`POST /api/contacts/requests/{id}/accept|reject`；`DELETE /api/contacts/{userId}`。未被任一方拉黑时，拒绝／删除后可以用新requestId发起不限轮数的独立申请；旧已结请求409 `REQUEST_STALE`，不能以旧accepted恢复关系。每对同方向仅一个有效pending，不同ID重复409 `CONTACT_REQUEST_PENDING`，原ID同参查询不重复建单／计数。新pending每申请人／接收人每分钟5次、申请人总每分钟30次，超限429 `CONTACT_RATE_LIMITED`，下一窗口可再申请。接受／拒绝终结该对其他旧pending；删除同时移除双方好友并退休旧请求／通信准入，无一键undo。
- `DELETE /api/contacts/requests/{id}` 只允许该入站请求的接收人从自己的申请列表移除。当前待处理申请按拒绝结束当前轮次，已处理申请保持原结论。重复删除按原请求幂等，好友关系及申请人的发出记录保留。本人快照排除该条，增量发送删除状态，原材料对已删除自己收件项的接收人停止交付。
- `verificationText`、`verificationAttachmentId` 和 `verificationAttachmentIds` 均可省略，空留言和无附件可直接发起申请。文字去首尾空白，最多 500 个 Unicode 标量。最多九份附件，可混合图片和视频。多附件按 `verificationAttachmentIds` 的顺序提交，两个附件字段互斥。同一请求 ID 的验证材料或附件顺序改变时返回 `IDEMPOTENCY_CONFLICT`。提交本人 UUID 返回 `SELF_CONTACT`。
- 获权的申请条目通过 `GET /api/contacts` 返回 `requesterName`、`createdAt` 和实际验证字段。附件以 `verificationAttachments: [{id,name,contentType}]` 按提交顺序返回，同时用旧有单附件字段投影第一份材料。存量单附件申请迁移后也可通过列表读取。
- `POST /api/media/contact-verification` 逐件走现有稳定媒体上传，单件上限为图片 20 MiB 或视频 64 MiB，并核验实际内容类型。`GET /api/media/contact-verification/{id}` 在材料成功绑定到申请后检查请求双方资格。第三方、已删除该申请或被拉黑的接收者无法下载。材料与聊天附件和举报证据用途隔离，单个材料只能绑定一个申请。一份材料不符合绑定条件时整条申请不写入。
- `PUT /api/media/contact-verification/{id}/poster` 由视频材料所有者保存首帧 JPEG，JSON 使用 Base64 字段 `jpeg`，最长边为 360 像素，原始 JPEG 不超过 128 KiB。同一视频保留首次成功保存的首帧。`GET /api/media/contact-verification/{id}/poster` 沿用好友申请附件的读取授权，旧材料没有首帧时返回 404，原件接口仍可独立使用。
- `PUT|DELETE /api/blocks/{userId}`：拉黑保留双方friend／联系人列表，任一方block均拒绝双向direct新消息和媒体绑定；共同群成员／获权历史继续按既有ACL，不补投旧未提交队列。已有好友可打开或创建direct进入设置，阻断期间sendAdmission为空。block/unblock都退休旧通信代际；解除后当前仍为friend且另一方未阻断，才重新取得新sendAdmission。删除后解除block不恢复好友。原成功消息核对／合法历史与新投递分别处理。
- `POST /api/contacts/{peerId}/reopen` `{requestId}`保留旧客户端兼容返回，不能恢复好友或旧申请。当前新申请不以reopen为前置门，UI不再显示“允许此人新好友申请”；relationship的inboundGate／inboundReopened仅兼容旧策略元数据，不授予通信／恢复关系。
- <span id="stable-media-upload">聊天附件上传</span>　`GET /api/media/capabilities` 返回 `supported:false,e2eeRequired:true,maxInlineBytes:262144`。新附件走[消息密文](#e2ee-v1)。`POST /api/media` 不再接收明文文件，旧附件继续按原权限下载。

<span id="chat-album-video-upload">旧版聊天相册视频分片上传</span>

> 仅保留历史记录说明。创建、分片、海报、完成写入均返回 422。

| 路由 | 请求与结果 |
| --- | --- |
| `POST /api/media/video-uploads` | 由当前可发言的会话成员提交 `{requestId,conversationId,name,size}`。以原请求编号创建或读取原任务。总字节数使用十进制字符串。 |
| `GET /api/media/video-uploads/{requestId}` | 查询当前已确认偏移。上传全程绑定同一账号、设备、认证会话、恢复代次和原会话。 |
| `PUT /api/media/video-uploads/{requestId}?offset=<decimal>` | 发送最多 2 MiB 的 `application/octet-stream`。从已确认的偏移继续，重复提交的片段须与原字节相同。 |
| `POST /api/media/video-uploads/{requestId}/poster` | 提交与原视频对应的 JPEG，每边最多 480px，最多 512 KiB。 |
| `POST /api/media/video-uploads/{requestId}/finish` | 服务端收全并校验真实视频轨后发布私有附件。已完成原请求再次查询或完成时返回同一附件 ID。客户端使用原客户端消息 ID 提交普通视频消息。 |
| `GET /api/media/{id}/poster` | 发送者或具备原件读取权限的收件人获取 JPEG。原件失权或过期时，同样失去首帧读取权限。历史视频没有专用首帧时返回 404。 |

开始、查询、续传、上传首帧和完成操作返回 `{requestId,state,received,size,name}`，状态为 `prepared` 或 `committed`。字节位置为十进制字符串。完成后另含 `id` 和 `contentType`。请求同时携带 Bearer 和当前 `X-JobsIM-Auth-Family`。单片边界用于传输，总视频体积与时长按原件和可用磁盘处理。普通附件、举报材料、头像和好友申请仍使用各自上传入口。
- `GET /api/capabilities` → `{features:{...},versions:{...}}`。管理员 `PUT /api/capabilities/{name}` 接收 `{enabled,expectedVersion,requestId,stepUpId}`，成功返回已提交的 `{name,enabled,version,requestId}`。响应中断可沿用完整原请求取得原操作结果，版本冲突时重新读取当前状态。仅开放已实现且可变的能力，不能开启 after_receipt 或关闭强制 E2EE。
- `GET /api/health` → `{status,service}`；管理员`GET /api/admin/status`报告真实依赖、所选保护档与未验收项。备份为受控运维命令，不返回数据库连接串或秘密。

<span id="support-logs">**内部日志查询与故障处理**</span>

- `GET /api/support/logs/access` 使用当前会话，返回 `{allowed,admin,advanced,aiEnabled,views:[{id,name,services}]}`。仅返回已授权视图。实例从未配置视图时，管理员可直接查询内置视图 `@instance`。该标识不能配置或授权。首次配置后，旧标识失效，删除最后一个视图也不会恢复。浏览器沿用会话族、同源和 CSRF 校验。服务端每次核验实例、账号状态及[当前授权](../support_log_views.go)。
- `POST /api/support/logs/query` 接收 `{viewId,minutes,from?,to?,query?,before?,scene?,client?,version?,user?}`。例如 `{"viewId":"chat","minutes":15,"scene":"send"}`。界面点选服务、状态与级别，回车或点击查询即可。可选 `query` 兼容服务、级别、状态码、诊断码和排查码的[精确匹配](../../../大前端代码/PC／Web端代码/Web/README.md#support-logs)，最多 512 字节。整个请求限 4096 字节。
- 快捷时段为 5、15、30、60、360、1440 分钟。自定义传 `minutes:0` 和 RFC 3339 的 `from`、`to`，含开始、不含结束，限最近 24 小时。`before`、`nextBefore` 使用安全整数，0 表示首查或无更多结果。续页传前一页的 `nextBefore`、时间边界和相同条件。
- 场景 `login/send/upload/sync/account` 分别匹配登录、发消息、媒体上传、同步和账号操作，`rate` 匹配 429，`server` 匹配 5xx。`network` 单查客户端报告的网络故障，状态为 0，诊断码为 `NETWORK_ERROR`，计入本次查询的警告数，排除在网关统计、工单、模型分析和告警之外。
- 可选 `client` 为 `web/ios/android/harmony/macos/windows/cli` 之一。`version` 接受 1～32 个英文字母、数字或 `._+-`。来源是请求头 `X-JobsIM-Client`、`X-JobsIM-Version`，仅供排查。缺失或无效时留空。账号 ID 仅取自通过请求鉴权的会话，匿名事件不关联账号。
- 只有管理员能传 `user`，按完整账号 UUID、用户名、当前昵称或带国家码的已验证手机号精确匹配。用户名区分大小写，前缀 `@` 限定用户名。昵称经通讯录服务核实，重名可能匹配多人。手机号使用既有绑定摘要匹配。低权查询带此条件返回 403，未匹配返回空列表。
- 返回 `{from,to,oldestAt,limited,total,buckets,items,nextBefore,stats}`。每页最多 30 条，按时间及序号倒序，含 `at,service,level,status,code,traceId,durationMs` 与可用的 `client,version,action`。仅管理员能看到已关联的 `userId`。HTTP 4xx 为 `warn`，5xx 为 `error`。网关耗时计至上游响应头或连接失败。
- 服务端按完整筛选结果计算 12 个等长时段与 `stats`。提供 `warn,error,users,services`、服务排行 `rankings[{service,count}]` 和前 50 个故障分组 `groups[{service,status,code,count,lastAt,traceId}]`。账号数仅统计已关联的去重账号。具备完整采集覆盖时，`previous` 返回同条件前一个等长时段的总数。缺少可比时段时省略。客户端自报不提供 `previous` 或网关心跳 `seenAt`。
- `POST /api/support/logs/client` 需要有效登录。补报耗时传 `{traceId,durationMs}`，同一账号同一排查码只取首次提交，按网关事件账号匹配。恢复联网后补报近一小时故障传 `{service,action,at,durationMs}`，不传排查码。仅接受八个业务服务及五类业务动作或 `request`，耗时限 0～300000 整数毫秒。返回 202 和 `{"accepted":true}`，不披露关联是否成功。
- `POST /api/support/logs/timeline` 接收 `{viewId,traceId}`，返回按时间升序的 `events[{at,service,action,source,status,durationMs,traceId,code?}]`。来源为 `client/gateway/service`。技术客服只看到本次排查码下已授权服务的记录。管理员可见同视图内同一账号前后五分钟最接近的网关异常和网络故障，各限 30 条。时间接近只表示相关线索。
- `POST /api/support/logs/ops` 接收 `{viewId,action,traceId?,id?,threshold?,language?}`。`list` 查看清单，`create/analyze` 使用网关排查码，重复建单沿用原工单。管理员可按 `id` 执行 `resolve/ack`，或用 `configure` 调整当前视图的阈值。阈值为 0～10000 的整数，0 关闭，开启后每服务分别统计最近五分钟的 5xx。五分钟内同一服务的告警合并，确认后本轮不会重复触发。
- 操作响应包含 `admin,aiEnabled,threshold,tickets,alerts`。工单按视图允许的服务筛选，告警同时限定视图和服务，各取最多 50 项，优先显示未处理项。分析响应另含 `analysis` 和 `source`，来源为 `ai` 或 `rules`。仅主动分析调用[本机模型](../README.md#support-logs)，禁止发送账号、原文、排查码或用户提示词。模型关闭、超时或结果无效时使用规则建议。
- 网关为业务代理异常返回 `X-JobsIM-Trace-ID`。仅收集白名单摘要及至多 12 次直接内部服务调用的耗时与状态，排除后台、宿主、日志接口和未登录探测 401。不采集原始路径、IP、凭据、请求正文或错误原文。队列上限 2048 项，每批最多 128 项。写入失败或积压可能丢失事件。心跳间隔 20 秒，超过 60 秒未更新、近期有缺口或查询网络自报时，`limited` 提示数据可能不全。
- 身份库按批次或心跳每分钟清理，网关与客户端事件各保留最近 24 小时及最新 10 万序号以内。无匹配的客户端耗时两分钟后清理。告警、已解决工单和 `auth.support_queries` 审计保留 30 天。未解决工单独立保留脱敏摘要。查询、时间线和工单操作在返回前提交审计，记录操作者、时间、授权视图、字段名或动作、结果与条数，不保存查询文本、被查手机号或排查码。调试归零清空业务表及内存队列。
- 查询、客户端上报、时间线和工单操作按账号分别限每自然分钟 30 次，分析另限 5 次。400 检查参数与时间，401 重新登录，403 核对授权和浏览器来源，404 表示当前范围内无对应记录，429 等待下一分钟。会话失效和限流在业务查询前拒绝。原始日志、导出和删除接口不开放。

<span id="service-monitor">**工作台与宿主监控**</span>

- `GET /api/admin/monitor` 沿用管理员会话鉴权。普通账号返回 403，身份或恢复日志无法完成鉴权时拒绝读取。仅此接口包含 `users: {registered, online, offline}`，统计查询失败时为 `null`。注册数计入已完成注册的管理员、普通和封禁账号，排除未完成注册、墓碑与已完成注销的账号。在线数按[有效租约](#contact-presence)去重，同一账号多端只计一次。注册数与在线数读取同一个数据库快照，离线数为二者之差。
- 仅本实例管理员可通过 `GET /api/admin/users/registered?q=&page=1&limit=20` 读取[注册明细](../admin_registrations.go)。账号范围和在线判断与工作台一致。可按用户名（可带 `@`）或用户 ID 做不区分大小写的字面包含搜索。服务端先筛选，再按注册时间和用户 ID 降序分页。页码从 1 开始，每页默认 20 条，最多 100 条，分页参数非法返回 400。
  - 响应为 `{total,items:[{id,username,displayName,registeredAt,online}]}`。总数指匹配账号数，当前页为空仍返回总数和空数组。昵称取自当前页的通讯录档案，无档案时使用注册名称。注册时间为 UTC。结果禁止缓存，不包含账号处置字段或会话凭据。
- `GET /api/host/monitor` 供受信宿主服务端通过 HTTPS 调用。请求只携带一份 `Authorization: Bearer <token>`，不得附带 `Origin`。未配置返回 404，认证失败返回 403。可沿用现有受信聊天令牌，或在网关启动前将 `JOBS_IM_MONITOR_TOKEN_FILE` 指向独立的只读监控令牌文件。只读令牌不授予聊天与管理权限，宿主接口不查询或返回账号统计。
- 令牌文件使用当前运行用户拥有的普通文件，拒绝符号链接。Unix 权限为 `0600`，Windows 校验文件所有者与访问控制列表。使用 32～256 个不含空白的随机可见 ASCII 字符，可保留行末换行。更换后重启网关。令牌仅在双方后端保管，不写入浏览器、URL 或日志。

网关在请求通过认证后实时采样。两个接口均返回 `{checkedAt,status,services:[{role,status,stage,latencyMs}]}`，禁止缓存。角色顺序为 `gateway`、`identity`、`directory`、`conversation`、`message`、`media`、`control`、`journal`、`governance`、`sync`。网关计量本次入口鉴权耗时，其余角色并发检查固定内部地址、角色身份及数据库。同步角色和已配置消息总线的发布者还读取实际工作线程连接状态。角色异常时仍以 HTTP 200 返回其余样本，整体取最严重状态，账号统计单独判断。无法取得快照时由调用方提示失联。

| 状态 | 环节 | 判定 |
| --- | --- | --- |
| `healthy` | `ok` | 探针正常，耗时小于 500 毫秒 |
| `overloaded` | `latency`、`pool` | 响应达到 500 毫秒或数据库连接池占用达到 90%。连接全部占用时直接告警，避免探针排队 |
| `failed` | `http`、`timeout`、`database`、`jetstream` | 请求失败、角色不匹配或近期业务 5xx，探测达到 2 秒，数据库不可用或消息总线断开 |

各角色在业务错误出口只记录最近一次 HTTP 5xx 时间，15 秒内以 `http` 告警。无新故障时自动解除，进程重启清空。客户端取消、4xx 和监控查询本身不触发此告警。探针不写入聊天数据。该快照反映采样时点的可达性、依赖和负载，无法单独证明消息端到端送达或完整灾备可用。详见[角色与数据所有权](../README.md#roles)。

## <span id="jobs-toc-heading-17" data-jobs-toc="v2">五、独立角色</span><!-- jobs-toc:heading-end -->

单Go工程提供`--service=gateway|identity|directory|conversation|message|media|control|journal|governance|sync`独立启动；开发`--service=all`在同进程拉起独立HTTP角色、每角色数据库池和schema。内部端口从base起依次为identity至sync，共9个；journal使用另一个真实PG集群。角色通过受鉴权内部HTTP调用，不JOIN其他域私表、不共享事务。此开发切片尚未等于已验收微服务部署，跨机mTLS、最小权限、完整日志恢复、强保护等须后续真实验收。

`GET /api/me/export`仍仅导出本人账号／联系人／有效会话目录元数据，不含聊天正文、Cookie、token、密码哈希、恢复码或E2EE秘密；正式本人包另见[第十一节](#personal-data-export)。引用式转发与实验导出是独立能力，不能因转发可用便宣称链级导出holder已完成。

## <span id="jobs-toc-heading-18" data-jobs-toc="v2">六、管理员强验证与凭据重置</span><!-- jobs-toc:heading-end -->

首位管理员只通过`jobsimops --mode bootstrap-admin`在本人受控机器初始化，显式提供私密TOTP登记文件和密码环境变量。普通注册不占用admin/root等保留名，不交付共享默认密码，不把管理员重置等同于登录目标账号。

- `POST /api/auth/step-up` `{action,targetId,requestId,otp,payload}` → `{authorizationId,expiresAt}`。TOTP六位／30秒／±1窗口，每步只成功一次；新证明120秒。payload是将要提交的原业务JSON对象；服务端剔除requestId／stepUpId后规范化并计算带钥摘要，客户端不自制无钥密码摘要。绑定管理员／设备、动作、目标、原操作、版本、安全代际与restore epoch。
- action为`capability.update`、`account.state`、`account.reset_grant`、`report.resolve`。首次消费需在有效期内；已持久消费的同一原操作可在当前身份与安全代际仍有效时继续其prepared交接，不能换目标或载荷。已完成操作沿原requestId查询／重试原结果。
- `GET /api/admin/users?q=` → `{items:[AdminUser]}`。AdminUser含`id,username,displayName,state,version,securityVersion,admin,recoveryState,stateBeforeTombstone,banUntil,deletionState`。
- `PATCH /api/admin/users/{id}/state` `{state,reason,expectedVersion,requestId,stepUpId,permanent?,banUntil?}`；state为active/banned/tombstoned。封禁需明确永久或未来截止；当前解封仍须明确管理员操作，不把已记录期限冒充自动解封。恢复墓碑保留原封禁，旧会话始终无效。`GET /api/admin/operations/{requestId}`查询原结果。
- `POST /api/admin/users/{id}/reset-grants` `{reason,expectedVersion,requestId,stepUpId}` → `{id,userId,credential?,credentialAvailable,expiresAt,status,version,requestId}`。密码重置凭证为600秒、单次、绑定用户／用途／安全代际／恢复epoch，颁发即撤旧会话并拒绝旧密码登录。原凭证只首次返回；丢响应后查询不再回显，必须经新的强验证操作重发。
- `POST /api/auth/reset-password` `{username,grant,password,requestId}` → `{status}`，提交本人新密码、消费凭证并再次撤旧会话，不自动登录，不改变封禁，不重置MFA；不能拿账号恢复码或重置凭证互换用途。

## <span id="jobs-toc-heading-19" data-jobs-toc="v2">七、头像与举报治理</span><!-- jobs-toc:heading-end -->

- `POST /api/me/avatar`，multipart `file`＋`requestId`＋`expectedVersion=profileVersion`。静态图和 GIF 的文件上限为 2 MiB。JPEG／PNG 解码后去除元数据并中心裁剪，生成 512 和 128 像素 JPEG。多帧 GIF 按原图像预算验证并重编码。静音 MP4 的 `file` 以 `JIMV1` 开头，后接 4 字节大端海报长度、有效图片海报、单视频轨 MP4。服务端检查时长、画面尺寸和轨道，拒绝音轨，将海报转为 128 像素 JPEG。iOS 视频可选择不超过 60 秒的原片，上传沿用通用媒体服务容量（文件 64 MiB、请求 65 MiB）。响应为 `{user,operationId,status,current,result}`，状态为 `applied`、`prepared`、`cancelled` 或 `superseded`。
- `DELETE /api/me/avatar/operations/{requestId}` 取消本账号的这一次头像上传，返回与查询原操作相同的结构。先到的取消请求会记录原单，随后到达的同 ID 上传也返回 `cancelled`。正在准备的原单转为 `cancelled`，已发布或已被取代的原单保留结果。再次取消可安全重试。
- `GET /api/me/avatar/operations/{requestId}`查询原完成事实，后续头像覆盖或删除后仍保持原 result 且 `current=false`。`GET /api/avatars/{id}` 的当前头像沿用本人、好友、共同有效会话及双向拉黑规则。历史头像仅限本人，必须有仍有效的已发布历史引用。头像与聊天附件用途独立。
- 含音轨的 iOS 视频使用 `JIMV2`。固定前缀后依次记录 4 字节大端海报长度、4 字节大端静音视频长度、海报、静音 MP4 和本人有声 MP4。沿用原上传容量及幂等操作。普通头像请求继续读取静音根件。只有通过根件当前访问规则且与媒体所有者一致的本人可用 `GET /api/avatars/{id}?playback=1` 取得有声版本。旧静音记录回退到原根件。删除原头像历史后，播放派生件的读取权限随原根件收回。
- `GET /api/me/avatar/history` → `{items:[{id,avatarURL,avatarThumbnailURL,createdAt,current,contentType}]}`。从本人确认完成的头像设置和当前资料读取记录，对照媒体文件，按当前头像优先及设置时间倒序返回。原始媒体文件缺失的旧条目不列出，缩略图缺失时可读原件。`contentType` 区分静态图、GIF 与静音 MP4。
- `PUT /api/me/avatar/history/{id}` 接收 `expectedVersion`，成功返回 `{selected:true}`。仅允许重新启用属于本人、尚未移除且原件仍可读的历史主件。已为当前头像时幂等，资料版本冲突时返回 409。
- `DELETE /api/me/avatar/history/{id}` → `{deleted:true}`。按本人和原头像主件 ID 幂等移除指定历史项，原图和缩略图链接同时失效。删除当前头像时清空公开头像字段并推进资料版本。独立日志记录删除意图和结果，恢复时重放删除限制。
- `POST /api/reports/evidence`：独立举报材料multipart `file`＋稳定上传8字段`requestId/userId/deviceId/familyId/restoreEpoch/name/size/sha256`，size为十进制字节字符串，实际字节SHA256小写hex。只接受真实图片≤20MiB／视频≤64MiB，purpose由入口固定为report_evidence，不能伪装聊天附件。`GET /api/reports/evidence/capabilities`返回stable-upload-v1及maxBytes／maxImageBytes／maxVideoBytes／maxRequestBytes字符串边界和resultPath；`POST /api/reports/evidence/upload-results`体为相同8字段，只查原责任。同体明确重试固定objectId，原ID跨purpose或改身份／metadata为冲突，恢复／擦除floor继续拒旧。
- 上传成功／原结果为`{protocol,requestId,uploadState:'committed',id,name,contentType,size,sha256,url}`；size在响应为JSON整数，url是本人鉴权预览`/api/reports/evidence/<objectId>`。不能用metadata存在表示字节已上传完成，也不能把URL放进普通聊天附件绑定。
- `POST /api/reports` `{targetType:'message'|'user'|'conversation',targetId,reason,requestId,evidenceIds?:[UUID],selectedMessageIds?:[UUID]}` → `Report={id,reporterId,targetType,targetId,targetUserId?,reason,state,version,createdAt,updatedAt}`。旧4字段请求摘要兼容；最多10个不同本人材料、50条不同当前获权消息，全部由用户主动选择，任一不合格不部分建单。保存对象引用与消息当前contentVersion，不复制全会话或旧聊天正文。message目标的targetUserId由源发送者权威解析；conversation兼容目标不虚构被举报用户。
- `GET /api/reports`只列本人；`GET /api/admin/reports`只允许当前管理员，两者为`{items,includesChatBodies:false}`；可选state／reporterId／targetUserId过滤，列表最多100条。`GET /api/reports/{id}`只读本人详情；`GET /api/admin/reports/{id}`官方管理端详情：`{report,evidence:[{id,name?,contentType?,size?,sha256?,url?,available}],selectedMessages:[{id,conversationId?,senderId?,type?,text?,contentVersion?,createdAt?,attachmentURL?,available}],includesWholeConversation:false}`。available=false只保id，不回旧正文／URL。
- 详情evidence URL为`/api/reports/evidence/<objectId>?reportId=<reportId>`；选中聊天附件的管理端URL为`/api/admin/reports/<reportId>/messages/<messageId>/attachment`，本人路径为`/api/reports/...`。必须带当前鉴权／同源BFF读取字节，不能裸用公开图片地址；当前管理员／举报单关联、原举报者当前源权限、精确contentVersion、撤回／焚毁／删除／保留期及media floor在每次读取重新验证。失败401/403/404/410，private,no-store；临时来源依赖未知也只展示unavailable，不回退缓存。文件缺失／软链／非原对象不能宣称可用。
- 管理员`PATCH /api/admin/reports/{id}` `{state:'reviewed'|'dismissed'|'action_required',reason,expectedVersion,requestId,stepUpId}`与`GET /api/admin/report-operations/{requestId}`保持既有MFA／原操作／CAS语义；材料查看不授予处置权。

联系人／改名／举报材料的新增8个顶层用例已按当前源码实际通过，含2项纯规则、6项隔离PG生产角色处理器；补验17项既有上传／保留期／用户名／准入锁及2项锁复制夹具，共27个不同顶层方法通过，完整外置overlay和生产包go vet均通过。原附件首次下载失败及修正、原vet失败、环境skip与固定SHA原件补验分别保留在[恢复窗口证据](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Backend/Resume/20261118T062611Z/summary.json)，不将重复执行累加为新方法数。PG用例为每例随机专属数据库、角色同库各schema及进程内RPC，不代表真实HTTPS／NATS／双PG灾备／原生UI；3份已同步断言的HTTP脚本及跨端接线仍待真实环境验证。此前[低磁盘源码阶段](../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/Backend/summary.json)原件冻结保留。申诉、群头像和完整I验收仍不在本切片结论内。

## <span id="jobs-toc-heading-20" data-jobs-toc="v2">八、受控导出实验</span><!-- jobs-toc:heading-end -->

只有显式启动`--experimental-exports`才开放本节实验路由与构建器；实验包范围为可获权普通聊天及真实附件，不能替代[正式本人数据导出](#personal-data-export)。`chat_export`现在声明正式入口，不开启或改写实验协议。实验关闭后保留受控清理组件继续排空此前责任。

`POST /api/me/exports {requestId}` → HTTP202 `{job,decryptionKey,keyReturned,format}`，原ID重试200但不回显key；`GET /api/me/exports/{id}`查状态；`POST .../cancel {requestId}`；`POST .../download-ticket {}` → `{downloadToken,expiresAt}`；`GET .../download`同时发送当前会话和`X-JobsIM-Download-Token`。独立源holder确认必须先于正文读取；编辑／撤回／退群／账号及设备撤权先冻结准入、撤任务并等旧worker/reader文件锁排空、清完整prefix后再完成源动作。短期派生制品不从备份恢复ready或旧key，恢复强制取消后重新授权新任务。实际公开源钩子、竞态和恢复仍在验证，不能将实验协议测试当作全部I或安全恢复门禁通过。

实验包只要包含forward就明确拒绝构建，任务failed且`failureCode='FORWARD_EXPORT_UNSUPPORTED'`，清理完整prefix；不能略过转发行后发布不完整包，也不能仅登记目标holder便复制链上源正文。manifest／register／read三个内部入口均拒这个分支。普通消息导出剔除临时forwardAdmission许可字段，不把源资格证明制成长期制品。链级正文holder尚未实现；正式包对forward仅提供明确占位。

## 九、<span id="authoritative-sync">权威快照与增量同步底座</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

这是有明确coverage的同步协议，不把会话history分页当全账户同步。`features.authoritative_sync`及`features.sync_jetstream`仅在部署配置自托管[**NATS JetStream**](https://docs.nats.io/nats-concepts/jetstream)后为true，不能由管理员关闭；未配置时公共sync接口503 `SYNC_NOT_CONFIGURED`。总线是I基础依赖，HTTP owner回放只作受鉴权补偿。该切片不代表端侧存储已合格，不发收讫ACK，`after_receipt`继续false。

schema1实际覆盖本人公开账号／设备元数据／本人profile、本人联系人与私人关系／申请、当前有效会话及成员ID、当前可读消息／互动／公告、消息附件引用及历史合法成员的最小global墓碑；该schema没有服务端已读、云草稿、服务端偏好及完整peer资料流，附件字节独立下载。候选schema2增量见[9.5本人状态](#sync-self-state)，不改变固定57／旧schema1覆盖；云草稿、完整账号注销、正式导出、普通迁移、qualified ACK等I功能仍须继续交付。`coverage.included/excluded`为机器可读范围，`classification='explicit_known_only'`、`absence='unknown'`；缺行不推断global或cloud_only。

### 9.1、<span id="sync-registration">设备与流绑定</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- `PUT /api/sync/device {requestId,storeGeneration}`。storeGeneration为当前真实本地库创建时保存的小写UUID，requestId稳定8～128字节；user／device／personal来源／恢复epoch均取当前认证，不信客户端自报。响应含`scopeId,principalId,sourceContextId,deviceId,storeGeneration,restoreEpoch,streamId,qualification:'transport_only',qualifiedAck:false`。
- 同一认证device／epoch不能改storeGeneration。空库或替换库必须经本人新认证取得新device，不从旧安全库pair继承游标；409 `STORE_GENERATION_CHANGED`保留旧责任。换设备可以读取同本人／来源／epoch的流，但签名边界仍绑定各自device／store。
- `GET /api/sync/context`返回上述上下文及`head,minimumPosition:'0',permissionGeneration,authorizedScopes,coverage,snapshotRequired:true,transport:{kind:'nats_jetstream',connected,httpReplay:'compensation'}`。这是能力与当前范围，不证明任何端已安装快照；不得据此发ACK。
- sourceContextId当前只实现`personal`。边界精确身份为scope／source／principal／restoreEpoch／stream，设备token还绑定device／store。所有counter按十进制字符串处理，不能转换为浮点数。

### 9.2、<span id="sync-snapshot">完整页清单与安装顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`POST /api/sync/snapshots {requestId,storeGeneration,schemaVersion:'1',pageSize}`，pageSize为1～100。首次201，原ID／原body重复200同一manifest，不续期；异参409 `IDEMPOTENCY_CONFLICT`。manifest为：

```json
{
  "snapshotId":"UUID", "scopeId":"UUID", "principalId":"UUID",
  "sourceContextId":"personal", "deviceId":"UUID", "storeGeneration":"UUID",
  "restoreEpoch":"1", "streamId":"UUID", "schemaVersion":"1",
  "boundary":"123", "boundaryToken":"opaque signed cursor",
  "ownerWatermarks":{"auth":"10","directory":"20","conversation":"30","message":"40"},
  "permissionGeneration":"opaque monotonic-factor digest",
  "classificationWatermark":"40", "coverage":{},
  "pageManifest":[{"page":0,"count":50,"digest":"sha256 hex"}],
  "expiresAt":"UTC RFC3339"
}
```

快照有效1800秒，当前基本资源界限为200000个引用，超出明确503 `SYNC_CAPACITY_EXCEEDED`，不返回截断manifest。每个owner以真实数据keyset完整采集、所有页同watermark，全部capture结束后再读每个单调clock；三轮仍变化503 `SYNC_SNAPSHOT_BUSY`。clock在业务事务内锁行递增并同事务写Outbox，未提交低序不能迟到。个人流行锁覆盖采集至snapshot／边界提交，另端不能把边界推进到快照未包含的后续消息。多owner通过API取得共同稳定切点，不假称跨数据库分布事务。

`GET /api/sync/snapshots/{id}/pages/{page}`只允许当前本人／device／epoch／store。返回`{snapshotId,page,refs,referenceEnvelope,pageDigest,items,permissionGeneration,restoreEpoch,installable,requiresFinalValidation:true,requiresAtomicInstall:true,qualifiedAck:false}`。ref为`{owner,kind,id,revision,revisionEpoch,subjectUserId?,conversationId?,targetUserId?,state}`，不含正文／附件字节／密码／token／密文正文。referenceEnvelope是原refs JSON的base64url字节；**先对解码字节SHA256核manifest/pageDigest，再解析并深比较refs与items[].ref**，不得换一组未验证的ref或依赖跨语言重新序列化。

每个item是当前重新鉴权的`{ref,state,currentRevision,currentRevisionEpoch,revisionMatch,bodyDigest?,bodyEnvelope?,object?}`。state为available／global／unavailable／redacted／unknown；只有存在object时附bodyEnvelope，即该object原JSON字节的base64url，bodyDigest只哈希这些原字节。端侧核摘要、解析bodyEnvelope并深比较object后才用于展示／落盘；它不属于固定pageDigest，不能把当前新正文冒充原页版本。无body的未知／失权项不保留旧bodyEnvelope。任一revisionMatch=false、unknown或redacted时installable=false，禁止安装该边界。forwardUnavailable仍是可恢复当前投影，不能由客户端永久锁存。

`POST /api/sync/snapshots/{id}/validate {pageDigests:[按manifest次序完整提供]}`只作安装前复核。服务端核原归属、截止、全部页存在、密文AAD／摘要／数量／引用白名单；两轮按owner核原refs版本及当前epoch、前后核permissionGeneration。源版本变更／权限ABA为409 `SNAPSHOT_INVALIDATED`，缺／错／乱序页清单400 `SNAPSHOT_MANIFEST_INCOMPLETE`。无关新append不废原引用，通过boundary后的delta接续。成功为：

```json
{"canInstall":true,"boundaryToken":"原manifest同一个token","restoreEpoch":"1",
 "permissionGeneration":"原manifest同一个值","classificationWatermark":"当前已检查水位",
 "requiresLocalAtomicInstall":true,"qualifiedAck":false}
```

- 先把完整manifest和各页放入独立staging；校所有envelope、页数／顺序／数量／摘要／schema／epoch／permission，缺页或失败保留旧库与staging，不推进原游标，不把未出现的本地记录删除。
- 再做final validate。它不证明客户端已持久化，也不能消除响应返回到本地commit间的撤权竞态。端侧持调用捕获的实例／来源／账号／device／store／family及permission围栏，迟到响应不得覆盖后来登录或新代际。
- 最后在真实本地事务中合并投影和不可逆删除事实，并与**原boundaryToken**原子安装；事务未提交不更新活动游标。安装后立即从该token调用changes，先核当前权限再展示新cloud投影；发现新权限／恢复代际时限制受影响内容、按当前规则归档合法本地普通副本并重基线。global事实仍须清除，不能按缺失推断云删除类别。

### 9.3、<span id="sync-increments">增量、重放与删除分类</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`GET /api/sync/live` 在已登记设备上建立 WebSocket。原生端使用正常 Bearer 授权。浏览器使用同源会话 Cookie 和准确的 Origin，提供 `jobsim-sync-v1` 及 `jobsim-family.<当前认证家族UUID>`，服务端只选择 `jobsim-sync-v1`。家族 ID 用于绑定既有 Cookie 会话上下文。

实时通道只接受协议控制帧，发送固定提示 `{"type":"sync_available","version":1}`。客户端初次接入、重连和收到提示时均以最后落盘的连续游标请求 changes。连接失效、通知遗漏或超限时沿同一 HTTPS 路径补齐，游标提交、权限重验、消息接受和合格收讫仍经各自原接口。服务端每连接只保留一项待发提示，合并或放弃提示不会跳过权威历史。

`GET /api/sync/changes?cursor=<boundaryToken>&limit=100`，limit为1～500。cursor是不透明签名值，必须原样耐久保存，不能用history的epoch:sequence或拆成浮点数。返回`{items,cursor,position,head,hasMore,restoreEpoch,permissionGeneration,authorizedScopes,snapshotRequired,qualifiedAck:false}`。每个owner原origin只导入一次，用户流origin唯一与head同事务分配；重放不新占游标。

**[增量响应边界](../sync_changes.go)**　默认 100 个位置。完整 JSON（含授权范围、签名游标、转义及末尾换行）最多 1 MiB，先到字节上限就返回可容纳的连续前缀。`position` 和 `cursor` 同指末个覆盖位置，`head` 保留本次读取的流头。`hasMore=true` 时，本页事务落盘后从新游标续取。首个完整事件或授权元数据单独超限分别返回 HTTP 409 `SYNC_EVENT_TOO_LARGE`、`SYNC_METADATA_TOO_LARGE`。流内缺口返回 HTTP 503 `SYNC_STREAM_INCOMPLETE`。错误响应均不签发新游标，保留上次有效位置，禁止跳过或立即循环请求。见[字节边界与续页测试](../sync_changes_test.go)。

- 可见项为`{kind:'reference',position,originEventId,eventDigest,eventEnvelope,ref,projection}`。eventEnvelope为原`{position,originEventId,ref}` JSON的base64url，SHA256核eventDigest后深比较公开字段；projection当前body单独按bodyEnvelope验证。事件不因正文后来变化重新签发origin或改eventDigest。
- 已分配但当前失权项为`{kind:'redacted',from,to,rangeDigest}`，明确覆盖闭区间，不暴露禁见对象ID／来源／origin。客户端把引用事件或明确跳过区间、origin去重事实和新cursor在同一事务提交，不能静默越洞。
- permissionGeneration由各owner本人的单调权限计数构成，退群再加入、拉黑再解黑不会回到旧值。旧边界遇变更始终snapshotRequired=true，不能只把新permission写回旧cursor洗白；应处理必要global清理、限制已失权cloud投影并取新快照。authenticated GET不等于已阅，不发qualified ACK。
- `POST /api/sync/classifications {messageIds:[1..100个UUID]}`用于本地已有记录逐项分类，返回`{items:[{messageId,classification,restoreEpoch}],missing:'unknown',cloudOnlyInferred:false}`。已知recall是global，当前可读普通内容available，缺失／无法证明／仅失去云权限均unknown。历史成员按原消息创建时合法membership_period证明才可得最小global墓碑；新快照也采集这些历史合法且已deleted的最小refs，即使不再有原群云读取资格，也不会因跳过旧cursor而遗漏该global事实；不会恢复旧群云正文、媒体或新发信资格，猜陌生ID也不能获得墓碑事实。

新Message附`creationEpoch,creationSequence`，在真实INSERT保存原创建tuple，编辑／互动／恢复不改。旧行无可靠证据为`unknown`，不伪造为当前epoch；原有sequence仍是当前消息事件序号。mutable ref的revisionEpoch按当前instance restore epoch重基线，新E1低version可覆盖旧E0高version；旧epoch边界409 `RESTORE_EPOCH_CHANGED`，旧设备与旧Outbox不迁移或改ID重发。

### 9.4、<span id="sync-transport">持久事件与总线边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

各owner只写本schema的sync_clock／sync_object_versions／sync_permission_versions／sync_outbox；sync角色只写自身schema。Outbox和NATS消息仅有来源／对象引用／版本／最小动作，无明文、E2EE密文正文或附件字节。固定scope的JetStream使用文件存储、单副本、7天／256MiB，消费器单durable；这不是强保护RPO0。

发布端按所属服务的事件位点读取有上限的批次，在发布及等待 JetStream 确认前释放数据库连接。仅在恢复代际与原发布位点均匹配时，通过短语句提交有效 PubAck 的连续前缀；未知结果沿原 origin 重投并保留 Outbox。sync消费事务严格校schema／scope／owner／epoch／位点／原ref，origins唯一落盘后才Ack。HTTP owner回放与NATS共用同一个原事实校验：重复必须完全相等，同origin异ref／同位点异origin503 `SYNC_ORIGIN_CONFLICT`；顺序缺口503 `SYNC_OWNER_INCOMPLETE`，事务回滚且不推进导入水位。总线断开仍保留PG责任，由HTTP补偿接续；恢复总线后重复不新分配用户游标。配置／subject冲突失败关闭，不覆盖其他stream，公网TLS不能关闭证书验证。

公共sync JSON同样持同机共享准入围栏直到响应完成；来源内容／权限排他动作等待排空。当前仍是同主机规范化StateDir，不宣称跨主机分布原子性或已完成端侧耐久资格。恢复后的新stream／epoch强制重新注册／取快照；旧总线消息不能在新epoch授予旧资格。

### 9.5、<span id="sync-self-state">schema2本人读进度、会话视图与字号偏好</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

这是当前候选的后端限定切片，已在独立双物理PG／真实HTTPS／JetStream域完成[8组定向验证](../../../../.项目相关报告/测试/后端/2026-11-16-S2双PG与真实同步/README.md)，不表示五端已接线、完整I通过或固定57服务已升级。该8组报告执行时云草稿尚未挂；当前基础文本云草稿闭环见[9.6](#cloud-text-drafts)，不追认历史输入已验证新功能；`after_receipt`继续false。

**协商只选择同步协议。** 注册可增加`schemaVersion:'2'`；context／changes／classifications以`?schemaVersion=2`选择该注册，snapshot body同样冻结`schemaVersion:'2'`。省略或`'1'`沿旧schema1；其注册响应和签名cursor不强塞新的schema字段，coverage及事件过滤保持原范围。S2与S1是同user／source／epoch下的不同stream；物理`scope/source/user/device/restoreEpoch/storeGeneration`绑定独立于schema，不能以升级schema绕过空库409，也不改变可信连接profile、聊天namespace或认证device。旧cursor不能补字段伪装新schema。

S2新增`preferences`（directory owner）、`conversation_view/read_state/read_observation`（sync owner）。本人状态与owner clock／Outbox同事务提交；sync自身publisher和consumer分开，origins／streams／events没有源捕获触发器，避免导入回灌。capture和hydration沿原envelope／双采集／final validate规则；快照read投影固定`countStatus:'not_computed'`，不把采集之后实时计算的未读数塞入原cut。

| 入口 | 原始请求／响应 |
| --- | --- |
| `GET /api/me/preferences` | `{scopeId,sourceContextId:'personal',userId,revisionEpoch,version,fontPreset,explicit}`；目前只同步`fontPreset:'small'|'standard'|'large'`，不宣称主题／语言或peer隐私开关已同步 |
| `PATCH /api/me/preferences` | `{requestId,revisionEpoch,expectedVersion,fontPreset}` → `{operationId,status:'applied',current,result:{revisionEpoch,version,fontPreset}}` |
| `POST /api/me/preferences-results` | 完整原PATCH body，只核已成原事实；未知404 `PREFERENCE_OPERATION_NOT_FOUND`，不会创建。`GET /api/me/preferences/operations/{requestId}?revisionEpoch=<原epoch>`另供原操作元数据查询，不代替原body摘要证明 |
| `GET /api/conversations/{id}/view` | 本人`{id,scopeId,sourceContextId,userId,conversationId,revisionEpoch,version,pinnedRank,mutedUntil,archived,hidden,manualUnread,manualUnreadGeneration,manualUnreadMarkedAt,manualUnreadFrom}`；没有记录时返回v0默认，不写库 |
| `PATCH /api/conversations/{id}/view` | `{requestId,revisionEpoch,expectedVersion,changes:{...}}`；支持`pinnedRank:null|0..999999`、`mutedUntil:null|UTC RFC3339`、`archived/hidden/manualUnread:boolean`。显式布尔null拒绝；省略字段保持原值 |
| `POST /api/conversations/{id}/view-results` | 完整原PATCH body → `{operationId,status:'applied',current,result:<原view>}`；未知404 `VIEW_OPERATION_NOT_FOUND`，不创建 |
| `GET /api/conversations/{id}/read` | 当前有云读取资格时返回本人read视图，含精确字符串`unreadCount/countSourceWatermark`及`countStatus:'exact_current_source'`；不是对方已读回执 |
| `PUT /api/conversations/{id}/read` | `{requestId,revisionEpoch,membershipGeneration,observedMessageIds:[0..200个不重复UUID]}` → `{operationId,status:'applied',current,result:{revisionEpoch,version,membershipGeneration,readPoint:{epoch,sequence},observedMessageIds,countStatus:'not_computed',continuityStatus,hasMoreEligible,hasUnorderedEligible}}` |
| `POST /api/conversations/{id}/read-results` | 完整原PUT body，仅查原成功事实；未知404 `READ_OPERATION_NOT_FOUND`，不校成新观察、不推进读点 |

所有epoch／version／generation／计数／creation tuple都保持规范十进制字符串，requestId稳定8～128字节。实例、本人和personal来源由当前认证取值，不接受body改user/source。偏好／view使用CAS；read按真实观察并集合并并在本地事务重试CAS，不接受客户端自报“服务端最大sequence就是已读”。实际创建tuple、当前membership／历史起点和每批message owner水位必须相符；未观察的eligible洞阻止prefix前移，legacy未知不造顺序，自发／已撤回／入群前不可读消息不冒充未读。已被证实连续prefix覆盖的普通观察会压缩，并发布最小removed指针。

`manualUnread`是独立用户意图：显式设置时必须带`changes.expectedManualUnreadGeneration`，重复标记也推进自身generation；旧代际清除409 `MANUAL_UNREAD_CHANGED`，普通read观察不会自动清它。可选`manualUnreadFromMessageId`只在主动标记未读时接受当前可读真实消息，不保存引用正文。view的hidden／archive不是消息删除或云授权变更；移动／Web端如何应用静音、排序与字号仍须各端接线验证。

写意图先耐久保存原body／nonce／epoch／成员代际，未知先用对应`*-results`原body查单。原ID异body409 `IDEMPOTENCY_CONFLICT`；旧成功事实仍回原result，`current=false`不得覆盖后来的当前值；未知404不推断成功、不自动换ID。未成旧epoch409 `RESTORE_EPOCH_CHANGED`，read未成旧成员代际409 `QUALIFICATION_CHANGED`；偏好／view CAS冲突为`PREFERENCE_VERSION_CONFLICT/VIEW_VERSION_CONFLICT`。read源连续变化、元数据缺损或超过本机稀疏观察界限明确503 `READ_SUMMARY_BUSY/READ_SUMMARY_INTEGRITY_FAILED/READ_CAPACITY_EXCEEDED`，不降为近似数；保留原意图及未确认显示状态。

离群后公共read接口仍拒云资格；S2可投影已合法保留的本人metadata，read视图`writable=false`，旧观察`currentlyApplicable=false`，不会授回正文／媒体或把旧成员读点继承为新成员已读。原epoch元数据保留显示值但当前effective版本从0重基线；真实备份恢复后的S2连续性尚未在本次Phase B重跑。完整peer已读公开开关、附件字节、端侧原子安装及qualified ACK继续明确排除；基础文本云草稿另按9.6交付，云附件上传队列不在该云草稿范围。

### 9.6、<span id="cloud-text-drafts">旧版文本云草稿与回复引用</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

当前只同步本人独立输入的UTF-8文本（≤16384字节）及同会话回复引用，附件待上传字节／本地队列仍留本端，不伪装为云端可迁移文件。当前来源只有认证派生的personal；不接受body自报user/source。`features.cloud_drafts`在当前实现配置自托管NATS后为true，不由管理员改写；配置标记不替代真实NATS就绪或端侧存储资格。实际验证见[云草稿报告](../../../../.项目相关报告/测试/后端/20261116-云草稿/README.md)。

- `GET /api/conversations/{id}/draft`返回`{id,scopeId,sourceContextId,userId,conversationId,revisionEpoch,version,contentState:'empty|owned|unavailable',ownedText:string|null,replyState:'none|available|unavailable',reply:null|{messageId,sourceVersion},draftAdmission,writable,pendingOperationId?,recovery?:{operationId,ownedText}}`。默认无记录为v0／empty，不写库。draft版本与会话view版本独立，所有epoch/version保持规范十进制字符串。
- 当前禁止 PUT 和 PUT 查单。旧版 PUT 的完整原 body 为`{requestId,revisionEpoch,expectedVersion,draftAdmission,ownedText,reply:null|{messageId,sourceVersion,replyAdmission}}`；`ownedText`必须显式字符串（允许空字符串），不能缺省或null。PUT是完整替换而非字段补丁；sourceVersion取Message.contentVersion，replyAdmission取当前精确GET消息的`Message.replyAdmission`（dr1），不得用forwardAdmission代替。回复只保存ID／版本／原资格及holder，不保存quote正文。
- `DELETE /api/conversations/{id}/draft`完整原body为`{requestId,revisionEpoch,expectedVersion,draftAdmission}`，显式清空本人草稿及旧未发布正文。`draftAdmission`（da1）来自精确GET草稿，绑定本人security／原成员与关系准入／恢复epoch，区别于消息回复dr1。requestId稳定8～128字节；旧proof不能补成最新proof重投旧意图。
- PUT／DELETE响应为`{operationId,status:'prepared|applied|retired',current,result:{revisionEpoch,version,contentState,replyState}}`。**HTTP200不单独表示保存成功，只有status=applied才是原草稿正提交；prepared仍在执行，retired禁止沿原意图发布。** 结果不携旧ownedText或quote，current=false不能回滚后来草稿。
- `POST /api/conversations/{id}/draft-results {method:'PUT|DELETE',body:<完整原body>}`仅查原事实。未知404 `DRAFT_OPERATION_NOT_FOUND`绝不创建，原ID异方法／异body／异会话409 `IDEMPOTENCY_CONFLICT`。未知先耐久保留原body／nonce并查单；允许同原ID／原body重试原PUT／DELETE收尾，不能自动改reply、proof、epoch或换ID。

新意图先在sync本地事务持久化加密intent／原摘要和版本槽，随后准备message owner的持久holder、保护无正文独立journal floor、promote原holder，再在同一sync事务核floor／pending／epoch并正提交owned ciphertext与原引用。没有本地PG事务跨owner RPC持锁。并发同草稿CAS只一方提交；409 `DRAFT_VERSION_CONFLICT`或`DRAFT_OPERATION_PENDING`要求先核当前／原操作，不能按客户端时间覆盖。

源编辑、global撤回、成员离开与账号安全失效先把相关holder持久标记revoking，并在sync回调确认后才cleared；来源消息／forward祖先的后代引用也纳入。原回调、selector摘要、prepared intent与denial floor均可续跑，worker只重试未完成责任，不靠TTL宣告清完。旧holder release不能抢掉revoking责任。外层public SH／来源动作EX覆盖至响应结束，内部同StateDir证明的RPC不嵌套加锁。

**独立文本与源引用分开。** 已正提交草稿的源失效只去reply资格／预览，ownedText保留且草稿版本推进；离群后仍可读本人已存文本并显式DELETE清理，writable=false禁止新PUT／回复授权，不恢复云历史。source暂时未知同样不扣住本人文本；replyState是当前投影，不由客户端永久锁存。若回复资格在新意图尚未正提交时失效，原操作可200返回retired；本人新输入保留在GET.recovery，用户可明确采纳独立文本、移除／重选引用后按最新GET/CAS创建新意图。recovery不会自动覆盖当前输入或自动发送。已进正式消息Outbox的原body一律不因草稿更新而改写、重绑proof或改ID补发。

独立journal只记录scope／本人／会话／对象／epoch／版本／owned-content HMAC／typed action与replyState／原operation，不含正文、密文正文、quote、AT／RT或临时许可。set／clear／reply_unavailable floor重放只阻旧发布：清空阻备份旧text复活；当前digest无相应备份正文时为unavailable，不回退另一个旧text；匹配的本人cipher仍可保留。恢复gate退休全部旧prepared／active reply授权和旧epoch正准备，新epoch有效版本从0重基线；旧未成body409 `RESTORE_EPOCH_CHANGED`，不能靠重入／新登录／改epoch修复旧授予。已成原操作只回原metadata，current=false不恢复旧正文。

草稿通过schema2的`kind:'draft'/owner:'sync'`指针进入Outbox／JetStream／快照／增量；S1不接收此kind。snapshot投影不带da1，变更前仍须精确GET草稿取新意图proof。实际客户端本地冲突保护、显示及端侧S2安装仍须各端验证，不据此签发收讫ACK；after_receipt仍false。

## 十、<span id="durable-content-receipts">存储批准与独立正文收讫</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

当前新增协议以`features.durable_receipt_protocol`声明，在配置JetStream的候选上可用；默认没有批准存储，原`sync/device`仍返回`transport_only/qualifiedAck:false`。启动参数`--receipt-policy-file`或`JOBS_IM_RECEIPT_POLICY_FILE`读取外置`{profiles:[{id,buildDigest,verificationDigest,storageContract:'native_sqlite_full_v1'}]}`；精确构建及存储测试报告SHA由部署者批准，不能把该记录当作远程硬盘证明或二进制运行身份认证。空策略继续拒绝资格升级，浏览器缓存不能自报合格。

| 入口 | 请求与结果 |
| --- | --- |
| `PUT /api/sync/storage` | `{requestId,storeGeneration,revisionEpoch,profileId,buildDigest,verificationDigest}`；只能声明已登记的当前物理库及精确批准项。返回`{result,current,storage,deletionEligible:false,afterReceiptEnabled:<当前批准物理库＋实际传输与删除事实就绪>}`，原请求异参409；换批准项产生新qualificationId，同项原身份不变 |
| `GET /api/sync/storage?schemaVersion=2` | 当前本人／device／epoch／物理库的`storage:{qualificationId,storeGeneration,restoreEpoch,profileId,buildDigest,verificationDigest,storageContract,qualified,objectQualified}`；未声明为false，不写新资格 |
| `POST /api/sync/receipt-challenges` | `{messageId,schemaVersion?}`；当前合格声明且仍能完整读取普通消息才返回原`bodyEnvelope/bodyDigest`、内容版本和时限一小时的原挑战。绑定实例／本人／device／物理库／epoch／qualification／内容与权限代际；引用转发另需完整source-holder合同，当前拒绝 |
| `POST /api/sync/receipts` | `{requestId,storeGeneration,revisionEpoch,qualificationId,kind:'message_content',challenge,bodyDigest}`；原生端必须先校验原字节，并在本地耐久事务提交正文与原回执意图。服务端验证原挑战、当前内容版本与权限、存储批准，并在SQL事务持久原请求摘要及结果 |
| `POST /api/sync/receipt-results` | 与上一行完全相同的原body，只查询已成原事实；未知404 `RECEIPT_OPERATION_NOT_FOUND`，异参409 `IDEMPOTENCY_CONFLICT`，绝不创建新回执或更换原proof |

结果的`storageQualifiedAtCommit:true`仅表示提交时部署批准项相符；`contentVersion/restoreEpoch/bodyDigest`是原内容事实，后续编辑不会改写。旧结果不确认新版或新设备，策略撤销不撤回已记录的历史事实。未提交旧epoch、换库／device、旧qualification、旧内容、权限ABA及过期挑战分别明确拒绝；调用方保留原意图，不自动补新proof或换nonce。

以上正文回执保持`objectComplete:false,targetRangeComplete:false,deletionEligible:false`，不能确认附件完整字节。原4组纯规则／3组真SQL证据见[正文检查点](../../../../.项目相关报告/测试/后端/20261116-收讫与草稿实现/README.md)；当前CLI正文receipt_outbox的67本地验证另见[端侧报告](../../../../.项目相关报告/测试/CLI/20261116-正文收讫/README.md)，不追认原后端轮次已测试该客户端。冻结目标、累计确认、编辑代际与保留worker已接入；单次receipt原结果中的false不冒充整范围完成。启用门槛与本轮证据见[当前收讫清理](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/收讫清理.md)。

### 10.1、<span id="durable-object-receipts">独立完整对象收讫</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

新增只读实现能力`features.durable_object_receipt_protocol`。部署批准的`storageContract:'native_sqlite_full_file_fsync_v1'`须以精确构建和验证报告覆盖原件文件fsync、父目录fsync及SQLite FULL事务；旧`native_sqlite_full_v1`没有对象资格。合同持久绑定qualification，修改批准合同不会自动升级旧声明，显式新声明旋转资格；原请求仍只回原结果。该批准不能替代实际客户端耐久证据。

| 入口 | 原请求与结果 |
| --- | --- |
| `POST /api/sync/object-receipt-challenges` | `{parentReceiptId,schemaVersion?}`，parentReceiptId为同本人／设备／物理库／epoch／qualification的**已提交正文回执requestId**。重新核当前内容版本与权限、原件绑定和实际文件SHA后返回`challenge:'ro1.…',parentReceiptId,messageId,conversationId,contentVersion,restoreEpoch,storeGeneration,qualificationId,bodyDigest,object:{objectId,sizeBytes,sha256,contentType},expiresAt,requiresDurableOriginalObject:true`；sizeBytes为规范十进制字符串，当前最多64 MiB |
| `POST /api/sync/object-receipts` | `{requestId,storeGeneration,revisionEpoch,qualificationId,kind:'object_received',parentReceiptId,challenge,objectId,sizeBytes,objectDigest}`。客户端必须完整下载原件并校字节数／SHA、文件及目录fsync后，以FULL本地事务保存对象描述及原receipt_outbox，再提交原body。URL、预览和旧rc1不能代替ro1；转发引用暂拒 |
| `POST /api/sync/object-receipt-results` | 同上一行完整原body，只查既成结果；未知404 `OBJECT_RECEIPT_OPERATION_NOT_FOUND`，异参409 `IDEMPOTENCY_CONFLICT`，不创建事实。已成结果在proof过期／批准撤销后仍按原版本返回；未知意图不能自动换nonce／proof重建 |

对象结果的`objectComplete:true`只指该设备、物理库及资格对该原件的历史确认，`targetRangeComplete/deletionEligible:false`。提交前再次检查原时限，等待本域行锁跨过截止不能确认。正文、对象字节与原证明不复制入服务端事件或回执结果；原件GET／HEAD完整响应持SH，源变更EX需等待流排空。源码及实际输入／通过／磁盘中断边界见[对象收讫检查点](../../../../.项目相关报告/测试/后端/20261116-完整对象收讫/README.md)，不外推真实端落盘、HTTPS或删除策略完成。

## 十一、<span id="personal-data-export">正式本人数据导出</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

当前后端已通过独立真实验证，`features.chat_export=true`为只读实现能力；与五条旧实验入口及`--experimental-exports`分别管理。只支持认证派生的当前本人／实例／personal来源，不接受请求自报其他owner或source。证据、原失败和精确输入见[正式导出报告](../../../../.项目相关报告/测试/后端/20261116-正式本人导出/README.md)，不外推五端入口、全I或243项验收。

| 入口 | 原意图与结果 |
| --- | --- |
| `POST /api/me/data-exports` | `{requestId,restoreEpoch}`；两项均字符串，nonce稳定8～128字节，epoch规范十进制；新建202，原完整body同nonce重试200，返回下述任务视图；每本人24小时最多3任务，失败也计入，不静默换ID |
| `POST /api/me/data-export-results` | 与创建完全相同的原body，仅查已成任务；未知404 `EXPORT_OPERATION_NOT_FOUND`，不新建。异body或跨实验purpose复用409 `IDEMPOTENCY_CONFLICT` |
| `GET /api/me/data-exports/{id}` | 当前本人任务视图；不是任务ID持有即授权，其他本人404。恢复后允许核对旧已成元数据，但不能重新获得交付 |
| `POST /api/me/data-exports/{id}/cancel` | `{requestId}`为独立稳定取消nonce，不能误用含restoreEpoch的创建body；状态先拒交付，writer／reader排空、完整prefix与sealed key清理完成后才返回清理完成 |
| `POST /api/me/data-exports/{id}/download-ticket` | `{}`→`{downloadToken,expiresAt,format:'zip'}`；须当前ready、当前身份／全部源仍获权且版本／期限相符；默认60秒，不晚于任务截止 |
| `GET /api/me/data-exports/{id}/download` | 当前认证＋`X-JobsIM-Download-Token`，Web另守原BFF family／CSRF合同；经受控gateway交付`application/zip`／`no-store`，不返回解密key |

任务视图为`{job,format:'zip',scope:'personal_current',capturedAt?,coverage:[],exclusions:[]}`。公开`job`为`{id,artifactId,restoreEpoch,buildGeneration,state,expiresAt,cleanupState,failureCode?}`，代际均十进制字符串、公开时间UTC RFC3339；`userId/deviceId/permissionGeneration`是服务端内部绑定，不在HTTP JSON返回，客户端不能要求这些隐藏字段。state为`requested/building/ready/cancelled/expired/failed`；原任务结果不证明当前仍可下载，必须重新查当前状态／票据。`cleanupState='source_handoff_pending'`表示还有最终持久交接，不能显示已清完。创建成功响应丢失时沿原完整body只读查单；404仍保留原意图，可显式同ID同body重试，绝不猜测新nonce。

固定capture覆盖当前本人公开账号字段、公开设备元数据、本人profile与静态头像、联系人／申请／拉黑等私有关系、当前获权会话及成员代际、公告纯引用、本人view／read及稀疏观察、已应用ownedText草稿与reply纯引用、来源字号偏好、本人举报理由／公开状态、当前普通消息和真实图片／动图／音频／视频／文件。举报只读reports公开reporter字段，不含管理员操作reason、他人report或聊天证据正文。容量超过明确20,000引用／owner、40,000总引用、单metadata对象512KiB、消息10,000条或制品1GiB时明确失败，不发布静默截断包。

ZIP内有`account-export.json`、`manifest.json`、`Data/<owner>/<kind>/<id>.json`、普通消息及安全UUID附件路径，原文件名只放metadata。普通forward明确占位，零来源正文、源附件URL或临时许可。密码／恢复码／ATRT／Cookie／E2EE秘密、客户端Outbox／原发送恢复库、pending草稿恢复text和所有fa1／dr1／da1／sendAdmission等临时授予不进入制品；普通包不承担迁移恢复会话或密钥。附件精确字节、MIME、长度与hash验证，不以别名或扩展名冒充。

每个源owner在读正文前持久prepared holder→独立typed journal→active；register／read／check均绑定原job／artifact／本人／epoch／build／源版本和期限。governance的本人report使用独立单调版本表及同事务触发器，不新增同步stream或把管理员私密理由装进源。正式源写的EX围栏先排空旧下载，源PG事务把相关holder设revoking并写cleanup账本，事务释放后跨owner清包／final journal ACK完成，才flush有界小JSON及Set-Cookie。失败503 `EXPORT_CLEANUP_PENDING`必须保留原请求；已成原nonce重试也继续旧账本，不因没有新trigger漏过收尾。同服务RPC只继承实际仍存活、method/path/规范StateDir绑定的私有锁scope；外部伪造header不免service认证或文件锁，过期scope拒调用。

制品默认24小时，封装key仅以实例key密封留服务端至合法清理；下载在源SH／artifact SH内先完整验证密文长度／SHA、每块AEAD和final、无尾随字节，再从原不可变文件第二遍解密经TLS交付，零明文落盘暂存。损坏／截断409 `EXPORT_INTEGRITY_FAILED`发生在任何ZIP正文之前；错票／到期票403 `EXPORT_DOWNLOAD_AUTH_REQUIRED`。开始后的取消／到期／网络断开只留下客户端不完整ZIP，不往流中追加JSON。源版本变化／global／撤权、任务取消／到期都会拒交付并清理；unknown holder拒绝下载，worker仅恢复持久未决责任，不靠TTL宣布清完。普通RT轮换不改变已捕获公开设备版本，不误撤包。

恢复只重建拒旧事实，全部旧epoch任务取消、sealed key／ticket清空、完整prefix与metadata／media holder退休；旧create body仍可查metadata，旧未成epoch409 `RESTORE_EPOCH_CHANGED`。已交付到用户控制的外部ZIP不由服务端声称远程抹除。收讫+n及cloud_only任务已接入相同源撤交付和期限收紧边界；原生批准、实际传输与独立事实未就绪时after_receipt仍false，不能借独立24小时包延寿。

## <span id="jobs-toc-heading-31" data-jobs-toc="v2">十一、普通个人端侧迁移</span><!-- jobs-toc:heading-end -->

> 旧协议留档。当前 `migration-capabilities.enabled=false`。配对和创建端点拒绝新请求，旧包不包含新设备解密密钥。

独立同实例／同账号／personal迁移采用配对、加密capsule、另一次已认证HTTPS重新认证取钥和目标整批联网validate；不会新建服务器消息或迁移凭据／Outbox／qualified ACK。源撤权、原版本变化、global、截止与恢复均退旧交付，失败保源。完整请求、公开manifest原字节信封及AES-GCM格式见[普通迁移合同](./普通迁移/README.md)，当前源码与实际验证边界见[实现报告](../../../../.项目相关报告/实现进度/20261116-剩余能力闭环/普通端侧迁移.md)。

## <span id="jobs-toc-heading-32" data-jobs-toc="v2">十二、本人资料二维码与群成员确认</span><!-- jobs-toc:heading-end -->

| 入口 | 当前授权和结果 |
| --- | --- |
| `GET/PUT /api/me/profile-discovery` | 当前本人用户名访问偏好，关闭后仍有确切匹配，新的用户名路径依服务端拒绝。普通资料和联系人继续按各自授权读取。 |
| `POST /api/me/profile-code` 及同路径 `/resolve` | 当前账号签发 `contact` 或 `file` 专用码，有效 5 分钟。解析和使用验证实例、身份、有效期及用途。联系码沿好友申请，文件码沿媒体收发。 |
| `GET/POST /api/media/profile-files`、`GET/PUT /api/media/profile-files/{id}` | 本人收件箱、凭文件用途码提交本人媒体、接收决定及许可下载。发件人和接收人绑定，有效 24 小时。接受前无法读取文件，重复提交同对象不会重复交付。 |
| `GET/PUT /api/conversations/invitation-confirmation` | 获取或保存当前账户的 `enabled` 布尔值。缺记录为 false，开关在群创建和添加成员时共同生效。 |
| `GET /api/conversations/member-invitations` | 目标本人查当前有效邀请，链接由当前会话服务生成。 |
| `GET /api/conversations/{id}/member-invitations` | 当前群成员可查询必要的待确认摘要，无接收人链接。 |
| `POST /api/conversations/member-invitations/accept` | 以 `{inviteId}` 明确接受，校验目标、群角色、好友与恢复代际、有效期和容量，加入及接受结果同事务。 |

## 十三、<span id="verified-contact-bindings">本人联系方式绑定</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

已验证联系方式继续按原接口与主绑定槽兼容。沿用本人个人会话鉴权，浏览器写请求执行原同源与 CSRF 校验。他人资料继续返回 `hidden`。当前基础版档案填写使用[本人填写的邮箱和电话](#profile-contact-details)。

| 入口 | 合同 |
| --- | --- |
| `GET /api/me/contact-bindings` | 返回 `{email:[],phone:[],delivery:{email:Bool,phone:Bool}}`。每项含 `id,kind,value,verifiedAt,isPrimary`，主项在前，时间为 RFC 3339。通道关闭或未配置时对应 `false`，已验证记录仍可读。模拟短信不计入真实投递能力。 |
| `POST /api/me/contact-bindings/challenges` | 传 `{kind:"email"｜"phone",value}`。邮箱使用完整地址，手机号使用含国家码的国际格式。实例的投递服务确认接收后返回 201 和 `{challengeId,expiresAt}`。短信开关开启且未配置供应商时返回 `simulated:true`，不投递。客户端响应无验证码，邮箱未配置或实际投递失败返回 503 `CONTACT_BINDING_DELIVERY_UNAVAILABLE`。无效输入返回 400 `INVALID_CONTACT_BINDING`。 |
| `POST /api/me/contact-bindings/verify` | 传 `{challengeId,code}`，六位码保留前导零。验证当前账号、登录会话家族、恢复代际以及原请求中已固定的类型和目标。有效期最多 10 分钟，以返回的到期时间为准。单挑战最多试错 5 次。未知挑战、跨账号或家族、错误、过期及超次均返回 400 `CONTACT_BINDING_CODE_INVALID`。成功返回列表，直投渠道的同次成功原码在短有效期内重试幂等，JobsEmailVerification 结果只领取一次，回包丢失时重新读取绑定列表。 |

仅 `simulated:true` 的短信挑战允许任意含非空白字符的测试输入，最多 128 字符。成功响应也有 `simulated:true`，只保存本人未验证的联系方式，不生成可找回凭据，不进入真实验证码验证流程。接入供应商后新挑战须按六位真实码验证。

同账号重复的规范化目标在验证后保持同一条，已被其他账号占用的目标仅在验证邮箱或手机号控制权后返回通用 409 `CONTACT_BINDING_UNAVAILABLE`。发码对本人及目标分别限流，验证按本人再限流。每类型第一项占原兼容主槽，之后的项在本人列表附加。主槽仍仅作档案兼容投影。

服务进程从 `JOBS_IM_CONTACT_BINDING_DELIVERY_FILE` 读取[验证服务配置](../../../../部署/README.md#contact-verification)。配置 `jev` 后，普通邮箱通过 JobsEmailVerification v1 申请、核验并领取结果。直投通道单独使用 `email`、`phone` 配置。每通道包含 `endpoint`、`token`，可选 `caPEM`。文件由实例服务账户独占。提供方使用 HTTPS POST 接收 `{kind,destination,challengeId,code,expiresAt,purpose:"profile_contact_binding"}`，并用 `Authorization: Bearer <token>` 鉴权；`Idempotency-Key` 为 `challengeId`。注册和找回时直投的 `purpose` 分别为 `jobsim_register`、`jobsim_recover`。提供方接受实际投递后返回 2xx，并避免记录验证码。受信 CA、域名及有效期检查由 TLS 校验，重定向直接失败。邮件或短信渠道的发送与生产凭据由部署方配置。

## 十四、<span id="profile-contact-details">本人填写的邮箱和电话</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

两个入口使用当前已登录的本人账户和个人来源。Web 同源与 CSRF、移动端会话、注销及恢复代际沿已有鉴权。接口不接收目标用户，其他设备用同一账号登录后可以读取最新保存结果。

| 入口 | 合同 |
| --- | --- |
| `GET /api/me/profile-contact-details` | 返回 `{emails:[String],phones:[String]}`。无值返回空数组，每组按添加顺序。 |
| `PUT /api/me/profile-contact-details` | 使用 `{kind:"email"｜"phone",value:String,operation:"add"｜"remove"｜"replace",previousValue?:String}` 原子修改一项并返回当前两组数组。同值的重复添加或移除幂等。每类上限 20 条。无效输入返回 400 `INVALID_PROFILE_CONTACT_DETAIL`，新条目超容量返回 409 `PROFILE_CONTACT_DETAILS_LIMIT`。 |

邮箱在去除两侧空白后最多 254 字节，同一账户按忽略大小写去重。电话可包含国家／区域区号，保存输入形式，校验时允许开头加号、3 至 15 个数字及空格、连字号、圆括号、小数点，总长最多 40 字节。电话去重忽略分隔符，保留有无国际区号前缀的含义。本人填写的数据私有保存。仅填写内容不能证明身份。删除同时撤销该值的验证及找回资格。修改用 `previousValue` 指定旧值。规范化后相同的地址保留验证状态。换值时在同一事务中撤销旧绑定和找回凭证、保存新值。新地址须重新验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
