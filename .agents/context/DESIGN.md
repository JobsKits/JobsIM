# <span id="前言">JobsIM 界面设计</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、用途与来源](#purpose)
- [二、设计变量](#tokens)
- [三、状态与验证](#states)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## 一、<span id="purpose">用途与来源</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

Operate：日常沟通应用。产品和当前阶段依据现有需求及用户明确的原生优先授权。视觉参数为Codex可逆工程默认，不记为用户逐项审批。

实际采用jobs-frontend-experience组织任务闭环；ui-ux-pro-max提取原生触点、可见焦点、主题与状态；frontend-design明确色彩／字体／布局；impeccable context及craft-floor用于克制的操作界面和实际截图；web-design-guidelines用于语义、焦点、错误及输入检查。检索工具的营销Hero建议不适用于聊天工作区。方向seed为seed:a0240c8d2089656b，第5候选采用安静的对话工作台：熟悉导航、信息节奏和清晰消息层次，视觉服务日常操作。

## 二、<span id="tokens">设计变量</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 主色#287C66，浅色底#F5F7F4、白面#FFFFFF、正文#263A34；深色底#18201C、面#202A26、正文#E2ECE5、主色#91CFB7。
- Web自托管Source Sans 3，中文及藏文走系统字体回退；原生各自采用平台文字语义和缩放。
- 原生移动端以各操作系统的系统字库和语言回退为基础。一级导航、列表标题、消息正文、解释与时间保持一致的体量差，App 字号偏好与系统放大共同生效。沿用松绿主题、原生控件和现有交互。见 [iOS](../../代码/项目代码/项目代码/iOS/DESIGN.md)、[Android](../../代码/项目代码/项目代码/Android/DESIGN.md)及[鸿蒙](../../代码/项目代码/项目代码/HarmonyOS/DESIGN.md)。
- Desktop为76px导航／320px会话／弹性消息；小屏按会话列表→消息重组，保留原生平台返回行为。
- 图标先查询iconfont，页面未能取得可核授权资源；Web复用官方Lucide(ISC)本地构建，各原生端用系统／Material图标。[品牌图标](../../代码/项目代码/项目代码/Web/Public/Logo.svg)为蓝色渐变气泡内的白色纸飞机，姓名字母头像为语义回退。业务端仍使用松绿主题。官网以深蓝背景与浅蓝航线展示交互地球，[官网交互](../../官网/README.md#deployment)独立于聊天工作区。

## 三、<span id="states">状态与验证</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

客户端不再显示演示浮标和入口。[官网三期交互](../../AGENTS.md#website-demo)独立展示当前界面与标明范围的规划预览，访客可以免注册试用。真实账号离线保留缓存、草稿和稳定Outbox。按钮有可见焦点、输入法Enter不误发；Dialog支持Escape、Tab循环和焦点返回。三主题／十语和移动溢出有浏览器验证。当前截图与冻结输入归项目根`.项目相关报告/测试/`下各端专项，iOS最新入口为[界面整改证据](../../.项目相关报告/测试/前端/iOS/20261118-UI整改/README.md)。缺目标SDK的端不宣称视觉或真机验收。

iOS登录门复用本人AppDoor Style1；图片／可选本地静音视频、半透明毛玻璃表单与实色侧栏，输入框背景和描边、居中标题及克制字号。视频在离页／后台／减少动态效果时暂停；记住密码按钮和找回密码位于密码下左右两侧，密码及确认密码各有眼睛；圆／眼睛视觉18～20pt但触控至少44pt。卡片禁用户上下拖动／惯性滚动和回弹，保留键盘程序避让；实色侧轨18pt、副说明统一“Jobs荣誉出品”。卡片不放技术恢复／帮助展开／OTP自选；OTP只按服务端策略／明确挑战出现，重新验证放登录设置，认证／改密／注销的原证明可用时内部核对，证明缺失时经设置中的重新验证自然提示补充；保留原绑定／nonce，404不自动新建。导航／状态栏／返回更多和cell背景随有效主题完整刷新；所有空列表使用一个图片在上、主副标题在下的UIButton重载入口。

<a id="🔚" href="#前言">返回前言</a>
