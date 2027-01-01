# <span id="前言">用 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 验证 JobsMobileDB 离线消息</span>

![Platform HarmonyOS](https://img.shields.io/badge/platform-HarmonyOS-2563eb) ![Language ArkTS](https://img.shields.io/badge/language-ArkTS-0f766e) ![Demo JobsMobileDB](https://img.shields.io/badge/demo-JobsMobileDB-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、编译与运行](#jobs-toc-heading-2)
- [二、接入与检查](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、编译与运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

鸿蒙工具链要求使用 ASCII 工程路径。[准备脚本](./prepare.mjs)从[本地模块](../../../项目代码/Packages/HarmonyOS/README.md)复制运行库和示例源文件，在系统临时目录生成可由 [**DevEco Studio**](https://developer.huawei.com/consumer/cn/deveco-studio/) 打开的隔离工程。请在本目录运行以下命令，确保临时目录的上级路径只包含工具链支持的字符。安装运行另需签名和测试设备。

```sh
stage="$(node prepare.mjs)" && cd "$stage" || exit 1
ohpm install --all
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

每次修改源码后重新生成暂存目录。未签名 HAP 位于该目录的 `entry/build/default/outputs/default/`，取出产物后可移除本次暂存目录。

启动后点击「离线发送一条」。首次操作会同时生成 1,000 条历史消息。退出应用再打开，点击「重开数据库」，待发送应为 1 条。点击「重复确认两次」，待发送应变为 0，已发送应为 1。需要重新开始时，点击「重置示例」并确认。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、接入与检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- **引入本地库**　[工程配置](./build-profile.json5)登记 `jobs_mobile_db`。[依赖清单](./entry/oh-package.json5)从 `entry` 目录通过 `file:../../../../项目代码/Packages/HarmonyOS` 定位同一模块。
- **调用入口**　[单页源码](./entry/src/main/ets/pages/Index.ets)用 [**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 导入 `Demo`，执行 `await Demo.execute(directory, 'A', action)` 后校验结果。
- **验证范围**　未签名安装包已编译，双架构原生库已核对。界面操作和重启持久化待设备验证，详见[资产盘点](./.项目相关报告/资产盘点.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
