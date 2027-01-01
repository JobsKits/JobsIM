# JobsRelayKits · 标准中继与私有组网

![Rust](https://img.shields.io/badge/Rust-relay-b7410e) ![WebRTC](https://img.shields.io/badge/WebRTC-TURN-2563eb)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、中继、组网与验证范围](#product-capabilities)
- [二、模块与核心流程](#architecture)
- [三、按系统运行](#deployment)
- [四、依赖与运行条件](#dependencies)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：273（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

JobsRelayKits 为开发者提供独立的 WebRTC 中继节点和设备私网，支持临时浏览器协助，也能按设备身份与服务权限联通私网。

- **支持平台**　中继和组网程序面向 [**MacOS**](https://www.apple.com/macos/)、[**Windows**](https://www.microsoft.com/windows/)、[**Ubuntu**](https://ubuntu.com/)、[**Debian**](https://www.debian.org/)、[**Rocky Linux**](https://rockylinux.org/) 和 [**Alibaba Cloud Linux**](https://www.alibabacloud.com/en/product/alibaba-cloud-linux) 构建。

[接入说明](./.接入示例/README.md) · [离线网页](./.接入示例/index.html) · [接口参考](./.接入示例/api.html)

## 一、<span id="product-capabilities">中继、组网与验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **部署脚本**　除上述系统外，还提供 [**RHEL**](https://www.redhat.com/en/technologies/linux-platforms/enterprise-linux) 和 [**CentOS Stream**](https://www.centos.org/centos-stream/) 的[部署与反部署入口](./部署/README.md)。八个平台各自保留一个系统文件夹即可，源码模式保留业务工程，离线模式使用已核验的两个程序。RHEL 和 CentOS Stream 没有单独的发布包。
- [浏览器双端实测](./.测试/浏览器/README.md)在一台电脑上查看视频帧、双向回执、选中路径和[断流恢复](./.测试/浏览器/README.md#recovery)。
- [双节点接管](./.测试/双节点验收/README.md)在独立节点间切换，支持预留端口、排空、故障恢复和重启后回收。支持[同机多实例部署](./部署/README.md#nodes)。
- [独立中继](./项目代码/relay/README.md)支持 UDP、TCP 和 TLS/TCP 客户端入口，可在自有节点和 coturn 间切换。
- [JobsRemote 接入](./.需求/模块路径与成功记录/README.md#questions)可联动本机调试实例，也可连接同机已有的受控节点。独立工程与宿主[同步维护源码](./.测试/副本同步/README.md)。
- [设备私网](./项目代码/mesh/README.md)提供用户态 IPv4/UDP 隧道、设备审批、虚拟地址、主机路由、访问策略、[设备独立授权](./项目代码/mesh/README.md#offline)和[自动同步与撤销](./项目代码/mesh/README.md#sync)。
- [两端验收工具](./.测试/异地验收/README.md)按设备分发一次性测试票，支持独立只读监测与持续压测。
- [真实路径联调](./.测试/路径联调/README.md)将同一条加密会话从直连切换到 TURN，再恢复直连。
- [Three.js 官网](./.官网/README.md#run)和[离线首页](./.官网/index.html)展示路径演示、架构图及[三方逐项评测](./.官网/README.md#score)。顶栏可选十种界面语言及明暗模式，两项默认跟随系统。

**0.1.0 开发版**通过 MacOS arm64 全部 11 项平台验收和 iPhone 13 真机两轮中继、组网回环测试。Windows ARM64 已交叉编译，客户机内验收待核。详见[跨平台实测](./.官网/index.html#platform-evidence)。[负载与权限回归](./.项目相关报告/负载与权限回归/README.md)覆盖突发压测、连续接管、租户配额与设备续租。提供[本机与异构平台验收工具](./.测试/平台验收/README.md)。此前见[多节点回归与生产缺口](./.项目相关报告/多节点回归/README.md)。[生产成熟度估分](./.官网/index.html#engineering-score)为 79／100，目标为 95 分以上。官网 19／20 仅适用于给定功能检查点。 [生产准备实测](./.项目相关报告/生产准备/README.md)、[首轮原始计数](./.项目相关报告/首轮实测/README.md)与[未验收清单](./.TODO/TODO.md#release)分别维护。尚未完成异地公网、真实换网及各系统原生部署验收。JobsRemote 和 JobsIM 保持独立。

## 二、<span id="architecture">模块与核心流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**浏览器与宿主**　官网是独立静态站。管理操作只在回环接口提供。示例使用合成画面，凭据只放在页面内存中。

```mermaid
flowchart TD
    Web["浏览器"] --> Page["独立官网与评测快照"]
    Web --> Admin["本机管理界面"]
    Admin --> Control["本机 v1 接口与实时计数"]
    Web --> Demo["调试双端示例"]
    Web --> PoolDemo["调试双节点接管示例"]
    PoolDemo --> Pool["选择节点并复核原会话"]
    Pool --> Auth
    Demo --> Auth["分端获取连接参数"]
    Auth --> ICE{"实际选中路径"}
    ICE -->|直连| Data["帧解码与消息回执"]
    ICE -->|中继| TURN["自有节点或 coturn"]
    TURN --> Data
    Data --> Fault{"数据中断且双方授权有效？"}
    Fault -->|是| Restart["同会话重新协商"]
    Restart --> ICE
    Fault -->|停止或授权失效| End["关闭连接并撤销临时授权"]
```

**服务与设备**　[接入示例](./.接入示例/README.md)展示中继和私网的调用方法。受信业务服务负责业务许可。接入用户态私网时仍须核验设备与路由。

```mermaid
flowchart LR
    Host["受信业务服务"] --> Issue["临时凭据签发"]
    Host --> Pool["本机调度与独占回收日志"]
    Pool --> Scope["租户临时授权与全池额度"]
    Scope --> Seats["候选节点为两端保留真实端口"]
    Seats --> State
    Issue --> State["进程内授权与配额"]
    Bind["网络入口与 C++ 帧检查"] --> Engine["Rust 中继状态机"]
    State --> Engine
    Engine --> Flow["按流排队与发送前复核"]
    Flow --> UDP["独立 UDP 分配与回收"]
    Operator["本地授权管理员"] --> Mesh["设备与主机路由审批"]
    Mesh --> DB["SQLite 登记与访问策略"]
    DB --> Signed["按设备签发短时快照"]
    Signed --> Sync["受保护的文件通道"]
    Sync --> Gate["独立验证代次、期限与权限"]
    DB --> Gate
    Gate --> Wire["用户态 WireGuard 加密隧道"]
    Wire -->|联调| UDP
```

## 三、<span id="deployment">按系统运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

独立项目的持续集成与草稿发布（见 `.github/Distribution/README.md`）配置了六类系统共 11 个目标。`.发布包/` 仅用于本地编译、调试和离线部署，整个目录由 Git 忽略。Apple 芯片 Mac 可按[本地打包与离线启动](./部署/README.md#local-build)准备两个程序。要同时构建官网，请按下面的源码流程操作。

在项目根目录运行下列 MacOS 命令，保持第二条命令所在窗口打开。在浏览器查看脚本报告的[管理页](http://127.0.0.1:7080/)、[双端实测](http://127.0.0.1:7080/demo)和[官网](http://127.0.0.1:7080/site/)。以下地址使用默认端口。离线浏览可直接双击[官网首页](./.官网/index.html)。

```shell
./部署/MacOS/【MacOS】双击部署（快捷入口）.command --check --offline
./部署/MacOS/【MacOS】双击部署（快捷入口）.command --debug --site
# 另一个终端停止服务
./部署/MacOS/【MacOS】双击反部署（快捷入口）.command --debug --stop
```

[部署参数和前置条件](./部署/README.md#commands)包含按需准备工具链、可信制品模式与线上证书要求。八套系统的部署和反部署入口无参数启动时，按空回车进入 [**fzf**](https://github.com/junegunn/fzf) 独立全屏菜单，确认或取消后恢复原屏。调试和线上实例各自保存配置。正式模式不会打开调试页面，公网双向验收要在另一网络单独完成。重启和恢复分别用 `--restart` 和 `--restore`，后者只接受本实例已校验备份。以下流程来自各系统实际脚本说明。Windows 与六种 Linux 已做脚本检查，未在其原生系统上完成验收。

<details>
<summary><span id="deployment-flow">各系统通用部署流程</span></summary>

```mermaid
flowchart TD
    Start["平台快捷入口"] --> Mode{"选择本机调试或服务器线上"}
    Mode -->|本机调试| Dev["隔离目录、调试凭据和访问范围"]
    Mode -->|服务器线上| Prod["核对目标主机、域名和操作权限"]
    Dev --> Check["扫描主机、核对版本与必需能力"]
    Prod --> Check
    Check --> Plan{"依赖是否满足？"}
    Plan -->|缺失或不兼容| Fetch["显示来源和变更范围，下载并校验"]
    Fetch --> Verify{"安装或升级后复检"}
    Verify -->|失败或取消| Restore["清理本轮临时项，恢复旧版本并说明原因"]
    Plan -->|满足| Ready["备份配置，交接本项目旧实例"]
    Verify -->|通过| Ready
    Ready --> Launch["按选定角色启动"]
    Launch --> Test{"入口、转发、策略与路由探针"}
    Test -->|失败| Restore
    Test -->|通过| Report["按角色列出可用入口、证据与运行菜单"]
```

</details>

[MacOS 部署与反部署](./部署/MacOS/README.md)

<details>
<summary>MacOS 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["MacOS 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

[Windows 部署与反部署](./部署/Windows/README.md)

<details>
<summary>Windows 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["Windows 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

[Ubuntu 部署与反部署](./部署/Ubuntu/README.md)

<details>
<summary>Ubuntu 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["Ubuntu 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

[Debian 部署与反部署](./部署/Debian/README.md)

<details>
<summary>Debian 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["Debian 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

[RockyLinux 部署与反部署](./部署/RockyLinux/README.md)

<details>
<summary>RockyLinux 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["RockyLinux 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

[AlibabaCloudLinux 部署与反部署](./部署/AlibabaCloudLinux/README.md)

<details>
<summary>AlibabaCloudLinux 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["AlibabaCloudLinux 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

[RHEL 部署与反部署](./部署/RHEL/README.md)

<details>
<summary>RHEL 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["RHEL 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

[CentOS 部署与反部署](./部署/CentOS/README.md)

<details>
<summary>CentOS 启动、检查与恢复流程</summary>

```mermaid
flowchart TD
    A["CentOS 快捷入口"] --> N["按实例名称隔离配置与端口"]
    N --> B{"模式和授权"}
    B -->|取消| E["不启动新服务"]
    B -->|本机| C["校验工具、制品与锁文件"]
    B -->|线上| D["确认监听范围、证书和用户托管条件"]
    D --> C
    C -->|缺项| F{"允许准备依赖？"}
    F -->|是| G["下载、校验并复检"]
    F -->|否| E
    G -->|失败| E
    G -->|通过| H["构建候选版本或复制已验包"]
    C -->|满足| H
    H --> I{"组网示例与配置通过？"}
    I -->|否| E
    I -->|是| J["核实归属，线上排空后切换"]
    J --> K{"本机探针通过？"}
    K -->|否| L["仅尝试恢复原先在线的托管实例"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

</details>

## 四、<span id="dependencies">依赖与运行条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 单元 | 工具与版本 | 声明及锁定 |
| --- | --- | --- |
| 中继 | [**Rust**](https://www.rust-lang.org/) 与 Cargo，本机 1.95.0，C++17。stun 0.17.4、Tokio 1.54.2、Axum 0.8.9、rustls 0.23.49、rusqlite 0.39 与内置 SQLite | [声明](./项目代码/relay/Cargo.toml) · [锁文件](./项目代码/relay/Cargo.lock) |
| 私网 | 工程整体要求 Rust 1.89+ 及 C/C++ 工具，BoringTun 0.7.1、SQLite 3.51.3。独立 WireGuard 参考对端仅测试时需要 Go | [声明](./项目代码/mesh/Cargo.toml) · [锁文件](./项目代码/mesh/Cargo.lock) |
| 路径联调 | 直接引用两份本地 Rust 库，使用独立锁文件 | [声明](./.测试/路径联调/Cargo.toml) · [锁文件](./.测试/路径联调/Cargo.lock) |
| 官网及浏览器验证 | [**Node.js**](https://nodejs.org/) 20+，npm，Three.js 0.187.0、Playwright Core 1.66.1。浏览器验证需安装 Chrome | [声明](./.官网/package.json) · [锁文件](./.官网/package-lock.json) |

[需求与架构](./.需求/项目需求与开发评审/README.md) · [测试矩阵](./.测试/README.md#matrix) · [后续宿主部署规则](./.需求/模块路径与成功记录/README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
