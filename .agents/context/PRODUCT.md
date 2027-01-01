# JobsIM Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Stack

用户已确认原生优先：iOS Swift/UIKit、Android Kotlin/Compose、HarmonyOS ArkTS/ArkUI；Web沿既定React/TypeScript，CLI和后端Go。具体选型与验证由Codex负责。

## Users

自托管实例的日常聊天用户与部署管理员。

## Product Purpose

免费、完整源码公开、可独立部署的即时通讯。I 基础自托管进入测试收尾，II 标准版从 I 分出并开始开发。III 进阶版尚未启动。共用官网按最前一期的实际进度展示，业务修复逐级向上同步。

## Capabilities and Constraints

单一现行需求见[IM 需求明细表](../../.需求/IM需求明细表.md/IM需求明细表.md)。一对一前台通话已前置到 I。多人通话、地图与公开 SDK 分属 II 各专项，I、II 的单聊和群聊新消息强制 E2EE，保留 TLS，拒绝明文降级，支付和加密协议切换属于 III。各端原生UI，不采用Flutter/React Native或WebView壳替代。所有正式写请求正常调用API，断网保留真实上下文、稳定待发身份和缓存。按[官网与部署要求](../../.需求/IM需求明细表.md/IM需求明细表.md#project-web-and-deployment)停用产品内演示服务、账号和入口。每次前端变更按[项目规约](../../AGENTS.md#website-demo)同步官网三期本地交互。具备简繁中、藏、英、日、法、西、德、俄、韩十语言及白天/黑夜/系统三主题。不能以构建或模拟器结果代替全量验收。

## Brand Commitments

名称JobsIM。iOS认证采用用户指定的本人AppDoor Style1、图片／视频背景、毛玻璃卡片与实色侧栏；标题居中、克制字号、描边输入框及双密码眼睛。卡片禁手势上下滚动但保键盘程序避让，实色侧轨18pt、副说明统一“Jobs荣誉出品”；圆形／眼睛图标视觉18～20pt、44pt触控。连接与重新验证集中右上齿轮独立设置，异常用取消／跳转设置持久弹框；卡片无技术恢复／帮助展开和OTP自选，OTP由服务端策略／明确挑战决定，认证／改密／注销仅原证明可用时内部核对，证明不足经设置唯一重新验证补充，原绑定／nonce不改且404不自动新建。资料页点头像设置、支持静态／GIF动态，保存最末；空列表统一图片／主标题／副标题竖排可重载按钮。其余视觉参数是Codex的可逆工程默认。

## Evidence on Hand

既有需求／架构／验收台账、本人Swift／UIKit模板和项目相关报告中的冻结输入、构建及运行证据。跨三期的 243 项主验收仍未完成；每份证据只覆盖对应源码和环境，旧包不追认新UI。原始xlsx保留不覆盖。

## Product Principles

- 消息和会话是主角，跨端遵守同一授权/幂等合同。
- 安全资格按真实保护档启用，未实现不伪装成功。
- 正式账号与演示数据隔离。

## Accessibility & Inclusion

原生平台习惯、键盘/读屏、字号缩放、完整空态与重载、长文案与减少动效。
