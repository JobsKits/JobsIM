import bundledResults from '../Results.json'
import { mount } from './Scene.js'
import { installPreferences } from './Language.js'

const one = s => document.querySelector(s)
const jumps = one('aside')
const [up, down] = jumps.querySelectorAll('a')
const scroller = document.scrollingElement
const header = document.querySelector('header')

function updateJumps() {
  const end = scroller.scrollHeight - scroller.clientHeight
  const focused = document.activeElement
  jumps.hidden = end <= 1
  up.hidden = scroller.scrollTop <= 1
  down.hidden = scroller.scrollTop >= end - 1
  if (jumps.hidden) return
  if (focused === up && up.hidden) down.focus({ preventScroll: true })
  if (focused === down && down.hidden) up.focus({ preventScroll: true })
}

function layout() {
  document.documentElement.style.setProperty('--bar-height', header.offsetHeight + 'px')
  updateJumps()
}

jumps.addEventListener('click', event => {
  const link = event.target.closest('a')
  if (!link || event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return
  event.preventDefault()
  window.scrollTo({ top: link === up ? 0 : scroller.scrollHeight, behavior: 'instant' })
  updateJumps()
})
const resize = new ResizeObserver(layout)
resize.observe(header)
resize.observe(document.body)
window.addEventListener('resize', layout)
window.addEventListener('scroll', updateJumps, { passive: true })
layout()

if (__KIT__) {
  installPreferences()
  // 双击首页时没有服务端路由，复用随组件分发的离线练习。
  if (location.protocol === 'file:') {
    for (const link of document.querySelectorAll('a[href="/demo/"]')) {
      link.href = '../.测试/接入验证/Web/Embedded/index.html'
      link.title = '在本机练习申请、允许和收回控制'
    }
    for (const link of document.querySelectorAll('a[href="/"]')) {
      link.href = 'https://jobskits.github.io/JobsRemote/'
    }
  }

  const results = location.protocol === 'file:'
    ? Promise.resolve(bundledResults)
    : fetch('./Results.json', { cache:'no-store' }).then(r => r.ok ? r.json() : null)
  results.then(data => {
    if (!Array.isArray(data?.items) || !data.items.length) return
    const report = one('#report')
    // 在线报告晚到时保住下方锚点的位置，读者已离开该区域则不干预。
    const anchor = one('#databases:target, #bottom:target')
    const top = anchor?.getBoundingClientRect().top
    const el = (tag,text) => Object.assign(document.createElement(tag), { textContent:text })
    report.replaceChildren(el('h3',data.title || '最新记录'))
    for (const { name, value, detail } of data.items) {
      report.append(el('strong', name+' · '+value), el('p',detail||''))
    }
    if (top >= -1 && top < innerHeight) {
      const shift = anchor.getBoundingClientRect().top - top
      if (shift > 0) window.scrollBy({ top:shift, behavior:'instant' })
    }
  }).catch(() => { /* 静态说明在离线时保留。 */ })
} else if (location.protocol === 'file:') {
  for (const link of document.querySelectorAll('a[href="/kits/"]')) {
    link.href = 'https://jobskits.github.io/JobsRemoteKits/'
  }
}

if (!__KIT__) document.querySelectorAll('.view').forEach(setupDiagram)
function setupDiagram(view) {
  const flow = view.firstElementChild
  const fingers = new Map()
  let x = 0, y = 0, zoom = 1
  const draw = () => {
    const dx = view.clientWidth * Math.max(.1,zoom/2-.3)
    const dy = view.clientHeight * Math.max(.1,zoom/2-.3)
    x = Math.min(dx,Math.max(-dx,x))
    y = Math.min(dy,Math.max(-dy,y))
    flow.style.transform = 'translate('+x+'px,'+y+'px) scale('+zoom+')'
  }
  function scale(ratio, cx, cy) {
    const rect = view.getBoundingClientRect()
    const next = Math.max(.6,Math.min(5,zoom*ratio))
    x += ((cx ?? rect.x+rect.width/2)-rect.x-rect.width/2-x)*(1-next/zoom)
    y += ((cy ?? rect.y+rect.height/2)-rect.y-rect.height/2-y)*(1-next/zoom)
    zoom = next
    draw()
  }
  function reset() { x=y=0; zoom=1; draw() }
  const actions=[()=>scale(.8),reset,()=>scale(1.25)]
  view.nextElementSibling.querySelectorAll('button').forEach((b,i)=>b.onclick=actions[i])
  view.onkeydown = e => {
    if (e.ctrlKey||e.metaKey) return
    const keys = { '-':actions[0], Home:reset, '0':reset, '+':actions[2], '=':actions[2],
      ArrowLeft:()=>x-=16, ArrowRight:()=>x+=16, ArrowUp:()=>y-=16, ArrowDown:()=>y+=16 }
    if (Object.hasOwn(keys,e.key)) { e.preventDefault(); keys[e.key](); draw() }
  }
  view.addEventListener('wheel', e => {
    e.preventDefault()
    scale(Math.exp(-e.deltaY*.002),e.clientX,e.clientY)
  },{ passive:false })
  view.onpointerdown=e=>{
    if (e.button>1) return
    e.preventDefault()
    view.focus({ preventScroll:true })
    view.setPointerCapture(e.pointerId)
    fingers.set(e.pointerId,e)
  }
  function geometry() {
    const [a,b=a]=fingers.values()
    return [(a.clientX+b.clientX)/2,(a.clientY+b.clientY)/2,Math.hypot(b.clientX-a.clientX,b.clientY-a.clientY)]
  }
  view.onpointermove=e=>{
    const last=fingers.get(e.pointerId)
    if(!last)return
    const [cx,cy,d]=geometry()
    fingers.set(e.pointerId,e)
    const [nx,ny,nd]=geometry()
    if(last.button===1) return scale(Math.exp((cy-ny)*.01),last.clientX,last.clientY)
    if(d>1&&nd>1) scale(nd/d,cx,cy)
    x+=nx-cx; y+=ny-cy; draw()
  }
  view.onlostpointercapture=e=>fingers.delete(e.pointerId)
  new ResizeObserver(draw).observe(view)
}

let active=0
const stage=one('.stage')
const status=one('#status')
const buttons=[...document.querySelectorAll('.picker button')]
const labels=__KIT__ ? ['浏览器提供画面和交互','Rust 检查会话与授权','C++ 映射画布坐标'] :
  ['对方只看，你来操作','授权后可操作练习桌面','画面继续，操作权回到你手里']
let scene
function select(i){
  active=i
  buttons.forEach((b,n)=>b.setAttribute('aria-pressed',String(n===i)))
  if (scene) scene.show(i)
  stage.parentNode.dataset.step=String(i)
  status.textContent=labels[i]+' · '+(stage.classList.contains('active') ? '拖动旋转示意图' : '静态示意图')
}
buttons.forEach((b,i)=>b.onclick=()=>select(i))
const next=()=>select((active+1)%buttons.length)
try { scene=mount(stage,next,()=>select(active)) } catch { stage.classList.remove('active') }
select(0)
stage.addEventListener('keydown',e=>{
  if(e.key==='Enter'||e.key===' '){ e.preventDefault();next() }
})
