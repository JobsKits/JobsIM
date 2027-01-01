import * as T from 'three'
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js'

const mint = 0x62ffe3, cobalt = 0x637bfc, ice = 0xdfeeff, coral = 0xff785e, ink = 0x0a1b48
const vec = (...v) => new T.Vector3(...v)
const flat = color => new T.MeshBasicMaterial({color})
const finish = color => new T.MeshStandardMaterial({color, roughness: .36, metalness: .22})

function mesh(parent, geometry, material, x, y, z) {
  const item = new T.Mesh(geometry, material)
  item.position.set(x, y, z)
  parent.add(item)
  return item
}
function group(parent, x, y, z) {
  const g = new T.Group()
  g.position.set(x, y, z)
  parent.add(g)
  return g
}
function box(parent, mat, x, y, z, w, h, d, r = .055) {
  return mesh(parent, new RoundedBoxGeometry(w,h,d,2,r), mat, x,y,z)
}
function ring(parent, mat, y, radius, thickness) {
  const item = mesh(parent, new T.TorusGeometry(radius, thickness, 6, 80), mat, 0,y,0)
  item.rotation.x = Math.PI / 2
  return item
}

// 点阵地形在两台设备之间形成山脊，流量需沿实际启用的链路越过阻断点。
function terrain(parent) {
  const surface = new T.PlaneGeometry(11.1, 9.1, 75, 59)
  const pos = surface.attributes.position
  const colors = []
  const base = new T.Color(0x3966bb), ridge = new T.Color(0x7bb5ff)
  const color = new T.Color()
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i), z = pos.getY(i)
    const edge = Math.max(0, 1 - (x/5.55)**2 - (z/4.55)**2)
    const h = Math.exp(-((x - .5*Math.cos(1.7*z))**2) * .7) *
      (1 + .5*Math.cos(z*1.2) + .23*Math.sin(4*x-3*z))
    const relief = .14*Math.sin(2*x+3*z) + .08*Math.cos(3*x-z*5) + .045*Math.sin(7*x+z*4)
    const height = (h * .54 + relief + .1) * edge
    pos.setXYZ(i, x, height - .8, z)
    color.copy(base).lerp(ridge, height)
    colors.push(...color.toArray(), Math.min(1, edge * 2.4))
  }
  surface.setAttribute('color', new T.Float32BufferAttribute(colors, 4))
  const common = {vertexColors:true, transparent:true, depthWrite:false}
  mesh(parent, surface, new T.MeshBasicMaterial({...common, wireframe:true, opacity:.12}), 0,0,0)
  const dots = new T.BufferGeometry()
  dots.setAttribute('position', pos)
  dots.setAttribute('color', surface.attributes.color)
  parent.add(new T.Points(dots, new T.PointsMaterial({...common, size:1.75, sizeAttenuation:false})))
}

function haloTexture() {
  const image = document.createElement('canvas')
  image.width = image.height = 128
  const ctx = image.getContext('2d')
  const gradient = ctx.createRadialGradient(64,64,1,64,64,64)
  for (const [offset, alpha] of [[0,1],[.17,.69],[.42,.22],[1,0]]) {
    gradient.addColorStop(offset, 'rgba(255,255,255,'+alpha+')')
  }
  ctx.fillStyle = gradient
  ctx.fillRect(0,0,128,128)
  return new T.CanvasTexture(image)
}

