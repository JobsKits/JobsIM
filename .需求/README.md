# JobsIM

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、产品全貌与实施标段](#product-editions)
- [二、文档入口与阅读顺序](#document-entry)
- [三、实施顺序、工程约束与验收](#delivery-stages)
- [四、目录与资源约定](#repository-layout)
- [五、当前合同检查与实际验收门禁](#independent-audit)
  - [5.1、检查范围与状态](#audit-scope)
  - [5.2、分域合同检查](#audit-scores)
  - [5.3、稳定合同检查项与落实位置](#audit-findings)
  - [5.4、主链自洽性与真实交付门禁](#audit-closed-rules)
  - [5.5、已有文档检查证据与适用边界](#audit-regression)
  - [5.6、数据库与安全合同检查（AUD18）](#audit-20261018)
  - [5.7、并发、截止与恢复反例检查（REG18）](#regression-audit-20261018)
  - [5.8、当前用户旅程与部署回归检查](#current-journey-regression)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：181（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**JobsIM：围绕消息通信，打造免费、完整源码公开、可快速自托管的通用 IM。** IM 即即时通信，核心是把消息可靠地发出去、收下来，并让同一账号的多个终端保持一致；核心代码稳定后再建设面向其他产品的 SDK 与宿主接入能力。

## 一、<span id="product-editions">产品全貌与实施标段</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**基础版测试收尾，标准版已从基础版分支启动，进阶版暂未启动。243 个主验收项仍全部未验收。** 本目录保留编码前全部需求、配套架构、数据库设计、通信图解和验收台账，只维护一套现行需求。工程与实测证据分别见[代码](../项目代码/README.md)、[测试](../.测试/README.md)和[实现进度](../.项目相关报告/实现进度/README.md)；[部署交付](./IM需求明细表.md/IM需求明细表.md#guided-installation)明确以李林哲工程现行六系统目录、双击部署／反部署及完整交互为基准；当前原生路线、模式、原点回退、受保护journal及逐系统证据与[部署架构](./IM后端架构表.md/IM后端架构表.md#guided-deployment)和T-44～46／ARCH-33同源核对。工程交付包含项目根`.codegraph`机器索引、可交互终端可见二维码，以及Xcode与磁盘一致的蓝色同步文件夹和有效真机签名；目录显示、源码索引、编译与设备安装分别验收。以下完整能力仍是实施目标，SDK 留到核心代码稳定后，不以文档检查或编译成功代替业务验收。

- **看产品** · [三期交互体验](./IM需求明细表.md/IM需求明细表.md#website-demo) · [官网产品线](./IM需求明细表.md/IM需求明细表.md#website-products) · [后台注册明细](./IM需求明细表.md/IM需求明细表.md#admin-registrations) · [当前功能与标段](#product-editions) · [完整需求](./IM需求明细表.md/IM需求明细表.md#前言) · [竞品优势吸收](./IM需求明细表.md/IM需求明细表.md#competitive-requirements)
- **看单机同步和视频通话** · [同步热路径、离线一致性、WSS 与基础版 WebRTC](./IM需求明细表.md/IM需求明细表.md#single-node-sync-webrtc)
- **看常见问题** · [消息防丢、弱网去重与协议选型](./FAQ.md/FAQ.md)
- **看设计参考** · [产品背景](../.agents/context/PRODUCT.md) · [界面设计](../.agents/context/DESIGN.md)
- **看文档** · [按角色选择阅读入口](#document-entry) · [目录与资源](#repository-layout) · [通信方式图解](./IM通信方式图解.md/IM通信方式图解.md)
- **看进度** · [分阶段实施与验收](#delivery-stages) · [逐项验收台账](./IM功能验收表.md/IM功能验收表.md)
- **看合同** · [检查范围](#audit-scope) · [稳定检查项](#audit-findings) · [主链门禁](#audit-closed-rules) · [用户旅程回归](#current-journey-regression) · [数据库约束](#audit-20261018) · [异常反例](#regression-audit-20261018) · [已有检查证据与边界](#audit-regression)
- **看消息弱网合同** · [产品规则](./IM需求明细表.md/IM需求明细表.md#weak-network-message-contract) · [网络与业务边界](./IM通信方式图解.md/IM通信方式图解.md#weak-network-message-flow) · [客户端行为](./IM前端架构表.md/IM前端架构表.md#weak-network-client-contract) · [服务端交付](./IM后端架构表.md/IM后端架构表.md#weak-network-delivery-architecture) · [事务与恢复](./JobsIM数据库设计.md/JobsIM数据库设计.md#weak-network-storage-contract) · [故障注入](./IM功能验收表.md/IM功能验收表.md#weak-network-cases)

- **看移动端** · [iOS 消息摘要、搜索与档案](./IM需求明细表.md/IM需求明细表.md#ios-previews-search-profile-20261127) · [移动端视觉细化](./IM需求明细表.md/IM需求明细表.md#mobile-visual-refinement-20261127) · [iOS 搜索入口、聊天反馈与设置](./IM需求明细表.md/IM需求明细表.md#ios-search-composer-settings-20261128) · [iOS 登录设置、诊断与个人二维码](./IM需求明细表.md/IM需求明细表.md#ios-auth-settings-qr-20261128) · [iOS 相册扫码和好友申请附件](./IM需求明细表.md/IM需求明细表.md#ios-qr-contact-request-20261128)
- **看本轮移动端变更** · [服务器连接与认证分组](./IM需求明细表.md/IM需求明细表.md#mobile-auth-section-states-20261128) · [登录资料、撤回与个人名片](./IM需求明细表.md/IM需求明细表.md#ios-initial-profile-recall-contact-card-20261128) · [个人中心与联系人字母索引](./IM需求明细表.md/IM需求明细表.md#ios-me-tab-and-contact-index-20261128) · [iOS 双文件导入与认证反馈](./IM需求明细表.md/IM需求明细表.md#ios-auth-import-history-feedback-20261128) · [iOS 导入诊断、头像与会话编辑](./IM需求明细表.md/IM需求明细表.md#ios-import-crash-avatar-message-edit-20261128) · [头像下拉轮播与认证门跨端复用](./IM需求明细表.md/IM需求明细表.md#avatar-auth-reusable-demos-20261128)

- **看移动端个人中心、好友与聊天交互** · [头像、扫码、地址、表情、录音和消息状态](./IM需求明细表.md/IM需求明细表.md#mobile-profile-chat-polish-20261129)

- **看调试数据库归零** · [六系统入口与备份及续跑边界](./IM需求明细表.md/IM需求明细表.md#deployment-database-reset)
- **看工程持续集成** · [前后端工作流要求](./IM需求明细表.md/IM需求明细表.md#jobsim-ci)
- **看头像和聊天分享** · [JobsIM iOS](./IM需求明细表.md/IM需求明细表.md#ios-avatar-chat-sharing-20261128) · [头像轮播与联系人索引组件](./IM需求明细表.md/IM需求明细表.md#avatar-contact-index-component-parity-20261128)

一套中性的后端，面向 [**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/)、[**鸿蒙**](https://developer.huawei.com/consumer/cn/)、[**Web**](https://developer.mozilla.org/zh-CN/docs/Web)、CLI（终端／命令行）和 [MacOS、WindowsOS 原生桌面客户端](./IM需求明细表.md/IM需求明细表.md#native-desktop)。原五端保留各自的验收基线，两款桌面客户端分别记录实现和实测范围。用户端负责聊天操作，管理后台负责配置与治理，后台服务负责可靠传递和数据保护。

**I 基础版 → II 标准版 → III 进阶版，按依赖和可验收成果累进推进同一产品。** 每次核验以最新确认的[现行范围](./IM需求明细表.md/IM需求明细表.md#edition-profiles)为准，前置的能力在后续标段只保留继承引用。界面调整同时核对数据、接口和验收；外部渠道与独立资源的条件见[依赖准入](./IM需求明细表.md/IM需求明细表.md#dependency-lots)。

- **I 基础自托管｜尽快搭建可用的日常聊天**
  - **用户端** · 用户名／密码、恢复码与设备会话 · 资料／静态、GIF、静音视频头像和历史、手工好友和名片 · 自愿在私聊标题显示市县 · 单聊／群聊 · 文本、图片／动图、音频／视频消息与文件 · 编辑、回复、反应、转发、搜索、@、置顶与收藏 · 会话、草稿、未读、历史、失败重试、离线与多端同步 · 前台／本地通知、十语主题、三档字体与无障碍
  - **管理后台** · 权限、功能开关与审计 · 封禁／解封 · 账户墓碑／恢复 · 举报与本人导出
  - **后台服务与部署** · 可靠消息与权限校验 · 本地受控媒体存储 · 保留与删除策略 · 默认单机快速自托管、基本备份和受控恢复 · 成对部署／反部署、状态与排障

- **II 扩展集成｜外部能力与协作按条件接入**
  - **[首批开发](./IM需求明细表.md/IM需求明细表.md#standard-first)** · Web 通话切换设备与弱网提示、免费会员策略与扩展分页。各端按实际证据验收。[独立部署监控与限时管理授权](./IM需求明细表.md/IM需求明细表.md#standard-deployment-monitor)仍在规划。
  - **用户端** · 邮件真实投递／邮箱验证与恢复 · 第三方登录 · 厂商远程推送 · 多人实时通话扩展 · 屏幕共享 · 一对一远程控制 · 地图卡片、限时实时位置和附近发现 · 确认后同步通讯录 · 频道、话题、投票 · 机器人及定时／计划任务
  - **管理后台** · 渠道配置、机器人授权与任务管理 · 免费会员等级及继承能力勾选
  - **后台服务** · 投递／推送适配、多人通话的媒体资源、独立地图和附近发现服务、机器人开放接口和任务调度；各自记录账号、权限、凭据、费用、失败回退与真实验收
  - **II-06 宿主接入与产品化** · 学术服务平台是首个接入场景，先实现 JobsIM Web／移动端聊天组件，再接宿主。独立中间件桥接身份、会话和业务资源。公开 SDK 另按产品化计划评审。 [接入需求](./IM需求明细表.md/IM需求明细表.md#host-chat-embedding) · [专项验收](./IM功能验收表.md/IM功能验收表.md#host-chat-acceptance)
  - **II-07 屏幕共享与远程控制（规划）** · [独立组件](./IM需求明细表.md/IM需求明细表.md#standard-remote-desktop)与 JobsIMKits、JobsMobileDB 并列。标准版共享可单独使用，控制明确授权后启用。进阶版继承，另验会议和加密专项。当前只梳理[需求](../.TODO/02-远程控制/README.md)、[总体架构](../.TODO/02-远程控制/00-总体架构设计/README.md)和[验收计划](../.TODO/02-远程控制/01-验证与验收/README.md)。

- **III 高级专项｜私密性、强保护与独立业务**
  - **用户端** · 对话端到端加密、阅后即焚、独立加密模块与协议切换 · 备用服务地址自动切换 · 按需启用组织、客服、复杂社区、专项会议、券／积分、财务、钱包及 AI
  - **管理后台** · 场景与保护档配置 · 资金能力开关 · 独立财务权限、账单查询与对账
  - **后台服务** · 密钥与协议生命周期 · III-02 强保护灾备、自动 HA 与可信入口组 · 资金／账单、普通支付和数字货币钱包收付款分别立项和验收

媒体文件消息与群聊、[消息置顶／@／收藏](./IM需求明细表.md/IM需求明细表.md#edition-profiles)属于基础；实时通话、厂商远程推送等需要的外部渠道或独立资源另行接入，未配置时不阻塞普通聊天，也不伪造验证码或投递成功。高级模块按场景分别启用，后台勾选仍须满足权限、依赖和客户端支持条件。[备用地址组](./IM需求明细表.md/IM需求明细表.md#advanced-endpoint-group)与强保护属于专项，单机起步不宣称跨站 RPO=0。

**基础聊天完全不接入支付，不开户、不扣款、不连接钱包或要求支付凭据。** [普通支付与数字货币钱包收付款](./IM需求明细表.md/IM需求明细表.md#payments-wallet-scope)均属后续 III 专项；普通支付通过实际持牌渠道 SDK／API，内部余额转账依[账单合同](./IM需求明细表.md/IM需求明细表.md#transfer-billing)，钱包签名、广播、链上确认及对账另有状态与恢复边界。免费会员等级用于能力分配；收费订阅、数字购买和广告当前不启用。

会话安全模式仍决定可用组合：E2EE 会话禁用普通投票和云位置分享，切换前完成停止／排空，旧普通内容保留原标签，详见[组合边界](./IM需求明细表.md/IM需求明细表.md#crypto-providers)。

当前交付主线为**中心化 IM**：由同一后台体系管理通信，可以使用多台服务器。去中心化、联邦和附近蓝牙／Wi-Fi 为候选扩展，需另行明确身份、权限、同步和支持终端；多个服务地址仍可属于同一个中心。通俗说明及架构图见[通信方式图解](./IM通信方式图解.md/IM通信方式图解.md#im-categories)。

## 二、<span id="document-entry">文档入口与阅读顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 文档 | 主要读者 | 负责说明 |
| --- | --- | --- |
| [IM需求明细表](./IM需求明细表.md/IM需求明细表.md) | 产品、新人、所有参与者 | 唯一现行需求、实施标段、用户行为、竞品吸收、依赖、权限与异常规则 |
| [常见问题](./FAQ.md/FAQ.md) | 使用者与接入开发者 | 消息防丢、弱网重试、通信协议与 SIP 选型 |
| [IM通信方式图解](./IM通信方式图解.md/IM通信方式图解.md) | 希望先看图理解的人 | 中心化／去中心化、消息流向、OpenIM 同步参考、附近通信与责任边界 |
| [IM前端架构表](./IM前端架构表.md/IM前端架构表.md) | 客户端开发与测试 | 原五端与两个原生桌面工程、平台路线、本地存储、同步、构建与产物 |
| [IM后端架构表](./IM后端架构表.md/IM后端架构表.md) | 后端开发与运维 | 微服务、接口、数据所有权、硬件、依赖、部署与备灾 |
| [JobsIM数据库设计](./JobsIM数据库设计.md/JobsIM数据库设计.md) | 前后端开发、DBA与测试 | 完整字段字典、关系约束、精确类型、索引、生命周期与迁移门禁 |
| [IM功能验收表](./IM功能验收表.md/IM功能验收表.md) | 开发、测试与验收人员 | 逐项状态、适用标段与保护档、通过证据及回归范围 |

非技术读者先看需求文档前言中的功能导航，再看通信图解。开发人员按职责进入前后端架构，并对照同一需求编号和验收项工作。

首次使用自托管实例按[连接与 TLS 信任合同](./IM需求明细表.md/IM需求明细表.md#instance-connection-contract)取得公开连接描述、核对实例、建立可信连接，再进入[本地账号](./IM需求明细表.md/IM需求明细表.md#local-account-contract)、[联系人](./IM需求明细表.md/IM需求明细表.md#contact-relationship-contract)和[群生命周期](./IM需求明细表.md/IM需求明细表.md#group-lifecycle-contract)。[首连顺序图](./IM通信方式图解.md/IM通信方式图解.md#first-instance-connection)解释普通固定入口与后续多入口专项的区别。

iOS交互以[原生界面合同](./IM需求明细表.md/IM需求明细表.md#ios-native-ui-contract)为准：联系人／消息／当前账户三Tab，认证图片或视频背景和毛玻璃卡片、18pt实色侧轨、添加账号时提供[返回应用](./IM需求明细表.md/IM需求明细表.md#mobile-account-removal-and-return)、18～20pt视觉且44pt触控的双眼睛／记住图标；卡片不接上下拖动，保键盘程序避让，勾选且真实登录后才记住密码；右上齿轮推独立连接设置并容纳重新验证身份；卡片去技术恢复与帮助展开，OTP由服务端策略／明确挑战决定，认证／改密／注销的原证明可用时内部核对，证明缺失时经设置中的重新验证自然提示补充；保留原绑定／nonce，404不自动新建。产品只提供真实实例认证，弱网时沿用原账号缓存与待发。

[iOS 聊天时间线与返回体验](./IM需求明细表.md/IM需求明细表.md#ios-chat-timeline-20261127)记录日期、获权阅读、语音波形、持久化历史恢复和返回标题，归基础版。

[iOS 离线、资料与设置](./IM需求明细表.md/IM需求明细表.md#ios-offline-profile-settings-20261127)和[iOS 联系人、头像与 Tab](./IM需求明细表.md/IM需求明细表.md#ios-contacts-avatar-tabs-20261127)均归基础版。账号恢复、资料字段与发现、群邀请按照当前身份授权，界面与本机历史边界同步校验。

`IM需求明细表.xlsx` 保留为原始输入资料；当前产品规则以需求文档及其配套合同为准。README 是总入口，详细定义在专题文档中维护。

[iOS 消息角标、档案和头像](./IM需求明细表.md/IM需求明细表.md#ios-profile-contact-avatar-20261127)与[iOS 聊天输入栏和底部面板](./IM需求明细表.md/IM需求明细表.md#ios-chat-composer-panels-20261127)均为基础版现行交互。

[iOS 档案、消息列表与聊天菜单修正](./IM需求明细表.md/IM需求明细表.md#ios-profile-messages-polish-20261127)与[iOS 语音倍速、波形拖拽和录音 Demo](./IM需求明细表.md/IM需求明细表.md#ios-voice-seek-demos-20261127)延续基础版合同。本人档案可填写多个联系方式，登录和找回走原有验证流程。

[iOS 档案、导航图标与隐藏会话](./IM需求明细表.md/IM需求明细表.md#ios-profile-tabs-hidden-20261127)补足本人档案的扫码、地址与联系方式编辑，统一联系人、消息的顶部和底部图标，并明确会话隐藏与恢复入口。

## 三、<span id="delivery-stages">实施顺序、工程约束与验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 实施顺序 | 工作重点 | 完成条件 |
| --- | --- | --- |
| 持续：现行需求维护 | 吸收竞品优势，保持功能、依赖、页面状态、数据、标段和验收一致 | 本目录维护唯一现行需求；代码已进入 I 实施，SDK 后置，不另建版本对照 |
| I 基础自托管 | 本地身份、消息同步、五端媒体、日常交互治理、快速搭建与基础验收 | 先 CLI／Web 真服务闭环，再接一个原生端、媒体群聊和其余端；限定平台可先试用，最终仍须五端适用项通过。外部账号、支付和 SDK 不作为本阶段前提 |
| II 扩展集成 | 外部身份／推送、多人通话扩展、[屏幕共享与远程控制](./IM需求明细表.md/IM需求明细表.md#standard-remote-desktop)、地图卡片／实时点／附近发现、协作自动化、会员和逐项集成验收 | 依真实渠道与独立资源就绪情况逐项实施；未配置项明确关闭，失败不阻塞无关基础聊天；代码稳定后才安排 II-06 SDK／桥接产品化 |
| III 高级专项 | 私密通信、III-02 强保护与连接韧性、组织、营销财务、钱包及 AI | 每项按实际支持端、外部条件和保护档取得专项证据，并完成基础回归；普通支付和钱包收付款均须另验，未通过不声明可用 |

CLI 可以先打通最小消息链路，**单端试用不代表五端基础全部交付**。CLI 用结构化数据和文件路径完成适用能力，不模拟图形界面。工程分工见[实施标段](./IM需求明细表.md/IM需求明细表.md#construction-lots)，发布条件见[验收门禁](./IM功能验收表.md/IM功能验收表.md#phase-gates)。

另起新工程，从零实现 IM 业务；旧项目仅提取有价值的工程经验。iOS 使用 <u>[**Swift**](https://www.swift.org/)</u>，承接本人模板的 `JobsByPods`、依赖解耦、安装／构建挂载和 DSL 点语法＋链式语法，具体见[前端工程合同](./IM前端架构表.md/IM前端架构表.md#ios-template)。技术选择服从稳定、受支持与可维护，AI 是主要实现工具，工程决策和验证由 [**Codex**](https://openai.com/codex) 承担。

[一键部署与反部署](./IM需求明细表.md/IM需求明细表.md#guided-installation)从基础标段交付，学习陈泉羽／李林哲项目的少输入启动、依赖体检、生命周期、扫码入口、原点保护和备份恢复。默认基本自托管，只处理本实例并保留数据；选择清理时先备份验证或明确确认清零。III-02 的跨故障域 A／D／B／C／E／F、自动 HA 与实测 RPO/RTO 另按强保护合同准入。本机体验与正式生产有不同资源和运行成本，第一阶段工程与部署入口已开始落盘，具体完成范围及真实验证证据见[实现进度](../.项目相关报告/实现进度/README.md)，不据此宣称全量基础验收通过。

基础交付包含正式客户端的固定单入口连接设置。部署终端提供不含秘密的 URL／连接描述，用户核对 `deploymentId`、协议与证书／CA 指纹后再登录；公网使用公有信任 HTTPS，无域名局域网按受控本地 CA、正确 SAN 和平台信任流程接入。原生／CLI 的新增信任限于该实例；Web 未建立目标系统／浏览器信任时明确阻断，不能绕过证书警告或关闭 TLS 校验。连接描述不携带账号、恢复码或令牌，部署记录须能引导清理本实例归属的配置与信任，详见[首次连接](./IM需求明细表.md/IM需求明细表.md#instance-connection-contract)。

验收台账当前共 **243 个主项，均为未验收**，资金模块另有挂在既有编号下的专项子场景。文档检查、代码生成、编译成功和真实业务验收分别记录；选定技术方案不代表功能已经通过。

## 四、<span id="repository-layout">目录与资源约定</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

原始[icon.png](../icon.png)保留于工程根目录，需求原有图解和xlsx继续留存；原22个PNG／SVG／xlsx文件已逐一与原Git对象核对，字节内容未改变。

```text
JobsIM/.需求/
├── README.md                         # 原仓库内容／需求总入口
├── FAQ.md/
│   └── FAQ.md                        # 消息可靠性与协议选型
├── IM需求明细表.md/
│   ├── IM需求明细表.md
│   ├── IM需求明细表.xlsx              # 原始输入资料
│   └── 图解资源/
├── IM前端架构表.md/
│   └── IM前端架构表.md
├── IM后端架构表.md/
│   └── IM后端架构表.md
├── JobsIM数据库设计.md/
│   └── JobsIM数据库设计.md
├── IM功能验收表.md/
│   └── IM功能验收表.md
└── IM通信方式图解.md/
    ├── IM通信方式图解.md
    └── 图解资源/通信方式/             # PNG 与可编辑 SVG
```

专题文档使用与文件全名一致的目录包装，图片随所属文档管理；文档内使用相对链接与稳定章节锚点。本目录 `README.md` 承担需求首页入口，仓库根 `README.md` 导航到需求、代码、测试与部署。架构图保留可编辑源，文字、图示、字段和验收条件须同步维护。

## 五、<span id="independent-audit">当前合同检查与实际验收门禁</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### 5.1、<span id="audit-scope">检查范围与状态</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

检查对象为现行需求、前后端架构、JobsIM 数据库设计、通信图解、验收台账及本地引用，沿“需求 → 设计／数据 → 验收”核对。AUD、AUD18、REG18 保留为稳定合同检查编号，便于定位已知异常及其验收入口；不以文档评分代表产品质量、安全认证或已实现。

原始 `IM需求明细表.xlsx` 保留为输入资料，当前不修改；产品规则直接维护在同一份现行需求，字段和关系约束只在独立数据库文档维护。依赖版本、平台能力及具体技术选择仍须在实施时核对来源和实际支持条件。

当前没有业务代码、五端构建或真实灾备演练证据。**243 个主验收项仍全部未验收**；文档内保留的既有静态检查和隔离语义探针见[证据边界](#audit-regression)，不能当作此次已执行的检查或真实业务通过。工程决策与实际验证继续由 Codex 承担，用户负责产品目标与体验反馈。

### 5.2、<span id="audit-scores">分域合同检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 各分域按当前合同和实际适用标段检查；设计文字完整只代表有可执行依据，实际通过仍须实现和取证。

| 分域 | 当前检查内容 | 实际通过条件 |
| --- | --- | --- |
| 产品需求 | I／II／III 范围、基础静态／GIF／静音视频头像与历史、私聊市县标签、外部依赖后置、E2EE 投票／位置组合及有效阅读入口 | 功能、异常、依赖和验收可追踪；仅已验证能力可启用 |
| 后端与数据 | 权威 owner、字段／关系、换票、持有者清理交接、位置生命周期 | 实际 API、迁移、事务、并发和恢复按合同验证 |
| 前端架构 | 五端安全凭据、Web 同源与会话生命周期、模板及本地存储 | 原生构建、设备行为、离线／重连及退出分别取证 |
| 功能验收 | 保留 243 主项及资金、合同、数据库子场景的稳定编号 | 按标段与保护档执行；未配置或未执行保持未验收 |
| 通信图解 | 按控制权分类，蓝牙／Wi-Fi 共同通道用中性色；图源、图片及正文可解释一致 | 当前图例／阶段说明可读；通信实现与安全责任另行实测 |

P1 表示影响权限隔离、凭据安全或账务完整性的合同风险，P2 表示对应标段实施前须落实的业务／存储要求，P3 表示表达或引用一致性检查。优先级不表示运行中的软件已有实测漏洞。

### 5.3、<span id="audit-findings">稳定合同检查项与落实位置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 编号 | 检查风险 | 当前合同与阅读入口 | 实际验收 |
| --- | --- | --- | --- |
| AUD-01 | P2：E2EE 与普通投票的组合 | E2EE拒绝普通投票及云位置；切换前结束／排空，旧普通内容保留原标签，API不补旧明文，禁止自动降级。[组合合同](./IM后端架构表.md/IM后端架构表.md#crypto-feature-boundary) | AUDC-02／03、SEC-08未执行 |
| AUD-02 | P2 位置的数据所有者和生命周期 | 基础目录服务负责私聊市县标签的读取、撤回和恢复代际。标准版独立位置服务负责卡片及附近发现的授权、受众、暂停／停止、期限和清理。[产品](./IM需求明细表.md/IM需求明细表.md#location-product-contract) · [接口](./IM后端架构表.md/IM后端架构表.md#location-service-contract) · [字段](./JobsIM数据库设计.md/JobsIM数据库设计.md#location-tables) | AUDC-04～07、FE-056／057未执行 |
| AUD-03 | P2：恢复代际及来源键一致 | 资料／联系人／会话视图及草稿有代际，API／快照／CAS统一比较；来源键全链路text，安全代际和不可变账本按各自责任处理。[数据合同](./JobsIM数据库设计.md/JobsIM数据库设计.md#schema-conventions) | AUDC-08、T-49／53未执行 |
| AUD-04 | P2：换票失响应后的凭据交付 | PKCE绑定原申请方；300秒内同请求重取原会话原凭据，旋转／撤权即失效；超期先撤旧会话再新挑战；Web另保短期原Cookie交付材料，浏览器确认后才开放聊天。[完整流程](./IM后端架构表.md/IM后端架构表.md#exchange-credential-delivery) | AUDC-09、T-34未执行 |
| AUD-05 | P2：计划正文与收藏引用清理 | 收藏／置顶纯源引用，snapshot强制NULL；计划区分源引用、独立草稿与周期模板，300秒终态清理和30天绝对上限，准确holder键交接。[保留与清理](./IM后端架构表.md/IM后端架构表.md#schedule-favorite-retention) | AUDC-10～12、T-10／20／30未执行 |
| AUD-06 | P2：五端凭据存放及退出 | 五端使用具体系统设施；Web同源BFF／HttpOnly Cookie，CSRF／Origin校验，CLI安全设施不可用不落明文；明确刷新、失响应、离线退出与撤销。[平台表](./IM前端架构表.md/IM前端架构表.md#credential-platform-defaults) · [Web合同](./IM前端架构表.md/IM前端架构表.md#web-credential-contract) | AUDC-13～15、SEC-02／07未执行 |
| AUD-07 | P3：工程迁移后的有效引用 | 需求、前后端工程引用均以实际目录为准；检查文档内锚点、跨文件引用、模板与图片。[模板入口](./IM前端架构表.md/IM前端架构表.md#ios-template) · [部署参考](./IM后端架构表.md/IM后端架构表.md#guided-deployment) | 当前链接须逐项检查；原检查证据不自动适用新位置 |
| AUD-08 | P3 基础头像媒体与历史 | 基础头像允许预设、静态图、真实多帧 GIF 和静音短视频。校验格式、大小、像素预算、时序和权限，按媒体类型展示原件或兼容预览。历史选择和删除复核当前所有权。[FE-011](./IM需求明细表.md/IM需求明细表.md#profile-contacts) | AUDC-01、FE-011未执行 |
| AUD-09 | P3：共同通信通道与分类表达 | 蓝牙／Wi-Fi共同通信通道使用灰色，中心化／去中心化按控制权分类；图源、图片和正文说明须对应，素材内阶段称呼按图旁现行说明解释。[分类图](./IM通信方式图解.md/IM通信方式图解.md#im-categories) | 图文检查与真实通信验收分开记录 |

相邻合同继续生效：附近发现按同应用／个人发现域筛选，分别核验双方身份映射；个人置顶与群级置顶采用各自唯一键；投票／位置卡片清理覆盖其owner正文并阻断迟到请求重新写回；CLI位置只读与停止边界、加密切换待完成状态、Web会话秘密存储、Cookie最后一跳及恢复责任分别检查。静态文字不改变任何主项的验收状态。

### 5.4、<span id="audit-closed-rules">主链自洽性与真实交付门禁</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 主链 | 当前文档合同 |
| --- | --- |
| 标段与权限 | 按依赖交付、后台开关、服务端拒绝未交付／未配置能力、停用保留历史及必要收尾；会员等级不替代权限和安全模式 |
| 部署与首次连接 | 基础正式客户端提供固定单入口配置；先核对公开连接描述、TLS 与实例身份再交付凭据，更换实例隔离本地数据与会话；不依赖 Debug 开关或 III 地址组 |
| 消息与删除 | 接受、设备收讫、用户已读分开；未知结果沿原ID对账；n秒是执行资格延迟，云删与全局焚毁分开，派生持有者不能漏清或复活 |
| 多端与灾备 | 独立设备进度、Web耐久限制、恢复代际和完整快照；凭据／撤权／期限与删除事实不随旧备份恢复；单机备份与III-02强保护分别验收 |
| 资金与账单 | 基础不接支付；后续普通支付、内部转账及钱包收付款分态，转账依赖账单，聊天卡片不决定到账；未知结果不重复扣款，停用／封禁仍保留受控收尾 |
| 演示与通信分类 | 模拟数据不进入真实消息或账本；单机体验有独立生产准入；多入口仍可归同一中心，附近通道需单独实现 |

真实五端构建、弱网／崩溃、容量、安全、资金和备灾演练继续按[验收台账](./IM功能验收表.md/IM功能验收表.md)执行。现有243主项、12资金子场景及15合同子场景均没有实际通过证据；硬件／SLO为已选设计与测量目标，尚无实测结果。单一合格E2EE协议也不能代替实际第二协议切换的验收。

### 5.5、<span id="audit-regression">已有文档检查证据与适用边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下为原文保留的 **2026年10月9日六份文档及相关图资源**检查记录，只覆盖当时的文档形态。引用数、图数和路径属于该次检查样本，不是当前文档重新检查的结果；阶段范围、头像与演示等现行要求以正文为准。

| 已有检查项 | 原记录及适用限制 |
| --- | --- |
| 合同回归 | 当时核对了五端、owner／字段／默认参数、来源权限、期限／撤权／恢复、投票与位置组合、交付凭据及清理责任；标段调整后的适用范围须按当前合同重验 |
| 本地路径、锚点与图片 | 895处本地引用全部有效；章节ID无重，图片实际加载成功，README入口和新增合同链接可跳转 |
| 图源与图资源 | 20段Mermaid均实际解析／渲染成功；通信分类PNG／SVG与需求副本一致，附近节点为中性色 |
| 结构与格式 | 六文档标题导航、表格列数、代码块闭合及尾空格检查通过，`git diff --check`通过 |
| 验收台账保护 | 243主编号集合与未验收状态保留；12资金及15合同子场景均未执行 |
| 原输入保护 | xlsx的修改前后SHA-256一致，未修改原输入或旧工程代码 |

这些记录只说明已有文档及图资源检查范围。后续合同调整须同步产品、前后端架构、数据库与验收后重新检查；业务代码、并发、设备行为及灾备仍须独立取证。

### 5.6、<span id="audit-20261018">数据库与安全合同检查（AUD18）</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

AUD18-01～09 承接来源隔离、关系约束、去重、账本、凭据、精确值、私密打开及导出清理的检查，适用于各能力实际进入的标段。数据库字段、关系与生命周期有集中定义；实际 SQL 迁移、接口实现和产品验收仍待执行，依赖按各自来源和复核日期在实施时验证。

按职责维护：[JobsIM数据库设计](./JobsIM数据库设计.md/JobsIM数据库设计.md#data-design)集中承载表／共同模板、字段、约束、资金生命周期、关系图、精确类型、权限、事务、索引、分区限制、端侧映射及迁移门禁。后端保留服务、协议、数据所有权、部署和运维，前端逻辑表说明端侧职责；字段字典与物理约束不另存副本。

| 编号／优先级 | 检查风险与影响 | 当前合同与依据 | 需求正文 | 实际验证 |
| --- | --- | --- | --- | --- |
| AUD18-01／P1 | 来源仅在缓存裁剪，联系人真源没有来源键；私人备注／偏好和已读可能跨宿主覆盖 | profiles全局资料与source_preferences分开；contacts及read_cursors按来源；好友解析双方各自上下文，全局拉黑保留安全入口。[来源合同](./JobsIM数据库设计.md/JobsIM数据库设计.md#database-access) | [来源隔离](./IM需求明细表.md/IM需求明细表.md#external-integration) | DBC-01未执行 |
| AUD18-02／P2 | 计划循环FK首次INSERT无路径、payload可串父计划；零余额开户无last_transaction；自聊／namespace关系约束不足 | 延迟循环FK、预生成双ID、完整父子版本键；零额首次开户允许空最后交易；自聊唯一和namespace完整主体／代际FK。[关系约束](./JobsIM数据库设计.md/JobsIM数据库设计.md#structural-constraints) | [首次创建与归属](./IM需求明细表.md/IM需求明细表.md#data-correctness-contract) | DBC-02未执行 |
| AUD18-03／P2 | 同步Inbox按时间分区与原PK／UNIQUE不兼容，简单加日期又放宽去重 | 首期普通表保留全局业务唯一；后续分区须单独迁移并证明跨日期去重。[分区合同](./JobsIM数据库设计.md/JobsIM数据库设计.md#partition-policy) | [跨日期逻辑唯一](./IM需求明细表.md/IM需求明细表.md#data-correctness-contract) | DBC-03未执行 |
| AUD18-04／P1 | 账本跨行平衡只有原则，普通CHECK不能执行；posted后追加分录也会篡改历史 | 受控posting、逐资产复合FK、非空有效平衡分录与提交时校验；posted后分录禁止增删改。[入账合同](./JobsIM数据库设计.md/JobsIM数据库设计.md#ledger-posting) | [入账与历史](./IM需求明细表.md/IM需求明细表.md#transfer-billing) | DBC-04未执行 |
| AUD18-05／P1 | 单个refresh摘要被覆盖后无法定位旧token的family，绝对期限也缺落点 | 保留refresh_token_history摘要与代际；session固定idle／absolute截止，轮换同锁、旧token重用撤family。[身份模型](./JobsIM数据库设计.md/JobsIM数据库设计.md#identity-tables) | [刷新生命周期](./IM需求明细表.md/IM需求明细表.md#session-refresh-contract) | DBC-05未执行 |
| AUD18-06／P2 | bigint／uint64／38位金额缺统一协议和本地排序表示，Web Number可能舍入 | 精确十进制协议串，SQLite类型边界和IndexedDB固定宽排序键、跨端向量。[类型](./JobsIM数据库设计.md/JobsIM数据库设计.md#exact-types) · [端侧](./JobsIM数据库设计.md/JobsIM数据库设计.md#client-database) | [精确值](./IM需求明细表.md/IM需求明细表.md#data-correctness-contract) | DBC-06未执行 |
| AUD18-07／P2 | 一次查看只有功能名，无跨端消费与字节／密钥边界 | 每收件用户跨设备／来源唯一消费，在线先消费后单次viewer，崩溃不复活；不合格E2EE组合拒绝。[一次查看](./IM需求明细表.md/IM需求明细表.md#private-open-contract) | [一次查看](./IM需求明细表.md/IM需求明细表.md#private-open-contract) | DBC-07未执行 |
| AUD18-08／P2 | 关闭公开已读与焚毁首读触发之间缺独立路径，机器人是否触发不清 | 独立私密打开事件及journal截止，不公开读者；人类接收方首次在线打开，列表／下载／bot不启动。[隐私合同](./IM后端架构表.md/IM后端架构表.md#privacy-export-contract) | [私密打开](./IM需求明细表.md/IM需求明细表.md#private-open-contract) | DBC-08未执行 |
| AUD18-09／P2 | 数据导出包缺源清单和删除持有者交接，源global后旧包可能继续下载 | export任务／items／制品，源版本与权限重验、取消／到期撤下载并清包／暂存，外部副本边界明确。[导出合同](./IM后端架构表.md/IM后端架构表.md#privacy-export-contract) | [数据导出](./IM需求明细表.md/IM需求明细表.md#data-export-contract) | DBC-09未执行 |

上述检查均对应需求功能、产品规则或数据正确性合同，沿原 FE／BE／SEC／T 编号追踪；[需求追踪](./IM需求明细表.md/IM需求明细表.md#critical-contract-trace)与验收 DBC 条目互相链接，后端架构不保留数据库字段副本。

AUD、12 个资金、15 个合同与 9 组 DBC 子场景继续保留，并挂在原主编号下；**243 个主项仍全部未验收**。优先级按[分域检查](#audit-scores)解释，不能将文档风险当作软件已被实测的漏洞。

**已有证据摘录：** 下表来自原文中的 2026年10月18日检查记录，仅覆盖当时的文档及隔离探针，不表示本轮重新执行或完整产品通过。

| 已有检查 | 原记录与边界 |
| --- | --- |
| 数据职责与原文保护 | 当时核对159条表／共同模板迁移，146行原样保留、13行按合同调整，另有8个模型；记录只说明该次文档迁移保护，不是数据库已建表或SQL已执行 |
| 文档结构与链接 | 7份文档、244个标题、1097处本地引用有效；ID／章节号／导航／表格列数／围栏检查通过，`git diff --check`通过 |
| 图与实际预览 | 全部23段Mermaid实际渲染成功，数据库4段含存储图、迁入资金状态图和两张分域ER；目录定位及新图可读性已预览 |
| 隔离数据库语义探针 | [**PostgreSQL**](https://www.postgresql.org/) 18.6 / [**PGlite**](https://pglite.dev/) 0.5.10（WASM）15项通过、0失败；验证延迟／复合FK、初始零余额、空值／部分唯一、分区键限制、精确数值边界。仅最小DDL语义，不等于完整迁移、posting、并发或耐久验证 |
| 验收与输入保护 | 243主编号集合与全部未验收状态不变；原xlsx修改前后SHA-256一致；12资金、15合同和9数据库子场景均未执行 |

尚未生成完整业务工程、部署数据库或执行五端业务／资金／灾备验收，所有 9 组 DBC 状态保持未执行。上述隔离结果不替代完整迁移、业务并发、耐久或发布证据。

### 5.7、<span id="regression-audit-20261018">并发、截止与恢复反例检查（REG18）</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

REG18 保留以下具体反例，用于检查需求、前后端架构、独立数据库与验收是否覆盖同一结果。各项按其实际标段执行，不用静态文字替代完整迁移、并发、字节清理、客户端或资金结果。

| 编号／优先级 | 反例与影响 | 当前约束与依据 | 待执行专项 |
| --- | --- | --- | --- |
| REG18-01／P1 | 导出worker取得正文后暂停，源删除因未登记该包而宣告完成，worker随后落盘使云副本复活 | 取正文前源owner耐久登记prepared持有者；稳定构建／恢复代际栅栏覆盖正文流、暂存、分段与finalize；关闭／排空并核对全部版本后才完成清理。[需求](./IM需求明细表.md/IM需求明细表.md#data-export-contract)／[服务交接](./IM后端架构表.md/IM后端架构表.md#privacy-export-contract)／[数据事务](./JobsIM数据库设计.md/JobsIM数据库设计.md#export-holder-fencing) | DBC-09 |
| REG18-02／P2 | A于10:00打开固定10:01全局截止，B于10:00:50打开若忽略尚未到期global，会获准看到10:01:50 | 已建立且journal保护的未来global截止也约束viewer，B仍在10:01关闭；到期前不提前执行global删除。[需求](./IM需求明细表.md/IM需求明细表.md#private-open-contract)／[前端](./IM前端架构表.md/IM前端架构表.md#client-deletion-policy)／[数据](./JobsIM数据库设计.md/JobsIM数据库设计.md#conversation-message-tables) | DBC-07／08 |
| REG18-03／P2 | 发送时焚毁60秒，打开前默认改为1天；无逐消息burn快照会延长旧消息 | 发布策略与消息assignment保留焚毁开关／延迟／起点及发送时未读绝对截止，首开只读取原快照，合法改版不重置。[需求](./IM需求明细表.md/IM需求明细表.md#receipt-deletion)／[模型](./JobsIM数据库设计.md/JobsIM数据库设计.md#conversation-message-tables) | DBC-08 |
| REG18-04／P2 | 资金缓存旧E0/v20会拒绝恢复后权威E1/v1，到账／退款状态可能停旧 | 转账保存自身epoch/version，账单分别保存自身及源epoch/version，API／事件／快照一致比较。[需求](./IM需求明细表.md/IM需求明细表.md#transfer-billing)／[缓存](./IM前端架构表.md/IM前端架构表.md#local-schema) | DBC-06、T-53 |
| REG18-05／P3 | 平台映射引用及DBC-09的cloud_only和后成立n截止可能失配 | 平台映射使用独立数据库稳定链接；DBC-09覆盖cloud_only撤交付清包及动态收紧。见[验收条目](./IM功能验收表.md/IM功能验收表.md#database-audit-cases) | 文档引用与业务分别检查；实际业务待执行 |

数据库保留源owner持有者共同模板及其构建／恢复代际、writer租约、prepared／finalize准入和清理排空约束；后端不另存字段字典。DBC-06～09承接这些反例，243主项及12资金、15合同、9数据库子场景均保持未验收／未执行。

**已有证据摘录：** 原文保留的2026年10月18日记录称，当时7份文档、246个标题、133张表和1119处本地引用检查通过，208需求编号、243主验收及36专项原序列／状态、原167模型与字段保留，通信图解及xlsx摘要不变；这些数量和摘要只对应当时的检查样本，不表示当前文档结构或此次执行结果。原记录另含 [**PostgreSQL**](https://www.postgresql.org/) 18.6／PGlite 0.5.10 的15项隔离最小DDL／查询语义探针，覆盖burn参数空值／边界、prepared初始化、制品必填、writer租约字段、完整build复合FK、取消递增不改历史、旧构建／恢复代际／writer准入、未来截止和epoch元组比较，记录为15通过、0失败；探针未运行真实存储写入或客户端。原记录中的README→导出事务跳转、段落预览、数据库4段图渲染及`git diff --check`也仅限当时。完整迁移、真实并发、存储原子fence／排空、五端及灾备均未执行，243主项继续未验收。

### 5.8、<span id="current-journey-regression">当前用户旅程与部署回归检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本表是现行合同的检查入口，与 AUD／AUD18／REG18 共用同一套需求及验收台账。下列合同已纳入文档；**文档闭环不表示软件已验证**，真实实现、平台行为、异常结果和容量证据仍须逐项取得，243 个主项继续全部未验收。

| 旅程／检查点 | 当前合同与阅读入口 | 待实际验证 |
| --- | --- | --- |
| 部署后连接自己的服务器 | [固定单入口与 TLS](./IM需求明细表.md/IM需求明细表.md#instance-connection-contract)：可信部署终端交付公开连接描述，核对实例／协议／证书或 CA；公网可信 HTTPS 与无域名局域网受控 CA 分平台处理 | 正式五端首次连接、未信任／过期／错主机／错实例拒绝、换实例隔离及信任清理，III地址组另验同ID不同可信档案的清单／高水位隔离；不能借 Debug 或 III 轮询补齐基础入口 |
| 注册、登录与恢复 | [本地账号合同](./IM需求明细表.md/IM需求明细表.md#local-account-contract)：本地账号、密码与恢复码独立于外部邮件渠道 | 注册／重名／登录限流、账号与MFA恢复码用途分离、换组／旧会话处理、无恢复材料的明确结果 |
| 找人、建立关系与进群 | [联系人合同](./IM需求明细表.md/IM需求明细表.md#contact-relationship-contract)与[群生命周期](./IM需求明细表.md/IM需求明细表.md#group-lifecycle-contract)：发现、申请／邀请、拒绝、关系和角色变更均有权限边界 | 越权、拉黑再解黑后旧接受交接拒绝、重复／过期申请、成员退出／重入及批量批准、角色交接／解散的客户端与服务端一致结果 |
| 处理任务、权限状态与未知结果 | [头像与关系处理](./IM后端架构表.md/IM后端架构表.md#basic-relationship-group-media)、[事务模型](./JobsIM数据库设计.md/JobsIM数据库设计.md#transaction-design)：同头像操作可分多个独立处理job、一次发布；清pending后原结果仍可查，通信许可使用显式状态 | 裁剪／缩略图并行重试、发布丢响应及后续换图，原成功事实不被误判失败；direct／self／bot准入绑定真实参与者代际，旧授权不复活 |
| 换设备保留合法本地历史 | [导出与受控端侧迁移](./IM需求明细表.md/IM需求明细表.md#data-export-contract)：同项目、实例、账户与来源验真，暂存后校验并原子发布；个人文件不回灌服务端 | 版本／完整性／去重、最新权限与删除分类、失败不损原数据；不恢复旧会话秘密／E2EE 密钥，旧 Outbox 先按原身份对账 |
| 弱网发出后看不到结果，或翻历史时进新消息 | [弱网收发合同](./IM需求明细表.md/IM需求明细表.md#weak-network-message-contract)定义何时续发、何时只查原结果、何时保留阅读位置；[通信图解](./IM通信方式图解.md/IM通信方式图解.md#weak-network-message-flow)可追到旧工程设计及边界反例 | [弱网专项](./IM功能验收表.md/IM功能验收表.md#weak-network-cases)分别注入字节／帧边界、断线、接受响应丢失、积压、写库失败、撤权和迟到回包。主验收项保持原状态 |
| 日常媒体群聊与运维 | [容量模型](./IM后端架构表.md/IM后端架构表.md#capacity-model)、[SLO](./IM后端架构表.md/IM后端架构表.md#slo-baseline)、[探针告警](./IM后端架构表.md/IM后端架构表.md#health-alerts)、[备份与升级](./IM后端架构表.md/IM后端架构表.md#backup-migrations)：按实际 I 功能锁定混合负载、配额和统一阈值 | 群扇出、媒体并发／字节、磁盘与队列降档、告警送达、备份恢复、可回退升级；文本子负载结果不代表完整基础容量 |

本轮文档验证：8份受控Markdown的目录往返、表格、稳定编号及本地引用检查通过；7份产品文档共24段Mermaid实际渲染成功，生成目录及文内导航目标存在。现有166个具名表／模板条目及原字段保留；原xlsx未修改。账号、群、实例首连及任务／恢复合同的关键段落已实际预览；按运行保护档校验备份条件，并确认Bot／SDK只在后续标段交付。上述结果只覆盖文档，实际SQL／并发／五端／部署／容量与恢复仍未执行。

未通过项保留明确原因、处理动作和复验入口；未安装、未配置或未执行的能力继续标为未验收，不以链接有效、页面可见或单个探针健康代替业务通过。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
