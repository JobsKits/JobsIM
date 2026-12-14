# <span id="前言">JobsIM WebRTC 视频通话联调</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

以隔离的回环 HTTPS、真实 PostgreSQL 和 JetStream 服务托管当前 Web 构建。测试在该实例创建账号、接受好友申请并发起私聊。两套独立 Chromium 会话使用浏览器合成的摄像头和麦克风。

私有 JSON 配置由调用方提供，字段为 `isolatedRTCFixture: true`、`server`（形如 `https://127.0.0.1:34443`）和 `cert`（证书 PEM 路径，隔离实例可用自签名回环证书）。测试以该证书校验原生请求，为测试浏览器指定该证书公钥指纹。

```sh
JOBSIM_RTC_TEST_SEED="/本轮隔离配置/rtc.json" \
JOBSIM_PLAYWRIGHT_MODULE="/已安装的依赖/playwright" \
BROWSER_EXECUTABLE="/Chromium 可执行文件" \
node 测试/前端/Web/video-call.cjs/video-call.cjs
```

检查实际双向音视频 RTP 字节、接听前 SDP 隐藏、旁观者及多设备隔离、麦克风／摄像头开关、拒接、挂断、权限撤回和设备轨道释放。另以测试桥接调用真实信令，验证同源原生复用页面与 Web 页面互通。原生 WebView、手机硬件及跨网络 TURN 中继另行验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
