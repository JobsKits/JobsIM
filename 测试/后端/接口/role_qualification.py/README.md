# 群角色准入代际真实验证

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、准备与分阶段验证](#%E5%87%86%E5%A4%87%E4%B8%8E%E5%88%86%E9%98%B6%E6%AE%B5%E9%AA%8C%E8%AF%81)
- [二、角色变更与测试报告](#%E8%A7%92%E8%89%B2%E5%8F%98%E6%9B%B4%E4%B8%8E%E6%B5%8B%E8%AF%95%E6%8A%A5%E5%91%8A)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在受控测试实例执行，使用已有Python标准库和相邻[提及公告测试](../mentions_announcements.py/README.md)的HTTPS客户端；不安装依赖、不自动升级或停止服务。私密环境JSON、测试会话fixture均位于仓库外，fixture创建权限600，报告不含凭据或正文。

## 一、<span id="准备与分阶段验证">准备与分阶段验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本专项分两阶段，保证兼容性证据确实来自旧接口完成事实：

```shell
python3 ./role_qualification.py --environment-file /选择的私密环境.json --prepare
# 由实例owner在安全窗口受控升级；保留CA、deploymentId、epoch及数据。
python3 ./role_qualification.py --environment-file /同一私密环境.json --fixture-file /上一步打印的私密fixture.json
```

prepare只接受没有role_admission的新角色保护前服务，创建随机账号／群／真实消息和一条无role字段已成功公告；不会在已升级服务伪造旧提交。验证完撤销测试会话，因此旧fixture不是可反复登录的凭据包。当前已升级实例不能直接重跑prepare；复测须由owner准备可控旧服务切片，不由脚本回滚或更换产品服务。

## 二、<span id="角色变更与测试报告">角色变更与测试报告</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

验证owner→member→owner期间客户端未观察角色变化：旧未建@all、普通旧意图及公告发布／清除不能借返回资格首次提交；当前读取ACL内旧已成消息和旧无role公告仍可核对，不因补字段改变摘要。成员代际／joinedAt不变、无关成员token不变、同owner／改名不抬角色授权；超过JS精度的roleGeneration使用独立测试成员SQL夹具验证字符串，不冒充真实角色转让次数。

默认报告为`.项目相关报告/测试/后端/角色准入代际实测.json`及SHA256，另记录旧接口准备14项HTTP与新版46项HTTP／27项语义断言。旧[181／42提及公告报告](../../../../.项目相关报告/测试/后端/提及与公告实测.json)按当时源码保留，不将其当作新角色代码的自动回归结果。本专项不证明客户端UI、设备、跨主机围栏、完整恢复或全I验收。

默认报告现直接写入工程根 `.项目相关报告/测试/后端/执行记录/本轮唯一目录/`，Node 使用时间与 PID，Python 使用 UUID，避免覆盖迁入的历史固定文件。原有显式报告参数／环境变量优先；请选择新目录。本轮只核对独立执行目录表达式和脚本语法，没有重新运行业务测试或真实接口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
