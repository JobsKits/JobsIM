# <span id="前言">用 [**Flutter**](https://flutter.dev/) 验证 JobsMobileDB 离线消息</span>

![Framework Flutter](https://img.shields.io/badge/framework-Flutter-6355b9) ![Language Dart](https://img.shields.io/badge/language-Dart-0f766e) ![Demo JobsMobileDB](https://img.shields.io/badge/demo-JobsMobileDB-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行示例](#run)
- [二、接入与检查](#verify)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## 一、<span id="run">运行示例</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行以下命令。启动后只有一个页面，按按钮依次生成 1,000 条历史消息、离线发送、重开数据库、确认两次。离线发送后也可以直接退出再打开，检查待发仍为 1。确认后应看到消息 1,001 条、待发 0 条、已发送 1 条。再次确认，数字应保持不变。

```sh
flutter pub get --enforce-lockfile
flutter run
```

## 二、<span id="verify">接入与检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **接入**　[应用清单](./pubspec.yaml)通过 `../../../项目代码/Packages/Flutter` 引用[本地包](../../../项目代码/Packages/Flutter/README.md)。[页面入口](./lib/main.dart)导入 `package:jobs_mobile_db/jobs_mobile_db.dart`，把 `JobsMobileDB().run` 传给页面。启动只读，关闭后保留账号 A 的明文样例。
- **运行**　选择 [**Android**](https://developer.android.com/) 设备或安装 [**CocoaPods**](https://cocoapods.org/) 后选择 [**iOS**](https://developer.apple.com/ios/) 模拟器。浏览器可执行 `flutter run -d chrome`，需要 [**JSPI**](https://v8.dev/blog/jspi) 和 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)。
- **检查**　用 `flutter test` 运行[按钮顺序、分页前置检查与重试测试](./test/outbox_test.dart)。真实数据库的回读记录与未验范围见[资产盘点](./.项目相关报告/资产盘点.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
