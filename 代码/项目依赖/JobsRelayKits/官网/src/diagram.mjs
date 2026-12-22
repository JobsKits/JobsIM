const panel=document.querySelector('.graphs')
const charts=[...panel.querySelectorAll('.diagram')]
const picker=document.querySelector('#chart')
const reset=document.querySelector('#reset')
const states=charts.map(()=>({x:0,y:0,z:1}))
let active=0
function move(dx=0,dy=0,factor=1,px=0,py=0) {
  const s=states[active], old=s.z
  s.z=Math.min(8,Math.max(1,s.z*factor))
  const limit=(p,size)=>Math.min(1,Math.max(-1,p/(size||1)))*size
  s.x=limit(px+(s.x-px)*s.z/old+dx,panel.clientWidth*(s.z-1)/2)
  s.y=limit(py+(s.y-py)*s.z/old+dy,panel.clientHeight*(s.z-1)/2)
  charts[active].style.transform='translate('+s.x+'px,'+s.y+'px) scale('+s.z+')'
  reset.textContent=Math.round(s.z*100)+'%'
}
const source = document.querySelector('#source')
const files = __CHARTS__?.map(text => URL.createObjectURL(new Blob([text], {type:'text/plain;charset=utf-8'})))
function selectSource() {
  const name='diagram-'+active+'.mmd'
  source.download=name
  source.href=files?.[active] || './'+name
}
selectSource()
picker.onchange=()=>{
  active=Number(picker.value)
  charts.forEach((c,i)=>c.hidden=i!==active)
  selectSource()
  move()
}
reset.onclick=()=>move(0,0,0)
document.querySelector('#minus').onclick=()=>move(0,0,0.8)
document.querySelector('#plus').onclick=()=>move(0,0,1.25)
panel.onkeydown=e=>{
  const op={'+':[0,0,1.25],'=':[0,0,1.25],'-':[0,0,0.8],'0':[0,0,0],ArrowUp:[0,60],ArrowDown:[0,-60],ArrowLeft:[60],ArrowRight:[-60]}[e.key]
  if(op){e.preventDefault();move(...op)}
}
function local(e) {
  const r=panel.getBoundingClientRect()
  return {x:e.clientX-r.x-r.width/2,y:e.clientY-r.y-r.height/2}
}
panel.addEventListener('wheel',e=>{
  e.preventDefault()
  const p=local(e)
  move(0,0,Math.exp(-e.deltaY*0.003),p.x,p.y)
},{passive:false})
const touches=new Map()
function center(){
  const [a,b=a]=touches.values()
  return {x:(a.x+b.x)/2,y:(a.y+b.y)/2,d:Math.max(1,Math.hypot(a.x-b.x,a.y-b.y))}
}
panel.onpointerdown=e=>{
  if(touches.size>1||e.button>1)return
  e.preventDefault()
  panel.focus({preventScroll:true})
  panel.setPointerCapture(e.pointerId)
  touches.set(e.pointerId,local(e))
}
panel.onpointermove=e=>{
  if(!touches.has(e.pointerId))return
  const a=center()
  touches.set(e.pointerId,local(e))
  const b=center()
  if(e.buttons===4)move(0,0,Math.exp((a.y-b.y)/160),a.x,a.y)
  else move(b.x-a.x,b.y-a.y,b.d/a.d,a.x,a.y)
}
panel.onlostpointercapture=panel.onpointerup=panel.onpointercancel=e=>touches.delete(e.pointerId)
new ResizeObserver(()=>move()).observe(panel)
