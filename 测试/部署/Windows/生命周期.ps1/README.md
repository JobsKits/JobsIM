# <span id="前言">生命周期.ps1</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、范围](#jobs-toc-heading-1)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[测试源码](./生命周期.ps1)验证Windows自包含部署内核的host隔离行为，不执行真实Main。参数、夹具、工具和原生未验范围见[测试说明](../README.md)。

静态核对三个快捷入口使用的动作标记。部署和数据库归零通过 `deployment.entry` 定位部署脚本，反部署通过 `undeployment.entry` 定位反部署脚本。每个入口只能匹配一个同名脚本包。

本地访问专项核对回环未调用编码器且无扫码菜单。合成私有 IPv4 验证两项访问菜单、默认局域网、可选 Quick 以及公网切换后依旧独立交付局域网描述。ngrok 夹具核对取消、运行菜单独立确认、请求格式及仅清理临时分享资料。使用实际 OpenSSL 签发并严格验真会话证书，核对原 TLS 文件。证书夹具提供固定磁盘预算，真实磁盘门禁另有专项检查。可用 `JOBS_IM_OPENSSL` 指定已安装的 OpenSSL。

部署计时专项在宿主 PowerShell 核对实际子命令等待、连续 HTTPS 试探、失败状态及纯文本阶段起止。控制台缓冲区替身验证只改计时行，后台日志照常保留，行位置失效或终端缩放时降级为纯文本。Windows 原生终端的呈现待验。

网页二维码夹具核对唯一结果和文件路径、按需打开、地址变化换页及旧页失效与图片撤下。管理员交付夹具核对已验证的局域网和 Quick Tunnel 入口。账号密码紧跟后台二维码，仅写部署机调试交互控制台，连续展示同一入口时不会重复。模拟 HTTPS 信任和后台打开，核对预填令牌只在可信后台的打开动作中使用。

<a id="🔚" href="#前言">返回前言</a>
