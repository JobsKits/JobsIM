# JobsIM MacOS 客户端验证

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、编译和本机检查](#offline)
- [二、隔离服务](#live)
- [三、调试注入与纸飞机](#deployment)
- [四、窗口核验](#manual)
  - [登录与联系人核验](#jobs-toc-heading-6)
  - [设置与云草稿核验](#jobs-toc-heading-7)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：68（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[客户端](../../../项目代码/大前端代码/PC／Web端代码/MacOS/README.md) · [资产与验证范围](../../../.项目相关报告/资产盘点/README.md#native-desktop)。使用 [**Xcode**](https://developer.apple.com/xcode/) 的 Swift 工具链，在本目录用 zsh 执行。

## 一、<span id="offline">编译和本机检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[外观用例](./IMAppearanceTests.swift)对照 iOS 资源检查十语区域匹配、密码与恢复提示、繁体主题名。[网络层用例](./IMCoreTests.swift)和[登录用例](./IMLoginTests.swift)默认只做本地检查。网络层还校验注册图形码、绑定挑战、模拟短信应答字段及 245 个地区的号码往返转换、地区回退和跨语言搜索。登录用例检查调试、线上、未知下限及管理员改密边界，使用随机实例和独立钥匙串记录，结束时清除测试记录。[会话用例](./IMDesktopTests.swift)使用应用本身的服务器配置和会话状态，不需要在桌面输入账号。

```zsh
sources=../../../项目代码/大前端代码/PC／Web端代码/MacOS/Sources
out="$(mktemp -d)"
swiftFlags=(-swift-version 6 -parse-as-library -warnings-as-errors -target "$(uname -m)-apple-macos14.0")
xcrun swiftc "${swiftFlags[@]}" -D JOBS_IM_SEALED_TEST "$sources"/JobsIMCore/JSON{Decoder,Encoder}/*.swift \
  "$sources"/JobsIMCore/IMClient/IMSealedChat.swift IMSealedChatTests.swift -o "$out/SealedTests"
"$out/SealedTests"
xcrun swiftc "${swiftFlags[@]}" "$sources"/JobsIMCore/**/*.swift IMCoreTests.swift -o "$out/CoreTests"
xcrun swiftc "${swiftFlags[@]}" "$sources"/JobsIMCore/**/*.swift IMLoginTests.swift -o "$out/LoginTests"
xcrun swiftc "${swiftFlags[@]}" "$sources"/JobsIMCore/**/*.swift \
  "$sources"/Desktop/{ChatSession,DesktopError,ServerProfile,DesktopAccounts/DesktopAccounts}.swift IMDesktopTests.swift -o "$out/DesktopTests"
xcrun swiftc "${swiftFlags[@]}" "$sources"/JobsIMCore/IMClientError/IMClientError.swift \
  "$sources"/Desktop/{DesktopError,Preferences}.swift IMAppearanceTests.swift -o "$out/AppearanceTests"
"$out/AppearanceTests" "$PWD/../../../项目代码/大前端代码/移动端代码/iOS/JobsIM/Resource"
env -u JOBS_IM_TEST_ORIGIN -u JOBS_IM_TEST_CA "$out/CoreTests"
env -u JOBS_IM_TEST_ORIGIN -u JOBS_IM_TEST_CA "$out/LoginTests"
```

[端到端加密用例](./IMSealedChatTests.swift)以临时密钥验证与 iOS 共用的实现，覆盖双人和三人收发、256 KiB 附件、发送者和会话绑定、伪装密文的旧原单、缺员拒发与新增设备核对。编译标记只用于该测试。应用构建使用实际钥匙串，需另验重启、切换账号、换机审批与撤销。

本机检查拒绝非 HTTPS、带用户信息或路径的地址、无效证书及未登录访问。

## 二、<span id="live">隔离服务</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

仅在可销毁的注册开放实例执行。需要 127.0.0.1 上高于 1024 的独立 HTTPS 端口和系统未信任的测试 CA 公钥证书。测试会创建临时用户、联系人、群聊、消息和附件。请勿输入日常部署地址。

```zsh
read 'origin?隔离 HTTPS 回环地址 '
read 'ca?隔离 CA 公钥证书路径 '
JOBS_IM_TEST_ORIGIN="$origin" JOBS_IM_TEST_CA="$ca" "$out/CoreTests"
JOBS_IM_TEST_ORIGIN="$origin" JOBS_IM_TEST_CA="$ca" "$out/LoginTests"
JOBS_IM_TEST_ORIGIN="$origin" JOBS_IM_TEST_CA="$ca" "$out/DesktopTests"
```

- 网络层核对实例身份、证书拒绝、登录和注册重试、令牌刷新、三账号私聊与群聊、重复请求、跨页历史和旧消息撤回、群聊附件解密和字节比对、退出重登。
- 登录核对钥匙串范围、账号 ID 匹配、记住及取消保存、凭据发送前的实例身份检查、恢复码签发、拒绝错误码、低于实例下限时保留恢复码、按实例最短密码有效找回、原请求重试和重新登录。
- 桌面会话核对双账号好友申请、前后台上线与释放、非好友和拉黑可见范围、本机星标、解除拉黑及删除好友。另验发送权限、超长输入保留、切换会话时的草稿归属、收件去重、撤回和退出清理。
- [多账号](../../../项目代码/大前端代码/PC／Web端代码/MacOS/README.md#accounts)另建三个随机账号。核对添加失败保留、信任配置变更拒绝、切换后的待发回包、草稿与提醒回调隔离，确认原账号释放在线租约。隐藏非当前账号后重新登录，验证去重与原工作区保留。由第二台模拟设备撤销目标会话，验证原账号仍有效。退出当前账号后检查没有自动切换。
- 结果分开记录。未设置测试变量时，网络层会提示跳过联调，桌面会话用例返回失败。

## 三、<span id="deployment">调试注入与纸飞机</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

先在同一工作副本按[应用说明](../../../项目代码/大前端代码/PC／Web端代码/MacOS/README.md#configuration)构建局域网 Debug 及常规 Release。下列命令在本测试目录运行。[程序](./IMDeploymentTests.swift)默认在临时目录核对打包资源、新旧实例目录、同 ID 冲突、显式目录优先、换址与证书错误、跨实例拒绝、系统信任、发布包隔离及纸飞机轨迹。末尾追加 `--probe` 才会连接调试包中的实例，读取启动信息、核验部署身份和错误 ID 拒绝，不提交账号密码。

```zsh
mac=../../../项目代码/大前端代码/PC／Web端代码/MacOS
out="$(mktemp -d)"
xcrun swiftc -swift-version 6 -D DEBUG -warnings-as-errors -parse-as-library \
  -target "$(uname -m)-apple-macos14.0" "$mac"/Sources/JobsIMCore/**/*.swift \
  "$mac"/Sources/Desktop/{Appearance,NSImage+Make,FlightMark,DebugDeployment,ServerProfile}.swift \
  IMDeploymentTests.swift -o "$out/DeploymentTests"
"$out/DeploymentTests" "$mac/Build/Debug/JobsIM Debug.app" "$mac/Build/Release/JobsIM.app"
```

## 四、<span id="manual">窗口核验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

使用[通用包](../../../项目代码/大前端代码/PC／Web端代码/MacOS/README.md#build)在目标机运行。检查同一应用重复启动、最小窗口、浅深色与语言切换、登录注册、好友申请、建群、键盘发送、长历史滚动和附件选择。断网后核对失败环节，恢复后检查原消息只出现一次。退出后检查账号内容已清除。构建、程序联调、离屏渲染和实际点击分别记录。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">登录与联系人核验</span><!-- jobs-toc:heading-end -->

2026-12-19 的多账号检查在 MacOS 使用独立 HTTPS 回环实例和临时账号，网络、登录、桌面会话及部署资料检查均通过。登录及找回密码在信任范围不符时拒绝发送凭据。左上角入口、账号弹层和添加表单在浅深色下以 AppKit 离屏渲染，十种语言的新增资源随两种包完成核验。真实窗口连贯点击、弹层焦点、通知权限和 Intel 设备仍待实测。

2026-12-19 在本机打开 Debug 和 Release 窗口。Debug 初始收起「调试连接」，展开后可见自动注入的 HTTPS 地址和 `ca.crt`，收起后切换注册再返回登录，分组仍收起。「记住密码」默认未勾选。点「忘记密码」可进入账号恢复码表单，显示新密码与确认密码，返回后恢复登录页。Release 可打开和取消独立登录设置，登录表单不显示调试分组。这次窗口检查未提交账号或修改密码。

| 操作 | 预期 |
| --- | --- |
| 冷启动 Debug，切换到注册再回到登录 | 调试连接默认折叠，展开才显示注入地址和证书。纸飞机在 1.2 秒内完成环绕和落位，停稳后才出现蓝底，切换模式不重播 |
| 打开常规版 | 登录页没有调试分组，首次通过登录设置配置可信连接。更换地址或证书后旧密码不再回填 |
| 勾选记住密码并成功登录，再退出 | 点击用户名可下拉筛选。选择记录只回填，不提交。取消勾选后再次选择只有账号，密码为空 |
| 用恢复码找回密码 | 错误码显示失败，有效码返回登录，旧密码清除。管理员重置凭据单独验证 |
| 左上角点头像 → 添加其他账户 | 末项可达，原账号有选中标记。登录卡片的「返回应用」及 Esc 保留原工作区。切至注册或找回密码再回登录仍可返回 |
| 切换有不同草稿的两个账号 | 先核验目标身份，成功后只显示目标会话。断网和目标凭据失效时原账号仍可操作。切回后原草稿和发送状态保留 |
| 分别取消、确认移除条目及退出当前 | 取消不改变列表或会话。确认移除非当前条目只隐藏该行。确认退出当前回到登录页，即使还有其他账号也不自动切入 |
| 开关星标、拉黑与解除，取消删除 | 联系人分组更新。聊天设置可再次解除拉黑。取消删除不会改变好友关系 |
| 双方切换前后台 | 前台联系人能看到对方状态。关闭工作区后释放租约，看不到的状态保持空白 |

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">设置与云草稿核验</span><!-- jobs-toc:heading-end -->

在隔离实例使用两个临时账号与不同设备。单独记录服务器回执、系统授权、应用显示和实际导出文件。

| 操作 | 预期 |
| --- | --- |
| 按 **⌘,**，切换外观、语言和字号 | 设置分栏可操作，聊天文字和输入区响应字号。重新启动后保留偏好 |
| 修改昵称、生日、签名、地址，增删电话和邮箱 | 重新打开后结果与服务器一致，当前账号显示新昵称 |
| 更改用户名搜索和邀请确认，开启并撤回城市共享 | 修改有服务器回执。拒绝系统定位授权时不可显示为已开启 |
| 经系统授权开启本机提醒，切换正文预览 | 首次载入和翻阅历史均不通知。应用不活跃时当前聊天有新消息才提醒，关闭预览后看不到正文 |
| 撤销其他设备、改密、生成恢复码 | 不可直接撤销当前设备，旧密码失效，新密码能登录。恢复码仅在设备验证后显示一次 |
| 仅使用临时账号申请注销，在登录页核对、查询并撤销 | 原请求查不到时不可用登录页新建申请。冷静期内重新验证身份，撤销后复查为已撤销，再以原密码重新登录。授权过期或结果未知时，不可重用证明或换编号重发 |
| 提交临时好友举报、申请个人数据导出 | 举报列表可查。重试沿用请求号，ZIP 下载前复核状态，取消后不可再获取下载票据。本机 JSON 与正式 ZIP 分开核验 |
| 本机草稿与设备审批 | 输入草稿不得发送到服务器。新设备先处于待核对状态，旧设备批准后才接收后续消息 |

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>我是有底线的➤点我回到首页</b></a>
