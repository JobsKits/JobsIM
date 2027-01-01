# JobsMobileDB · [**React Native**](https://reactnative.dev/) 原生模块示例

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与消息核对](#%E8%BF%90%E8%A1%8C%E4%B8%8E%E6%B6%88%E6%81%AF%E6%A0%B8%E5%AF%B9)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本示例通过 Expo 演示如何写入、重开并核对消息。

## 一、<span id="运行与消息核对">运行与消息核对</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本例用 [**Expo**](https://expo.dev/) 构建 [**iOS**](https://developer.apple.com/ios/) 和 [**Android**](https://developer.android.com/) 开发客户端。应用入口是 [App.tsx](./App.tsx)。在当前目录执行以下命令，安装时会[建立本机链接](./link.mjs)，让自动链接工具从[本地模块](../../../项目代码/Packages/Expo/README.md)加载 `JobsMobileDBDemo`。

```sh
npm install
npm run check
```

用 `npm run ios` 或 `npm run android` 构建并运行原生客户端。[**Expo Go**](https://expo.dev/go) 缺少本模块。也可用 `npm run bundle` 只导出两端的 [**JavaScript**](https://developer.mozilla.org/en-US/docs/Web/JavaScript) 包。

点「写入、重开并确认」。首次使用应从 1,000 条样例增加到 1,001 条，确认后重开应有 0 条待发和 1 条已发送。重复运行复用账号 A 的演示数据与请求编号。关闭页面后丢弃迟到结果。只处理合成明文数据。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
