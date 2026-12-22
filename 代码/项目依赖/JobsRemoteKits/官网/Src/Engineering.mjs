const product = [
  {
    name: '邀请与共享',
    passed: [
      '同一份邀请只能领取一次。',
      '信令服务拒绝角色不符的请求。',
      'Chrome 选择真实标签页后，观看者只能看画面。',
      '共享端停止后，观看端清空画面。'
    ],
    pending: [],
    source: '测试/README.md · 信令、浏览器'
  },
  {
    name: '操作权限',
    passed: [
      '练习桌面收回控制后，视频轨道保持不变。',
      'iPhone 13 Safari 同机演练中，控制权在 30 秒后到期。',
      'MacOS 演示助手经本机授权后，可翻页和滚动指定 PDF。'
    ],
    pending: ['演示助手只支持指定 PDF，通用桌面操作尚未开放。'],
    source: '测试/README.md · 浏览器、iOS、MacOS'
  },
  {
    name: '连接与恢复',
    passed: [
      '本机两端 Chrome 在自动模式下选中直连。',
      '移除直连候选后，两端通过本机 TURN 中继接通。',
      '强制中继时，错误的凭据无法建立连接。'
    ],
    pending: ['尚未验证会话中途断网后的自动恢复。'],
    source: '测试/README.md · 媒体转发'
  },
  {
    name: '客户端覆盖',
    passed: [
      'MacOS ARM64 的 Qt 客户端完成协作页加载与退出清理。',
      'iOS 27.3 模拟器完成安装、启动、明暗切换和退出。临时签名版在 iPhone 13 上两次启动成功。'
    ],
    pending: [
      'iOS、Android 和鸿蒙应用的跨设备真机会话待验。',
      'Windows 和四款 Linux 发行版的 Qt 客户端仍待启动验证。'
    ],
    note: 'iPhone 13（iOS 27.4）的 Safari 通过 20 项检查，独立原生探针两轮各通过 24 项。VMware 已运行 Windows 11 Pro（ARM），尚未验证客户端会话。',
    source: '测试/README.md · 十端入口与应用验证'
  },
  {
    name: '媒体负载',
    passed: ['本机中继同时连接 4 对 Chrome 端点，30 秒内各对视频帧计数均有增长。'],
    pending: [
      '30 秒短测尚不能证明长时间共享稳定。',
      '尚无异地公网的首帧与输入延迟记录。',
      '尚未测量持续共享时的设备发热与耗电。'
    ],
    source: '测试/README.md · 并发短测、后续实测'
  }
]

const sdk = [
  {
    name: '授权规则',
    passed: [
      '共享者可拒绝控制申请，之后再接受新申请。',
      '许可到期后，核心拒绝继续操作。',
      '事件不能复用上一轮授权。',
      '重复或乱序的输入不会再次生效。'
    ],
    pending: [],
    source: '代码/项目代码/Core/README.md · 首轮压测记录'
  },
  {
    name: '核心回归',
    passed: [
      'MacOS 原生、翻译运行和 WebAssembly 各完成 10 万次会话、200 万次有效输入和 10 万次撤权拦截。',
      '原生端 16 个线程竞争同一序号，只有一次通过。',
      'WebAssembly 的 256 个会话槽位占满后，额外申请被拒绝。',
      '坐标测试覆盖边缘像素和无效输入。'
    ],
    pending: [],
    source: '代码/项目代码/Core/README.md · 首轮压测记录及 Tests 用例'
  },
  {
    name: '平台接入',
    passed: [
      'Apple 组件在 MacOS 和 iOS 模拟器各通过 3 项 Swift 用例。iPhone 13 真机两轮各通过 16 项原生检查。',
      'Android API 36 模拟器通过 JNI 调用，Java 完成 1,000 次会话。',
      'iPhone 13 Safari 通过 8 项离线 WebAssembly 检查。'
    ],
    pending: ['鸿蒙动态库已编出，尚未在真机运行。'],
    source: '代码/项目代码/Packages · 各端 README.md 及官网测试报告'
  },
  {
    name: '示例宿主',
    passed: [
      '13 个宿主内嵌的离线页均与组件交付内容一致。',
      'Android Java 和 Kotlin 宿主在模拟器完成授权流程。',
      'SwiftUI 宿主在模拟器验证了撤销和 30 秒自然到期。'
    ],
    pending: ['React Native 已打包，尚未在原生界面操作演练页。'],
    source: 'JobsRemote/测试/README.md · 宿主与原生包'
  },
  {
    name: '桌面兼容',
    passed: [
      'MacOS ARM64 通过 CTest、终端交互和退出验证。',
      'MacOS 翻译环境下，Win64 与 System V 调用约定各通过 257 轮。'
    ],
    pending: [
      'WindowsOS 仅有交叉检查，尚未在目标系统执行。',
      'Debian、Ubuntu、RockyLinux 和 AlibabaCloudLinux 尚未完成本机回归。'
    ],
    source: '代码/项目代码/Packages/Desktop/README.md · 复验范围与逐台验证终端程序'
  }
]

const weight = 5

function gap(text) {
  return `<mark class="score-gap">${text}</mark>`
}

function breakdown({ name, passed, pending, note, source }) {
  if (passed.length + pending.length !== 4) throw new Error(name + ' 需要 4 个验收点')
  const points = `${passed.length * weight}/20`
  const rows = [
    ...passed.map(point => `<li><b class="passed">通过</b>${point}</li>`),
    ...pending.map(point => `<li><b>${gap('待验')}</b><div>${gap(point)}</div></li>`)
  ].join('')
  const marks = '<i class="met"></i>'.repeat(passed.length) + '<i></i>'.repeat(pending.length)
  return `<details>
    <summary>${name}<span class="score-bar" aria-hidden="true">${marks}</span><span class="score-points">${pending.length ? gap(points) : points}</span></summary>
    <ul>${rows}</ul>${note ? `<p>${note}</p>` : ''}<small>依据 · ${source}</small>
  </details>`
}

export function engineeringScore(kit) {
  const groups = kit ? sdk : product
  const passed = groups.reduce((sum, group) => sum + group.passed.length, 0)
  const scope = kit
    ? '评估组件授权、合成输入与宿主接入。核心压测不衡量媒体吞吐量。'
    : '评估屏幕共享开发预览版。连接测试在本机完成，' + gap('公网表现待验。')
  return `<section id="engineering-score" aria-labelledby="score-title"><div class="wrap columns">
    <div>
      <h2 id="score-title">工程评分</h2>
      <div class="score-total">${passed * weight}<span>/100</span></div>
      <strong>通过 ${passed} 项 · ${passed < 20 ? gap(`待验 ${20 - passed} 项`) : '待验 0 项'}</strong>
      <p>${scope}</p>
      <small>项目自评 · <time datetime="2026-12-22">2026-12-22</time> 复核<br>依据 12 月 20 至 22 日的验证记录</small>
    </div>
    <div class="score-list">
      <small>每个分项含 4 个验收点。通过得 5 分，待验得 0 分。展开查看依据。</small>
      ${groups.map(breakdown).join('\n      ')}
    </div>
  </div></section>`
}
