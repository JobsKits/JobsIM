# <span id="前言">用 [**Android**](https://developer.android.com/) 验证 JobsMobileDB 离线消息</span>

![Platform Android](https://img.shields.io/badge/platform-Android-2563eb) ![Language Java](https://img.shields.io/badge/language-Java-0f766e) ![Demo JobsMobileDB](https://img.shields.io/badge/demo-JobsMobileDB-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、安装与运行](#jobs-toc-heading-2)
- [二、接入与检查](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、安装与运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

按[平台清单](./gradle/android-sdk-packages.txt)准备开发环境，连接一台 `API 26` 及以上的测试设备。在本目录运行以下命令或用 [**Android Studio**](https://developer.android.com/studio?hl=zh-c) 打开本目录，运行 `app`。

```sh
./gradlew :app:installDebug
adb shell am start -n com.jobs.mobiledb.example/.MainActivity
```

点击「离线发送一条」，首次操作会同时生成 1,000 条历史消息。强停后再打开，点击「重开数据库」，待发送仍应为 1 条。点击「重复确认两次」，消息总数应保持 1,001，待发送变为 0，已发送变为 1。[模拟器实屏](./.项目相关报告/confirmed.png)

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、接入与检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- **引入本地库**　[工程配置](./settings.gradle)通过相对路径定位[本地模块](../../../项目代码/Packages/Android/README.md)，[应用配置](./app/build.gradle)声明 `implementation project(':jobsmobiledb')`。复制到其他项目时按模块说明引入整个目录。
- **调用入口**　[单页源码](./app/src/main/java/com/jobs/mobiledb/example/MainActivity.java)用 [**Java**](https://dev.java/) 在串行工作线程调用 `Demo.execute(directory, "A", action, 0)`，核对结果后刷新界面。点击「重置示例」并确认可清空样例。
- **复核**　执行 `./gradlew :jobsmobiledb:assembleRelease :jobsmobiledb:lintDebug :app:assembleDebug :app:lintDebug`，检查[资产盘点](./.项目相关报告/资产盘点.md)中的构建与交互结果。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
