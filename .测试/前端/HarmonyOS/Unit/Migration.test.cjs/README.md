# 普通迁移限定回归

![JobsIM](../../../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、迁移反例与迟到响应](#%E8%BF%81%E7%A7%BB%E5%8F%8D%E4%BE%8B%E4%B8%8E%E8%BF%9F%E5%88%B0%E5%93%8D%E5%BA%94)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

这里记录普通迁移流程的异常输入和回归检查。

## 一、<span id="迁移反例与迟到响应">迁移反例与迟到响应</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

22项迁移反例：Go原JSON摘要、AES-GCM与原件摘要、目标／AAD／manifest／安装token、未知纯查、原family、forward撤权与未知隐藏、原责任无秘密、已提交不再取钥与生命周期。通过RunMigration入口转译实际源码后运行，Node crypto仅主机适配；当前22项通过；其中4项实际MigrationStore通过Python SQLite桥验证历史安装、cloud_only占位／deleted、global前置阻文件及回滚／旧上下文清理。SDK和设备未执行。

追加有效迟到global反例：真实安装forward holder，确认GET reads=1，挂起时生产eraseGlobal使holder为0，旧合法200不得回填先收集owned或forward；另核较高CV／deleted floor、正常forward占位可恢复。移动端字节预算低于4GiB足够仍可写，reserve不足／无效／溢出拒绝。修前17过2红与后续绿色分别封存。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
