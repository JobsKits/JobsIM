# <span id="前言">登录门与认证卡片</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、界面与背景](#appearance)
- [二、凭据、连接与演示边界](#credentials)
- [三、验证与标识](#checks)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[IMAuthVC](./IMAuthVC.swift)负责登录、注册、找回密码和原认证未知结果。[全局设置](../IMAuthSettingsVC/README.md)由右上角齿轮打开。界面使用 [**UIKit**](https://developer.apple.com/documentation/uikit) 与 [**SnapKit**](https://github.com/SnapKit/SnapKit)，沿用同一表单和 64pt 实心侧栏换位的 AppDoor Style1 动画。

## 一、<span id="appearance">界面与背景</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

首次进入时，卡片从中心放大到 110%，再回到原尺寸，全程 1 秒。登录和注册的纸飞机标志用 0.85 秒向右上方飞起并归位，切换到这两个页面时播放一次。输入文字和从设置返回不会重播。开启系统「减少动态效果」时直接显示静态卡片和标志。

主标题18pt、输入14pt、辅助12pt，实色切换侧轨文字18pt，并沿用应用字号调整；标题在不含侧栏的表单内容区居中。登录、注册和找回密码共用主按钮下的居中页脚。未连接时显示「请先连接你的服务器」。卡片超出可用高度时上下滚动，取消回弹，键盘弹出时保持焦点可见。密码及确认密码末端的眼睛分别控制显示，睁眼表示明文、闭眼表示掩码。眼睛及记住密码圆形图标视觉 18～20pt，触控区至少 44×44pt。操作文案随下一次行为变化。点按输入区域外时收起键盘，经点按的按钮也照常执行。账号、输入文字、背景和描边使用成对的明暗语义色。

[IMAuthBackgroundView](./IMAuthBackgroundView.swift)默认读取打包的[山湖图片](../../Resource/AuthMedia/AuthBackground.jpg)，兼容 `AuthMedia/` 子目录及构建资源平铺；[ImageIO工厂](../Factories/UIImage/IMAuthThumbnail+Make.swift)直接从URL缩采样至最长边1600，避免先解码完整4226×2847图。素材出处与许可由项目资产文档统一维护。

背景也可在源码配置为 `.image(named:)` 资产图或 `.video(name:fileExtension:posterNamed:)` 打包视频。视频静音循环，离开登录页、进入后台或开启减少动态效果时暂停；保留静态海报，不下载外部视频。中间表单使用系统薄毛玻璃及受控半透明底色；开启减少透明度时使用实底。左右切换侧栏始终保持品牌实色。

## 二、<span id="credentials">凭据、连接与演示边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

点用户名输入框时，[历史账户下拉框](./IMAuthUsernameSuggestions.swift)会锚定在输入框下沿，最多显示四行，其余可滚动。输入关键字会筛选并高亮匹配文字，选择结果时保留原用户名大小写。这里复用 Swift Demo 中的 [**FSPopoverView**](https://github.com/lifution/FSPopoverView)，将下拉框放在键盘上方的可用区域。

密码下方左侧为默认关闭的空／实圆“记住密码”，右侧为找回密码，两者与密码框左右边缘对应。历史用户名来自当前安装内成功登录的记录，须与已验证的服务器地址、部署身份、信任指纹及恢复代际匹配。删除 App 后，即使旧钥匙串项仍存在，新安装也无法读取这份应用历史。iOS 系统密码自动填充仍由系统管理。选择历史用户名时仅填入该账户曾主动保存的密码，仍需手动登录。取消勾选立即忘记密码并保留用户名，忘记失败会恢复勾选并显示错误。只有登录成功、连接档案与提交时一致且当前验证凭据匹配时才保存。账号注销完成后按 UID 精确清除本人全部历史记录，旧无 UID 记录按已核验注销原单的用户名兼容清理。

登录使用当前已验证的部署。旧演示连接的升级处理见[登录设置](../IMAuthSettingsVC/README.md#demo)。OTP 字段只在服务端发出明确挑战后显示。启动时缺少服务器或健康检查失败，会进入全局设置，显示「登录设置」分组。健康时保留登录门，齿轮打开基础设置及主动修改服务器地址的入口。

切换实例后清理输入、OTP 和请求签名，再读取新连接档案候选。提交捕获模式、请求号及连接上下文，执行中禁用表单和切换入口。登录名存在原未决改密或注销时才显示「重新验证身份」，按原绑定及证明流程核对旧结果。注册页仅在密码不合规时于对应输入框上方显示红字，并给该输入框添加红框。聚焦确认密码时立即校验首栏，清空输入可消除警告。用户名或密码为空时登录按钮置灰。空输入框内显示图标，输入后随占位文字隐藏。普通用户[注册、登录和找回密码](../../Services/IMSession/IMSession.swift)及[修改本人密码](../../Services/IMPasswordChangeService/IMPasswordChangeService.swift)共用实例下限。调试实例至少 4 个 Unicode 标量，线上实例至少 15 个。连接前，随包调试地址、实例身份和公开 CA 与当前配置匹配时，输入框先按 4 个标量提示。打开注册时会重试连接，验真后两栏和按钮使用服务端声明，声明异常或缺失时用 15。注册、找回和新建改密请求前再次核对实例规则。管理员改密仍至少 15 个标量。长度以 NFC 处理后的文本为准，最多 128 个标量和 512 UTF-8 字节。

实例开启 `registration_captcha` 后，「密码二次确认」下方出现[图形码](./IMRegistrationCaptcha.swift)。左侧「验证码」填写五位数字，保留前导零。右侧图片占整行宽度的 41%。[密码框](./IMAuthTextField.swift)为空时收起清除按钮并让出位置，输入时清除和显隐按钮各保留 44 × 44 pt 的触控区。

首次取图向 `POST /api/auth/captcha` 发送 `{"previousId":""}`，再次取图携带上一题编号。`JobsSwiftGraphicCaptcha` 只显示服务端图片。点图立即换题，按服务端 `expiresAt` 到期静默刷新，清空旧答案，保留账号和密码。页面离开、进入后台或提交时暂停计时，恢复后按原截止时间重新检查。加载失败时点击重试图标。

`email_otp` 与 `sms_otp` 任一开启，注册成功后才询问是否继续[账户身份绑定](./IMIdentityBindingVC.swift)。可选稍后办理，也可在「个人中心 → 我的档案 → 联系方式」修改。绑定页仅显示已开启方式，点右上方问号查看用途。邮箱前缀和域名分别输入，发送后展开左侧验证码框。右侧用 `JobsCountdownButton` 倒计时 60 秒。启用手机绑定后，模拟流程可输入任意非空字符，完成后提示「号码已保存，未验证」。

[区号选择](./IMDialingPickerVC.swift)用于注册后的手机绑定、我的档案里新增或编辑手机号，以及手机找回。默认跟随系统地区，无法识别时选中国 `+86`。点击手机号左侧独立按钮，可按国家或地区名、区号、旗帜和地区代码筛选 245 项。每一行显示旗帜、本地化名称和区号。粘贴 `+81 90 1234 5678` 或 `0081 90 1234 5678` 时，[号码处理](./IMDialingRegion.swift)自动拆分区号与本地号码。切换地区后须重新验证，原倒计时继续。向服务端提交的号码保持 E.164 格式，编辑旧记录时保留原值用于定位。

找回密码时选择可用且已验证的联系方式，客户端显示脱敏提示，完整输入由服务器匹配后才发码。仅开启模拟短信时，用户无需输入账号即可转客服。手机找回要求实例同时声明 `sms_otp` 和 `sms_recovery`。没有可用方式时进入[应用内客服](./IMVisitorSupportVC.swift)。访客会话独立于登录凭据，只允许当前受信实例的客服页面，关闭后回到登录页。

## 三、<span id="checks">验证与标识</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

当前认证、服务器健康预检和全局设置验收见[资产盘点](../../../../../../../.项目相关报告/资产盘点/README.md)。冻结测试保留手势、44pt 触控、Next 键盘、卡片深浅外观及专用演示登录证据。真实管理员 MFA、原未决操作、视频实播和完整 iPhone 交互待验收。[冻结测试报告](../../../../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/README.md)

主要可访问标识：`auth.settings`、`auth.cardTitle`、`auth.modeSwitch`、`auth.username`、`auth.password`、`auth.confirmPassword`、`auth.captchaCode`、`auth.captchaImage`、`auth.recovery.country`、`binding.country`、`profile.contact.country`、`jobs.country.search`、`jobs.country.list`、`auth.password.visibility`、`auth.confirmPassword.visibility`、`auth.rememberPassword`、`auth.recover`、`auth.primary`。所有新增文字集中维护十种 `Localizable.strings`，不修改第三方 Pods。

<a id="🔚" href="#前言">返回前言</a>
