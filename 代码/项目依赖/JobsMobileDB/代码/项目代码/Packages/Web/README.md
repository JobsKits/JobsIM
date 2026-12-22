# <span id="前言">JobsMobileDB · 浏览器包</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：25（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

浏览器应用可用此包在本地保存并核对离线消息。

## 一、<span id="工程接入">工程接入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 [**Vite**](https://vite.dev/) 工程中用 [**npm**](https://www.npmjs.com/) 安装本目录，如 `npm install ./Packages/JobsMobileDB`。在构建配置中注册[资源插件](./vite.cjs)。[包入口](./index.mjs)和[类型](./index.d.ts)提供建库、读写、回执查询和关闭操作。

```javascript
import { jobsMobileDB } from '@jobs/mobile-db/vite'
export default { plugins: [jobsMobileDB()] }
```

## 二、<span id="网页调用与运行条件">网页调用与运行条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从站点根页面调用。若应用在嵌套路径，给 `openDatabase` 的第二个参数传入资源所在的根路径，如 `/app/`。每个工作线程独占一个文件。重试时复用原操作标识及内容。清除站点数据会删除文件。

```javascript
import { openDatabase } from '@jobs/mobile-db'

const db = await openDatabase({
  path: 'sample.db',
  scope: 'sample',
  migrations: [['CREATE TABLE note(body TEXT NOT NULL)']],
  statements: {
    add: { sql: 'INSERT INTO note VALUES(?)', args: 't', cols: '' },
    list: { sql: 'SELECT body FROM note', args: '', cols: 't' }
  }
})
try {
  await db.write('op-1', [{ stmt: 'add', values: ['test'], changes: 1 }])
  console.log((await db.read('list')).rows)
} finally {
  await db.close()
}
```

需要安全上下文和 [**JSPI**](https://v8.dev/blog/jspi)、[**Web Locks**](https://developer.mozilla.org/en-US/docs/Web/API/Web_Locks_API)、[**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system)。仅在综合靶场使用 `jobsMobileDB({ demo: true })` 和 `loadDemo()` 引入[完整演示](./Assets/Demo.mjs)。独立示例和业务验证只加载数据库运行文件。[许可](./Assets/LICENSE) · [第三方说明](./Assets/ThirdPartyNotices.txt)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
