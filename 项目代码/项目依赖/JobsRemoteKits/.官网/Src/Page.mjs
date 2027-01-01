import { engineeringScore } from './Engineering.mjs'

const app = {
  brand: 'JobsRemote',
  title: '共享你的屏幕，<br>由你决定何时停。',
  intro: '教家人改设置，或与同事一起排查问题。选好窗口，发出邀请，确认对方身份后再分享。',
  action: '打开网页体验版', route: '/app/', peer: 'JobsRemoteKits', peerRoute: '/kits/',
  quick: '能做什么', start: '从邀请到看见，只需三步',
  lead: '先用练习桌面试一次，不必展示自己的文件。',
  modes: ['共享画面', '练习控制', '收回控制'],
  steps: [
    ['选择分享内容', '打开体验版，选「共享屏幕」并在浏览器里确认窗口，或选「共享练习桌面」试用。'],
    ['邀请一个人', '复制一次性邀请链接，私下发给对方。对方打开链接后，先请求观看。'],
    ['亲自点允许', '确认对面是你邀请的人，再允许观看。结束时停止共享，画面就会断开。']
  ],
  questions: [
    ['对方能操作我的电脑吗？', '普通共享只能看。需要对方帮忙翻页时，可单独启动 Mac 演示助手，选择“预览”中的 PDF。你在电脑上确认后，对方可翻页和滚动 30 秒。随时收回，画面继续。'],
    ['我不想把整块屏幕给别人看。', '在浏览器里只选需要展示的窗口。确认前请先检查内容，收起可能弹出私人信息的通知。取消选择就不会开始共享。'],
    ['手机和电脑都能用吗？', 'iPhone 13 的 Safari 27.4 已通过 12 项同机 WebRTC 演练和 8 项离线检查。iOS 应用已在真机上启动，跨设备会话待验。手机能否共享系统屏幕取决于浏览器和系统权限。本站暂不提供原生安装包。'],
    ['客户支持团队怎么接入？', '可用 JobsRemoteKits 在自己的产品中接入共享会话。先打开独立演示，验证授权、收回和停止，再评估具体平台。']
  ],
  architecture: ['共享端', 'WebRTC', '观看端'],
  technical: '浏览器用 WebRTC 传输画面和操作。配置中继后，直连不通时可以经中继建立连接。会话中会显示实际路径。跨公网连通性还需单独验证。'
}
const sdk = {
  brand: 'JobsRemoteKits',
  title: '在你的应用里<br>加入远程协助。',
  intro: '同一条屏幕流，观看与控制分开授权。在浏览器中体验双端交互，再选择宿主需要的能力。',
  action: '运行独立 Demo', route: '/demo/', peer: 'JobsRemote', peerRoute: '/',
  quick: '能力边界', start: '先验证一次完整的授权与撤销',
  lead: '以售后支持为例。坐席需要看见问题，客户始终可以收回练习桌面的操作权。',
  modes: ['浏览器', '会话授权', '坐标映射'],
  steps: [
    ['运行双端演示', '在独立 Demo 中建立本机的两个 WebRTC 端点。先观察练习桌面，确认只看时无法操作。'],
    ['单独授权控制', '在观看端申请操作，在共享端允许。点击练习画布，观察坐标对应的位置。真实屏幕仍然只读。'],
    ['撤销，再停止', '先收回控制，检查画面继续、输入失效。再停掉共享，检查关闭后的旧会话不能继续操作。']
  ],
  questions: [
    ['能只接入屏幕共享吗？', '可以按只看场景评估组件。宿主提供业务身份和邀请上下文，控制必须另行申请。接入正式业务前应验证成员资格、离开与过期行为。'],
    ['Rust、C++ 和 WebRTC 如何分工？', 'Rust 核心负责会话与授权状态，C++ 负责输入坐标映射，浏览器 WebRTC 负责媒体和数据传输。浏览器可通过 WebAssembly 使用核心，原生端接入仍需分别验证。'],
    ['能接管系统鼠标和键盘吗？', '独立演练只操作练习画布。另有 MacOS 演示助手，针对指定 PDF 提供翻页和滚动，每次须在共享者的 Mac 上确认。通用键鼠和其他平台尚未开放。'],
    ['哪些工作由宿主负责？', '宿主核实业务身份与设备，处理邀请、离开和账号变更。上线前应分别验证中继配置、隐私告知、断网回收和业务授权撤销。']
  ],
  architecture: ['宿主应用', '会话授权 · Rust', '坐标映射 · C++'],
  technical: '这张图展示中间件的职责。宿主决定哪些设备可以进入会话。控制必须依附有效共享，坐标只有通过授权校验才可用于交互。'
}
export function mark(kit) {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 44 44"><rect width="44" height="44" rx="13" fill="${kit ? '#9667ff' : '#165be9'}"/><path d="M17 30h-5a3 3 0 0 1-3-3V14a3 3 0 0 1 3-3h20a3 3 0 0 1 3 3v7" stroke="white" stroke-width="3" fill="none"/><path d="M18 18l18 9-7 2-3 8Z" fill="white"/></svg>`
}

