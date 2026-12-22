import {groups,score,states,readReport} from './score.mjs'
import './diagram.mjs'
const $=s=>document.querySelector(s)
const reports=__REPORTS__
const media = matchMedia('(prefers-color-scheme: dark)')
function theme() {document.documentElement.dataset.theme=media.matches?'dark':'light'}
theme()
media.addEventListener('change',theme)
const cases=[
  ['直连受阻，','就走中继。','临时协助时，访客通过浏览器接入。长期互访时，把设备加入私网，按身份分配访问权限。'],
  ['设备入网，','按需放行。','为常用设备分配稳定的私网地址，再决定谁可以访问哪项服务。连接路径改变，权限依旧受控。']
]
const descriptions=['两端直接互通，数据无需经过中继。','两端无法直连，获准的流量由中继节点转发。','直连恢复，验证新路径后停止使用中继。','访问策略拒绝了请求，切换路径也无法获得授权。']
const icons=['端点 A　⇄　端点 B','端点 A　⇄　中继　⇄　端点 B','端点 A　⇄　端点 B','端点 A　×　端点 B']
let scene=0,route=1, renderer
function show(){
  const [start,end,intro]=cases[scene]
  $('#headline').replaceChildren(start,document.createElement('br'),el('em',end))
  $('#intro').textContent=intro
  document.querySelectorAll('[data-scene]').forEach(b=>b.setAttribute('aria-pressed',Number(b.dataset.scene)===scene))
  document.querySelectorAll('[data-route]').forEach(b=>b.setAttribute('aria-pressed',Number(b.dataset.route)===route))
  $('.caption').textContent=descriptions[route]
  $('#route-icon').textContent=icons[route]
  renderer?.(route,scene)
}
document.querySelectorAll('[data-scene]').forEach(b=>b.onclick=()=>{scene=+b.dataset.scene;route=scene?0:1;show()})
document.querySelectorAll('[data-route]').forEach(b=>b.onclick=()=>{route=+b.dataset.route;show()})
$('canvas').onkeydown=e=>{
  if(['ArrowLeft','ArrowRight'].includes(e.key)){
    e.preventDefault()
    route=(route+(e.key==='ArrowLeft'?3:1))%4
    show()
  }
}
import('./scene.mjs').then(m=>{
  renderer=m.init($('canvas'),$('#motion'))
  show()
}).catch(()=>{$('canvas').hidden=true})
const jumps=$('.jumps')
for(const link of document.querySelectorAll('#engineering-score .refs a')){
  link.addEventListener('click',()=>{ document.getElementById(link.hash.slice(1)).open=true })
}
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

