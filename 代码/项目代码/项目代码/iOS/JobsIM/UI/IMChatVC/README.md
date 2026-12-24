# <span id="前言">聊天交互</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、会话与对方设置](#jobs-toc-heading-2)
- [二、消息操作与草稿](#jobs-toc-heading-3)
- [三、举报与验证](#jobs-toc-heading-4)
- [四、聊天组件源码](#chat-components)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、会话与对方设置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从「联系人」或「消息」进入单聊或群聊，[按住左缘右拖](./IMChatParkingGesture.swift)不足四分之一回弹，到四分之一松手正常返回，保持触摸到八成则收缩并触发一次触感反馈。[悬浮按钮](../IMRootVC/IMParkedConversations.swift)跨 Tab 显示，拖动后吸附左右两侧，避开联系人字母索引。多项时右上显示红色数字，列表展示对应头像。本次登录仅在内存保存会话标识和成员代际。点按单项直达，多项展开列表，长按单项也能打开列表。恢复前重新读取会话，左滑只移除挂起。摇动清空挂起时触发一次振动，没有挂起时沿用摇动撤回确认。拖动期间只移动页面快照，快速反向拖动也能完整复位。

进场结束和滚动停止后复核当前窗口命中、对方消息和内容可见性。停止计时不会取消已经确认可见的回执，提交后同步列表、未读筛选和 Tab。未确认的原请求先只查结果，重新看到原消息后可点「重试已读回执」沿用原请求。仅收藏标记改变时保留现有气泡和媒体视图。

聊天push隐藏底Tab；一对一标题使用当前获权peer／member的显示名或用户名，UID不作为正常标题。图片/视频选择器请求系统 `.compatible` 表示，当前格式兼容性待设备验证。输入框外的根视图点击结束编辑，手势不取消按钮或消息触摸。右上进入对方设置，提供资料、当前账号本地星标、拉黑/解除、删除联系人和举报；拉黑保留联系人，由服务端禁止双方消息，不再提供允许再次申请开关。长按消息头像打开真实用户资料页。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、消息操作与草稿 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

确认发送位置后，时间线立即显示本人的气泡。发送失败时气泡右下角显示红色「重新发送」，同一原 ID 先查原结果。相册视频在传输中与传输完成后显示首帧。群聊可在输入 `@` 后选择当前成员。长按消息可收藏、置顶、举报和选择聊天记录。本人消息的撤回确认按钮采用红底，按钮内显示剩余时间，超时后置灰且不可点按。取消按钮使用透明背景。编辑仍限本人非空文本。编辑使用 `recallForEditing`：先选择覆盖或保存当前草稿，撤回原消息已确认后才把原文填入输入框；失败不提前替换输入。保存草稿在聊天设置中恢复，当前输入非空时再次确认，恢复不自动删除历史。正式请求沿原消息 ID/版本执行，不用 PATCH 冒充撤回。

首次同步未完成或同步暂时中断时，当前聊天页可显示本人刚发的文字及待发状态。服务器确认后仍需等待同步，此时不能据此判断对方已收到。离开、切换账号或失去会话权限时清除临时确认。重试先查询原消息，沿用同一条消息的 ID。

好友单聊的「＋」面板按实例能力并排显示「视频通话」与「语音通话」。入口独立查询服务端能力。[前台来电](../IMRootVC/IMRootVC.swift)在联系人、消息列表、私聊等页面统一检测，不依赖消息长连接。拨号和来电从底部全屏弹出。拨号不需再次点选，来电明确接听后才采集媒体。语音模式只请求麦克风，已接通语音切换到后台时保留音频并由原生接管心跳。视频与未接通呼叫退后台时结束。收到有效结束状态后停止音频、心跳和模拟器采集，前台最多给网页 750 毫秒显示结束状态。呼叫被服务端受理后，双方各显示同一条电话或摄像机图标消息，结束时更新结果或时长。[通话页面与证书校验](./IMVideoCallVC.swift)

[聊天背景](./View/IMChatWallpaper/IMChatWallpaper.swift)采用倾斜 18° 的交错图案。在线状态独立于位置刷新，暂时查不到时隐藏副标题。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、举报与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

举报打开[独立材料页](../IMReportComposerVC/README.md)，由用户明确选择消息和图片/视频。当前冻结build-31通过118单元及UI20同候选4方法，真实Mac普通认证、小林昵称聊天／真实消息、隐藏Tab与单浮标退出已验；材料方法另覆盖实际预览渲染、关闭／移除与本地演示提交。build-22的UI16十方法保留原键盘收起、头像资料、关系设置、撤回保存／恢复草稿等范围，不与当前四项累加。完整媒体撤回／正式官方举报网络链与iPhone全部触控仍待专项，详见[中央证据](../../../../../../../.项目相关报告/测试/前端/iOS/20261118-UI整改/README.md)，保留失败原件。

## 四、<span id="chat-components">聊天组件源码</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`View/` 下以组件名建目录。聊天输入使用 [IMChatComposerTextView](./View/IMChatComposerTextView/IMChatComposerTextView.swift)，录音由 [IMChatRecordingHold](./View/IMChatRecordingHold/IMChatRecordingHold.swift) 管理手势和录音生命周期。聊天与转发记录中的语音波形共用 `JobsVoicePlayback` 的 `JobsVoiceWaveformView`。[转发记录](./View/IMForwardHistoryVC/IMForwardHistoryVC.swift)

进入聊天时创建并布局工具面板和按钮，将面板收在可视区下方。点加号使工具面板和输入栏同时抬起，消息列表随输入栏调整可视范围。在最新位置时保留末条消息的可见性，翻阅历史时保留阅读位置。导航栏下只有实际需要的播放、置顶、连接等提示占据空间。[聊天页面](./IMChatVC.swift) · [工具面板](./View/IMChatComposerPanels/IMChatComposerPanels.swift)

从系统相册选择视频后，消息列表先显示首帧和圆环进度。点圆环可以暂停或继续，按服务器已确认的偏移接着传。退出 App 或网络重试耗尽后，待发项保留首帧和左下角中断标记。成功上传后按同一客户端消息 ID 提交。位置分享在取得系统授权后先确认链接，再按当前会话的发送授权提交。[相册视频上传](../../Services/IMChatVideoUploads/IMChatVideoUploads.swift) · [聊天页面](./IMChatVC.swift)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
