# 鸿蒙测试运行器

## 🔥 <span id="前言">前言</span>

> 当前总行数：5（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

入口为同目录 [运行测试.command](./运行测试.command)。模式、外置工具、签名、设备选择及证据见[上级说明](../README.md)。默认 `check`，工具缺失返回2；不会通过静态检查假称原生编译成功。

## 一、<span id="报告与设备选择">报告与设备选择</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

报告默认直接写入工程根 `.项目相关报告/测试/前端/HarmonyOS/` 下本次时间目录，可用 `JOBS_IM_HARMONY_REPORT_DIR` 指定独立目录。路径根据实际脚本位置解析，不依赖旧报告兼容链接；本轮仅 `zsh -n` 与默认／显式路径赋值检查通过，不据此声称 HAP 已编译。

交互选择设备时，回车确认当前项，`Esc` 或 `Ctrl+C` 取消。没有可用设备时可选择「刷新设备」。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
