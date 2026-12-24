# <span id="前言">举报材料编排</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、用户选择与提交](#jobs-toc-heading-2)
- [二、文件归属与原单恢复](#jobs-toc-heading-3)
- [三、验证边界](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、用户选择与提交 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

举报包含目标类型和 ID、原因、最多 50 条手动选择的聊天记录，以及最多 10 个照片、GIF 或视频材料。举报入口、标题和提交按钮使用警灯 🚨。编辑举报原因时右上角显示「完成」，点按后收起键盘并保留文字，不提交举报。原因提示位于输入框内，下面直接显示媒体网格。三列方形缩略图从左上角的加号开始排列，达到上限时隐藏加号。点材料进入分页预览，左右滑动浏览，底部圆点跟随当前页。长按材料可拖到屏幕底部红色区域删除。确认弹窗展示将要提交的媒体和聊天记录数量。

原生相册请求系统 `.compatible` 表示，对提供的 GIF 优先选用 GIF 文件并保存其原始字节。图片上限 20 MiB，视频上限 64 MiB。只上传确认的材料和选中的消息引用，服务端重新验证文件类别和大小。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、文件归属与原单恢复 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

选择器回调在原账号 namespace 和演示状态内验证，并检查账号未注销。界面副本写入 ApplicationSupport/JobsIM/ReportDrafts/<namespace.key>/<UUID>，目录登记所属 namespace，拒绝符号链接。副本使用私有权限及系统数据保护。共享 submitReport 在首次网络等待前写入 ReportOutbox 耐久原单。界面退出、提交成功及无效迟到回调只清理所属界面副本。「我的举报」保留原单恢复入口，从那里可继续尚未完成的提交。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、验证边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`testDemoReportSystemPickerPrivateCopyPreviewRemovalAndSubmit` 覆盖原生相册选择两份已知图片、格子尺寸和加号位置、左右分页、拖动删除与单份材料提交确认。旧版 Build 31 的源码、报告和截图保留原列表与 QuickLook 的验证范围，见[中央报告](../../../../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
