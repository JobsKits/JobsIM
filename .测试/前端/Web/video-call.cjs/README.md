# <span id="前言">JobsIM [**WebRTC**](https://webrtc.org/) 语音和视频通话联调</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、测试配置与执行命令](#%E6%B5%8B%E8%AF%95%E9%85%8D%E7%BD%AE%E4%B8%8E%E6%89%A7%E8%A1%8C%E5%91%BD%E4%BB%A4)
- [二、语音与邀请验证](#%E8%AF%AD%E9%9F%B3%E4%B8%8E%E9%82%80%E8%AF%B7%E9%AA%8C%E8%AF%81)
- [三、标准版设备切换与弱网提示（FE-051）](#%E6%A0%87%E5%87%86%E7%89%88%E8%AE%BE%E5%A4%87%E5%9B%9E%E5%BD%92)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：30（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[双端联调](./video-call.cjs)以隔离的回环 HTTPS、真实 [**PostgreSQL**](https://www.postgresql.org/) 和 [**JetStream**](https://docs.nats.io/nats-concepts/jetstream) 服务托管当前 Web 构建。测试在该实例创建账号、接受好友申请并发起私聊。两套独立 [**Chromium**](https://www.chromium.org/) 会话使用浏览器合成的摄像头和麦克风。

只核对标准版一对一通话中的设备切换和弱网提示时，可直接运行[设备回归](#标准版设备回归)，无需创建账号或启动后端。

## 一、<span id="测试配置与执行命令">测试配置与执行命令</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

双端联调命令从 JobsIM 根目录执行。私有 JSON 配置由调用方提供，字段为 `isolatedRTCFixture: true`、`server`（形如 `https://127.0.0.1:34443`）和 `cert`（证书 PEM 路径，隔离实例可用自签名回环证书）。测试以该证书校验原生请求，为测试浏览器指定该证书公钥指纹。

```sh
JOBSIM_RTC_TEST_SEED="/本轮隔离配置/rtc.json" \
JOBSIM_PLAYWRIGHT_MODULE="/已安装的依赖/playwright" \
BROWSER_EXECUTABLE="/Chromium 可执行文件" \
node .测试/前端/Web/video-call.cjs/video-call.cjs
```

## 二、<span id="语音与邀请验证">语音与邀请验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在产品根目录运行 `BROWSER_EXECUTABLE="<Chrome 可执行文件>" node .测试/前端/Web/video-call.cjs/system-answer.cjs "<Web 构建目录>"`。此[独立测试](./system-answer.cjs)复用官网的 Playwright，拦截站点请求，使用合成采集源与两个 WebRTC 连接。手动来电和错误 ID 不自动采集。已由系统接听的语音、视频只接受同一 ID 一次，并核对静音。该测试不触达 APNs 或真机。

语音用例核对只有音频轨道、双向传输、静音、权限拒绝、拒接、挂断与旧端兼容。视频用例检查实际双向音视频 RTP 字节、接听前 SDP 隐藏、旁观者及多设备隔离、麦克风／摄像头开关、拒接、挂断、权限撤回和设备轨道释放。另以测试桥接调用真实信令，验证同源原生复用页面与 Web 页面互通。全屏桥接覆盖语音、视频直接拨号、接听、拒接、时长、头像和小窗。还核对本地预览无音轨、远端单播放器、拖动边界、横竖屏切换、轻点换位后音轨不重建。语音模拟已接通后隐藏页面，检查网页暂停轮询、回到前台恢复播放并继续传输。原生 WebView 另见 [iOS 集成测试](../../iOS/README.md)，手机硬件及跨网络 TURN 中继另行验收。

另测邀请首次回包丢失后的重试、双方历史及界面记录去重、拒接、取消、语音与视频时长，以及通话记录和同名普通文本的编辑权限。静音后按双方接收端的音频能量增量与音量核对，再验证恢复。模拟对端进程崩溃时，保留端应在 15 秒内关闭页面、连接和采集，随后可再次呼叫。该时限只适用于此回环环境。

## 三、<span id="标准版设备回归">标准版设备切换与弱网提示（FE-051）</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[设备回归脚本](./devices.cjs)通过 [**Vite**](https://vite.dev/) 在 `127.0.0.1` 启动临时页面，加载[通话组件](../../../../项目代码/大前端代码/PC／Web端代码/Web/Src/VideoCall.tsx)和[设备面板](../../../../项目代码/大前端代码/PC／Web端代码/Web/Src/VideoCallDevices.tsx)。测试使用合成音视频轨道和浏览器原生的 `replaceTrack`，模拟设备列表、音频输出、信令和网络统计，不采集真实麦克风或摄像头。

先按 [Web 工程](../../../../项目代码/大前端代码/PC／Web端代码/Web/README.md)的锁文件安装依赖。使用 [**Node.js**](https://nodejs.org) 从本说明所在目录执行，按本机环境填写 [**Playwright**](https://playwright.dev/) 模块路径和浏览器可执行文件路径，无需 `JOBSIM_RTC_TEST_SEED`。省略这两个路径时，脚本尝试加载 `playwright` 模块并启动 [**MacOS**](https://www.apple.com/macos/) 应用目录中的 [**Google Chrome**](https://www.google.com/chrome/)。

```sh
JOBSIM_PLAYWRIGHT_MODULE="/已安装的依赖/playwright" \
BROWSER_EXECUTABLE="/Chromium 可执行文件" \
node ./devices.cjs
```

| 用例 | 核对结果 |
| --- | --- |
| 切换麦克风和摄像头 | 新轨沿用静音和关闭摄像头的状态，旧轨停止。本地预览只保留新视频轨，后置摄像头画面不镜像。 |
| 拒绝授权与替换失败 | 麦克风或输出切换被拒绝时显示错误，保留原选择。替换摄像头失败时释放候选轨，原音视频轨继续工作。 |
| 设备变更与语音模式 | 设备消失后仍可切回系统默认输出，手动刷新后恢复列表。缺少 `setSinkId` 时隐藏输出选择，语音通话不申请视频。 |
| 弱网与恢复 | 分别模拟每 101 个包丢失 6 个、当前连接往返耗时 550 毫秒，检查连续异常时的“网络不稳定”提示。丢包恢复后提示消失，挂断后停止采样。 |
| 挂断与轨道结束 | 等待采集或替换时挂断，检查迟到的轨道已释放。新麦克风轨意外结束时关闭通话。 |
| 键盘与小屏 | 回车展开设备面板，`Esc` 收起并返回焦点。在 `320 × 568` 深色大字模式下逐一检查十种语言的面板标题、横向溢出和操作区遮挡。 |

全部断言通过时输出 `PASS Web call devices` 及覆盖项，失败时输出错误并以非零状态退出。可设置 `JOBSIM_RTC_DEVICES_REPORT` 为截图目录，保存 `desktop.png` 和 `mobile.png`。

真实硬件切换、耳机实际出声和跨网通话质量仍需实机验收。双端媒体传输与真实信令按[联调命令](#测试配置与执行命令)另测。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
