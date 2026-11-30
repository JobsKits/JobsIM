# <span id="前言">Windows Deployment</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、入口与范围](#jobs-toc-heading-1)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、入口与范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[原生实施脚本](./【Windows】部署.ps1)提供本地部署和服务器 HTTPS。回环范围默认用于本机／模拟器，同 Wi-Fi 真机和临时公网须明确选择。脚本准备本实例双 PG 及 NATS，显示各构建阶段的耗时，并通过严格 HTTPS 检查后给出对应地址。操作与目标环境待验范围见[平台说明](../../README.md)。

跨项目联调使用 `host-run -State <独立绝对目录> -Yes`。该模式复用本机原生工具，以私有回环 HTTPS 发布本轮就绪收据，按受管进程归属支持配对停止。 [宿主模式与操作](../../README.md#host-chat-debug-deployment)

<a id="🔚" href="#前言">返回前言</a>
