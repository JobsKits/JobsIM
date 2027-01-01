# <span id="前言">JobsIM 项目官网</span>

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb) ![Type Website](https://img.shields.io/badge/type-Website-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、构建与访问](#deployment)
- [二、数据库与版本](#databases)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：96（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## 一、<span id="deployment">构建与访问</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

介绍页说明三个版本的主要能力。每次改动先维护[现行版本需求](../.需求/IM需求明细表.md/IM需求明细表.md#edition-profiles)，在同一任务核对官网版本标题与功能范围，并同步受影响的文案。网页随 JobsIM Web 一起打包，由同一 HTTPS 网关在 `/website/` 发布。Web 客户端使用 `/`，管理端使用 `/admin/`。

<span id="demo">**三期互动体验**</span>　打开[官网](./index.html#demo)，从首屏、顶栏「产品线 → 互动体验」或任一版本栏进入。顶部只分移动端、PC 端、Web 端。宽屏左右对话，窄屏切换视图，未读数字标出接收端。拖动地球可旋转，点击纸飞机只播放动画，往返时机头跟随飞行方向。聊天从空会话开始，聊天框不预填、不代发。无 WebGL 2 时仍能用屏幕内的控件。体验仅保存在当前页面，三期分别保留输入与状态。重置或刷新清空，不调用业务接口、系统命令、音视频设备或访客咨询。

| 标段 | 可以动手试的操作 | 实现与边界 |
| --- | --- | --- |
| I 基础版 | 移动端和 PC 端已预填不同的虚拟账号及密码，分别点「登录」即可进入。可体验注册和找回密码。手写消息、发附件、从另一端回复。可断网后发出，恢复连接看同一条消息到达。CLI 支持 `history 42`、`sync 42`、`outbox`，输入 `chat 42` 后逐行发送，或直接输入 `send 42 文本`。可用上下键调回命令，聊天时自动显示来信 | [命令来源](../项目代码/大前端代码/CLI端代码/cmd/jobsim/main.go)和[弱网语义](../.需求/IM需求明细表.md/IM需求明细表.md#weak-network-message-contract)。只模拟已具备发送资格的对话，指令回显示例经过精简 |
| II 标准版 | 在 Web 端选择麦克风、摄像头与扬声器，切换弱网，打开收藏修改分页 | 对照 standard 分支的 VideoCallDevices 和 LookupMembership。50 条起步，免费等级 2、150 条上限是演示样例。移动端和 CLI 保留基础操作 |
| III 进阶版 | 手动发送文字或附件，接收端点开后观察五秒倒计时和两端到期 | 规划预览。按 [FE-061](../.需求/IM需求明细表.md/IM需求明细表.md#private-open-contract)展示打开与过期。五秒是示例值，不提供真实加密、鉴权或安全删除 |

**移动端**合并展示 iOS、Android 和 HarmonyOS，按 [iOS 登录页](../项目代码/大前端代码/移动端代码/iOS/JobsIM/UI/IMAuthVC/README.md)和[聊天页](../项目代码/大前端代码/移动端代码/iOS/JobsIM/UI/IMChatVC/README.md)的布局缩放。山湖背景铺到状态栏，右上齿轮可调本页外观、语言和字号。中文提示为一行小字。登录和注册卡片从中央弹出，纸飞机标志随之入场，系统减少动效时静止。直接点「登录」后选择 Alex 进入空会话，返回可切换联系人、消息和个人中心。从侧栏打开注册，点进确认密码时校验第一栏。三期页内模拟均采用调试规则，注册、登录、找回和修改密码均至少 4 个字符。线上实例的用户密码至少 15 个字符。错误显示在各自输入框上方，清空或重输后撤下提示。表单仅校验格式，记住密码只演示开关，不保存凭据，不创建账号或更改密码。实际客户端的找回验证不受影响。

<span id="support-logs">**内部日志平台**</span>　在任一期[互动体验](./index.html#demo)点「Web 端 → 内部日志平台」。页面自动查询「消息与媒体」近 15 分钟的记录。点「消息发送失败」即可查看相关日志。要复查某条记录，粘贴排查码或诊断码后按回车。也可以切到「登录与同步」，选「身份认证」，点「503 服务不可用」。

按时间、服务、客户端和版本缩小范围，点趋势图上的时段或排行里的服务继续筛选。「故障汇总」将相同服务、状态码和诊断码的记录合并。展开逐条记录可查看请求时间线、排查建议和回复，或提交模拟工单。客户端断网要在「网络异常」里单独查，未到达网关的请求没有 HTTP 状态码。

演示与[正式管理端](../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogs.tsx)共用界面。官网模拟[技术客服权限](../.需求/IM需求明细表.md/IM需求明细表.md#support-logs)，仅见上述两个视图，不能按用户查或配置告警。[离线管理端](../.UI/管理端.html)可输入 `Lin` 查看同一模拟用户的相邻操作，或把告警阈值设为 1 查看近 5 分钟的服务异常。两处均使用[虚构样例](./Src/log-samples.js)，辅助分析只展示本地规则建议，不调用外部模型。官网收藏与工单仅在本次演示中保留，退出日志页或重置即清空。正式后台入口为「设置 → 内部日志平台」。

<span id="e2ee">**单聊与群聊加密**</span>　[通信协议](./index.html#e2ee)对比 HTTPS / WSS 传输保护和端到端加密，列明[两期实际范围](../README.md#e2ee)。三期[互动体验](./index.html#demo)均可打开「模拟缺少密钥」，此时单聊和群聊无法提交，输入与附件保留在本页。恢复后手动重发。Web 会话顶部的锁图标展示虚拟指纹，批准或撤销均需再次确认，授权设备变化后每个会话单独核对指纹。CLI 可输入 `devices` 与 `verify-devices 42` 查看示例。演示不生成真实密钥，不读写正式会话。

**断线重连**　在[三期演示](./Src/demo.js)中断网后发送文字或附件，恢复网络时可见两页补同步和待发数量。中途再次断网会暂停，重新追平后同一条消息只抵达一次。在 CLI 输入 `sync-status` 可查看模拟状态。在[长会话](./Src/demo-timeline.js)向上翻阅，另一端发来消息后，原阅读位置保持不动。点带数量的向下箭头，或聚焦后按回车，返回最新消息。

两页进度和本页待发队列仅用于演示，重置即清除。真实客户端按服务端连续游标、权限和原意图查单结果处理。演示不会确认收讫，进阶版仍为规划预览。

三期都可在 Alex 单聊右上角点电话图标[模拟系统来电](./Src/demo.js)。点「接听」即可进入通话，拒绝或挂断后回到原草稿。断网会结束演示并禁用入口。浏览器仅在本页切换状态，不发送聊天消息，不请求摄像头、麦克风或业务服务。iOS 客户端可经前台轮询或 [**PushKit**](https://developer.apple.com/documentation/pushkit) 收到邀请，由 [**CallKit**](https://developer.apple.com/documentation/callkit) 显示来电。锁屏来电、后台唤醒及真实音频需在配置推送和签名的真机上验证。

从「联系人」或「消息」进入聊天，按住左缘向右拖到屏幕八成处即可[挂起会话](./Src/demo-parking.js)。中途拖回左侧会复位。悬浮球可以拖动，松手吸附最近的左右边缘。只有一条挂起时点按直达，多条时右上显示红底白字计数，点按按头像选择。长按或右键也能打开列表，左滑移除一项，点「清空挂起」清除全部，仅移除快捷入口，支持振动的浏览器可提供反馈。

在「移动端」选择「直板」「折叠」或「展开」，体验[折展布局](../.需求/IM需求明细表.md/IM需求明细表.md#ios-duo-layout)。折叠时状态栏与标签栏靠右，悬浮球吸附在可用区域边缘。展开后会话、草稿和附件保留，文字按当前宽度重新排版，能放下一行的短句不提前换行。三期分别记住当前形态，重置后恢复直板。官网按浏览器可用空间缩放，实际尺寸以原生设备为准。

长按或右键「消息」再点「全部已读」，清除本页手机账号的 Tab、未读筛选和会话角标，下一封来信重新计数。长按或右键消息可收藏和取消收藏，操作时保留原气泡。发送时间另起一行，回执紧随时间。

基础版和标准版的演示手机可分别在单聊和群聊详情打开「分享已读状态」，默认关闭。看到最新消息时，手机自动清除当前会话的未读数。启用分享后，对端消息先显示单勾，手机在页面内模拟提交，确认后显示双勾。提交期间无需手动重试，断网恢复后等补同步完成再确认。演示不会向服务器提交回执。

「消息 → 群组」和「联系人 → 群聊」共用同一份群聊。点删除并确认后，两处与挂起列表同步移除，清除手机侧旧记录和草稿，保留对端记录。对端在群里发新消息时，两处重新出现群聊。[群聊详情](./Src/demo-group.js)可搜索并调整管理员、查看头像与身份、移除演示成员、查看资料及编辑举报内容。群主退出时显示转让说明。虚构的成员、时间和本页操作仅供演示，不会发送举报或操作线上群聊。

演示手机默认沿用官网语言与配色。在登录页右上角打开「设置」，可单独选语言，点按主题开关即切换白天和黑夜。切换时保留账号输入。消息、聊天、个人中心和退出后的登录页沿用所选语言和配色。各期分别保留选择，重置或刷新后恢复跟随官网。右侧电脑沿用页头设置。

<span id="jobs-email-verification">**邮箱验证**</span>　从「中间件 → [JobsEmailVerification](./index.html#jobs-email-verification)」查看[独立服务](https://jobs-email-verification-site.pages.dev/)的云端额度和[自托管方案](https://github.com/JobsKits/JobsEmailVerification#architecture)。演示工具栏可分别切换「模拟后台 · 邮箱绑定」「手机短信验证码绑定」和「注册图形验证码」。三期演示只默认打开邮箱绑定。真实后台默认全部关闭。

开启「注册图形验证码」后，「密码二次确认」下方会出现「验证码」输入框和五位数字图片。点击图片立即换码，满 3 分钟自动换码并清空旧验证码，保留账号和密码，不弹出过期提示。图片在本页生成，仅用于演示。

注册成功后，如有绑定方式可选，点击「继续绑定」或「以后再说」。试用[绑定流程](./Src/demo-verification.js)时，可点击问号查看用途。输入虚构的邮箱前缀与域名，点击「发送验证码」，在 60 秒倒计时左侧填入本页显示的六位模拟码并点「验证」。在「我的档案 → 联系方式」可修改和清空资料。邮箱换值后须重新验证，点击手机号左侧国家号，按名称或区号搜索，选择带旗帜的国家或地区。也可以直接粘贴完整国际号码。切换地区会清除原验证码，倒计时继续。短信演示接受任意非空文本。在本页保存号码后显示「号码已保存，未验证」，该号码不能用来找回密码。已登录时可从「设置 → 账号安全」输入并确认新密码。

在登录页填写刚才绑定的演示用户名，再点「找回密码」。邮箱提示保留首字符和域名，完整地址匹配才生成模拟码。模块关闭或该用户未绑定时，改为一对一客服模拟，切换身份后手动输入并发送回复。演示状态按标段保存在本页内存，刷新或重置清空，不连接邮件、短信、客服或正式账号。

**个人中心**参照 [iOS 个人中心](../项目代码/大前端代码/移动端代码/iOS/JobsIM/UI/IMPersonalCenterVC/IMPersonalCenterVC.swift)。点击头像选择本地图片或短视频，下拉头像查看历史。分组展示我的档案、我的收藏、设置和切换账号，退出登录需要确认。昵称与头像仅在本页模拟，退出或重置时清除。子页只演示部分操作，不访问相机和真实账号。

**收发消息**时点表情插入草稿，点「＋」选照片、视频、音频、文件、个人名片或手填位置。先核对附件，再点发送，也可取消。音频从本地文件导入，不录音、不定位、不上传。普通非视频附件上限 64 MiB。点图片可放大，媒体使用浏览器支持的格式。长按或右键普通消息可引用回复或置顶。回看历史时来信保留位置，拖动滚动条、点向下箭头或发送自己的消息可回到底部。

**PC 端**展开 MacOS、WindowsOS 和 CLI，返回时保留最近模式。基础版右侧默认 MacOS 登录页。MacOS 和 WindowsOS 共用 Alex 的 PC 登录状态，与手机端 Lin 分开。MacOS 用 ⌘ Return 发送，WindowsOS 用 Enter 发送、Shift + Enter 换行。**Web 端**可直接切换。电脑端的多个视图共用 Alex 的会话，手机端为 Lin。实际客户端覆盖范围见[产品线](#products)。

在 CLI 输入 `register`、`recover`、`profile-contacts` 或 `password-change`，按模拟提示操作。联系方式页用保存和验证按钮模拟新增、替换、清空及验证。找回不可用时显示实例客服路径。不要把密码或验证码写入命令行。在 CLI 输入 `chat`，用编号或点选进入已有群聊或好友 Lin 的单聊。还没建立单聊时可见「新建会话」，取消选择不会代建会话或发送消息。演示用 `42` 表示单聊，`43` 表示群聊，真实终端使用服务端返回的会话 ID。

[交互逻辑](./Src/demo.js)、[账号页](./Src/demo-auth.js)、[个人中心](./Src/demo-profile.js)、[附件](./Src/demo-media.js)、[时间线](./Src/demo-timeline.js)、[模型](./Src/demo-scene.js)和[十语场景](./Src/demo-copy.js)随地球资源一起打包。[构建入口](./build.mjs)与[本期离线 UI](../.UI/README.md)共用[资源读取逻辑](./demo-inputs.mjs)，提取当前 Web 的基础界面用词和 iOS 个人中心十语文案，检查三期入口与 CLI 命令。[官网登录背景](./Src/AuthBackground.jpg)取自 [iOS 随包山湖图](../项目代码/大前端代码/移动端代码/iOS/README.md)，原作者 James Wheeler，CC0。官网将长边缩至 1100 像素后内嵌到场景包。每次前端变化按[维护规则](../AGENTS.md#website-demo)更新行为，执行[变更检查](../.测试/前端/项目官网/check-demo.mjs/README.md)与[交互回归](../.测试/前端/项目官网/demo.mjs/README.md)。

<span id="github-pages">**GitHub Pages 自动发布**</span>

[静态官网](https://jobskits.github.io/JobsIM/)使用项目路径 `/JobsIM/`。[主分支工作流](https://github.com/JobsKits/JobsIM/blob/main/.github/workflows/jobsim-pages.yml)在推送 `main` 或版本分支的分发 CI 通过后汇总发布。[基础版](https://jobskits.github.io/JobsIM/basic/)和[标准版](https://jobskits.github.io/JobsIM/standard/)各自保留组件站。主站产品线与组件介绍直达 [JobsIMKits 官网](https://jobskits.github.io/JobsIM/JobsIMKits/)和 [JobsMobileDB 官网](https://jobskits.github.io/JobsIM/JobsMobileDB/)，两个子站可独立访问或返回主站。可在 [JobsIM website 运行记录](https://github.com/JobsKits/JobsIM/actions/workflows/jobsim-pages.yml)按提交核对构建和部署两个任务，也可在主分支手动重跑。仓库 Pages 发布源设为 GitHub Actions。版本分支仅接受来自本仓 `基础版` 或 `标准版` 的合格推送。

[官网构建脚本](./build.mjs)的 `--pages` 模式把图表源、地球和静态依赖打进项目根目录的 `Build/Pages/`。同时收录 [JobsIMKits 的静态页面](../项目代码/项目依赖/JobsIMKits/README.md#site)和 [JobsMobileDB 的构建产物](../项目代码/项目依赖/JobsMobileDB/.官网/README.md#start)。当前共 31 个文件。若数据库官网公布新测评，仅附带索引指定且通过校验的批次。上传前检查路径、三站互链、产品线与技术徽标，缺件、额外文件或文件链接会中止构建。发布包不含管理端、登录端、部署收据和证书。部署二维码与访客咨询只在自托管站点提供。

本地复核时先准备 [Web 依赖](../项目代码/大前端代码/PC／Web端代码/Web/README.md)。在本目录分别运行 `npm ci --ignore-scripts` 和 `npm --prefix ../项目代码/项目依赖/JobsMobileDB/.官网 ci --ignore-scripts`，再执行 `npm run build:pages`。[子路径回归](../.测试/前端/项目官网/pages.mjs)拦截浏览器请求并用本地目录响应，验证结果与当前线上版本无关。

<span id="self-hosted-sites">**随部署脚本发布三站**</span>　从部署结果打开 `/website/`，点击产品线或组件标题进入 `/website/JobsIMKits/` 或 `/website/JobsMobileDB/`，也可以直接打开终端列出的子站地址。从主站打开子站或从一个子站页脚前往另一个子站时，浏览器会新开标签页。页内目录仍定位到当前页面的对应板块。所有页面共用本次 HTTPS 网关和证书，无需等待 GitHub Pages 更新。

[Web 构建](../项目代码/大前端代码/PC／Web端代码/Web/vite.config.ts)和 [Pages 构建](./build.mjs)共用[组件文件清单](./component-sites.mjs)。Web 从源码构建数据库图示和示例，三站链接指向当前网关。Pages 保留 `/JobsIM/` 下的公开链接。[测试说明](../.测试/前端/项目官网/README.md#self-hosted-sites)覆盖两种路径。

[两站测试报告](../.项目相关报告/测试/回归/20261220-普通消息与提交/README.md#sites)只列当期数据。普通消息显示中位耗时与时限内外笔数。数据库真机专项按 1、2、4、8 路展示 1 MB 消息，分开统计按时、晚到和超时。两站各带一份 report-help.js，构建时核对内容一致。小蓝圈白问号在桌面悬停时显示说明，触屏轻点展开或收起，支持键盘聚焦。

首页使用 [**Three.js**](https://threejs.org/) 绘制地球、通信连线和纸飞机。鼠标移入地球区域，纸飞机沿发光轨迹绕行一圈，约 2.2 秒后停回原位。停留时不重复，移出再进入可重播。暂停轮播或启用减少动态效果时，悬停不触发飞行。拖动地球可旋转视角，点击可放飞纸飞机。键盘聚焦地球后，可用方向键旋转、按 Home 复位、按回车或空格放飞。动画仅在当前页面播放。启用减少动态效果时，点击改为调整视角。页头、站点图标及咨询面板使用统一的[蓝色气泡纸飞机](../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)。

左侧首张展示「让沟通跨端接续」和三个入口，第二张展示「数据库与版本」。右侧地球和纸飞机保持原位。每 6.5 秒横向轮播一次，也可以点下方两条短线切换。悬停文案或展开数据库详情时暂停自动切换。鼠标按住或触屏横向拖动文案时暂停计时，松手时只要有横向主导的位移，即使只移动 1 个 CSS 像素，也按方向切换一组。点击、垂直滚动、拖选徽标文字和取消手势保留当前内容。松开或取消后重新计时。键盘聚焦文案时，按左右键切换，空格暂停或恢复动效。轮播离屏、页面隐藏、旋转地球或键盘聚焦文案时暂停自动切换。系统启用减少动态效果时，用户手动切换。

WebGL 2 不可用或上下文丢失时，首屏显示[静态地球](./Globe.svg)，文案仍可切换。上下文恢复后重新显示交互场景。

页头始终置顶，按正文顺序导航，窄屏收起到菜单。组名滚到页头下沿时停住，随本组末尾一起移出。「项目特色」直接跳到正文。点击「产品线」可选择七端概览、互动体验或版本与功能。「中间件」分为 JobsMobileDB 和 JobsIMKits。章节与顶栏使用同一翻译，构建时核对名称、顺序和锚点。主题和语言靠右排列，部署入口位于 Banner。主题仅有跟随系统、白天、黑夜。首次访问默认黑夜，已保存的旧版玻璃主题自动改为跟随系统，随系统明暗实时切换。语言支持十种语言和跟随浏览器偏好。选择保存在本机浏览器，切换时保留当前页面及已选择的操作系统和架构图。页面超出视口时，首尾箭头固定在右侧页头下方，右下角留给咨询入口。点击箭头立即到达页首或页尾。白色描边的圆形按钮内只显示方向箭头，读屏名称跟随语言设置。页首只显示下箭头，页中显示两个方向，页尾只显示上箭头。视口或内容变化后重新判定，整页可见时两键都隐藏。

首屏 Banner 在本实例的官网、后端管理和用户端三个 HTTPS 入口及其二维码均可用后，才一起显示三张码与标签。轮播时入口固定在 Banner 右下角，窄屏排列在横排文案下方并靠右。切到其他应用或标签页后保留已经校验的二维码，返回时后台复检。鼠标悬停或键盘聚焦时，当前二维码放大 8%，三张码的预览均优先在各自上方居中显示，标签和相邻二维码保持原位。移开鼠标或移走焦点后恢复，按 Esc 可关闭预览。缩略图和预览使用同一张由网关按当前 HTTPS 地址生成的品牌二维码，不含认证参数。地址过期、页面不可用或任一码加载失败时隐藏整组和预览，健康恢复后重新确认。[官网扫码入口要求](../.需求/IM需求明细表.md/IM需求明细表.md#website-deployment-qr)

<span id="engineering-score">**工程自评**</span>　从顶栏或「日常沟通」进入[评分明细](./index.html#engineering-score)。2026-12-22 复核 11 月至 12 月的回归记录，五项各含四个检查点，每点有对应通过记录得 5 分，待验得 0 分。总分 **75/100**。未满分项只高亮实得分，分母保持常规样式，展开可查看依据。抽查只覆盖表内场景，完整需求进度仍以[功能验收表](../.需求/IM功能验收表.md/IM功能验收表.md)为准。

| 分项 | 得分 | 计分依据 | 尚未计分 |
| --- | ---: | --- | --- |
| 消息与附件 | 20/20 | [双账号文本、原 ID 重试及浏览器附件](../.项目相关报告/测试/回归/20261118-全项目回归/README.md#evidence)、[Mac 跨页加载](../.测试/前端/MacOS/README.md) | 本组四项均有记录 |
| 身份与会话 | 15/20 | [iOS 改密](../.项目相关报告/测试/回归/20261118-全项目回归/README.md#evidence)、[Mac 草稿隔离](../.测试/前端/MacOS/README.md)、[Windows 换址清理](../.项目相关报告/资产盘点/README.md#desktop-debug-deployment) | [CLI 在 Windows、macOS 和 Linux 上的凭据存储](../.测试/CLI/README.md#auth-refresh) |
| 服务与恢复 | 15/20 | [隔离数据库回归、JetStream 重启读回、备份解密](../.项目相关报告/测试/回归/20261118-全项目回归/README.md#evidence) | 真实断电后恢复 |
| 移动端 | 15/20 | [iPhone 签名安装与启动](../.项目相关报告/测试/回归/20261118-工程交付修正/README.md)、[Android 仪器测试和鸿蒙双包编译](../.项目相关报告/测试/回归/20261118-全项目回归/README.md#evidence) | 鸿蒙真机收发 |
| 桌面与互通 | 10/20 | [Mac 登录窗口](../.测试/前端/MacOS/README.md#manual)、[Windows x64 交叉构建及 37 项离线检查](../.测试/前端/WindowsOS/README.md#offline) | [Windows x64 实机窗口交互](../.测试/前端/WindowsOS/README.md#windows)、同一版本七端互通。[VMware 核验记录](../.测试/前端/WindowsOS/README.md#vmware)单列，不额外计分 |

明细由[静态正文](./index.html#engineering-score)和[十语翻译](./translations.js)共同维护。调整时同步总分、分项、刻度、入口及[浏览器回归](../.测试/前端/项目官网/README.md#coverage)。公开页面链接[测试方法](../.测试/README.md)，详细回归记录仅供本地复核。

<span id="products">**产品线**</span>。选择页头「产品线 → 七端概览」或「多端接续 → 查看产品线」进入 `/website/#products`。移动端包括 iOS、Android 和 HarmonyOS，桌面端提供 MacOS 和 WindowsOS 两个原生试用版，另有浏览器 Web 和命令行 CLI。平台名称分别链接到对应工程的使用说明。鼠标移入或键盘聚焦[设备插画](./Src/product-scene.js)时，Three.js 展示多端通信与纸飞机航迹。失焦、移出、减少动效或无 WebGL 时显示原插画。「开发中」「规划中…」用蓝字白色对话气泡，基础版保留 HOT。下方可继续查看[管理工作台](../项目代码/大前端代码/PC／Web端代码/Web/README.md#admin-workbench)、自托管部署、JobsIMKits 和 JobsMobileDB。注册用户查询只在认证后的后台开放。产品线和版本规划分列，查阅无需登录，静态中文可在未启用脚本时阅读。

项目特色包括自托管、日常沟通、多端接续和独立宿主嵌入。点击「👉点我了解通信协议与弱网恢复」后，在 `/website/#communication` 查阅协议说明。五项通信说明的图标使用紧凑圆角底框，标题可打开[通信协议词条](https://baike.baidu.com/item/%E9%80%9A%E4%BF%A1%E5%8D%8F%E8%AE%AE)。三色 `FAQ` 在 `/website/#faq`，解释设备授权和历史可见范围、消息恢复、原单去重以及基础版一对一视频通话的 WebRTC 选型。网页标明已验端、私有 CA 信任与按实例配置的 TURN 条件。详细说明见[仓库 FAQ](../.需求/FAQ.md/FAQ.md)和[现行需求](../.需求/IM需求明细表.md/IM需求明细表.md#single-node-sync-webrtc)。

<span id="editions">**版本与功能**</span>　从顶栏进入[三期对照](./index.html#editions)。各分支展示同一份产品进度。宽屏并排列出三期，窄屏依次展开，默认显示全部内容。关闭脚本仍可阅读中文，不保存额外偏好。每期继承前一期，栏目列出新增范围。实际通过情况按[各端验收记录](../.需求/IM功能验收表.md/IM功能验收表.md#phase-gates)核对。

- **I 基础版**保留火焰 `HOT` 角标。日常聊天、一对一通话、自托管和用户管理仍在收尾测试。
- **II 标准版**标为「开发中」。[首批开发](../.需求/IM需求明细表.md/IM需求明细表.md#standard-first)包括网页一对一通话设备切换及弱网提示、免费会员等级继承和搜索与收藏的分页额度。后续计划单列外部登录与推送、多人通话、位置分享、协作自动化、宿主扩展及[部署监控、推荐码与限时管理授权](../.需求/IM需求明细表.md/IM需求明细表.md#standard-deployment-monitor)。管理权限未激活时仍可聊天。[屏幕共享和远程控制](../.需求/IM需求明细表.md/IM需求明细表.md#standard-remote-desktop)分别列出，观看者需要另获授权才能操作。
- **III 进阶版**标为「规划中...」。继承标准版，另列私密通信、高可用、组织与会议、资金服务和 AI 等选配方向。跨网与近距离设备通信仍为候选。

<span id="deployment-modes">**[本地调试模式与线上模式](./index.html#deployment)**</span>　从首页轮播下方或「项目特色 → 自己部署」进入。电脑并排比较，窄屏优先展示当前实例。调试默认同网直连，临时分享网页仍属调试。线上使用正式域名和公信证书。注册、登录、找回和修改密码共用实例的用户密码下限。本地调试至少 4 个字符，线上至少 15 个字符。两种模式的管理员登录规则见[部署说明](../部署/README.md#deployment-admin)。切换部署模式需要重新部署，账号和消息不会自动迁移。

[自托管构建](../项目代码/大前端代码/PC／Web端代码/Web/vite.config.ts)将已校验收据的模式交给[官网首页](./component-sites.mjs)，首屏显示当前模式，对照区标出「当前实例」。不根据域名判断，不向首页写入实例地址或标识。离线预览、静态发布和未配置实例的构建只显示对比入口。点按入口仅跳转，本页三期互动仍使用模拟数据。

`/website/#deployment` 的「后端部署流程一览」提供六个后端系统的部署流程。操作系统选择框随当前名称缩放，箭头留在边框内。图表上方右侧的「查看部署 README」打开当前系统的部署流程小节，初始为 MacOS。构建从各系统部署 README 的 `deployment-flow` 区块提取 [**Mermaid**](https://mermaid.js.org/) 源码。单独复制某个系统后，其他系统的图表取自本期 `offline.js` 中的已发布图表快照。脚本流程改变时更新对应 README，并核对[图表翻译](./translations.js)。[各系统部署说明](../部署/README.md#systems)

`/website/#architecture` 默认展示模块拓扑，可切换到消息发送与恢复、转发引用生命周期或 [JobsMobileDB 跨端架构](../README.md#jobs-mobile-db-architecture)。「查看图示」与下拉框靠左，「查看 README 原图」与上一节的「查看部署 README」右对齐，窄屏换行后仍靠右。图源来自根 README 的[模块与核心流程](../README.md#flows)。三处图表接近可视范围或通过锚点打开时按需加载本地渲染器。图表容器在首次加载和绘制期间显示加载状态，失败时可直接重试或打开 README 原图。浅色和深色主题均使用绿色矩形表示步骤、琥珀色菱形表示判断、蓝色圆柱表示存储，连线标签直接显示在画布上。部署流程默认从开头以便于阅读的比例展示，架构图默认展示全图。图表操作说明供辅助技术朗读。鼠标滚轮、中键上下拖动、双指捏合或聚焦后按 `+`、`-` 均可缩放，按 `0` 恢复初始视图。放大后在图内拖动查看细节。三处图表独立保存当前页面上的缩放状态，换图后复位。[共用视图](./diagram-viewport.js)

右下角默认显示 [JobsIMKits 蓝底白色耳麦](../项目代码/项目依赖/JobsIMKits/README.md#web)。悬停时耳麦图标向左滑，右侧露出当前语言的「联系我们」。移开鼠标收起，键盘聚焦也可展开，触屏可直接点圆形按钮。点击图标或展开文字均打开同一个 JobsIMKits 单聊面板，面板标题前显示 JobsIM Logo。访客可发文字或文件，在同一浏览器查看回复并下载附件。单条消息最多 9 个文件。访客附件从首块上传时计入当前来源，同一来源累计最多 1 GB。点击面板外、将焦点移出面板或按 Esc 可收起，重新打开恢复当前网页的未发送草稿。刷新清空草稿，已发送历史由服务端根据浏览器 Cookie 恢复。后台在「官网咨询」独立收件，由已认证管理员回复并处理附件。双方连续 7 天没有发送消息，系统清理会话、记录和文件。浏览器 Cookie 只对本实例的咨询接口生效。未连接 HTTPS 实例时显示暂不可用。[官网咨询要求](../.需求/IM需求明细表.md/IM需求明细表.md#website-contact-kits) · [服务接口](../项目代码/服务端代码/Go/接口契约/README.md#website-contact-implementation)

<span id="services">**后端微服务**</span>。从「项目特色 → 自己部署 → 后端微服务」或 `/website/#services` 查看十个角色的名称与职责。正文和[管理工作台](../项目代码/大前端代码/PC／Web端代码/Web/README.md#admin-workbench)共用[十语服务目录](./translations.js)。官网不请求监控接口，也不显示端口、内网地址或实例状态。

<span id="jobs-mobile-db"></span>

`/website/#jobs-mobile-db` 用离线笔记介绍 [JobsMobileDB](../项目代码/项目依赖/JobsMobileDB/README.md)。应用在一次 [**SQLite**](https://sqlite.org/) 事务中保存笔记、待同步任务和操作回执。重启后可按原操作 ID 核对提交结果。当前开发版只用明文样例做隔离测试，JobsIM 不使用 JobsMobileDB 保存聊天记录。[五端接入示例](../项目代码/项目依赖/JobsMobileDB/.接入示例/README.md)按端说明安装和读写。

JobsMobileDB 板块直接展示原生桥接和 [**WebAssembly**](https://webassembly.org/) 如何共用数据库核心。桌面端图示在介绍右侧，窄屏下紧接简介。板块与「内部架构」共用[同一张图](../README.md#jobs-mobile-db-architecture)，各自独立缩放。点击「查看大图」或访问 `/website/#jobs-mobile-db-architecture` 可在「内部架构」中打开并分享。切换语言或主题会保留选图，板块内始终显示 JobsMobileDB。

<span id="jobsim-kits"></span>

`/website/#jobsim-kits` 介绍[单聊与聊天室接入](../项目代码/项目依赖/JobsIMKits/README.md#native)。宿主应用管理权限与导航，可按订单或预约的有效期限制聊天使用时长。独立的 JobsIM 服务处理消息、附件和同步。

以[网页单聊语音](../项目代码/项目依赖/JobsIMKits/README.md#host-voice)为例，宿主可为一次咨询授权 15 分钟。计时从首次接听开始，挂断后继续，重拨时沿用剩余时间，到期自动挂断。实际时长由宿主授权决定。

使用 Node.js 22.12.0 或更高版本。先按 [Web 环境准备](../项目代码/大前端代码/PC／Web端代码/Web/Scripts/准备环境.command/README.md)安装 Mermaid。工程使用缓存软链接时，直接在 Web 目录执行 `npm ci` 会清理其目标目录。在本目录执行以下命令。

```sh
npm ci
npm run build
```

[构建脚本](./build.mjs)将[地球交互](./Src/earth.js)与[地球模型](./Src/globe.js)打包到 `earth.js`。正式站由 [Web 的 Vite 构建](../项目代码/大前端代码/PC／Web端代码/Web/vite.config.ts)收录场景包、[官网脚本](./website.js)、[翻译](./translations.js)、样式和静态资源。新增资源时同步核对[网关公开清单](../项目代码/服务端代码/Go/web.go)。改动场景源码后先重新打包，再构建 Web。

离线预览直接打开[唯一首页](./index.html)，移动时保留同目录的脚本、样式、图标及依赖许可。修改官网或图表源后，在本目录执行 `npm run build`，原地更新 `offline.js`、`earth.js`、`mermaid.min.js`、`Logo.svg` 和 `NOTICES.txt`。构建不另建首页或 `Dist/`。离线预览隐藏部署入口码，咨询面板显示服务暂不可用。[浏览器回归](../.测试/前端/项目官网/README.md) · [资产与验证范围](../.项目相关报告/资产盘点/README.md#website-2)

测试与正式环境均使用 HTTPS。默认浏览器打开前检查实际网址及本机信任。首次调试请从可信终端核对并导入本实例公开 CA，再用终端菜单重新打开。[部署说明](../部署/README.md#local-browser-trust)

## 二、<span id="databases">数据库与版本</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

下滑到版本说明末尾，可查看 iOS、Android、HarmonyOS、命令行、服务端、MacOS 和 WindowsOS 的[七枚双色徽标](../.项目相关报告/测试/前端/项目官网/各端技术徽标.png)。每个平台独占一行，列出实际导入的主要系统框架、SDK 模块或标准库包。iOS 通过 [JobsCallKit](../项目代码/大前端代码/移动端代码/iOS/README.md#system-calls) 接入 CallKit 和 PushKit，后者按签名及服务端配置启用。WindowsOS 列出 `using` 引入的系统命名空间。没有可列模块的平台省略整行。Web／H5 的 IndexedDB 信息保留在上方数据库表中。[窄屏](../.项目相关报告/测试/前端/项目官网/各端技术徽标-窄屏.png)在平台名下方显示模块，按名称换行。图形内嵌在[首页](./index.html#databases)，可直接选取文字，离线和禁用脚本时也能阅读。

在首页切换到第二张，或从「自己部署」点击「查看各端数据库与版本」。直接访问 `/website/#databases` 也能打开第二张。点击数据库名称展开版本来源和结构，更多信息可在页内纵向滚动。Web、移动端和命令行在本地数据库保存消息、待发队列和同步进度。JobsIMKits 由宿主选择本地存储。官网静态展示这些信息，无需登录或连接用户数据库。

首屏轮播和「多端接续」用十种语言介绍[两个独立的原生桌面试用版](../.需求/IM需求明细表.md/IM需求明细表.md#native-desktop)。两端均可保存偏好，登录会话仅保存在内存中，尚未接入本地业务数据库。官网单列说明桌面版的存储范围与技术选型。

- [MacOS 14+](../项目代码/大前端代码/PC／Web端代码/MacOS/JobsIM.xcodeproj/project.pbxproj) 使用 SwiftUI 和 AppKit。
- [WindowsOS](../项目代码/大前端代码/PC／Web端代码/WindowsOS/JobsIM.csproj) 使用 C#、.NET 11 和 WPF，发布目标为 `win-x64`。

| 平台 | 数据库 | 版本依据 |
| --- | --- | --- |
| Web／H5 | 浏览器提供的 [**IndexedDB**](https://developer.mozilla.org/zh-CN/docs/Web/API/IDBFactory/open) | [JobsIM 库结构版本 1](../项目代码/大前端代码/PC／Web端代码/Web/Src/StorageDatabase.ts)，与浏览器实现版本分开 |
| iOS | 系统 [**SQLite**](https://www.sqlite.org/) 3，具体版本随系统变化 | [GRDB.swift 7.11.1](../项目代码/大前端代码/移动端代码/iOS/Podfile.lock) 负责访问和[迁移](../项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsIMStorage/Core/IMLocalStore/IMLocalStore.swift) |
| Android | 内嵌 [SQLite 3.50.1](https://www.sqlite.org/releaselog/3_50_1.html) | [Room 2.8.5、AndroidX sqlite-bundled 2.7.1](../项目代码/大前端代码/移动端代码/Android/app/build.gradle.kts)，[库结构版本 10](../项目代码/大前端代码/移动端代码/Android/app/src/main/java/com/jobs/im/Store.kt) |
| HarmonyOS | 系统 [**RDB**](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-V3/database-relational-overview-0000001333640877-V3/) 使用 SQLite，具体版本随系统变化 | [本地库入口](../项目代码/大前端代码/移动端代码/HarmonyOS/entry/src/main/ets/Data/Store.ets)，[最低兼容 API 12、目标 API 24](../项目代码/大前端代码/移动端代码/HarmonyOS/build-profile.json5) |
| JobsMobileDB 0.1.0-dev · 隔离验证 | 随包 [**SQLite**](https://www.sqlite.org/) 3.53.0 | [各端独立样例](../项目代码/项目依赖/JobsMobileDB/.项目相关报告/独立示例/README.md)，不作为默认会话库 |
| 命令行 | 内嵌 SQLite 3.54.1 | [modernc.org/sqlite v1.62.0](../项目代码/大前端代码/CLI端代码/go.mod)，[库结构版本 4](../项目代码/大前端代码/CLI端代码/cmd/jobsim/store.go) |
| 服务端 | 新部署使用 [**PostgreSQL**](https://www.postgresql.org/) 19.x，已有 18.x 实例可沿用原版本 | [业务库和恢复日志库分别存放，主版本一致](../部署/README.md#tool-versions) |

升级依赖或调整库结构时，同步[官网正文](./index.html#databases)与[翻译](./translations.js)，重新执行[官网回归](../.测试/前端/Web/browser.cjs/website-databases.cjs)。Android 更新驱动后核对各架构 `libsqliteJni.so` 的 SQLite 源码标识，命令行更新驱动后核对锁定模块的 `lib/sqlite.go` 中的 `SQLITE_VERSION`。

<a id="🔚" href="#前言">返回前言</a>
