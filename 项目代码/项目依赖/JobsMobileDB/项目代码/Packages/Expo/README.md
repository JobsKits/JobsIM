# <span id="前言">JobsMobileDB · [**Expo**](https://expo.dev/) 本地演示模块</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本地演示模块供 Expo 应用验证离线消息。

## 一、<span id="模块安装与调用">模块安装与调用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

放入 [**React Native**](https://reactnative.dev/) 宿主的 `modules/jobs-mobile-db`。自动链接读取[模块清单](./expo-module.config.json)，分别加载[苹果端声明](./ios/JobsMobileDBModule.podspec)和[安卓端声明](./android/build.gradle)。运行 `npx expo run:ios` 或 `npx expo run:android`，需要含本模块的原生客户端。不能仅用 [**Expo Go**](https://expo.dev/go) 运行。

```typescript
import { requireNativeModule } from 'expo'

const db = requireNativeModule<{ run(input: string): Promise<string> }>('JobsMobileDBDemo')
const result = JSON.parse(await db.run(JSON.stringify({ account: 'A', action: 'status', page: 0 })))
```

## 二、<span id="样例数据与运行限制">样例数据与运行限制</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

只操作明文样例。等前一次请求结束后，依次传 `seed`、`send`、`reopen`、`ack`，检查 `ok` 与 `verified`。确认后重开应有 1,001 条记录、0 条待发、1 条已发送。页面退出后丢弃过期回调。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
