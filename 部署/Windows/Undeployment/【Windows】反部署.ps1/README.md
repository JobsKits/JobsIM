# <span id="前言">Windows Undeployment</span>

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

[原生实施脚本](./【Windows】反部署.ps1)：选择仅停保留或进入清理。确认范围后按回车进入[共用归零流程](../../../README.md#database-reset)，输入任意字符再回车跳过。随后按原点撤回运行资源并保留 PostgreSQL、业务文件及恢复资料。依赖、参数、默认值、确认、数据原点、资源保护与Windows原生未验边界以[平台说明](../../README.md)为准。实现自包含，不加载其它平台的生命周期函数库。

<a id="🔚" href="#前言">返回前言</a>
