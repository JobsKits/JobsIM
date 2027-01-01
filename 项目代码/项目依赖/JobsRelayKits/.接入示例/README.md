# JobsRelayKits · 接入指南

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、中继节点 · 业务服务](#node)
- [二、中继池 · 双端调度](#pool)
- [三、Web 浏览器](#web)
- [四、Rust · 本地中继客户端](#rust)
- [五、私网设备端 · Rust](#mesh)
- [六、原生端 · C++17](#cpp)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：54（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

中继节点与中继池各有独立的本机控制口，同名路径须使用对应端口。按[部署说明](../部署/README.md)启动隔离的本地调试实例，凭据由宿主注入。下面的命令在组件根执行。业务服务负责鉴权，只把本次会话中属于当前一端的限时 ICE 配置交给客户端。

[离线网页](./index.html) · [接口参考](./api.html) · [项目代码](../项目代码/README.md) · [测试说明](../.测试/README.md)

## 一、<span id="node">中继节点 · 业务服务</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将 JR_NODE 设为调试节点本地地址，JR_ISSUER 设为签发角色令牌。为已授权成员分别签发，结束后撤销整个租户会话。确认返回的过期时间、传输策略和撤销结果。

<details><summary>中继节点 · 业务服务接入示例</summary>

```shell
curl --fail-with-body -H "Authorization: Bearer $JR_ISSUER" \
  -H 'Content-Type: application/json' "$JR_NODE/v1/ice" \
  -d '{"tenant":"demo","subject":"alice","session":"room-1","policy":"relay","transport":"udp"}'

curl --fail-with-body -H "Authorization: Bearer $JR_ISSUER" \
  -H 'Content-Type: application/json' "$JR_NODE/v1/revoke" \
  -d '{"tenant":"demo","session":"room-1"}'
```

</details>

## 二、<span id="pool">中继池 · 双端调度</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[节点配置](../项目代码/relay/README.md)准备池和可用节点。JR_POOL 指向池控制口，JR_TENANT_TOKEN 为本租户有效令牌。用唯一会话标识启动一次，记录 generation 以便切换，按顺序分发 peers。退出后核对 confirmed 和 pending。

<details><summary>中继池 · 双端调度接入示例</summary>

```shell
room="demo-$(date +%s)"
for op in start session revoke; do
  payload="{\"tenant\":\"demo\",\"session\":\"$room\"}"
  if [ "$op" = start ]; then
    payload="{\"tenant\":\"demo\",\"session\":\"$room\",\"transport\":\"udp\",\"subjects\":[\"alice\",\"bob\"]}"
  fi
  curl --fail-with-body -H "Authorization: Bearer $JR_TENANT_TOKEN" \
    -H 'Content-Type: application/json' "$JR_POOL/v1/$op" -d "$payload"
done
```

</details>

## 三、<span id="web">Web 浏览器</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将业务服务分发的本端配置传给浏览器。双方使用宿主信令交换会话描述和候选，离开时关闭连接。调试实例的 /demo 页面可按[双端验证](../.测试/浏览器/README.md)核对双向消息递增，生产环境不开放该页面。

<details><summary>Web 浏览器接入示例</summary>

```javascript
const peer = new RTCPeerConnection({
  iceServers: endpoint.iceServers,
  iceTransportPolicy: endpoint.iceTransportPolicy
})
peer.onicecandidate = ({ candidate }) => {
  if (candidate) sendCandidateToPeer(candidate)
}
const channel = peer.createDataChannel('echo')
channel.onopen = () => channel.send('ping')
```

</details>

## 四、<span id="rust">Rust · 本地中继客户端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

使用 Cargo 和原生 C++17 编译器，从[本地双端验证](../.测试/接入验证/Relay/local_pair.rs)复用连接流程。一次运行检查双向 ping、pong 和撤销后的分配回收。

<details><summary>Rust · 本地中继客户端接入示例</summary>

```shell
cargo run --locked --manifest-path 项目代码/relay/Cargo.toml --example local_pair
```

</details>

## 五、<span id="mesh">私网设备端 · Rust</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[设备代理说明](../项目代码/mesh/README.md)配置设备与路由授权。先运行[本机样本](../.测试/接入验证/Mesh/example.rs)，检查 UDP 回显、模拟路径切换和撤销。这里不改系统路由。

<details><summary>私网设备端 · Rust接入示例</summary>

```shell
cargo run --locked --manifest-path 项目代码/mesh/Cargo.toml -- demo
```

</details>

## 六、<span id="cpp">原生端 · C++17</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将 Frames.cpp 与[帧校验程序](../.测试/接入验证/Cpp/frame.cpp)链接。MacOS、Linux、MinGW 均可使用以下命令。期望识别 20 字节 STUN 帧并拒绝截断数据。

<details><summary>原生端 · C++17接入示例</summary>

```shell
out="$(mktemp -d)"
c++ -std=c++17 .测试/接入验证/Cpp/frame.cpp 项目代码/relay/Native/Frames.cpp -o "$out/frame"
"$out/frame"
```

</details>

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
