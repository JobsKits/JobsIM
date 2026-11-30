# JobsIM 测试证据

![Jobs出品，必属精品](../../代码/项目代码/前端/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、责任域](#jobs-toc-heading-2)
- [二、证据边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

测试脚本和源文件仍在[原测试入口](../../测试/README.md)。这里仅集中已归档输出与报告导航，真实结果范围以每轮摘要为准。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、责任域 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 入口 | 范围 |
| --- | --- |
| [iOS界面整改](./前端/iOS/20261118-UI整改/README.md) | 十二条当前源／低磁盘静态核验；新签名构建、真机与后端实链待验 |
| [工程交付验证](./回归/20261118-工程交付修正/README.md) | CodeGraph真实索引、终端二维码及iPhone有效签名／安装启动，未验项单列 |
| [部署需求对照](./部署/20261118-成对部署反部署/README.md) | 成对原生入口、归属保护与备份／反部署，平台证据分列 |
| [手机H5专项](./前端/Web/20261118-H5适配/README.md) | 移动触控／可见视口、桌面回归与原始失败，不代替真机 |
| [源码回归原记录](./回归/20261118-全项目回归/README.md) | 后端／五端／部署实跑及磁盘检测、附件异常、翻译与漏测修复；环境跳过单列，部署需求符合性未通过，不代表243项封版 |
| [此前回归与补缺](./回归/20261116-全项目回归/README.md) | 对应冻结输入的问题修复、分项结果和基础版缺口，保留历史原义 |
| [后端](./后端/README.md) | 协议、真实 HTTPS、数据库事务、恢复及故障边界 |
| [CLI](./CLI/README.md) | SQLite／故障、真实接口、TTY 与系统库边界 |
| [原生与 Web](./前端/README.md) | Android、iOS、HarmonyOS、Web 分构建证据 |
| [部署](./部署/README.md) | 按目标系统分开；脚本语法不等于目标系统安装 |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、证据边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

当前基线与待验差异见[资产盘点](../资产盘点/README.md)。原 SHA256SUMS 保留历史字节；若包含后来改过相对链接的 README，应结合[迁移记录](../迁移归档/20261115-集中报告/README.md)中的原导航副本核对，不能宣称迁移后的导航仍满足旧全文 SHA。

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>
