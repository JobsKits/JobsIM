# <span id="前言">【Windows】部署.ps1</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [部署流程图](#deployment-flow)
- [一、入口与范围](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：42（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[实施脚本](./【Windows】部署.ps1) · [平台说明](../README.md)。快捷入口通过本包的 `deployment.entry` 标记识别部署脚本。

## <span id="deployment-flow">部署流程图</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart TD
  A["双击 Windows 部署快捷入口"] --> M{"选择部署模式"}
  M -->|调试| D["选择局域网或临时公网，确认是否归零"]
  M -->|正式上线| R["配置正式 HTTPS 域名和证书"]
  M -->|取消| X["结束本次操作"]
  D --> T["选择 PostgreSQL 路线并准备工具"]
  R --> T
  T --> B["配置业务库和独立恢复日志库"]
  B --> P["核对端口、实例归属和备份策略"]
  P --> S["构建并启动服务，准备前端产物"]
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
  K -->|CLI| W{"能打开独立 CMD？"}
  W -->|是| L["在新窗口编译、核对实例并登录"]
  W -->|否| N["提示处理办法，保留部署结果"]
  L --> E["退出客户端，服务继续运行"]
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、入口与范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

只有实际需要下载且已锁定 SHA-256 的公开归档才会选路。系统 curl 查询 [Cloudflare](https://www.cloudflare.com/cdn-cgi/trace) 出口地区，仅使用地区码。境外、港澳台和地区未知时只测官方源。确认在中国大陆时，才对官方源及 Go 的[阿里云镜像](https://mirrors.aliyun.com/golang/)与 Node.js 的[npmmirror 镜像](https://developer.aliyun.com/mirror/npm) 读取 64 KiB 样本。大陆优先使用可用镜像。若首选低于 128 KiB/s 且另一条更快，改用快线。有备选时，首次传输持续 20 秒低速或遇到可重试的网络故障会切换线路。重试前重新核对地区，境外和地区未知时不会沿用大陆镜像。完整归档仍按原有摘要核验，校验失败不执行。

[原生实施脚本](./【Windows】部署.ps1)提供本地调试和正式 HTTPS。本地调试默认使用局域网 IP，可选择同时开启临时 HTTPS 域名，公网访问须另行确认。连接注册后限时重试暂时性的公网探测失败。脚本准备本实例双 PG 及 NATS，显示各构建阶段的耗时，严格验证 HTTPS 后交付对应地址和局域网设备资料。Cloudflare Quick Tunnel 经验证后，可在满足尺寸和颜色要求的交互终端扫描每条网址下的黑白整方格二维码，也可通过运行菜单打开离线扫码页。操作与目标环境待验范围见[平台说明](../README.md)。

跨项目联调使用 `host-run -State <独立绝对目录> -Yes`。该模式复用本机原生工具，以私有回环 HTTPS 发布本轮就绪收据，按受管进程归属支持配对停止。 [宿主模式与操作](../README.md#host-chat-debug-deployment)

按回车打开官网和后台，再通过运行菜单选择浏览器、CLI 或维护操作。依赖更新、管理员初始化及移动端交接见[平台说明](../README.md#access)。

选择 CLI 并按回车后，在[独立命令提示符窗口](../README.md#cli-window)中核对实例，选择登录、注册或忘记密码。输入 `help` 可重开中文菜单。关闭客户端不停止本轮服务。

<a id="🔚" href="#前言">返回前言</a>