function el(tag,text='',className=''){
  const n=document.createElement(tag)
  n.textContent=text
  n.className=className
  return n
}
function link({title,url}){
  const n=el('a',title)
  n.href=url
  n.rel='noopener noreferrer'
  n.target='_blank'
  return n
}
const percent=n=>Math.round(n*100)+'%'
function label(s) {
  if(!s.rated) return '尚未评测'
  if(s.complete) return s.lower+' / '+s.max+' 分'
  return '已获 '+s.lower+' 分，区间 '+s.lower+'–'+s.upper
}
function details(p,k,title) {
  const part=p.rows.filter(r=>r.id.startsWith(k)), s=score(part)
  const d=el('details'), top=el('summary')
  top.append(el('span',p.name,'mobile-name'),el('b',label(s)))
  top.setAttribute('aria-label',[title,p.name,label(s),'查看逐项证据'].join('，'))
  const levels=[...new Set(part.map(x=>x.level).filter(Boolean))]
  const rate=s.rate===null?(s.unknown?'暂无适用结果':'不适用'):percent(s.rate)
  top.append(el('small','覆盖 '+s.rated+'/'+s.total+'　'+(levels.join('、')||states[p.default])))
  d.append(top,el('p',p.environment),el('p','适用点通过率 '+rate))
  for(const row of part){
    const item=el('div','','point')
    item.append(el('strong',row.id+'　'+row.title+' · 5 分'),el('p',states[row.state]+'　'+row.note,row.state))
    if(row.owner)item.append(el('small',[row.owner,row.level,row.reviewer].join(' / ')))
    if(row.evidence)item.append(el('p',row.evidence))
    if(row.retest)item.append(el('p','复核记录　'+row.retest))
    if(Number.isInteger(row.source))item.append(link(p.sources[row.source]))
    d.append(item)
  }
  return d
}
function draw(products,info) {
  const out=$('#report')
  const complete=products.every(p=>p.summaryScore.complete)
  out.replaceChildren(el('p',(reports[0]===info?'':'历史快照　')+info.date+'　四个维度各 25 分。'+(complete?'全部项目已判定。':'有项目未完成验证，暂不排名。')+'展开分项可查看证据。'))
  if(!complete)out.append(el('p','已获分仅来自已核验项目。三方覆盖率不同，请勿把区间下限当作产品总分。','caution'))
  const cards=el('div','','products')
  for(const p of products){
    const card=el('article')
    card.append(el('h3',p.name),el('small',p.version),el('p',p.summary))
    const s=p.summaryScore
    card.append(el('small','覆盖率 '+percent(s.coverage)+'（'+s.rated+'/20）','coverage'))
    card.append(el('strong',label(s)))
    if(s.rated&&p.default==='limited')card.append(el('small','仅核对公开接口，没有运行分数。','scope'))
    if(s.risk)card.append(el('p','关键安全项失败，不建议上线。','fail'))
    if(!s.rated)card.append(el('p',p.reason,'reason'))
    const refs=el('div','','refs')
    refs.append(...p.sources.map(link))
    card.append(refs)
    cards.append(card)
  }
  out.append(cards)
  const table=el('div','','scores')
  const h=el('div','','score-row cols')
  h.append(el('strong','评测维度'),...products.map(p=>el('strong',p.name)))
  table.append(h)
  for(const [k,title] of groups) {
    const row=el('div','','score-row')
    row.append(el('h3',title),...products.map(p=>details(p,k,title)))
    table.append(row)
  }
  out.append(table)
  if (info.data && !info.url) {
    info.url=URL.createObjectURL(new Blob([info.data],{type:'application/json;charset=utf-8'}))
  }
  const source=link({title:'查看本次逐项记录',url:info.url||'./'+info.file})
  const foot=el('p','','hint')
  foot.append(source,'　规则 1.0，所有运行数据仅代表列出的条件。')
  out.append(foot)
}
let request=0
const picker=$('#version')
for(const r of reports)picker.add(new Option(r.id,r.id))
function reportURL() {
  const u=new URL(location.href)
  u.search=''
  u.searchParams.set('report',picker.value)
  u.hash='reports'
  return u
}
async function load(id) {
  const seq=++request
  const out=$('#report')
  out.textContent='正在读取评测报告…'
  const r=reports.find(x=>x.id===id)
  picker.value=id
  $('#copy').disabled=true
  $('#copy-status').textContent=''
  try {
    if(!r) throw Error('没有对应版本的报告')
    const resp=r.data===undefined ? await fetch('./'+r.file,{cache:'no-store'}) : new Response(new TextEncoder().encode(r.data))
    if(!resp.ok)throw Error('未找到报告文件')
    const data=await resp.arrayBuffer()
    if(!crypto.subtle)throw Error('请通过 HTTPS 打开以校验报告')
    const hash=await crypto.subtle.digest('SHA-256',data)
    if(Array.from(new Uint8Array(hash),v=>v.toString(16).padStart(2,'0')).join('')!==r.digest)
      throw Error('文件摘要不匹配')
    const products=readReport(JSON.parse(new TextDecoder().decode(data)))
    if(seq!==request)return
    draw(products,r)
    $('#copy').disabled=location.protocol==='file:'
    if(location.protocol==='file:') $('#copy-status').textContent='本地预览，部署官网后可分享网址。'
  }catch(e){
    if(seq!==request)return
    if(!reports.length){out.textContent='尚未发布评测，请在发布后重新打开。';return}
    const retry=el('button',r?'重新加载':'读取最新报告')
    retry.onclick=()=>{if(r)load(id);else {picker.selectedIndex=0;picker.onchange()}}
    out.replaceChildren(el('p','评测暂不可用。'+e.message),retry)
  }
}
if(!reports.length)picker.disabled=$('#copy').disabled=true
picker.onchange=()=>{history.replaceState(null,'',reportURL());load(picker.value)}
$('#copy').onclick=async()=>{
  const url=reportURL().href
  try {await navigator.clipboard.writeText(url);$('#copy-status').textContent='报告链接已复制'}
  catch{$('#copy-status').textContent=url}
}
load(new URL(location.href).searchParams.get('report')??reports[0]?.id).then(()=>{
  // 评测表异步插入后，再定位从说明文档直达的评分和实测详情。
  const target=document.getElementById(location.hash.slice(1))
  if(target?.matches('details.method'))target.open=true
  if(target?.matches('#engineering-score,details.method'))target.scrollIntoView()
})