const arrow = '<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 12h16M14 6l6 6-6 6"/></svg>'
function stepsDiagram(title, items) {
  return `<div class="figure"><h3>${title}</h3>
    <div class="flow" role="list" aria-label="${title}">${items.map(name => `<b role="listitem">${name}</b>`).join(arrow)}</div></div>`
}
function interactiveDiagram(title, items) {
  return `<div class="figure"><h3>${title}</h3>
    <div class="view" tabindex="0" role="group" aria-label="${title}，加减键缩放，方向键平移，Home 复位">
      <div class="flow">${items.map(name => `<b>${name}</b>`).join(arrow)}</div>
    </div><div class="tools"><button aria-label="缩小">−</button><button>适屏</button><button aria-label="放大">＋</button></div></div>`
}
export function page(kit) {
  const p = kit ? sdk : app
  const diagram = kit ? stepsDiagram : interactiveDiagram
  const link = `<a class="cta" href="${p.route}">${p.action} ${arrow}</a>`
  const logo = `<a class="logo" href="#top"><img width="36" height="36" alt="" src="./Mark.svg">${p.brand}</a>`
  return `<!doctype html>
<html lang="zh-Hans">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="description" content="${p.intro}">
<title>${p.brand} · ${kit?'远程协作组件库':'屏幕共享与远程协助'}</title>
<link rel="icon" href="./Mark.svg"><link rel="stylesheet" href="./Style.css">
<script src="./App.js" defer></script>
</head>
<body id="top" class="${kit?'kit':'product'}">
<header><div class="wrap row">
${logo}
<nav aria-label="主要导航">
  <a href="#steps">${p.start}</a>
  <a href="#quick">${p.quick}</a>
  <a href="#architecture">技术说明</a>
  <a href="#engineering-score">工程评分</a>${kit ? '\n  <a href="#results">测试报告</a>' : ''}
  <a href="#databases">数据库与版本</a>
</nav>
<a class="peer" href="${p.peerRoute}" target="_blank" rel="noopener">${p.peer} ${arrow}</a>
${kit ? '<select id="theme" aria-label="主题"><option value="system">跟随系统</option><option value="light">白天</option><option value="dark">黑夜</option></select>' : ''}
</div></header>
<main>
<section class="hero"><div class="wrap">
  <div class="intro">
    <h1>${p.title}</h1><p>${p.intro}</p>
    <div class="actions">${link}<a class="secondary" href="#quick">${p.quick}</a></div>
    <small>${kit?'独立示例可在本机体验，无需接入 JobsIM。':'普通共享只看。Mac 上的 PDF 翻页需要单独启动助手并授权。'}</small>
  </div>
  <div class="model">
    <div class="stage" role="group" tabindex="0" aria-label="三维示意图，拖动或方向键旋转，Home 复位，空格切换">
      <div class="fallback" aria-hidden="true"><i></i><i></i><i></i></div>
    </div>
    <div class="picker" role="group" aria-label="切换示意图">${p.modes.map((name,i)=>`<button aria-pressed="${i===0}">${name}</button>`).join('')}</div>
    <small id="status" role="status">静态示意图</small>
  </div>
</div></section>
<section id="steps"><div class="wrap">
  <h2>${p.start}</h2><p>${p.lead}</p>
  <ol>${p.steps.map(([title,desc],i)=>`<li><span>0${i+1}</span><h3>${title}</h3><p>${desc}</p></li>`).join('')}</ol>
</div></section>
<section id="quick"><div class="wrap columns">
  <div><h2>${p.quick}</h2><p>${kit?'面向产品选型与开发集成。':'看屏、帮忙和停止，分别由谁决定？'}</p>${link}</div>
  <div>${p.questions.map(([q,a],i)=>`<details${i===0?' open':''}><summary>${q}</summary><p>${a}</p></details>`).join('')}
  <h3>原生端规划</h3><p>iOS、Android、鸿蒙<br>WindowsOS、MacOS、Debian、AlibabaCloudLinux、RockyLinux、Ubuntu</p></div>
</div></section>
<section id="architecture"><div class="wrap columns">
  <div><h2>技术说明</h2><p>${p.technical}</p><a href="#databases">数据库与版本</a></div>
  <div>${diagram(kit?'组件职责':'画面传输', p.architecture)}
  ${diagram('本地运行',['启动服务','打开官网',kit?'独立 Demo':'网页体验版'])}
  <p>在 JobsRemote 根目录运行 <code>node 部署/Serve.mjs</code>，使用终端显示的本机地址。跨设备分享屏幕需另行配置可信 HTTPS 和网络访问。</p>
  </div>
</div></section>
${engineeringScore(kit)}
${kit?`<section id="results"><div class="wrap columns"><h2>测试报告</h2><div id="report" role="status"><p>当前未加载回归或压测数据。请先运行测试并生成结果。</p></div></div></section>`:''}
<section id="databases"><div class="wrap columns">
  <h2>数据库与版本</h2><div>
    <h3>浏览器与服务端</h3>
    <p>官网静态展示，无需账号或业务数据库。体验版信令只在服务内存中短期保存，不持久化邀请。画面和输入不交给信令服务保存。调试指标仅在内存中。</p>
    <h3>依赖与适用范围</h3>
    <p>官网三维模型使用 <a href="./THREE.txt">Three.js 0.180.0</a>。WebRTC 引擎版本由浏览器决定。原生移动端与桌面端的存储、版本和权限随各端另行验证。</p>
  </div>
</div></section>
</main>
<footer id="bottom"><div class="wrap row">${logo}<a href="${p.peerRoute}" target="_blank" rel="noopener">${p.peer}</a><a href="${p.route}">${p.action}</a></div></footer>
<aside aria-label="页面定位" hidden><a href="#top" aria-label="回到顶部">${arrow}</a><a href="#bottom" aria-label="到底部">${arrow}</a></aside>
</body></html>\n`
}
