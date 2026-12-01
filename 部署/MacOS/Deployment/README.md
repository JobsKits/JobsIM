# <span id="前言">JobsIM MacOS 部署入口</span>

![JobsIM](../../../代码/项目代码/项目代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、部署](#jobs-toc-heading-1)
- [二、检查与配对入口](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、部署 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

日常双击[部署快捷入口](../【MacOS】双击部署（快捷入口）.command)，它原样转交本目录的[原生实现](./【MacOS】部署JobsIM.command/【MacOS】部署JobsIM.command)，不依赖启动工作目录。先确认自述，再用fzf选择本地部署或服务器部署；取消模式或公开确认不会停止既有业务。

本地调试要求同一 Wi-Fi 可达的私有 IPv4。正式上线须验证带明示端口的 HTTPS origin、匹配 SAN 的证书、私钥及公有信任链。健康后显示实际 HTTPS 地址和前端构建收据。仅有显式确认时，在网络预检及严格 HTTPS 健康通过后尝试 Cloudflare 临时公开。失效后撤销旧公开地址与二维码，回到已验真的局域网服务。

局域网网关绑定实际 Wi-Fi 私有 IPv4，后端依赖保持回环。使用终端显示的实际地址、公开 CA 与指纹设置 iPhone。完整步骤见 [同一 Wi-Fi 真机调试](../README.md#wifi-device-debug)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、检查与配对入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`--check`、`--plan --mode local`只读，不联网、不探测工具或创建状态。正常运行执行官方版本及功能检查，来源/完整性不明时停止；不修改全局工具、系统信任或源码锁文件。资源原点及退出控制直接内嵌，实现和参数见[平台说明](../README.md)。

停止保留、备份和真实清理由[配对反部署](../Undeployment/README.md)处理，不能用停止代替反部署；独立journal和匹配实例钥默认保留。

<a id="🔚" href="#前言">回到首页</a>
