# <span id="前言">【AlibabaCloudLinux】部署.sh</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [部署流程图](#deployment-flow)
- [一、运行](#jobs-toc-heading-3)
- [二、安全与记录](#jobs-toc-heading-4)
- [三、范围与验收](#jobs-toc-heading-5)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：47（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[实施脚本](./【AlibabaCloudLinux】部署.sh) · [平台说明](../README.md)

## <span id="deployment-flow">部署流程图</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart TD
  A["运行 Alibaba Cloud Linux 部署快捷入口"] --> M{"选择部署模式"}
  M -->|调试| D["选择局域网或临时公网，确认是否归零"]
  M -->|正式上线| R["配置正式 HTTPS 域名和证书"]
  M -->|取消| X["结束本次操作"]
  D --> T["准备 Alibaba Cloud Linux 原生部署工具"]
  R --> T
  T --> P["核对端口、实例归属和备份策略"]
  P --> B["初始化业务库和独立恢复日志库"]
  B --> S["构建并启动服务，准备前端产物"]
  S --> H{"实例及 HTTPS 健康检查通过？"}
  H -->|失败| F["检查部署日志"]
  H -->|通过| Q{"已选择且确认公开临时地址？"}
  Q -->|否| O["打印一次部署结果"]
  Q -->|是| C["启动 Cloudflare Tunnel 并验证公网 HTTPS"]
  C -->|健康| O
  C -->|尚未就绪| U{"继续等待、重新建立或回退？"}
  U -->|等待或重试| C
  U -->|回退局域网| O
  O --> J{"三端构建资料核验通过？"}
  J -->|是| Y["提示用户手动运行 iOS、Android 或鸿蒙"]
  J -->|否| G["提示未就绪，保留公开文件导入方式"]
  Y --> I["交互终端按回车打开官网和后台"]
  G --> I
  I --> K["运行菜单"]
  K -->|返回部署结果| V["查看已打印的结果，服务继续运行"]
  V -->|回车| K
  K -->|CLI| W{"能打开独立终端？"}
  W -->|是| L["在新窗口编译、核对实例并登录"]
  W -->|否| N["提示处理办法，保留部署结果"]
  L --> E["退出客户端，服务继续运行"]
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、运行 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

在本目录运行下列命令，或使用上一级的[双击部署快捷入口](../双击部署（快捷入口）.desktop)。脚本按自身位置定位工程，独立运行，无须加载其他系统的实现。

```bash
/bin/bash './【AlibabaCloudLinux】部署.sh'
/bin/bash './【AlibabaCloudLinux】部署.sh' check
```

默认进入确认及 fzf 部署模式菜单，显式 `run` 可用 `--mode local` 或 `--mode server`。本地调试确认公开后，等待 Cloudflare 连接注册及公网验真，成功才显示临时域名。路径、工具与全部参数见[本平台说明](../README.md)。

在运行菜单选择 CLI 并按回车，在[独立终端](../README.md#cli-window)中核对实例，选择登录、注册或忘记密码。输入 `help` 可重开中文菜单。无法自动开窗时按提示另开终端。退出客户端不停止本轮服务。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、安全与记录 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

先按[分期部署](../../README.md#edition-state)核对本期代码、发行版、模式和实例目录。旧工作树变为分组时只允许登记的基础版接续。指定 `--state` 不修改默认引用。

生命周期、资源原点、UID／设备／inode与进程身份直接内嵌；程序、双PG、NATS、TLS和媒体只限本实例。受保护journal／秘密／实例身份文件、共享工具、已有外置归档与恢复钥保留；未知／并发变化不删，部分完成不说全量恢复。执行前阅读[验证与恢复边界](../README.md#前言)。

`check`、`plan` 和 `status` 只读。

可刷新终端在编译 Go、Web 和部署辅助工具时，在同一行约每秒更新已用时间，构建输出继续显示。重定向和纯文本模式保留构建输出与阶段起止结果。`operation.log` 记录阶段开始、结果和最终耗时。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、范围与验收 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[平台完整说明](../README.md)定义工具、预算、真实HTTPS／CA、实例归属、独立journal及秘密保留、检查点与失败边界。源码存在或隔离测试通过不代表Linux目标机原生验收。

<a id="🔚" href="#前言">返回前言</a>
