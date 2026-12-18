# JobsIM Web 测试报告

![Jobs出品，必属精品](../../../../代码/项目代码/前端/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、归档清单](#jobs-toc-heading-2)
- [二、校验边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

本页只提供归档导航。当前功能与实际验证范围统一见[资产盘点](../../../资产盘点/README.md)；历史失败、中间轮与跳过均保留，不跨构建合并计数。原执行入口保留在 `测试/`，新输出默认直接写这里。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、归档清单 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 名称 | 类型 |
| --- | --- |
| [总控工作台](../../../资产盘点/README.md#admin-workbench) | [隔离实例](./20261218-总控工作台/隔离实测.png) · [模拟告警](./20261218-总控工作台/模拟告警.png) · [官网微服务](./20261218-总控工作台/官网微服务.png) |
| [微服务卡片与菜单](../../../资产盘点/README.md#admin-service-cards) | [悬停与侧栏](./20261218-总控工作台/微服务卡片悬停.png) · [深色告警](./20261218-总控工作台/深色告警悬停.png) · [触屏末卡](./20261218-总控工作台/触屏末卡.png)（模拟数据） |
| [执行记录](./执行记录) | 新默认唯一执行目录；逐轮 scope 独立 |
| [20261116-S2本人状态](./20261116-S2本人状态/README.md) | 当前D5AKhDXw：26本地浏览器、11真实HTTPS／UI、16模拟认证分别通过；4family关闭，原失败与中间包保留 |
| [20261116-权威同步检查点](./20261116-权威同步检查点/README.md) | 历史DXdl9E2N：真实S1同步10组／认证8组；模块模拟与原失败分列，不追认S2 |
| [20261115-普通转发](./20261115-普通转发/README.md) | 分轮目录 |
| [20261115-登录续期HTTPS](./20261115-登录续期HTTPS/README.md) | 分轮目录 |
| [20261115-登录续期浏览器](./20261115-登录续期浏览器/README.md) | 分轮目录 |
| [20261115-认证输入保护](./20261115-认证输入保护/README.md) | 分轮目录 |
| [Web-Admin-HTTPS.png](./Web-Admin-HTTPS.png) | 原始证据 |
| [Web-Announcement-HTTPS.png](./Web-Announcement-HTTPS.png) | 原始证据 |
| [Web-Dark-Settings.png](./Web-Dark-Settings.png) | 原始证据 |
| [Web-Forward-Source-Unavailable.png](./Web-Forward-Source-Unavailable.png) | 原始证据 |
| [Web-Group-HTTPS.png](./Web-Group-HTTPS.png) | 原始证据 |
| [Web-Light.png](./Web-Light.png) | 原始证据 |
| [Web-Live-HTTPS.png](./Web-Live-HTTPS.png) | 原始证据 |
| [Web-Lookup-HTTPS.png](./Web-Lookup-HTTPS.png) | 原始证据 |
| [Web-Mobile-Settings.png](./Web-Mobile-Settings.png) | 原始证据 |
| [Web-System-Settings.png](./Web-System-Settings.png) | 原始证据 |
| [admin-result.json](./admin-result.json) | 原始证据 |
| [browser-result.json](./browser-result.json) | 原始证据 |
| [forward-result.json](./forward-result.json) | 原始证据 |
| [integration-result.json](./integration-result.json) | 原始证据 |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、校验边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

原 JSON／PNG／log／旧 SHA 字节保留。迁移可能仅改 README 的相对链接；原导航与原 SHA 已另存[迁移归档](../../../迁移归档/20261115-集中报告/README.md)。检查历史全文清单时必须使用原导航副本，新导航由迁移新清单独立核验。

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>
