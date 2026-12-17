# <span id="前言">用 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) 验证 JobsMobileDB 离线消息</span>

![Platform HarmonyOS](https://img.shields.io/badge/platform-HarmonyOS-2563eb) ![Language ArkTS](https://img.shields.io/badge/language-ArkTS-0f766e) ![Demo JobsMobileDB](https://img.shields.io/badge/demo-JobsMobileDB-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、编译与运行](#jobs-toc-heading-1)
- [二、接入与检查](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、编译与运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

用 [**DevEco Studio**](https://developer.huawei.com/consumer/cn/deveco-studio/) 打开本目录，保留与[本地模块](../../Packages/HarmonyOS/README.md)的相对位置。在已配置开发工具的终端执行以下命令即可构建。安装运行另需签名和测试设备。

```sh
ohpm install --all
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

启动后点击「离线发送一条」。首次操作会同时生成 1,000 条历史消息。退出应用再打开，点击「重开数据库」，待发送应为 1 条。点击「重复确认两次」，待发送应变为 0，已发送应为 1。需要重新开始时，点击「重置示例」并确认。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、接入与检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- **引入本地库**　[工程配置](./build-profile.json5)登记 `jobs_mobile_db`。[依赖清单](./entry/oh-package.json5)从 `entry` 目录通过 `file:../../../Packages/HarmonyOS` 定位同一模块。
- **调用入口**　[单页源码](./entry/src/main/ets/pages/Index.ets)用 [**ArkTS**](https://developer.huawei.com/consumer/cn/arkts/) 导入 `Demo`，执行 `await Demo.execute(directory, 'A', action)` 后校验结果。
- **验证范围**　未签名安装包已编译，双架构原生库已核对。界面操作和重启持久化待设备验证，详见[资产盘点](./项目相关报告/资产盘点.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
