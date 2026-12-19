# JobsIM 个人中心与头像历史验证

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、隔离服务验证](#api-verification)
- [二、原生 Demo 与 JobsIM 验证](#demo-and-app-verification)
- [三、三套 Demo 设备 SDK 构建补验](#device-sdk-build-verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

本轮先补齐[现行需求第 3.3.3 节](../../../../../需求/IM需求明细表.md/IM需求明细表.md#ios-personal-center-avatar-history)，再分 Objective-C 新旧与 Swift UIKit 两路编写头像历史 Demo，同时修改 JobsIM 个人中心、键盘与好友申请。

## 一、<span id="api-verification">隔离服务验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 验证 | 结果 |
| --- | --- |
| [头像与历史](../../../../../测试/后端/接口/avatar_reports.py) | 60 项严格 HTTPS 断言通过。两次发布后本人可读原图与缩略图，其他账户无权读旧头像。指定历史删除可重试，历史链接同时失效，删除当前图回到默认，旧设置回执不能恢复已删头像。 |
| [好友申请与同步](../../../../../测试/后端/接口/contact_verification.py) | 64 项严格 HTTPS 断言通过。验证接收者删除待处理和已处理申请、申请人和第三方不能删除、已建立好友关系保留、删除后不再交付该项材料，以及实际增量和新快照。 |
| [外置后端回归](../../../../../测试/后端/运行测试.py) | 56 份外置测试文件通过，启用隔离业务库和独立 journal 数据库的空库及重复迁移夹具。 |

使用本机隔离服务、专属 CA 和合成账号。头像删除的恢复拒旧代码已接入原独立日志重放，完整备份还原另验。

## 二、<span id="demo-and-app-verification">原生 Demo 与 JobsIM 验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 工程 | 验证 |
| --- | --- |
| [Objective-C 新工程](../../../../../../../JobsOCBaseConfigDemo@ByPods/项目相关报告.md/头像伸缩与历史轮播需求.md#verification) | 自有 `JobsOCAvatarHistory` 本地 Pod 安装及完整工作区构建通过。在实际安装的 Demo App 上，1 项端到端手势 XCUITest 通过。 |
| [Objective-C 旧工程](../../../../../../../JobsBaseConfig/JobsBaseConfig@JobsOCBaseConfigDemo/项目相关报告/头像伸缩与历史轮播需求.md#verification) | 同组件直接编入旧 App target，完整工作区构建通过。在实际安装的 Demo App 上，1 项端到端手势 XCUITest 通过。使用独立运行器避开旧测试 target 当前缺失的 `SDWebImage.h` 导入。 |
| Objective-C 组件交互 | iPhone 17／iOS 27.2 隔离组件通过 6 项 UIKit 状态核对与 1 项系统手势 XCUITest。覆盖拖动缩放、左右翻页、定时翻页与停止、长按删除指定图及收起。 |
| [Swift UIKit 工程](../../../../../../../JobsBaseConfig/JobsBaseConfig@JobsSwiftBaseConfigDemo/项目相关报告.md/App骨架功能盘点.md#pull-avatar-history-20261126) | 完整工作区构建通过，1 项 Demo XCUITest 在 iPhone 17／iOS 27.2 执行通过，覆盖下拉展开、横滑、长按指定图后选择删除及收起。 |
| [JobsIM iOS 原生回归](../../../../../测试/前端/iOS/UI/IMUITests.swift) | 在 iPhone 17／iOS 27.2 通过 6 项，0 失败、0 跳过。覆盖档案签名键盘避让与复位、离页自动保存、本人及只读档案移除头像、收藏文案、添加朋友点击框外失焦、账号底部窗体和退出确认、默认头像展开和收起后进入设置，以及申请删除拒绝旧投影。 |
| [JobsIM 相册补验](../../../../../测试/前端/iOS/README.md#avatar-photo-library-fixture) | 同一构建额外通过 1 项。点击个人中心头像进入设置，打开头像来源窗体，首次弹出系统照片权限，授权后在原生相册选中唯一合成头像并返回个人中心。 |

Swift Demo 通过后，JobsIM 经原本地模板依赖接入同一个 [JobsAvatarHistory Pod](../../../../../../../JobsBaseConfig/JobsBaseConfig@JobsSwiftBaseConfigDemo/JobsByPods/JobsAvatarHistory@Pods/README.md)。

JobsIM 的多账号现场切换、已登录 App 的头像历史与好友申请删除端到端、横屏键盘及正式设备验收仍待执行。头像与好友申请的服务端权限和写入结果已由本报告第一节的隔离 HTTPS 回归核对。

## 三、<span id="device-sdk-build-verification">三套 Demo 设备 SDK 构建补验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

2026-11-27 以 Xcode 27.2 和 iOS 27.2 设备 SDK，分别使用三套 `.xcworkspace` 主 App Scheme 与独立 DerivedData 完整构建。三套主 App 和 Widget 均按本机现有开发描述文件签名，实际产物通过 `codesign --verify --deep --strict`。

| 工程 | `Debug-iphoneos` arm64 | 项目记录 |
| --- | --- | --- |
| Objective-C 新工程 | 签名构建成功，0 错误、47 警告。头像 Demo 与本地 Pod 实际编译。App 根目录的 `README.md` 只由空态 Demo 的资源复制任务生成。 | [OC 新工程](../../../../../../../JobsOCBaseConfigDemo@ByPods/项目相关报告.md/头像伸缩与历史轮播需求.md#verification) |
| Objective-C 旧工程 | 签名构建成功，0 错误、22 警告。头像组件和 Demo 源码在旧工程主 App 直接编译。 | [OC 旧工程](../../../../../../../JobsBaseConfig/JobsBaseConfig@JobsOCBaseConfigDemo/项目相关报告/头像伸缩与历史轮播需求.md#verification) |
| Swift UIKit | 签名构建成功，0 错误、25 警告。另验无签名完整构建，确认 App、Widget 与 UnityFramework 的设备架构。 | [Swift UIKit 工程](../../../../../../../JobsBaseConfig/JobsBaseConfig@JobsSwiftBaseConfigDemo/项目相关报告.md/App骨架功能盘点.md#pull-avatar-history-20261126) |

验收命令显式传入 `JOBS_SKIP_BUILD_IPA=YES`，三套工程原 `build/模拟器.ipa` 的 SHA-256 一致。打包为 IPA 及实体设备安装另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
