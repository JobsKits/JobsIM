# JobsRelayKits · AlibabaCloudLinux 部署

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行条件与操作](#setup)
- [二、部署流程](#workflow)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：36（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本系统目录可单独复制。源码模式请把目录放回工程的 `部署/` 下，或设置 `JOBS_DEPLOY_ROOT` 为工程根目录绝对路径。离线制品模式使用 `JR_BUNDLE`、`JR_RELAY_SHA256` 和 `JR_MESH_SHA256`，不依赖源码或其他平台目录。

[部署快捷入口](./双击部署（快捷入口）.desktop) · [反部署快捷入口](./双击反部署（快捷入口）.desktop) · [命令与排障](../README.md#commands) · [隔离回归](./【AlibabaCloudLinux】部署回归.sh/README.md)

## 一、<span id="setup">运行条件与操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 AlibabaCloudLinux 的 Bash 终端进入本目录。先体检，再启动本机临时实例。保留运行终端，从另一个终端执行最后一行停机。

```shell
bash "./【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh" --check --offline
bash "./【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh" --debug
bash "./【AlibabaCloudLinux】反部署.sh/【AlibabaCloudLinux】反部署.sh" --debug --stop
```

- 使用 gcc-c++、openssl、ca-certificates 与 systemd、[**Rust**](https://www.rust-lang.org/) 1.89+、Cargo 和 C++17。按需准备 [**Node.js**](https://nodejs.org/) 20+、npm 及 [**fzf**](https://github.com/junegunn/fzf)。交互时按空回车进入独立全屏菜单。方向键或 Tab 切换，回车提交，Esc 或 Ctrl+C 退出并恢复原屏。
- [部署脚本](./【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh)无参数进入交互。`--prepare` 获取用户级 Rust 工具链，`--site` 同时构建官网。构建缓存与运行版本分开，`--offline` 要求本机缓存完整。
- [同机多节点](../README.md#nodes)首次启动时设置 `JR_PORT_BASE=24710`，在部署命令末尾加 `--instance=alpha`。第二个节点使用另一名称和不重叠的端口。后续状态、备份、停止、移除和恢复均传对应名称。默认实例不加名称。
- 线上必须在目标主机运行。配置 `JR_RELAY_IP`、`JR_CERT`、`JR_KEY` 后用 `--production` 取代 `--debug`。确认范围后由systemd 用户会话的临时单元运行。可关闭部署终端，注销或重启后须重新核实。
- [反部署脚本](./【AlibabaCloudLinux】反部署.sh/【AlibabaCloudLinux】反部署.sh)提供 `--stop` 和 `--remove`。前者仅停止，后者先备份再隔离归档。`--backup` 单独备份。密钥和正式证书需独立保管。
- 部署入口加 `--restart` 可沿用当前配置重启，加 `--restore` 可从同一运行目录和模式的最新备份恢复。确认历史凭据可用后输入 `YES`。线上交接先核实托管归属并等待活动分配归零。节点自检通过仍标记 `pending-external`，公网另行验收。

## 二、<span id="workflow">部署流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```mermaid
flowchart TD
    A["AlibabaCloudLinux 快捷入口"] --> B{"模式和授权"}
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
    I -->|是| J["停止已核实的旧实例，启动新版本"]
    J --> K{"本机探针通过？"}
    K -->|否| L["保留旧版本记录，线上尝试恢复原服务"]
    K -->|是| M["提交版本并报告入口，公网另行复测"]
```

**验证范围**　已检查语法，在 MacOS 上模拟用户服务命令复核归属、复用和交接失败恢复，尚未在本系统实机复验。线上托管与跨公网流量均未实测。详见[日志、回退与诊断](../README.md#commands)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