export function init(canvas, motion) {
  const context=canvas.getContext('webgl2',{alpha:true,antialias:true})
  if(!context)throw Error('WebGL unavailable')
  const renderer=new T.WebGLRenderer({canvas,context,alpha:true,antialias:true})
  renderer.setPixelRatio(Math.min(devicePixelRatio,2))
  const scene=new T.Scene()
  const camera=new T.OrthographicCamera(-5.5,5.5,3.5,-3.5,.1,50)
  camera.position.set(0,6.25,14)
  camera.lookAt(0,.9,0)
  const parent=new T.Group()
  scene.add(parent,new T.HemisphereLight(0xe8f8ff,0x6695e8,1.9))
  for(const [x,y,z,power,color] of [[3,7,4,2.5,0xffffff],[-4,1,-3,3,0x9bd6ff]]) {
    const light=new T.DirectionalLight(color,power)
    light.position.set(x,y,z)
    scene.add(light)
  }
  const halo = haloTexture()
  function glow(host, color, size, opacity, x,y,z) {
    const light = new T.Sprite(new T.SpriteMaterial({
      map: halo, color, opacity, transparent:true, depthWrite:false, blending:T.AdditiveBlending
    }))
    light.scale.setScalar(size)
    light.position.set(x,y,z)
    host.add(light)
    return light
  }
  const navy = finish(ink), metal = finish(0xbcd4ff), blue = finish(0x344caa)
  const led = flat(mint), light = flat(ice), active = flat(mint)
  const tint = flat(0x586ad9)
  terrain(parent)

  function stand(x,z,scale,mat) {
    const g=group(parent,x,0,z)
    g.scale.setScalar(scale)
    for(const [r,y,d,m] of [[1.27,-.35,.155,navy],[1.2,-.23,.08,mat],[1.23,-.1,.19,blue],[1.17,.015,.056,navy]]) {
      mesh(g,new T.CylinderGeometry(r, r, d, 48),m,0,y,0)
    }
    ring(g,mat,.06,1.04,.019)
    ring(g,tint,-.39,1.48,.011)
    glow(g,0x4663ff,4.8,.75,0,-.38,.02)
    return g
  }
  const hub=stand(0,-2.79,1.08,active)
  const beacon = glow(hub, mint, 4, .53, 0,1.34,-.73)
  // 主中继的三维标识来自站点图标，分层显示收包和转发。
  const crystal=group(hub,0,1.41,0)
  const core=group(crystal,0,0,0)
  core.rotation.y=-.39
  box(core,blue,0,0,-.08,1.49,1.49,1.18,.22)
  box(core,active,0,0,.23,1.5,1.5,.095,.046)
  box(core,navy,0,0,.47,1.52,1.52,.31,.155)
  box(core,finish(0x193674),0,0,.64,1.34,1.34,.09,.045)
  for(const side of [-1,1]) {
    for (const [y,mat] of [[.19,active],[-.13,flat(0x879cff)]]) {
      box(core,mat,side*.203,y,.722,.66,.152,.098,.048).rotation.z=-side*Math.PI/4
    }
    for(let i=0;i<5;i++) box(core,navy,side*.747,-.35+i*.18,-.2,.026,.08,.43,.01)
  }
  for(const r of [.45,.63,.81]) ring(hub,active,.084,r,.013)
  const lamps=[-1,1].map(side=>glow(crystal,mint,1.25,.87,side*.76,0,.15))

  function device(side, mobile) {
    const plinth=stand(3.47*side,1.77,mobile ? .94:1.03,led)
    plinth.rotation.y=-side*.42
    const screen=group(plinth,0,mobile ? 1.16:.98,mobile?0:-.38)
    const width=mobile ? 1.12:1.85, height=mobile ? 2.12:1.31
    screen.rotation.x=mobile?-.12:-.21
    box(screen,metal,0,0,0,width,height,.14,.07)
    box(screen,navy,0,0,.056,width-.048,height-.048,.084,.042)
    box(screen,finish(0x2b51ae),0,0,.103,width-.15,height-.16,.016,.008)
    if (!mobile) {
      box(plinth,metal,0,.21,.085,1.96,.14,1.32,.065)
      box(plinth,navy,0,.283,-.091,1.69,.023,.61,.011)
      for(let j=0;j<4;j++)box(plinth,tint,0,.3,-.28+j*.126,1.53,.015,.061,.007)
      box(plinth,blue,0,.285,.48,.67,.016,.285,.007)
      box(screen,light,0,.476,.123,1.68,.156,.018,.008)
      for(const [i,mat] of [flat(coral),tint,flat(0x14769e)].entries()){
        mesh(screen,new T.CircleGeometry(.033,12),mat,-.725+.11*i,.478,.139)
      }
    } else {
      box(screen,navy,0,.919,.133,.38,.09,.035,.017)
      box(screen,light,0,-.907,.127,.32,.026,.011,.005)
    }
    const browser=group(screen,0,-.065,.152)
    // 相同远程窗口在两端回显，私网场景改为设备身份徽章。
    box(browser,light,0,0,0,mobile ? .75:1.34,.72,.036,.018)
    box(browser,blue,0,.222,.021,mobile ? .66:1.24,.158,.021,.01)
    for(let k=0;k<3;k++){
      const w=(mobile ? .51:1.13)*[1,.66,.81][k]
      box(browser,blue,w/2-(mobile ? .26:.56),.029-k*.126,.029,w,.057,.018,.009)
    }
    const badge=group(screen,0,-.044,.163)
    mesh(badge,new T.CircleGeometry(.41,32),navy,0,0,0)
    mesh(badge,new T.TorusGeometry(.397,.032,6,40),led,0,0,.036)
    const check=group(badge,0,0,0)
    box(check,led,-.124,-.051,.056,.22,.076,.043,.019).rotation.z=-.8
    box(check,led,.078,0,.056,.379,.076,.043,.019).rotation.z=.83
    const cross=group(badge,0,0,0)
    for (const side of [-1,1]) box(cross,led,0,0,.056,.47,.076,.043,.019).rotation.z=side*.785
    return {browser,badge,check,cross}
  }
  const devices=[device(-1,false),device(1,true)]

  const left=vec(-3.31,1.56,1.19),right=vec(3.38,1.9,1.63)
  const via = new T.CubicBezierCurve3(left,vec(-3.06,3.8,.25),vec(-1.59,3.21,-1.66),vec(-.68,1.68,-2.6))
  const out = new T.CubicBezierCurve3(vec(.78,1.57,-2.43),vec(1.55,3.21,-1.66),vec(3.1,3.8,.14),right)
  const direct = new T.CubicBezierCurve3(vec(-2.63,.87,1.96),vec(-1.55,.64,2.43),vec(1.48,.64,2.43),vec(2.92,.9,1.96))
  function channel(path) {
    const g=new T.Group()
    parent.add(g)
    for (const [radius,opacity] of [[.028,1],[.085,.19],[.157,.054]]) {
      const material=flat(mint)
      if(opacity<1) Object.assign(material,{opacity,transparent:true,depthWrite:false,blending:T.AdditiveBlending})
      mesh(g,new T.TubeGeometry(path,64,radius,8,false),material,0,0,0)
    }
    const markers = [0,1].map(()=>{
      const packet=mesh(g,new T.CapsuleGeometry(.059,.16,4,10),flat(0xffffff),0,0,0)
      glow(packet,mint,.94,.89,0,0,0)
      return packet
    })
    const axis=vec(0,1,0)
    return {g,move(t) {
      markers.forEach((marker,i)=>{
        const u=(t*.36+.134+i*.5)%1
        marker.position.copy(path.getPointAt(u))
        marker.quaternion.setFromUnitVectors(axis,path.getTangentAt(u))
      })
    }}
  }
  const routes=[channel(via),channel(out),channel(direct)]
  const warning=group(parent,0,0,0)
  const stop=flat(coral)
  const gap=flat(0xee8c7d)
  for(const [a,b] of [[0,.414],[.537,1]]) {
    for(let i=0;i<9;i++) {
      const u = a + (b-a)*i/9
      const dash = mesh(warning, new T.CapsuleGeometry(.019,.105,2,6),gap,0,0,0)
      dash.position.copy(direct.getPointAt(u))
      dash.quaternion.setFromUnitVectors(vec(0,1,0),direct.getTangentAt(u))
    }
  }
  const barrier=group(warning,0,.705,2.46)
  barrier.rotation.x=-.34
  mesh(barrier,new T.CircleGeometry(.304,40),flat(0x441c36),0,0,0)
  mesh(barrier,new T.TorusGeometry(.304,.033,8,48),stop,0,0,.012)
  for(const a of [-1,1])box(barrier,stop,0,0,.028,.076,.41,.052,.02).rotation.z=a*Math.PI/4
  glow(barrier,coral,1.65,.5,0,0,-.04)

  const restored=group(parent,0,.705,2.46)
  restored.rotation.x=-.34
  mesh(restored,new T.CircleGeometry(.31,40),flat(0x103d42),0,0,0)
  mesh(restored,new T.TorusGeometry(.305,.03,8,48),led,0,0,.012)
  box(restored,led,-.093,-.037,.03,.167,.064,.03,.015).rotation.z=-.78
  box(restored,led,.058,.009,.03,.283,.064,.03,.015).rotation.z=.83

  const reduced=matchMedia('(prefers-reduced-motion: reduce)')
  let paused=reduced.matches,intersecting=false,lost=false,frame=0,t=0,last=0,state=1
  function render(){
    if(!lost)renderer.render(scene,camera)
  }
  function tick(ms){
    if(last && ms-last<33){frame=requestAnimationFrame(tick);return}
    if(last)t+=Math.min(90,ms-last)/1000
    last=ms
    routes.forEach(r=>{if(r.g.visible)r.move(t)})
    lamps.forEach((lamp,i)=>{lamp.material.opacity=.69+.28*Math.sin(t*4.52+i*Math.PI)})
    render()
    frame=requestAnimationFrame(tick)
  }
  function sync(){
    cancelAnimationFrame(frame)
    last=0
    motion.textContent=paused?'播放动画':'暂停动画'
    if(intersecting&&!document.hidden&&!lost&&!paused&&state!==3)frame=requestAnimationFrame(tick)
    else render()
  }
  function resize(){
    const {width,height}=canvas.getBoundingClientRect()
    const factor=Math.max(1,(width/height)*.565)
    camera.left=-5.62*factor
    camera.right=5.62*factor
    camera.top=5.62*factor*height/width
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
    parent.rotation.y=T.MathUtils.clamp(parent.rotation.y+e.movementX*.008,-.43,.43)
    render()
  }
  fallback.hidden=true
  motion.hidden=false
  resize()
  sync()
  return (next,kind)=>{
    state=next
    const relay=state===1, denied=state===3
    routes.forEach(({g,move},i)=>{
      g.visible=!denied&&(relay?i<2:i===2)
      move(t)
    })
    warning.visible=relay||denied
    barrier.scale.setScalar(denied?1.43:1)
    active.color.setHex(relay?mint:0x6274ae)
    led.color.setHex(denied?coral:state===2?0xb3ff94:mint)
    beacon.visible=relay
    lamps.forEach(item=>item.visible=relay)
    restored.visible=state===2
    for(const {browser,badge,check,cross} of devices){
      check.visible=!denied
      cross.visible=denied
      browser.visible=!kind
      badge.visible=!!kind
    }
    sync()
  }
}
