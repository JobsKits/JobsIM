import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'

const PI=Math.PI
function mesh(parent,geometry,material,x,y,z) {
  const object=new T.Mesh(geometry,material)
  object.position.set(x,y,z)
  parent.add(object)
  return object
}
const color=value=>new T.MeshStandardMaterial({color:value,roughness:.42,metalness:.17})
const plain=value=>new T.MeshBasicMaterial({color:value})
function slab(parent,w,h,d,r,m,x=0,y=0,z=0){
  return mesh(parent,new RoundedBoxGeometry(w,h,d,3,r),m,x,y,z)
}
function landscape(){
  const canvas=document.createElement('canvas')
  canvas.width=1200; canvas.height=800
  const g=canvas.getContext('2d')
  const sky=g.createLinearGradient(0,0,400,700)
  ;['#1971ff','#62dbf6','#ffdfaf','#fa897e'].forEach((c,i)=>sky.addColorStop(i/3,c))
  g.fillStyle=sky; g.fillRect(0,0,1200,800)
  g.fillStyle='#ffedbb'; g.beginPath(); g.arc(560,305,125,0,PI*2); g.fill()
  ;['#c18bc6','#9564c0','#6955c7','#344cba','#202f84','#0c2462'].forEach((c,i)=>{
    g.fillStyle=c
    g.beginPath();g.moveTo(0,800)
    for(let x=0;x<=1200;x+=3)g.lineTo(x,310+82*i+100*Math.sin(x/196+i*1.6)+27*Math.sin(x/85+i*3)+8*Math.sin(x/23))
    g.lineTo(1200,800);g.fill()
  })
  const tex=new T.CanvasTexture(canvas)
  tex.colorSpace=T.SRGBColorSpace
  return new T.MeshBasicMaterial({map:tex})
}
function product(root){
  root.rotation.y=.16
  const screen=landscape()
  const chrome=color('#b5d5fb'),dark=color('#121d39')
  const pc=new T.Group()
  root.add(pc); pc.position.set(-.66,.27,0)
  slab(pc,5.38,3.4,.24,.12,chrome)
  slab(pc,5.31,3.33,.16,.08,dark,0,0,.072)
  mesh(pc,new T.PlaneGeometry(5.02,3.04),screen,0,0,.156)
  slab(pc,.88,1.06,.17,.08,chrome,0,-2,-.12)
  slab(pc,1.9,.15,1.08,.07,chrome,0,-2.48,.04)
  const phone=new T.Group()
  root.add(phone)
  phone.position.set(2.29,-.38,1.4)
  phone.rotation.set(.005,-.42,-.08)
  slab(phone,1.69,3.26,.33,.16,chrome)
  slab(phone,1.64,3.2,.2,.1,dark,0,0,.085)
  const display=screen.clone()
  display.map=screen.map.clone()
  display.map.repeat.x=.34;display.map.offset.x=.28
  mesh(phone,new T.PlaneGeometry(1.51,2.99),display,0,0,.19)
  slab(phone,.54,.13,.074,.035,dark,0,1.36,.21)
  slab(phone,.63,.035,.02,.01,plain(0xffffff),0,-1.39,.2)
  const cursor=new T.Group()
  root.add(cursor);cursor.rotation.z=.12
  const shape=new T.Shape()
  shape.moveTo(0,0);shape.lineTo(.08,-1.12);shape.lineTo(.43,-.78)
  shape.lineTo(.69,-1.18);shape.lineTo(.9,-1.04);shape.lineTo(.65,-.66);shape.lineTo(1.13,-.6);shape.closePath()
  const paint=plain('#ff674d')
  const geo=new T.ExtrudeGeometry(shape,{depth:.09,bevelThickness:.035,bevelSize:.035,bevelSegments:4})
  mesh(cursor,geo,paint,0,0,.12)
  mesh(cursor,new T.ExtrudeGeometry(shape,{depth:.08,bevelThickness:.07,bevelSize:.1,bevelSegments:6}),plain('#ffffff'),0,0,-.03)
  const ring=mesh(root,new T.TorusGeometry(.47,.037,9,60),plain('#fff8df'),0,0,0)
  return (i,t)=>{
    paint.color.set(['#ff674d','#07b792','#315ffe'][i])
    cursor.position.set([.06,-1.7,-2.08][i], [.28,1,.3][i]+.08*Math.sin(t*2),1.14)
    ring.visible=i===1
    ring.position.copy(cursor.position)
    ring.scale.setScalar(1+.13*Math.sin(5*t))
  }
}
function developer(root){
  root.rotation.set(0,-.61,0)
  const tiles=[]
  const nodes=[]
  const white=plain('#e0dbff')
  const ink=plain('#070925')
  const colors=['#78f6ff','#b886ff','#fc82bb']
  for(let i=0;i<3;i++){
    const g=new T.Group()
    root.add(g); tiles.push(g)
    const trace=plain(colors[i])
    const body=color(['#195baf','#7528dd','#872e79'][i])
    slab(g,3.62,.23,3.62,.11,body)
    slab(g,3.55,.07,3.55,.03,trace,0,-.095)
    slab(g,3.4,.06,3.4,.026,ink,0,.102)
    slab(g,1.57,.24,1.57,.11,body,0,.22)
    for(let edge=0;edge<4;edge++){
      const pins=new T.Group()
      pins.rotation.y=PI/2*edge;g.add(pins)
      for(let k=-5;k<=5;k++){
        slab(pins,.03,.015,.57,.005,trace,k*.16,.14,1.12)
        slab(pins,.086,.08,.28,.035,white,k*.16,.16,1.51)
      }
    }
    for(let k=-1;k<=1;k++){
      slab(g,1.02,.035,.086,.016,white,0,.36,k*.27).rotation.y=-.28
    }
    for(let j=0;j<4;j++){
      const x=j&1?1.46:-1.46,z=j&2?1.46:-1.46
      mesh(g,new T.CylinderGeometry(.075,.075,.08,20),trace,x,.18,z)
      if(i<2)nodes.push(mesh(root,new T.SphereGeometry(.065,16,12),trace,x,0,z))
    }
  }
  return (mode,t)=>{
    tiles.forEach((o,i)=>{o.position.y=(1-i)*1.28+Math.sign(mode-i)*.24;o.position.z=mode===i?.49:0})
    nodes.forEach((o,i)=>{
      const a=Math.floor(i/4)
      o.position.lerpVectors(tiles[a].position,tiles[a+1].position,(t*.64+i*.17)%1)
      o.position.x+=i&1?1.46:-1.46
      o.position.z+=i&2?1.46:-1.46
    })
  }
}
export function mount(stage,next,refresh){
  const canvas=document.createElement('canvas')
  const gl=canvas.getContext('webgl2',{ antialias:true, alpha:true })
  if(!gl) return
  const renderer=new T.WebGLRenderer({canvas,context:gl,alpha:true,antialias:true})
  const scene=new T.Scene(), group=new T.Group(), root=new T.Group()
  scene.add(group);group.add(root)
  const camera=new T.OrthographicCamera(-4,4,3,-3,.1,60)
  camera.position.z=15
  const light=new T.DirectionalLight(0xffffff,2.1)
  light.position.set(-4,8,6)
  scene.add(light,new T.HemisphereLight(0xebf5ff,0xa1adff,2.3))
  const animate=__KIT__?developer(root):product(root)
  const reduce=matchMedia('(prefers-reduced-motion: reduce)')
  let frame=0,visible=false,lost=false,step=0,yaw=0,pitch=0,last=0
  function render(t=0){
    if(!visible||lost||document.hidden) return
    const time=reduce.matches?0:t/1000
    if(t===0||t-last>=33){
      animate(step,time)
      group.rotation.set((__KIT__?.42:.16)+pitch,yaw+.07*Math.sin(time*.63),-.07)
      renderer.render(scene,camera)
      last=t
    }
    if(!reduce.matches)frame=requestAnimationFrame(render)
  }
  function restart(){cancelAnimationFrame(frame);render()}
  stage.append(canvas)
  function change(value){
    lost=value
    stage.classList.toggle('active',!lost)
    restart();refresh()
  }
  canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();change(true)})
  canvas.addEventListener('webglcontextrestored',()=>change(false))
  new ResizeObserver(()=>{
    renderer.setPixelRatio(Math.min(devicePixelRatio,2))
    renderer.setSize(stage.clientWidth,stage.clientHeight,false)
    camera.right=3*stage.clientWidth/stage.clientHeight;camera.left=-camera.right
    camera.updateProjectionMatrix()
    restart()
  }).observe(stage)
  new IntersectionObserver(([entry])=>{visible=entry.isIntersecting;restart()}).observe(stage)
  document.addEventListener('visibilitychange',restart)
  reduce.addEventListener('change',restart)
  let drag
  stage.onpointerdown=e=>{
    drag={x:e.clientX,y:e.clientY,yaw,pitch}
    stage.setPointerCapture(e.pointerId)
  }
  stage.onpointermove=e=>{
    if(!drag)return
    yaw=drag.yaw+(e.clientX-drag.x)*.01
    pitch=T.MathUtils.clamp(drag.pitch+(e.clientY-drag.y)*.008,-.6,.6)
    restart()
  }
  stage.onpointerup=e=>{
    if(drag&&Math.hypot(drag.x-e.clientX,drag.y-e.clientY)<5) next()
    drag=null
  }
  stage.onpointercancel=()=>drag=null
  stage.onkeydown=e=>{
    if(!['ArrowLeft','ArrowRight','ArrowUp','ArrowDown','Home'].includes(e.key))return
    e.preventDefault()
    if(e.key==='Home')pitch=yaw=0
    else if(e.key==='ArrowUp'||e.key==='ArrowDown')pitch=T.MathUtils.clamp(pitch+(e.key==='ArrowUp'?-.13:.13),-.6,.6)
    else yaw+=e.key==='ArrowLeft'?-.2:.2
    restart()
  }
  stage.classList.add('active')
  return {show(i){step=i;restart()}}
}
