# JobsIM MacOS 原生桌面试用版

![Platform macOS](https://img.shields.io/badge/platform-macOS-2563eb)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、开始聊天](#start)
  - [添加其他账户与切换](#accounts)
- [二、偏好、会话与退出](#state)
- [三、从源码构建](#build)
- [四、项目配置支持](#configuration)
  - [安装与构建自动挂载脚本](#jobs-toc-heading-7)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：57（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

面向 [**MacOS**](https://www.apple.com/macos/) 14 及以上版本，支持 Apple 芯片和 Intel 处理器。使用 [**Swift**](https://www.swift.org/)、[**SwiftUI**](https://developer.apple.com/xcode/swiftui/) 与 [**AppKit**](https://developer.apple.com/documentation/appkit) 编写，直接连接[现有 JobsIM 网关](../../../服务端代码/Go/接口契约/README.md)。[桌面需求](../../../../.需求/IM需求明细表.md/IM需求明细表.md#native-desktop) · [测试](../../../../.测试/前端/MacOS/README.md) · [验证记录](../../../../.项目相关报告/资产盘点/README.md#native-desktop)

<span id="sealed-chat">**一对一与群聊默认强制端到端加密**</span>　仅用 HTTPS／WSS 时，服务器在连接终点能读取收到的正文。现在[发送设备](./Sources/JobsIMCore/IMClient/IMSealedChat.swift)先加密正文和附件，再把密文交给受保护的连接。每条消息使用独立的内容密钥，只为当前成员的已激活设备封装。接收端核对发送设备签名、会话和消息 ID 后解密。服务器仍可见会话成员、发送时间和消息大小等信息。

- 私钥按实例和账号保存在本机[钥匙串](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains)，不上传。首台设备登记后可用。新设备需要已激活的设备在「设备」页核对完整指纹并批准。首次通信按收到的设备列表建立信任，设备变化时请通过另一条可信渠道核对指纹。发现陌生设备时同时撤销其登录和加密设备资格。
- 成员缺少可用密钥或设备变动待核对时暂停发送。文字最多 16 KiB，单附件最多 256 KiB。重试复用原密文和原 ID，禁止改用明文。旧版云草稿、原地编辑和聊天文件直传已停用。
- 云端保存新消息密文，已列入收件名单的设备可以同步解密。新设备批准后可接收后续消息，不能自动解开此前历史。按 ⌘F 搜索本机已载入并解密的聊天记录。升级前的普通记录不会自动加密。设备被控制、私钥泄漏、对方另存或转发的副本仍有风险，当前版本没有前向保密。

## 一、<span id="start">开始聊天</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. 局域网联调打开 `Build/Debug/JobsIM Debug.app` 或解压 `JobsIM-MacOS-Debug.zip`。部署地址和公开证书自动注入。**调试连接（仅 Debug）** 默认收起，展开可核对来源、调整地址或导入证书。调试版与常规版可分别运行，偏好设置独立。当前应用仅作本机临时签名，未做开发者分发签名和公证。
2. 常规版打开 `Build/Release/JobsIM.app` 或解压 `JobsIM-MacOS.zip`。首次运行会打开 **登录设置**，之后可点齿轮修改。填写部署方提供的 HTTPS 地址，如 `https://im.example.org:8443`，不追加 `/api`。也可点 **导入** 选择 `connection.json`。自签实例还需选择已核实来源的 PEM 或 DER 根证书。保存时检查连接和实例，系统证书库保持原样。
3. 普通用户注册、登录、找回和修改密码共用当前实例的下限。调试实例至少 4 个字符，线上实例至少 15 个字符。管理员改密仍需至少 15 个字符。登录时可勾选 **记住密码**。下次点击用户名可查找历史账号，选择后仍需点击 **登录**。按服务器要求输入动态验证码。忘记密码时，输入用户名并点 **找回密码**，按脱敏提示补全已验证的邮箱或手机号。匹配后发送验证码，验证通过才能设置并确认新密码，成功后重新登录。仅开启模拟短信或两种绑定都关闭时，无需输入账号即可转客服。手机找回要求实例同时声明 `sms_otp` 和 `sms_recovery`。没有可用验证方式时，浏览器会打开当前服务器的客服会话。核对或撤销已有注销申请可点 **账号注销**。
4. 按 **⌘N** 打开新建会话，搜索用户名，发送好友申请。对方可在 **联系人** 页同意。点击联系人发起私聊，在联系人行或单聊右上角点 **…** 可设星标、拉黑、解除拉黑或确认删除好友。建群时填写群名并至少选择两位好友。
5. 左栏搜索会话名或联系人。按 **⌘Return** 发送文字，点回形针选取文件并核对收件人。单文件上限 256 KiB。点击收到的附件选择保存位置。
6. **⌘F** 搜索当前已加载的聊天记录。滚动到顶部可加载更早的消息。右键可复制文字，在服务端允许的时限内可撤回自己的消息。**⌘R** 手动刷新。发送结果不明时用原消息上的重试按钮核对，避免另发一条。

### <span id="accounts">添加其他账户与切换</span>

点左上角头像或用户名旁的下拉箭头打开 **切换账号**。蓝色勾号标出当前账号。

- 点列表末尾的 **添加其他账户**，在同一受信服务上登录或注册。可使用现有的登录历史、动态验证码和找回密码功能。登录按钮下方的 **返回应用** 可直接回到原账号。注册或找回密码时先切回登录页。
- 点其他账号行，核验身份成功后显示对应的会话、草稿和待发项。网络错误保留原工作区，恢复后可重试。目标登录失效时通过 **添加其他账户** 重新登录。再次登录同一账号只显示一行。
- 点其他账号右侧的 **ⓧ** 并确认，只在本机切换列表隐藏它，登录历史和其他设备不变。点当前账号右侧的退出图标并确认，只退出当前账号，回到登录页，不自动切到其他账号。

## 二、<span id="state">偏好、会话与退出</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 内容 | 行为和生命周期 |
| --- | --- |
| 窗口 | 单主窗口，默认 1040 × 710，最小 830 × 590。工具栏可切换十种语言、跟随系统、浅色、深色或液态玻璃，旧系统和辅助显示设置按可用材质回退 |
| 登录品牌区 | [纸飞机预览](../../../../.项目相关报告/资产盘点/原生桌面/JobsIM-Flight.mp4)。每次进入登录页播放一次，1.2 秒内完成小范围环绕，中心停稳后蓝色气泡才淡入。切换注册或找回密码时不重播。减少动态效果或高对比度时保持静止 |
| 偏好 | 点左下角 **设置** 或按 **⌘,**。语言、外观默认跟随系统，文字大小默认标准。系统偏好另存上次成功连接的地址，Debug 以本轮部署资料为准 |
| 提醒 | 默认关闭，按实例、恢复轮次和账号保存开关。允许通知后，仅在应用不活跃且当前聊天同步到新消息时提醒。正文预览另行开启，关闭提醒时一起关闭 |
| 用户档案、隐私 | 在「联系方式」新增、修改、删除邮箱和电话，绑定后显示「已验证」。修改后须重新核验。电话验证依赖短信通道。还可修改昵称、签名、生日和地址。用户名搜索、进群确认和城市共享以服务器回执为准。开启共享时请求一次定位，提交城市及取整到 0.1 度的坐标，关闭时撤回服务器记录 |
| 登录设备、账号安全 | 在设备列表核对登录时间和到期时间，确认后可撤销其他设备。登录后输入新密码并确认，管理员还需动态码。成功后重新登录。生成新恢复码需要已记住密码并验证设备所有者，旧码会失效，新码仅本次显示 |
| 账号注销 | 在 **设置 → 账号安全** 输入当前密码，仔细核对账号后再确认。申请受理会退出全部设备。在原机登录页选择 **账号注销**，输入用户名、点 **重新加载** 查看本机记录。原密码可核对原申请，查询和撤销会重新验明本人。恢复码用后即失效。撤销以服务器截止时间为准，完成后需重新登录 |
| 我的举报 | 选择好友、填写原因并确认提交。可刷新查看本人举报记录与处理状态 |
| 数据工具 | 可导出账号目录或本机已加载的消息文本 JSON。正式导出可申请、核对原任务、下载 ZIP 和取消。按账号、实例及恢复轮次保存本机请求编号，不保存下载凭证。归档另存后由你保管 |
| [手机区号](./Sources/Desktop/IMDialingField.swift) | 注册后绑定、档案联系方式和手机找回都能点按独立区号按钮，按国家或地区名、区号、旗帜、地区代码筛选。默认使用系统地区，识别失败时使用中国 `+86`。粘贴 `+` 或 `00` 开头的完整国际号码自动拆分。切换区号后，旧验证码失效，已有倒计时继续。新号码按 E.164 格式提交 |
| 登录 | 登录缺少账号或密码时不可提交。注册时按开关在确认密码下方显示五位图形码，可点图刷新。注册成功后，若实例已开启邮箱或手机绑定，可选择进入[账户身份绑定](./Sources/Desktop/IdentityBinding.swift)或稍后在档案中完成。邮箱前缀与域名分别输入。获取验证码后显示输入框，重发至少间隔 60 秒。模拟流程可输入任意非空字符，完成后提示「号码已保存，未验证」。找回时按脱敏提示填写已验证的地址，服务端匹配后再发码。开关关闭或没有可用绑定时在浏览器打开当前实例的客服会话。成功登录后用户名存入本机钥匙串。记住密码默认关闭，明确勾选后才保存密码。历史按应用安装、实例、恢复轮次、地址和证书信任范围隔离。取消勾选、修改密码或成功找回后清除旧密码。会话凭据和手选证书仅在内存中，点击 **退出登录** 清空当前会话并请求服务端撤销 |
| [多账号](#accounts) | 同一连接下的每个账号独立保留会话、草稿和待发项。切换后原账号停止轮询和提醒，释放在线租约。发送中的回包仍归发起账号。关闭进程后不保留登录会话、聊天内容及本机草稿，重新打开需主动登录 |
| 联系人 | 星标保存在本机用户偏好中，按登录范围和账号隔离。星标朋友置顶分组，删除联系人时清除对应星标。拉黑状态以服务端为准，解除拉黑后可再操作好友关系 |
| 在线状态 | 工作区前台立即上线，每 30 秒续期。进入后台、关闭工作区或退出时尝试释放。进程被强行结束或失联时由服务端按 90 秒租期过期。联系人列表仅对服务端许可的好友显示在线或离线，未知状态不显示 |
| 刷新 | 工作区打开时，每轮间隔约 3 秒刷新会话和当前聊天，目录约每 5 轮检查一次。会话列表请求失败时延至约 6 秒重试，离开工作区停止轮询 |
| 消息 | 输入和待发项按会话保存在内存。草稿仅留在本机。未核对的请求请在退出或结束进程前处理。当前无本地业务数据库、持久发件箱、远程推送及音视频通话，未写入设备耐久收讫 |

## 三、<span id="build">从源码构建</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录使用 [**Xcode**](https://developer.apple.com/xcode/) 打开 [JobsIM.xcodeproj](./JobsIM.xcodeproj/project.pbxproj)，选择 JobsIM 和本机运行。工程使用 Swift 6，构建阶段引用同仓库 [iOS 语言资源](../../移动端代码/iOS/JobsIM/Resource/) 和本端的补充文案，应用包内含所需资源。复现通用包可运行以下命令。

```zsh
xcodebuild -project JobsIM.xcodeproj -scheme JobsIM -configuration Release \
  -destination 'generic/platform=macOS' 'ARCHS=arm64 x86_64' ONLY_ACTIVE_ARCH=NO \
  CONFIGURATION_BUILD_DIR="$PWD/Build/Release" build
codesign --verify --strict Build/Release/JobsIM.app
lipo -archs Build/Release/JobsIM.app/Contents/MacOS/JobsIM
ditto -c -k --keepParent Build/Release/JobsIM.app Build/JobsIM-MacOS.zip
```

[浅色会话预览](../../../../.项目相关报告/资产盘点/原生桌面/MacOS-浅色.png) · [深色会话预览](../../../../.项目相关报告/资产盘点/原生桌面/MacOS-深色.png)。预览使用隔离账号和 AppKit 离屏渲染。

## 四、<span id="configuration">项目配置支持</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">安装与构建自动挂载脚本</span><!-- jobs-toc:heading-end -->

先按[部署说明](../../../../部署/README.md)启动服务。在本目录选择 Xcode 的 Debug 配置运行，或执行以下命令生成通用调试包。

```zsh
xcodebuild -project JobsIM.xcodeproj -scheme JobsIM -configuration Debug \
  -destination 'generic/platform=macOS' 'ARCHS=arm64 x86_64' ONLY_ACTIVE_ARCH=NO \
  CONFIGURATION_BUILD_DIR="$PWD/Build/Debug" build
codesign --verify --strict 'Build/Debug/JobsIM Debug.app'
ditto -c -k --keepParent 'Build/Debug/JobsIM Debug.app' Build/JobsIM-MacOS-Debug.zip
```

- JobsIM 目标的「JobsIM 部署资料」阶段每次编译前同步调用[本端脚本](./Scripts/EmbedDeployment.rb)。脚本先清理两项旧资源。Release 到此结束。Debug 使用系统 Ruby 和 OpenSSL，复用 [iOS 收据校验](../../移动端代码/iOS/Scripts/EmbedDeployment.rb)。日志在 Xcode 构建报告或当前终端。无安装钩子，无需安装 Pod。
- 默认按当前仓库的实例引用读取 `frontend-build.json`。构建和本机刷新均识别 `~/Library/Application Support/` 下的 `JobsSoftwareProjects/IMServer/Instances/<实例 ID>` 和旧址 `JobsIM/Instances/<实例 ID>`。两处同 ID 时停止自动选择。另建实例后需重新构建 Debug 应用。可用 `JOBS_IM_DEPLOY_STATE` 指向部署状态目录，或用 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 指定收据文件。后者优先。局域网调试默认读取相邻 `TLS/ca.crt`，也可通过 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE` 指定公开 CA。不得提供私钥。
- Debug 应用资源内仅生成公开的 `部署地址.json` 和局域网需要的 `信任证书.crt`。局域网调试只接受带端口的私有 IPv4 HTTPS 根地址，公网收据走系统信任。资料缺失或校验失败会阻断构建。仅隔离测试可在未指定上述三个参数时设置 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1`，保留手动入口。
- [调试连接](./Sources/Desktop/DebugDeployment.swift)在启动及登录页空闲返回前台时核对本机同一实例的公开资料。手动编辑后不会自动覆盖，改址会清除关联证书和密码。提交凭据前验证 TLS 与部署 ID。迁移时保留整个应用包，其他电脑使用包内资料，地址变化后可重新构建。调试包仅供有权访问该实例的开发设备使用。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>我是有底线的➤点我回到首页</b></a>
