# jobs_mobile_db 示例 · 离线消息队列

启动先读取状态。在支持 JSPI 和 OPFS 的浏览器中，使用独立的本地站点数据，生成 1,000 条样例后离线发送一条，重开数据库，再确认两次。确认后应有 1,001 条消息、待发 0 条、已发送 1 条。请使用空白示例环境，数据会保留在当前来源。鸿蒙清单仅供依赖解析。

在本目录执行以下命令。

```sh
flutter pub get
flutter test
flutter run -d chrome
```

[启动入口](./lib/main.dart) · [交互测试](./test/example_test.dart) · [浏览器入口](./web/index.html) · [依赖清单](./pubspec.yaml) · [鸿蒙差异](./pubspec.ohos.yaml) · [组件说明](../README.md)
