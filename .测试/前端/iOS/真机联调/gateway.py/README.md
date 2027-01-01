# JobsIM · iOS 真机联调网关

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 🔥 <span id="前言">前言</span>

[启动器](./gateway.py)只运行本期的[隔离测试](../../../../后端/接口/ios_live_gateway_test.go)。iPhone 通过 HTTPS 访问实际的网关和业务路由，私聊与群聊的两个对端使用[正式 Web 加密模块](../../../../../项目代码/大前端代码/PC／Web端代码/Web/Src/E2EEProtocol.ts)。[**Node.js**](https://nodejs.org/) 进程保存对端密钥，网关将密文写入本次新建的 [**PostgreSQL**](https://www.postgresql.org/) 实例，同步使用本机独立的 [**NATS JetStream**](https://docs.nats.io/nats-concepts/jetstream)。内部服务调用使用进程内测试通道，各角色共享本轮临时库。普通后端测试默认跳过这个长时用例。

## 一、<span id="run">启动条件</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 在 Mac 上准备 [**Python**](https://www.python.org/) 3.9 及以上、本期要求的 [**Go**](https://go.dev/) 与已缓存依赖、支持 TypeScript 类型剥离与 WebCrypto 的运行时、`pg_ctl`、`initdb`、`psql` 和 `nats-server`。启动器优先使用 `PATH`，可复用本机 JobsServices 的工具链，不下载依赖。
- 两期依次测试。数据库仅绑定 `127.0.0.1:62381`。端口被占用会停止，不接管运行中的实例。测试网关限回环或指定的私有 IPv4 地址。真机只在受控测试网络中使用，提前准备包含测试地址 IP SAN 的临时服务证书，手机只导入本次测试的公开 CA。
- 在分期根目录执行。提前把 `IOS_ADDR` 设为测试地址和端口，把 `IOS_CRT`、`IOS_KEY` 设为临时证书和私钥的绝对路径。另有签发 CA 时设置 `IOS_CA`。请为测试文件使用专用样本，不要选取个人资料。

```zsh
umask 077
export IOS_STATE="$(mktemp -d "${TMPDIR:-/tmp}/jobsim-iphone.XXXXXXXX")"
export IOS_FILE="$IOS_STATE/JobsIMProbe.txt"
printf 'JobsIM attachment probe\n' > "$IOS_FILE"
python3 ".测试/前端/iOS/真机联调/gateway.py/gateway.py" --execute > "$IOS_STATE/gateway.log" 2>&1 &
gateway_pid=$!
```

## 二、<span id="verify">收发和验收</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- `IOS_STATE` 必须是工程外的全新私有目录。等待启动器完成服务健康检查、登录、设备同步和快照校验。由[真机测试](../../UI/IMUITests.swift)的驱动程序读取权限为 `0600` 的 `ready.json`，不要打印或上传其中的用户名和密码。首次登记的主账号公钥由手机生成。
- 私聊联系人 WebAlice，群聊名称 WebGroup。收到 `ReadyOne` 和 `ReadyGroup` 后，分别输入 `HelloOne` 和 `HelloGroup`，确认收到 `EchoHelloOne` 和 `EchoHelloGroup`。测试对端通过 HTTPS 读取历史，核对数据库密文，再用 WebCrypto 验签和解密。
- 将与 `IOS_FILE` 字节相同的合成文件放入测试应用的文档目录，使用手机发送。附件限 1 到 262144 字节。默认按源文件名匹配，可用 `IOS_FILE_NAME` 指定手机端的显示文件名。接收端核对文件名、原始字节数和 SHA-256 后才发送 `FileOK`。省略 `IOS_FILE` 时只测文字和已读。
- `events.jsonl` 按请求记录时间、来源、方法、接口类别、状态、错误代码和耗时毫秒，省略请求体、凭据、完整路径及查询参数。分别查看 `PUT /read` 和 `POST /read-results`。结束时还会核对两条初始消息的已读操作和已读游标。这里验证的是本人已读位置，不会自动开启向联系人公开已读。
- 单独验证原生注册用例时设置 `IOS_TEST_REGISTRATION=1` 和 `IOS_TEST_ONLY=1`。仅第一个开关允许临时注册，沿用实际请求频率限制。第二个开关停用对手机回声及已读的断言，应另查对应的原生测试结果。
- 仅做回环自测时，设置 `IOS_SMOKE=1` 和带回环 IP 的临时证书。WebCrypto 进程代替手机，程序自动退出。回环测试不覆盖真机、系统钥匙串和文件选择器。

## 三、<span id="cleanup">结束与清理</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

确认 `echoOne`、`echoGroup` 及启用附件时的 `fileOK` 标记已生成，等待手机显示回执后再结束。网关最多等待 30 分钟。

```zsh
touch "$IOS_STATE/stop"
wait "$gateway_pid"
```

检查退出码和 `gateway.log`。启动器停止本次创建的服务，清理私有数据库、队列、登录文件和临时口令。测试目录保留脱敏事件、运行日志和回执标记。调用者负责清理测试证书、测试文件及手机端的临时配置。

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>

