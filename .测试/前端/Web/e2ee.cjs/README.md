# <span id="前言">Web 端到端加密回归</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 🔥 前言

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从本目录执行 `node e2ee.cjs`。使用本机 [**Chrome**](https://www.google.com/chrome/)、[**Playwright**](https://playwright.dev/) 和 Web 工程锁定依赖。可通过 `JOBSIM_PLAYWRIGHT_MODULE` 指定模块位置，`BROWSER_EXECUTABLE` 指定浏览器。脚本使用临时浏览器配置、随机临时密钥和隔离的本地接口夹具，不接入已有实例。

检查单聊和群聊的真实界面收发、消息刷新、端侧搜索、小附件与大小限制、设备授权和撤销。独立接收方用 [**Node.js**](https://nodejs.org/) 验签、解密并核对正文。另检查待发消息的密文持久化、不可导出私钥、上下文绑定、无效输入、旧接口和明文拒绝。运行通过仅证明 Web 夹具范围，真实服务互通、其他端与生产安全审计另验。

<a id="🔚" href="#前言">回到首页</a>
