# JobsRemoteKits · 浏览器接入

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、媒体发布与会话处理](#%E5%AA%92%E4%BD%93%E5%8F%91%E5%B8%83%E4%B8%8E%E4%BC%9A%E8%AF%9D%E5%A4%84%E7%90%86)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[ScreenPeer](./Peer.mjs)通过标准 WebRTC 传输一条屏幕轨道和一条有序数据通道。[ScreenSession](./Session.mjs)加载[编译核心](../../Core/README.md#build) `项目代码/Core/Dist/remote.wasm`。[双端示例](../../../.测试/接入验证/Web/Demo.mjs)演示同页两个端点，信令可替换为宿主服务。

## 一、<span id="媒体发布与会话处理">媒体发布与会话处理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 发布时传入经本机确认的 `track`。观看端只传回调。共享端 `describe()` 产生 offer，观看端 `describe(offer)` 回答，发布端 `receive(answer)` 完成协商。默认没有外部 ICE 服务。经授权传入 `iceServers`、`iceTransportPolicy`，可选择 `all` 或 `relay`。仅中继时未取得可用候选即拒绝。`onRoute` 和 `route()` 根据选中候选对返回 `direct`、`relay` 或 `unknown`，不暴露地址。
- 接收视频后以播放器首帧判断观看状态。使用 `send` 发送短消息，请求与许可分开。普通选屏分支拒绝输入，练习画布仅消费通过 `accept` 的坐标。可选的 [MacOS 助手](../MacOS/README.md)独立复核前台窗口、文档、许可及序号。
- 独立媒体端点用 `close()` 回收连接。共享者另行停掉采集轨道并释放会话。停止后清空播放器。已有通话接入时应按轨道归属停止，不能直接关闭借来的连接。
- 每个会话使用一份 WebAssembly 实例。只使用本机单调时间。异常网络、未兼容对端与权限失效需重新确认。无代管身份、自动录制、后台常驻或远程命令接口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
