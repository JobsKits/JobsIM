import * as T from 'three'
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js'

export function init(canvas, motion) {
  const context=canvas.getContext('webgl2',{alpha:true,antialias:true})
  if(!context)throw Error('WebGL unavailable')
  const renderer=new T.WebGLRenderer({canvas,context,alpha:true,antialias:true})
  renderer.setPixelRatio(Math.min(devicePixelRatio,2))
  const scene=new T.Scene()
  const camera=new T.OrthographicCamera(-5.5,5.5,3.5,-3.5,.1,50)
  camera.position.set(0,7.5,12)
  camera.lookAt(0,.85,0)
  const parent=new T.Group()
  scene.add(parent,new T.HemisphereLight(0xcfeaff,0x4278bb,2))
  const light=new T.DirectionalLight(0xffffff,3)
  light.position.set(3,8,5)
  scene.add(light)
  const aqua=0x49ffdf,ice=0xb9d6ff,blue=0x6079ff,ink=0x112857
  function solid(to,geo,color,x,y,z,flat=false) {
    const mat=flat?new T.MeshBasicMaterial({color}):new T.MeshStandardMaterial({color,roughness:.32,metalness:.32})
    const obj=new T.Mesh(geo,mat)
    obj.position.set(x,y,z)
    to.add(obj)
    return obj
  }
  function box(to,x,y,z,w,h,d,color,r=.08,flat=false) {
    return solid(to,new RoundedBoxGeometry(w,h,d,2,r),color,x,y,z,flat)
  }
  function ring(to,y,r,w,color){
    const a=solid(to,new T.TorusGeometry(r,w,6,100),color,0,y,0,true)
    a.rotation.x=Math.PI/2
    return a
  }
  const dots=[]
  for(let i=-19;i<=19;i++)
    for(let j=-15;j<15;j++)if(i*i+j*j<235)dots.push(i*.38,-.13,j*.38)
  const grid=new T.BufferGeometry()
  grid.setAttribute('position',new T.Float32BufferAttribute(dots,3))
  parent.add(new T.Points(grid,new T.PointsMaterial({size:.023,color:0x648aca})))
  function stand(x,z,angle) {
    const g=new T.Group()
    parent.add(g)
    g.position.set(x,0,z)
    g.rotation.y=angle
    ring(g,-.05,1.53,.014,0x3662b6)
    box(g,0,0,0,2.25,.22,1.87,0x344789,.15)
    box(g,0,.125,0,2.2,.04,1.85,0x617cfc,.08,true)
    box(g,0,.22,0,2.2,.17,1.85,0x334f9e,.1)
    return g
  }
  const hub=stand(0,-1.87,-.52)
  const indicators=[]
  for(let i=0;i<3;i++){
    const y=.61+i*.53
    box(hub,0,y,0,1.94,.45,1.58,ice,.12)
    box(hub,0,y,.78,1.67,.27,.06,ink)
    indicators.push(box(hub,-.6,y,.83,.25,.061,.026,aqua,.02,true))
    for(let j=0;j<7;j++)box(hub,.02+j*.105,y,.825,.04,.12,.01,blue,.009,true)
  }
  for(const r of [.17,.3,.44])ring(hub,1.905,r,.03,ink)
  const devices=[]
  for(const side of [-1,1]){
    const g=stand(side*3.18,1.52,-side*.43)
    devices.push(g)
    box(g,0,.38,.1,1.87,.12,1.18,ice)
    box(g,0,.443,.09,1.55,.02,.55,ink)
    for(let j=0;j<4;j++)box(g,0,.46,-.08+j*.11,1.44,.012,.032,0x759dc9)
    box(g,0,.45,.515,.65,.01,.22,0x7395d5)
    const screen=new T.Group()
    screen.position.set(0,.41,-.39)
    screen.rotation.x=-.2
    g.add(screen)
    box(screen,0,.62,0,1.87,1.29,.13,ice)
    box(screen,0,.62,.07,1.73,1.1,.04,ink)
    box(screen,0,.99,.104,1.5,.115,.01,blue)
    for(let j=0;j<4;j++){
      const w=[.75,1.08,.55,.91][j]
      box(screen,-.71+w/2,.79-j*.15,.11,w,.052,.01,j%2?aqua:0x88a6ff,.02,true)
    }
  }
  function route(a,b,mid) {
    const g=new T.Group()
    parent.add(g)
    const line=new T.QuadraticBezierCurve3(new T.Vector3(...a),new T.Vector3(...mid),new T.Vector3(...b))
    solid(g,new T.TubeGeometry(line,58,.025,8,false),aqua,0,0,0,true)
    const halo=solid(g,new T.TubeGeometry(line,58,.1,8,false),aqua,0,0,0,true)
    Object.assign(halo.material,{transparent:true,opacity:.16})
    const particles=Array.from({length:4},()=>solid(g,new T.SphereGeometry(.074,12,12),0xffffff,0,0,0,true))
    return {g,move(t){particles.forEach((p,i)=>p.position.copy(line.getPointAt((t*.27+i*.25)%1)))}}
  }
  const routes=[
    route([-2.55,1.12,.79],[-.71,1.5,-1.48],[-1.93,2.98,-.1]),
    route([.71,1.5,-1.48],[2.55,1.12,.79],[1.93,2.98,-.1]),
    route([-2.51,.57,1.53],[2.51,.57,1.53],[0,2.04,2.1])
  ]
  const denied=new T.Group()
  parent.add(denied)
  for(const a of [-1,1])box(denied,0,1,1.7,.17,1,.18,0xff837f,.08,true).rotation.z=a*.8
  const reduced=matchMedia('(prefers-reduced-motion: reduce)')
  let paused=reduced.matches,intersecting=false,lost=false,frame=0,t=0,last=0
  function render(){
    if(!lost)renderer.render(scene,camera)
  }
  function tick(ms){
    if(last)t+=Math.min(40,ms-last)/1000
    last=ms
    routes.forEach(r=>r.move(t))
    parent.rotation.z=.011*Math.sin(t*1.7)
    render()
    frame=requestAnimationFrame(tick)
  }
  function sync(){
    cancelAnimationFrame(frame)
    last=0
    motion.textContent=paused?'播放动画':'暂停动画'
    if(intersecting&&!document.hidden&&!lost&&!paused)frame=requestAnimationFrame(tick)
    else render()
  }
  function resize(){
    const {width,height}=canvas.getBoundingClientRect()
    const factor=Math.max(1,(width/height)*.565)
    camera.left=-5.35*factor
    camera.right=5.35*factor
    camera.top=5.35*factor*height/width
    camera.bottom=-camera.top
    camera.updateProjectionMatrix()
    renderer.setSize(width,height,false)
    render()
  }
  new ResizeObserver(resize).observe(canvas)
  new IntersectionObserver(([entry])=>{intersecting=entry.isIntersecting;sync()}).observe(canvas)
  document.addEventListener('visibilitychange',sync)
  reduced.addEventListener('change',()=>{paused=reduced.matches;sync()})
  motion.onclick=()=>{paused=!paused;sync()}
  const fallback=canvas.previousElementSibling
  canvas.addEventListener('webglcontextlost',e=>{
    e.preventDefault()
    lost=true
    canvas.style.visibility='hidden'
    motion.hidden=true
    fallback.hidden=false
    sync()
  })
  canvas.addEventListener('webglcontextrestored',()=>{
    lost=false
    canvas.style.visibility=''
    motion.hidden=false
    fallback.hidden=true
    sync()
  })
  canvas.onpointerdown=e=>canvas.setPointerCapture(e.pointerId)
  canvas.onpointermove=e=>{
    if(!canvas.hasPointerCapture(e.pointerId))return
    parent.rotation.y=T.MathUtils.clamp(parent.rotation.y+e.movementX*.008,-.53,.53)
    render()
  }
  fallback.hidden=true
  motion.hidden=false
  resize()
  sync()
  return (state,kind)=>{
    routes.forEach(({g,move},i)=>{
      g.visible=state!==3&&(state===1?i<2:i===2)
      move(t)
    })
    denied.visible=state===3
    indicators.forEach(item=>item.material.color.set(state===1?aqua:0x859ec4))
    for(const device of devices)device.children[0].material.color.set(state===3?0xff837f:(kind?aqua:0x3662b6))
    render()
  }
}
