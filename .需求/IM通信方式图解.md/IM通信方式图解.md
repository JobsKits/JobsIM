# IM通信方式图解 · 中心化与去中心化

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、通信方案与阅读顺序](#%E9%80%9A%E4%BF%A1%E6%96%B9%E6%A1%88%E4%B8%8E%E9%98%85%E8%AF%BB%E9%A1%BA%E5%BA%8F)
- [二、先看一级分类：中心化与去中心化](#im-categories)
- [三、中心化 IM：消息交给同一个后台体系](#centralized-im)
  - [3.1、悟空放在图中的位置](#wukong-classification)
  - [3.2、OpenIM 的定位与可学习的同步机制](#openim-reference)
  - [3.3、基础首次连接：先认准实例，再登录](#first-instance-connection)
  - [3.4、弱网下的消息投递、重连与补缺](#weak-network-message-flow)
- [四、去中心化 IM：再看消息由谁接力](#decentralized-im)
  - [4.1、不同运营方的服务器互通：联邦](#federated-chat)
  - [4.2、中继转送：选择由谁暂存密文](#relay-chat)
  - [4.3、设备互联：终端承担更多责任](#peer-chat)
- [五、附近蓝牙／Wi-Fi：没有互联网也能聊天的场景](#nearby-chat)
  - [5.1、两台设备在附近，建立本地通信路径](#nearby-path)
  - [5.2、对方不在附近或没在线，消息不会凭空送达](#offline-nearby)
- [六、后端业务架构确实有很大差异](#responsibility-boundaries)
- [七、同一个产品，可以有不同的通信实现](#product-assembly)
- [八、标段 III 多 BaseURL：同一个中心的多个入口](#advanced-entry-pool)
- [九、名词解释：先用一句话理解](#plain-glossary)
- [十、当前适用边界与验证责任](#design-status)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：297（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

先看图中的消息经过哪里，再看账号、历史和管理权限由谁负责。一级分类采用 **中心化 IM／去中心化 IM**；去中心化下面再介绍不同实现。本文是产品视角的阅读分类，不把整个行业强行划成互斥路线。

## 一、<span id="通信方案与阅读顺序">通信方案与阅读顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

需求核对日期：**2026年11月14日**。JobsIM 维护一份现行需求，按 **I 普通聊天与快速自托管 → II 外部能力与协作增强 → III 安全与专项定制** 分标段实施，默认先完成单机快速自托管。去中心化、蓝牙／附近 Wi-Fi 属于需独立立项的通信候选，尚未选定实现或列入标段 I。图中的竞品机制是公开资料归纳，不代表本产品已经实现或验收。

标段 III 的中心化多 BaseURL 入口组是已明确的功能需求，包含预埋、失达轮询、连通后刷新及前端发版整组更新；目前仅完成设计，尚未实现或验收。

图以本地图片直接展示，同时保留 [**Mermaid**](https://mermaid.js.org) 可编辑源码。箭头表示逻辑通信关系，不表示绕过鉴权、所有设备同时在线或消息已经可靠保存。

| 阅读入口 | 先理解的内容 |
| --- | --- |
| [一、一级分类](#im-categories) | 中心化与去中心化，按控制权理解 |
| [二、中心化、悟空与 OpenIM](#centralized-im) | 单机或多台服务器都可能属于同一个中心，以及可学习的同步机制 |
| [基础首次连接](#first-instance-connection) | 从可信部署终端核对实例与 TLS，再提交账号凭据 |
| [弱网消息投递](#weak-network-message-flow) | 区分实时提示、重连补拉、可靠收讫和用户已读 |
| [三、去中心化的不同实现](#decentralized-im) | 不同服务器互通、中继转送、设备互联 |
| [四、附近蓝牙与 Wi-Fi](#nearby-chat) | 没有互联网时的附近聊天，以及离线等待 |
| [五、后端业务架构的差异](#responsibility-boundaries) | 账号、同步、删除、管理与备灾分别由谁负责 |
| [六、我们的产品如何组织](#product-assembly) | 同一个产品，分别实现通信与信任机制 |
| [七、专项多 BaseURL](#advanced-entry-pool) | 同一个中心的多个入口，失达后切换及两种更新途径 |
| [八、名词解释](#plain-glossary) | 用短句理解联邦、节点、中继、P2P 和确认信号 |
| [九、当前适用边界](#design-status) | 已定需求、候选路线与未验收事实 |
| [产品需求](../IM需求明细表.md/IM需求明细表.md#communication-classification) | 阶段与功能范围 |
| [后端责任边界](../IM后端架构表.md/IM后端架构表.md#communication-ownership) | 当前工程基线与未来标段 |

## 二、<span id="im-categories">先看一级分类：中心化与去中心化</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**中心化：通信体系依赖同一个运营方管理。去中心化：通信控制权分散给不同运营方或用户设备。**分类要看实际部署和会话路径；同一个产品可以支持两类。

![IM 一级分类与去中心化的不同实现](./图解资源/通信方式/01-一级分类.png)

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart TD
    IM[IM 通信方式] --> C[中心化 IM]
    IM --> D[去中心化 IM]
    C --> C1[同一个运营方管理<br/>可以部署很多台服务器]
    D --> F[不同运营方的服务器互通<br/>联邦]
    D --> R[可选择不同运营者的中继<br/>暂存和转送消息]
    D --> P[用户设备相互通信<br/>P2P]
    P --> N[附近蓝牙或 Wi-Fi<br/>可选通道 也可供中心化 App 扩展]
    C -.->|可以增加附近通信| N
    classDef central fill:#eaf2ff,stroke:#3767ad,color:#172b49;
    classDef distributed fill:#e8f5ef,stroke:#347754,color:#163b29;
    classDef channel fill:#f1f3f5,stroke:#747b83,color:#243344;
    class C,C1 central;
    class D,F,R,P distributed;
    class N channel;
```

</details>

蓝色表示中心化体系，绿色表示去中心化路线，灰色表示两类都能采用的通信通道；蓝牙／Wi-Fi 的使用本身不决定产品归类。

下面三条去中心化路线可以组合，不是必须三选一。“去中心化”也有程度差异：聊天可以分散，附件、通知或账号入口仍可能依赖集中服务。开源、自部署、加密、服务器数量和使用区块链，都不能单独证明通信控制权已经分散。

**服务地址回答“连到哪里”；Wi-Fi／蓝牙回答“用什么连接”；中心化／去中心化回答“谁控制通信”。**客户端配置一个或多个 BaseURL，可以用于故障切换或不同入口；多个地址背后由同一方统一管理，仍属中心化。实际消息连接还可能使用独立实时通道，不必与 HTTP 的 BaseURL 一一对应。

| 看起来相近的场景 | 实际归类 |
| --- | --- |
| 两部手机连同一个 Wi-Fi，消息仍交给统一后台 | 中心化 |
| 两部手机通过蓝牙交换消息，这次收发不经过统一后台 | 设备互联路径；整个产品是否去中心化还要看身份和其他依赖 |
| 两家独立运营的 IM 服务器通过互联网互通 | 联邦式去中心化，不需要蓝牙 |

## 三、<span id="centralized-im">中心化 IM：消息交给同一个后台体系</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

甲把消息交给运营方的服务器，服务器保存并投递给乙；乙离线时，服务器按保留规则等待乙重新连接。账号、云历史、多端同步和后台管理有统一的责任方。

![中心化 IM 的消息流向及统一运营边界](./图解资源/通信方式/02-中心化.png)

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart LR
    A[甲的 App] -->|发送消息| S
    subgraph OP[同一个运营方管理]
        S[IM 服务器集群<br/>可以有很多台机器]
        H[(云端聊天历史)]
        M[统一账号与管理权限]
        S -->|保存| H
        M -.->|校验身份和权限| S
    end
    S -->|乙上线后投递| B[乙的 App]
    B -->|可靠保存后收讫| S
```

</details>

多台服务器、副本和故障接替提升可靠性，但同一个运营方仍控制整个体系。**“服务器分布式”与“通信控制权去中心化”要分开理解。**

JobsIM 默认先用单机快速自托管承载普通聊天；上图展示中心化的通用责任关系，其中的“服务器集群”表示可扩展形态，不是首次运行必须准备多台机器。本机持久化与备份要能验证恢复；同机多进程、同盘副本或客户端已有记录都不能充当异地耐久副本，单机模式不宣称具备跨故障域 RPO=0。后续强保护部署继续遵守既有 A／D／B／C／E／F 合同及其验收门禁，不能把换入口当作灾备切换已经合格。

### 3.1、<span id="wukong-classification">悟空放在图中的位置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[**WKongAI**](https://github.com/WuKongIM/WKongAI) 是 [**WuKongIM**](https://github.com/WuKongIM/WuKongIM) 的分叉仓库。本次核查固定到代码提交 `00e8787c56f65374513e3ab0ca359c093cff2d54`：客户端向服务器取得路由并建立连接；集群节点采用领导者选举及副本配置。[客户端连接](https://github.com/WuKongIM/WKongAI/blob/00e8787c56f65374513e3ab0ca359c093cff2d54/demo/chatdemo/src/view/Chat.vue#L61-L91)、[领导者选举](https://github.com/WuKongIM/WKongAI/blob/00e8787c56f65374513e3ab0ca359c093cff2d54/pkg/raft/raft/node_become.go#L8-L53)、[副本配置](https://github.com/WuKongIM/WKongAI/blob/00e8787c56f65374513e3ab0ca359c093cff2d54/exampleconfig/cluster1.yaml#L31-L42)

据此，本次归类为 **中心化 IM 下的分布式服务器集群**。它有去掉固定主节点依赖的设计；本次公开源码审阅没有找到足以证明跨独立运营方联邦或终端 P2P 的实现。该判断限于上述仓库和提交，不外推全部版本或商业产品，也不把集群能力称为虚假宣传。

### 3.2、<span id="openim-reference">OpenIM 的定位与可学习的同步机制</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[**OpenIM**](https://openim.io/) 提供可嵌入业务应用的通信能力：OpenIMServer 承担 IM 传输与同步，客户端 SDK 处理连接、本地记录和状态同步，ChatServer 另行承载注册、登录和应用管理。自托管让部署者掌握自己的控制域；其普通私有部署仍由同一后台协调账号和消息，不能仅凭开源或多机就称为去中心化。[官方组件概览](https://docs.openim.io/docs/guides/getting-started/overview)

值得学习的是完整同步链路：官方说明离线消息上线后补拉、换设备或重装后按服务端可用历史漫游、同账号消息跨设备同步；纯 [**JavaScript**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript) SDK 的本地存储能力另有差异。官方 SDK Core 的消息同步源码还展示了按会话记录已同步 `seq`、与服务端进度比较、发现缺口后按范围补拉的做法。这些是 JobsIM 设计和验收的参考，仍须自己验证乱序、重复、断线、分页、保留期限、删除事实及权限变化，不能以长连接正常或收到了最新一条消息代替同步完整。[离线、漫游与多端概念](https://docs.openim.io/docs/guides/getting-started/concepts)、[消息进度与补拉源码](https://github.com/openimsdk/openim-sdk-core/blob/main/internal/interaction/msg_sync.go)

JobsIM 当前先交付完整普通聊天产品，不提前将自有 SDK 产品化作为起步门槛；以后再评估共享通信内核与平台包装。对照 OpenIM 时逐组件核对开源、商业交付与平台差异，群聊文字／媒体消息、RTC 信令、媒体服务和群音视频分别评估，不把 Demo 上出现的界面当作 IM Core 已提供全部业务。[组件能力与范围](https://docs.openim.io/docs/guides/getting-started/open-source-capabilities)、[SDK Core 的共享职责](https://github.com/openimsdk/openim-sdk-core#features)

### 3.3、<span id="first-instance-connection">基础首次连接：先认准实例，再登录</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

单机自托管后，正式客户端也要能填写／扫描一个固定服务入口；它属于标段 I，不依赖 Debug 环境切换或标段 III 地址组。部署者从可信部署终端取得 URL／公开连接描述，其中包含 `deploymentId`、协议与证书或 CA 指纹，不含密码、恢复码、私钥或令牌。用户先核对这些公开信息，再建立连接和登录；不能从尚未信任的服务器下载一份 CA 后就自动接受它。

公网入口使用公有信任 HTTPS／WSS。无域名局域网可以显式采用受控本地 CA，证书须包含实际连接主机／IP 的 SAN：原生端与 CLI 仅在本实例专用信任存储中信任已核对的 CA／证书，同时继续校验主机与有效期；Web 按目标系统和浏览器的受控流程手工信任本地 CA，或使用公有信任 HTTPS。浏览器尚未信任时直接阻断，不能要求用户绕过证书警告，也不能关闭 TLS 校验。部署工具记录本实例信任材料的归属及清理方法，不自动修改机器全局信任。

以下顺序图保留为可编辑源码，解释可信信息如何先于账号凭据建立；不表示已实现客户端或自动配置平台信任。

```mermaid
sequenceDiagram
    participant D as 可信部署终端
    participant U as 用户
    participant C as 正式客户端或浏览器
    participant S as 自托管实例
    D->>U: URL与公开连接描述<br/>实例ID 协议 证书或CA指纹
    U->>C: 输入或扫描并核对公开信息
    Note over U,C: 按平台建立受控信任<br/>Web加载页面前由浏览器验证TLS<br/>信任指引来自部署端
    C->>S: 发起TLS握手
    S-->>C: 提供证书链
    alt TLS信任 主机 SAN或有效期不合格
        C-->>U: 阻断并提供部署端修复指引<br/>不发HTTP请求或账号凭据
    else TLS校验通过
        C->>S: 匿名请求公开实例身份与协议
        S-->>C: 返回公开实例信息
        alt 实例身份和协议全部合格
            C-->>U: 展示已核对的目标实例
            U->>C: 确认并提交账号凭据
            C->>S: 经可信连接注册或登录
            S-->>C: 返回当前实例的会话
        else 实例身份或协议不符
            C-->>U: 阻断并说明修复入口<br/>不提交账号凭据
        end
    end
```

更换实例必须重新核对并隔离本地数据、待发队列和会话，不把旧实例的令牌发往新地址。证书轮换和信任更新也走受控核对；基础单入口的普通重连只连接已确认实例，不静默扩大为多入口轮询。完整定义见[连接与 TLS 信任合同](../IM需求明细表.md/IM需求明细表.md#instance-connection-contract)，后续入口组见[第七节](#advanced-entry-pool)。

### 3.4、<span id="weak-network-message-flow">弱网下的消息投递、重连与补缺</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

一次 TCP 读取可能只有半条消息，也可能同时读到多条。旧 IM 移动端用长度包头界定每条消息，iOS 尝试把暂时读不全的字节留待下次拼接，Android 分别读满固定头和声明的正文。JobsIM 的 WSS 库按 WebSocket 消息边界接收完整通知。每条通知只提示有变化，接收端按上次耐久游标从 HTTPS 取得缺失的消息与删除事实。合格设备在补拉并保存成功后才能确认收讫。下图以服务端已提交的发送为例。[TCP 分段规则](https://www.rfc-editor.org/rfc/rfc9293.html#section-3.7) · [WebSocket 分片规则](https://www.rfc-editor.org/rfc/rfc6455.html#section-5.4)

```mermaid
sequenceDiagram
    participant A as 发送端
    participant S as JobsIM 服务端
    participant B as 接收端
    A->>A: 先保存原发送意图
    A->>S: 发出带稳定消息ID的原请求
    S->>S: 完成原消息和同步事件的耐久提交
    alt 原请求结果到达
        S-->>A: 已接受
    else 请求已经发出但结果未到达
        A->>A: 保留原单并标记结果未知
        A->>S: 恢复后先查询原ID
        S-->>A: 返回原请求已接受
        Note over A,S: 查不到原结果仍待核对<br/>原资格有效并由用户明确操作才可重试原请求
    end
    alt 接收端在线且及时收到提示
        S-->>B: WSS提示同步有变化
    else 断网 提示遗漏或接收过慢
        B->>B: 回前台或受控重连后调度补拉
    end
    B->>S: 带上次耐久游标请求权限过滤的增量
    alt 原游标仍有效
        S-->>B: 返回缺失事件
    else 游标过期或恢复代际变化
        S-->>B: 依权限返回完整快照与新边界
    end
    alt 持久事务保存内容 删除事实与连续游标成功
        opt 本设备具备对应收讫资格
            B->>S: 发送本次持久收讫
        end
        opt 用户实际阅读
            B->>S: 另记阅读状态
        end
    else 缺页或持久化失败
        B->>B: 保持原游标并等待补齐
    end
```

并发重复提示可合并，接收端收到新提示仍从已保存位置补齐。若接收端满盘或持久化失败，游标停在原位置。重连保持已确认实例，恢复代际变化或旧游标到期须依权威快照重建。厂商通知属于标段 II，仍只唤醒同步。图示是标段 I 的回归目标，当前实现与完整设备验证以资产盘点和验收记录为准。见[后端弱网交付合同](../IM后端架构表.md/IM后端架构表.md#weak-network-delivery-architecture)。

## 四、<span id="decentralized-im">去中心化 IM：再看消息由谁接力</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### 4.1、<span id="federated-chat">不同运营方的服务器互通：联邦</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

类似不同公司的邮箱互相发信：甲使用 A 的服务器，乙使用 B 的服务器，两家遵守同一通信协议。各自管理自己的用户，不需要把账号全部交给同一家运营方。

![不同运营方通过联邦协议互通](./图解资源/通信方式/03-联邦互通.png)

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart LR
    A[甲的 App] --> SA
    subgraph OA[A 运营方独立管理]
        SA[甲所属的 IM 服务器<br/>自己的账号与历史]
    end
    SA <-->|公开互通协议| SB
    subgraph OB[B 运营方独立管理]
        SB[乙所属的 IM 服务器<br/>自己的账号与历史]
    end
    SB --> B[乙的 App]
```

</details>

参考 [**Matrix**](https://matrix.org/) 的服务器互通协议：同一房间中的事件在参与服务器之间传递并保存。它仍使用服务器，每个用户仍依赖自己的服务器；分散的是运营和管理权，不表示任意一家的服务器消失后，其用户一定无感继续通信。[Matrix 联邦协议](https://spec.matrix.org/latest/server-server-api/)

Matrix 的设备交叉签名和服务端加密密钥备份也值得作为后续 E2EE 设计参考：设备信任与账号登录分开，取回密钥备份仍需要解密密钥；备份可减少对另一台在线设备的依赖，但不能凭登录成功就宣称已恢复全部加密历史。JobsIM 将这类设备验证、密钥恢复和不可恢复提示放入标段 III 的专项合同，不提前增加普通聊天的使用门槛。[设备交叉签名](https://spec.matrix.org/latest/client-server-api/#cross-signing)、[加密密钥备份](https://spec.matrix.org/latest/client-server-api/#server-side-key-backups)

### 4.2、<span id="relay-chat">中继转送：选择由谁暂存密文</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

甲把加密后的消息交给双方通信关系使用的中继，乙上线后取走。中继负责转送；终端负责解密和自己的聊天记录。不同网络的身份和历史规则不同，不能只凭“用了中继”就认定已经去中心化。

![可选择不同运营者中继的密文转送模式](./图解资源/通信方式/04-中继转送.png)

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart LR
    A[甲的设备<br/>本地聊天记录] -->|提交密文| R1[本次通信使用的中继<br/>暂存密文]
    R1 -->|乙上线后取得密文| B[乙的设备<br/>解密并保存]
    A -.->|建立通信关系时可选| R2[其他运营者或自建中继]
    R2 -.->|需双方按协议建立路径| B
```

</details>

参考 [**SimpleX Chat**](https://simplex.chat/)：没有全局用户标识，使用可选择、自建的消息中继；参考 [**Session**](https://getsession.org/)：私聊密文交给分布式节点网络转送和暂存。这两者的具体身份、路由与暂存协议不同；上图只是共同思路，不是任一产品的完整实现图。[SimpleX 架构](https://simplex.chat/docs/simplex.html)、[Session 网络](https://docs.getsession.org/session-network)

图中的可选中继不表示旧消息可以自动迁移。需要另查附件、手机通知和公开社区的依赖；例如 SimpleX 的 iOS 及时推送目前依赖官方通知服务，Session 的附件、通知和社区也有不同的服务边界。[SimpleX 隐私政策](https://simplex.chat/privacy/)、[Session FAQ](https://getsession.org/faq)

### 4.3、<span id="peer-chat">设备互联：终端承担更多责任</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

双方设备建立可信连接并交换消息，账号信任、本地历史和接收确认更多由终端处理。连接路径可能借助网络中继；“设备互联”不等于两台设备之间必须没有任何路由或转发设施。

![设备互联模式中的聊天历史和通信责任](./图解资源/通信方式/05-设备互联.png)

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart LR
    A[甲的设备<br/>身份密钥和本地历史] <-->|双方可达时交换加密消息| P[设备间连接路径<br/>可借助网络中继]
    P <-->|双方各自确认并保存| B[乙的设备<br/>身份密钥和本地历史]
```

</details>

参考 [**Briar**](https://briarproject.org/)：在线时通过 Tor 网络连接设备，互联网中断时可以借助附近蓝牙／Wi-Fi 同步。双方错峰上线时，可以使用 Briar Mailbox 辅助投递。[Briar 工作原理](https://briarproject.org/how-it-works/)

## 五、<span id="nearby-chat">附近蓝牙／Wi-Fi：没有互联网也能聊天的场景</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### 5.1、<span id="nearby-path">两台设备在附近，建立本地通信路径</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

例如同一场馆、户外活动或互联网中断时，两台设备仍能发现并确认对方，利用蓝牙或可连通的本地 Wi-Fi 路径交换消息。Wi-Fi 接入互联网与本地 Wi-Fi 可通信是两件事；具体连接方式和有效范围需按平台实测。

连上同一个公共 Wi-Fi，不代表两台设备能相互连接：热点可能启用设备隔离，App 仍需支持发现、配对和实际通信。[无线客户端隔离说明](https://documentation.meraki.com/Wireless/Operate_and_Maintain/How_Tos/Firewall_and_Traffic_Shaping/Wireless_Client_Isolation)

![附近蓝牙或本地 Wi-Fi 聊天不经过中心后台](./图解资源/通信方式/06-附近通信.png)

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart LR
    subgraph LOCAL[附近通信范围内]
        A[甲的手机<br/>已确认对方身份]
        L[蓝牙或本地 Wi-Fi<br/>可以没有互联网<br/>须设备和系统支持]
        B[乙的手机<br/>保存接收到的消息]
        A -->|加密消息| L
        L --> B
        B -->|保存后发送确认| L
        L --> A
    end
    SERVER[中心后台<br/>不参与这次附近收发]
    style SERVER fill:#f4f4f4,stroke:#888,stroke-dasharray:5 5,color:#444;
```

</details>

**蓝牙／Wi-Fi 是通信通道，不自动决定整个产品属于哪一类。**一个主要依赖中心后台的 App，也可以额外提供附近通信；这时必须说明哪些聊天行为可离线完成，哪些仍需要后台。

本产品保留该候选场景，具体协议及平台实现由 Codex 设计和验证。能力启用前分别核查设备发现／配对确认、通信加密、权限、后台运行、耗电、距离、断线重连及两端可靠保存。不得先承诺 iOS、Android、鸿蒙、Web、CLI 都有等价支持；也不默认陌生设备能够自动接力转送消息。

### 5.2、<span id="offline-nearby">对方不在附近或没在线，消息不会凭空送达</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

没有其他通信路径时，消息留在发送设备等待。若已建立可用的中继／离线邮箱路径，可以先暂存密文；这不是终端已经收到消息。

![对方离线时的等待、中继暂存和终端收讫区别](./图解资源/通信方式/07-离线等待.png)

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart TD
    A[甲发送消息] --> Q[消息先进入本机待发队列]
    Q --> C{现在有可用路径吗}
    C -->|乙可达| B[乙收到并可靠保存]
    C -->|乙离线但中继可达| R[中继或离线邮箱暂存密文]
    R --> RS[回复仅已暂存<br/>尚未送达乙设备]
    C -->|没有可用路径| W[继续本机待发<br/>展示尚未送达]
    R -->|乙上线取得消息| B
    W -->|重新检测到可用路径| C
    B --> K[乙设备发回收讫确认]
```

</details>

Briar Mailbox 是辅助错峰通信的公开例子，需要额外可达的设备，不表示在所有设备和网络都断开的情况下仍能跨城市送达。[Briar Mailbox 官方说明](https://briarproject.org/how-it-works/)

附近投递与以后上传云端需用同一消息标识去重，并分开显示“对端收讫”和“云端已接受／已同步”。中心后台没有接收或确认的消息，不能冒充现行云历史、异地耐久或后台删除策略已经完成；离线设备也不能声称已实时获知管理员封禁／撤权。安全期限、离线授权与恢复后的对账需在专项合同中落定。

## 六、<span id="responsibility-boundaries">后端业务架构确实有很大差异</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**中心化由我们的后台统一承担多项责任；去中心化把这些责任分给不同运营者或终端。**联邦和中继仍有后端，设备互联则把更多责任下沉到终端。

| 事情 | 现行中心化主线 | 去中心化需要另外明确 |
| --- | --- | --- |
| 账号与管理 | 我们管理账号、鉴权、封禁和墓碑 | 各运营方／设备管理什么；无全网管理员时如何拒绝不可信身份 |
| 离线消息 | 我们的服务器按策略保留并补投 | 谁暂存、保留多久；无可用路径时如何等待和显示状态 |
| 多端与历史 | 统一后台协调各设备的进度和可用历史 | 谁授权新设备、提供历史、处理顺序与冲突；未持有的历史不能凭空恢复 |
| 收讫与删除 | 合格终端落盘后确认；我们负责自有存储的 n 秒清理与回调 | 中继收到与终端落盘分开；远端副本的清理只能按其协议及控制权处理 |
| 备灾与恢复 | 快速自托管先验证本机持久化与备份；强保护部署另验主／异地副本、独立备份和受控恢复 | 每个运营方的备份、端侧历史及密钥分别保护；别人的副本不自动成为合格灾备 |

现行云历史保留、多端不依赖另一部手机在线、管理员权限及各部署模式分别适用的 RPO/RTO，均针对当前中心化控制域和实际保留范围。去中心化不能直接继承这些保证；单机快速自托管也不能继承尚未部署、未验收的异地保护等级。Matrix 的内容删除机制不能等同于保证所有远端磁盘物理擦除。[Matrix 删除语义](https://spec.matrix.org/latest/client-server-api/#redactions)

正式设计中的“不信任客户端输入”继续成立：服务器要验证来访请求，设备互联时接收设备也要验证对方身份、消息真实性和授权。后台不参与，不代表校验可以省略；责任转移后需定义新的可信依据。

## 七、<span id="product-assembly">同一个产品，可以有不同的通信实现</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

工程建议保留一个产品体系，复用适合共享的界面、本地存储接口和消息标识；通信、身份信任、同步及恢复按模式分别实现。共用接口不表示所有模式使用相同账号、数据库表和回执规则。

![同一产品共享客户端能力但分别实现通信和信任机制](./图解资源/通信方式/08-产品组织.png)

图中的“自有灾备”表示中心化模式的责任归属；单机起步与后续强保护的实际部署、耐久等级及证据分别核对，不表示首次运行已经具备异地副本。

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart TD
    APP[同一个 IM 产品体系<br/>中心化是当前主线 其余为可组合候选] --> SH[可复用部分<br/>聊天界面和输入组件<br/>本地存储接口和消息标识]
    SH --> C[中心化实现<br/>统一账号与服务器同步]
    SH --> F[联邦实现<br/>跨运营方身份和事件互通]
    SH --> R[中继实现<br/>队列授权和密文暂存]
    SH --> P[设备互联实现<br/>设备信任和端侧同步]
    C --> CB[中心化后台<br/>单机起步 强保护另按合同验收]
    F --> FB[独立运营方的服务器]
    R --> RB[选定的中继网络]
    P --> PB[用户设备及必要辅助路径]
```

</details>

这是一份组织建议和研究图，不是已经选定四套协议或决定同时开发四条路线。现行标段 I／II／III 围绕同一套中心化产品推进，以唯一现行需求为依据，按依赖和可验收成果组织，共用同一用户体系。去中心化按可选专项另行确定实际网络、协议和支持端；标段 III 不等于必然去中心化。

| 实施标段 | 聊天能力与资源边界 |
| --- | --- |
| I 普通聊天与快速自托管 | 基本账号密码与会话，单聊／群聊，文本、图片／动图、音频／视频消息及文件；编辑、回复、转发、反应、搜索、@、置顶、收藏；前台与本地通知，管理、备份和可独立运行的单机部署 |
| II 外部能力与协作增强 | 邮件真实投递、远程厂商推送、RTC、[屏幕共享与远控](../IM需求明细表.md/IM需求明细表.md#standard-remote-desktop)、地图等外部渠道或独立资源，以及自动化协作增强；未配置这些资源时普通聊天仍能使用，不能伪造外部投递成功 |
| III 安全与专项定制 | E2EE、阅后即焚、协议切换、多入口，以及财务、AI、链上等专项；分别明确密钥、授权、恢复、数据及实际依赖边界 |

基础版同时支持录制后投递的音视频消息，以及前台一对一视频通话。视频通话的邀请、接听和挂断走 HTTPS 信令，实时音视频由 WebRTC 加密传输。不同网络按 ICE 选择可用路径，需要中继时使用实例已配置的 TURN。多人通话和厂商后台来电有独立验收范围。[基础版单机通话合同](../IM需求明细表.md/IM需求明细表.md#single-node-sync-webrtc)

**标准版规划**　[屏幕共享和远控共用一条屏幕流](../../.TODO/02-远程控制/00-总体架构设计/README.md#transport)。通话内新增屏幕轨道，独立共享只需屏幕。多人房间按成员权限转发。一对一另获控制许可后才通过数据通道发送键鼠事件。收回控制保留画面，停止共享保留原通话。

新增模式须明确会话所属网络、身份、加密和历史责任；后台勾选不能静默改变已有会话。转换模式要有显式授权及数据迁移方案。附近通信独立定义设备／通道能力，不用更换传输地址冒充账号和同步机制已经兼容。

阶段范围见 [需求表](../IM需求明细表.md/IM需求明细表.md#communication-classification)，服务责任见 [后端架构](../IM后端架构表.md/IM后端架构表.md#communication-ownership)，端侧隔离见 [前端架构](../IM前端架构表.md/IM前端架构表.md#communication-client-boundary)。既有 FE-092／095 与 ARCH-19 承接后续实际立项的协议、平台、来源和证据检查；当前仍未验收，图文检查不代表功能通过。

## 八、<span id="advanced-entry-pool">标段 III 多 BaseURL：同一个中心的多个入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**相当于同一座服务大厅有几扇门：一扇门进不去，就试另一扇；后台、账号和聊天记录仍是同一套。**用于连接故障或入口受干扰的容错，不把它称为去中心化。不能仅凭一次连不上就确定故障原因。

客户端预埋一组可信服务地址；当前地址失达后，逐个尝试其他候选，找到真正属于本 IM 且协议可用的地址后切换。切换成功时拉取新版地址清单；下次客户端发版也可以替换整组。**该能力在标段 III 独立实施；普通聊天起步通过[首次连接设置](#first-instance-connection)确认固定入口，不启用组轮询和组刷新，仍保留普通重连与网络反馈。**

![中心化入口轮询及动态和发版更新地址组](./图解资源/通信方式/09-高级入口组.png)

图内“高级版”对应本文标段 III 的入口组专项，阶段口径以本节正文及可编辑源码为准；现有图片保留为机制示意，不代表另行维护一个产品版本。

<details>
<summary>展开架构图可编辑源码</summary>

```mermaid
flowchart TD
    START[标段 III 入口组专项<br/>已启用入口组能力] --> A[连接当前 BaseURL]
    A --> OK{我们的 IM 服务可用吗}
    OK -->|可用| USE[正常聊天<br/>不逐消息扫描地址组]
    OK -->|连接失达| POOL[从可信组取下一个候选]
    POOL --> CHECK{证书 身份和协议<br/>全部验证通过吗}
    CHECK -->|是| SWITCH[切换至合格入口<br/>仍是同一套后台和账号]
    CHECK -->|否且还有候选及预算| POOL
    CHECK -->|整轮失败| OFF[保留本机待发<br/>显示离线并退避重试]
    SWITCH --> RESUME[按原消息 ID 对账<br/>随后补同步]
    SWITCH --> REFRESH[拉取新版地址清单<br/>并验证]
    REFRESH --> VERIFY{签名 版本和期限<br/>有效吗}
    VERIFY -->|有效| SAVE[原子更新本地地址组]
    VERIFY -->|无效或拉取失败| KEEP[保留仍有效的旧组]
    UPDATE[客户端发版<br/>预埋新版整组清单] --> VERIFY
```

</details>

“ping 通”在这里表示 **确实连到了我们认可的 IM 服务**。网址能返回网页，不等于后台身份正确；中间跳转页、错误服务器、证书无效或协议不兼容都不能收到账号密码和令牌。

地址清单需要官方签名，类似盖章的地址簿，防止被替换成别人的服务器；旧版清单不能覆盖已经接受的新版。动态刷新失败不能清空仍有效的旧组，整组失联时也不能凭空得到新地址；保留本机待发，等待网络恢复或前端发版引入新组。Web 页面尚未加载时，页面内部的地址池还没有运行，不能救回网页自身入口。

切换过程中，已经发送但没有拿到确认的消息仍可能成功，必须按原消息标识查询／重试。新入口须满足原有权限、删除和灾备要求；换地址不能绕过封禁，也不能把未准备好的备站直接当主站。服务端已降档时停止新组轮询，保留合法收尾和对账，不假称所有入口都能立即继续聊天。

完整行为见 [入口组专项需求](../IM需求明细表.md/IM需求明细表.md#advanced-endpoint-group)，清单和参数见 [后端合同](../IM后端架构表.md/IM后端架构表.md#endpoint-group-contract)，五端行为见 [前端合同](../IM前端架构表.md/IM前端架构表.md#endpoint-group-client)。

## 九、<span id="plain-glossary">名词解释：先用一句话理解</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 名词 | 通俗解释 | 容易混淆的地方 |
| --- | --- | --- |
| 中心／控制域 | 对这套账号、服务和权限负责的管理范围 | 不等于某一台机器或某一个网址 |
| 分布式／集群 | 多台机器协作工作 | 同一家统一管理时，仍可能是中心化 |
| 节点 | 网络里参与通信的一台服务器或设备 | 节点多，不代表运营者也独立 |
| 联邦 | 不同运营方的服务器按约定互通 | 类似不同邮箱互发邮件；各方仍有自己的后台 |
| P2P／设备互联 | 用户设备建立连接并交换数据 | 可以借助网络中继，不等于绝对无服务器 |
| 中继 | 帮忙转送，有时暂存消息的设施 | 中继收到，不等于对方设备已收到 |
| 离线邮箱／Mailbox | 对方暂时不在线时，替其等待消息的设施 | 需要可达的设施，不会凭空跨越断开的网络 |
| 节点发现／配对 | 找到对方，并确认是否愿意建立联系 | 扫描到设备不代表已获信任或读取权限 |
| Wi-Fi／蓝牙 | 设备之间采用的连接通道 | Wi-Fi 不一定有互联网；两者都不单独决定中心化分类 |
| BaseURL | 客户端 HTTP API 使用的基础服务地址 | 多个地址可通向同一中心；实时消息通道还可有独立地址 |
| 地址组／清单 | 一组允许尝试的服务入口及更新规则 | 必须可信，不能接受任意网络返回的域名 |
| 端到端加密／E2EE | 消息由终端加密，只有获权接收终端能解密 | 加密程度和通信控制权是两个维度 |
| ACK／确认信号 | 某个环节回复“这一环节完成了” | 服务器接受、中继暂存、终端可靠收讫、用户已读必须分开 |
| 收讫 | 合格接收设备已经可靠保存消息 | 附近确认只说明本次对端保存；触发云删还须满足后台目标设备和耐久合同，通知／画气泡不足以证明 |
| 备份与副本 | 副本帮助接替运行，备份帮助恢复历史状态 | 陌生节点恰好有消息，不等于我们的备灾已合格 |

## 十、<span id="design-status">当前适用边界与验证责任</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

现行中心化实施顺序为：标段 I 完成普通单聊／群聊、完整常用消息与交互、五端可靠收发、管理备份和单机快速自托管；标段 II 接入外部渠道与独立资源并增强协作；标段 III 实施私密性、多入口及已选专项。入口组属于已明确需求；去中心化的具体协议、附近通道及平台支持属于需独立方案和验证的候选范围。图解不把二者混同，也不把去中心化强制绑定区块链或钱包。

当前需求、前端架构、后端架构、[JobsIM 数据库设计](../JobsIM数据库设计.md/JobsIM数据库设计.md)、验收表与本文分别承担产品合同、端侧方案、服务责任、数据约束、证据登记及阅读解释，编号与标段互相映射。**243 项功能和工程验收仍全部未验收。**本文目前属于文档设计；真实源码、客户端构建、连接故障、签名／权限、多端数据和灾备演练仍由 Codex 实施并留证，用户负责产品目标与体验反馈。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
