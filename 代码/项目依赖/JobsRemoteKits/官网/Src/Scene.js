import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'

const PI = Math.PI
const point = (x, y, z) => new T.Vector3(x, y, z)
const paint = color => new T.MeshBasicMaterial({ color })
const finish = (color, metalness = .24) =>
  new T.MeshStandardMaterial({ color, metalness, roughness: .34 })

function attach(parent, object, x = 0, y = 0, z = 0) {
  parent.add(object)
  object.position.set(x, y, z)
  return object
}

function mesh(parent, shape, surface, ...position) {
  return attach(parent, new T.Mesh(shape, surface), ...position)
}

function box(parent, size, radius, surface, ...position) {
  return mesh(parent, new RoundedBoxGeometry(...size, 3, radius), surface, ...position)
}

function illustration(width, height, draw) {
  const canvas = document.createElement('canvas')
  canvas.width = width
  canvas.height = height
  draw(canvas.getContext('2d'), width, height)
  const texture = new T.CanvasTexture(canvas)
  texture.colorSpace = T.SRGBColorSpace
  texture.anisotropy = 4
  return texture
}

function panel(parent, texture, w, h, x, y, z) {
  const surface = new T.MeshBasicMaterial({
    map: texture, transparent: true, depthWrite: false
  })
  return mesh(parent, new T.PlaneGeometry(w, h), surface, x, y, z)
}

function rect(ctx, color, x, y, w, h, radius = 0) {
  ctx.fillStyle = color
  ctx.beginPath()
  ctx.roundRect(x, y, w, h, radius)
  ctx.fill()
}

function dot(ctx, color, x, y, radius) {
  ctx.fillStyle = color
  ctx.beginPath()
  ctx.arc(x, y, radius, 0, PI * 2)
  ctx.fill()
}

function softLight(parent, tint, width, height, ...position) {
  const texture = illustration(128, 128, ctx => {
    const bloom = ctx.createRadialGradient(64, 64, 0, 64, 64, 64)
    bloom.addColorStop(0, tint + 'b0')
    bloom.addColorStop(.45, tint + '66')
    bloom.addColorStop(1, tint + '00')
    rect(ctx, bloom, 0, 0, 128, 128)
  })
  const plane = panel(parent, texture, width, height, ...position)
  plane.renderOrder = -2
  return plane
}

function extrude(parent, drawing, surface, bevel, depth, ...position) {
  const shape = new T.Shape()
  drawing(shape)
  return mesh(parent, new T.ExtrudeGeometry(shape, {
    depth, bevelSegments: 4, bevelSize: bevel, bevelThickness: bevel
  }), surface, ...position)
}

function pointer(parent, size, tint) {
  const cursor = attach(parent, new T.Group())
  const outline = path => {
    path.moveTo(0, 0)
    path.lineTo(.04, -.87)
    path.lineTo(.29, -.64)
    path.lineTo(.5, -1)
    path.lineTo(.68, -.9)
    path.lineTo(.47, -.54)
    path.lineTo(.82, -.51)
    path.closePath()
  }
  extrude(cursor, outline, paint(0xffffff), .074, .09)
  const face = extrude(cursor, outline, paint(tint), .016, .06, 0, 0, .16)
  cursor.scale.setScalar(size)
  return { cursor, face }
}

function beam(parent, points, tint, width, density) {
  const path = new T.CatmullRomCurve3(points)
  const surface = paint(tint)
  mesh(parent, new T.TubeGeometry(path, 60, width, 10, false), surface)
  const glow = paint(0xffffff)
  const beads = Array.from({ length: density }, () =>
    mesh(parent, new T.SphereGeometry(width * 1.6, 12, 10), glow))
  return t => beads.forEach((bead, i) => {
    path.getPointAt((i / density + t * .29) % 1, bead.position)
  })
}

// Only this selected window is mirrored. Desktop chrome and the dock stay local.
function sailingWindow() {
  return illustration(1200, 750, ctx => {
    const sky = ctx.createLinearGradient(0, 0, 0, 480)
    ;['#2649ce', '#967bed', '#fd92a2', '#ffc580', '#fff0b2'].forEach((c, i) => sky.addColorStop(i / 4, c))
    rect(ctx, sky, 0, 0, 1200, 750)
    dot(ctx, '#fffbd4', 665, 353, 132)
    const fill = (color, path) => {
      ctx.fillStyle = color
      ctx.fill(new Path2D(path))
    }
    fill('#c487c6', 'M0 250L90 186L234 300L286 275L506 400L647 429L706 465L814 410L944 369L1080 230L1200 209V510H0Z')
    fill('#7c69c9', 'M0 158L106 248L164 236L305 386L438 404L503 455L585 481L802 486L932 411L1020 403L1130 268L1200 286V520H0Z')
    fill('#514bb3', 'M0 267L126 333L212 411L309 427L453 495H814L942 455L1015 435L1145 319L1200 327V532H0Z')
    const sea = ctx.createLinearGradient(0, 477, 0, 750)
    sea.addColorStop(0, '#ffe4a5')
    sea.addColorStop(.34, '#ed95aa')
    sea.addColorStop(1, '#454fc1')
    rect(ctx, sea, 0, 477, 1200, 280)
    for (let i = 0; i < 56; ++i) {
      const width = (Math.sin(i * 32) * .4 + .6) * (320 - i * 3)
      rect(ctx, '#fffac59c', 660 + 26 * Math.cos(i) - width / 2, 478 + 4 * i, width, 3)
    }
    fill('#212e81', 'M0 368L145 419L210 475L313 506L332 534H0ZM1200 384L1097 433L1020 514L933 543H1200Z')
    fill('#fffef6', 'M483 313Q348 468 337 560L480 555ZM499 408L499 555L592 561Z')
    fill('#263069', 'M319 575H614L562 613H375Z')
    rect(ctx, '#263069', 489, 302, 6, 276)
    fill('#ff4836', 'M495 303L562 322L495 342Z')
    for (let i = 0; i < 5; ++i) {
      const x = 788 + i * 54, y = 230 - i * 15 + 25 * Math.sin(i)
      ctx.strokeStyle = '#493e88'
      ctx.lineWidth = 7
      ctx.stroke(new Path2D('M'+x+' '+y+' q16 0 26 14 q4 -17 24 -19'))
    }
    rect(ctx, '#f9fbff', 0, 0, 1200, 66)
    ;['#ff766f', '#ffc54d', '#3ad8a0'].forEach((c, i) => dot(ctx, c, 36 + 35 * i, 33, 11))
    rect(ctx, '#d2ddf4', 434, 23, 300, 19, 10)
  })
}

function laptop(root, artwork) {
  const machine = attach(root, new T.Group(), -1.23, .51, -.28)
  machine.rotation.set(.08, .19, .015)
  const aluminum = finish('#bfcee5', .48)
  const rim = finish('#101832')
  box(machine, [5.03, 3.27, .17], .08, aluminum)
  box(machine, [4.97, 3.21, .13], .065, rim, 0, 0, .053)
  const wallpaper = illustration(1500, 940, ctx => {
    const blue = ctx.createLinearGradient(0, 0, 1200, 940)
    blue.addColorStop(0, '#2640df')
    blue.addColorStop(.6, '#39afff')
    blue.addColorStop(1, '#0f30c1')
    rect(ctx, blue, 0, 0, 1500, 940)
    ctx.fillStyle = '#c3eaff59'
    ctx.fill(new Path2D('M0 790Q232 278 785 250T1500 50V254Q1318 120 630 476T0 790'))
    ctx.shadowBlur = 46
    ctx.shadowColor = '#02062b'
    rect(ctx, '#fff', 150, 49, 1200, 750, 25)
    ctx.shadowBlur = 0
    ctx.save()
    ctx.clip()
    ctx.drawImage(artwork.image, 150, 49)
    ctx.restore()
    rect(ctx, '#ffffff55', 458, 836, 584, 84, 26)
    ;['#57ecff', '#4877ff', '#ffe367', '#fbf8ff', '#ff8162', '#89e5b4', '#f4f6ff', '#4ea3ff'].forEach((c,i) =>
      rect(ctx, c, 475 + 70 * i, 850, 56, 56, 15))
  })
  panel(machine, wallpaper, 4.8, 3.008, 0, 0, .122)
  box(machine, [.56, .12, .03], .015, rim, 0, 1.51, .14)
  const keyboard = illustration(1024, 614, ctx => {
    for (let row = 0; row < 6; row++) {
      for (let col = 0; col < 14; col++) {
        if (row === 5 && col > 3 && col < 10) continue
        rect(ctx, '#1c2843', 36 + col * 68, 18 + 60 * row, row===5 && col===3 ? 468 : 62, 52, 9)
      }
    }
    rect(ctx, '#798cae', 310, 390, 404, 200, 16)
    rect(ctx, '#bfcee4', 314, 394, 396, 192, 12)
  })
  const base = attach(machine, new T.Group(), 0, -1.65, 1.43)
  box(base, [5.09, .17, 3.02], .078, aluminum)
  panel(base, keyboard, 5, 2.96, 0, .088, 0).rotation.x = -PI / 2
  box(base, [.88, .05, .02], .01, finish('#71809b'), 0, .034, 1.51)
  return machine
}

function handoff(root) {
  const badge = attach(root, new T.Group(), 2.14, 1.86, .84)
  const surface = new T.MeshStandardMaterial({ roughness: .26, metalness: .12 })
  const rim = new T.CylinderGeometry(.64, .64, .13, 80)
  mesh(badge, rim, finish('#eef8ff')).rotation.x = PI / 2
  mesh(badge, new T.CylinderGeometry(.565,.565,.08,80), surface, 0,0,.083).rotation.x = PI / 2
  const faces = ['#1758eb', '#05a881', '#ed5344'].map((tint, i) => {
    const texture = illustration(240,240,ctx => {
      if (!i) {
        ctx.fillStyle = '#fff'
        ctx.fill(new Path2D('M22 120Q120 -12 218 120Q120 252 22 120Z'))
        dot(ctx,tint,120,120,43)
        dot(ctx,'white',120,120,22)
      } else if (i===1) {
        ctx.fillStyle='#fff'
        ctx.fill(new Path2D('M56 28L207 125L142 130L185 194L151 215L108 147L61 193Z'))
      } else {
        ctx.lineWidth=18
        ctx.strokeStyle='#fff'
        ctx.stroke(new Path2D('M78 125V92A42 42 0 1 1 162 92V125'))
        rect(ctx,'white',51,98,138,100,17)
        dot(ctx,tint,120,140,14)
        rect(ctx,tint,114,140,12,29,4)
      }
    })
    return panel(badge,texture,1,1,0,0,.132)
  })
  return (mode, time) => {
    faces.forEach((f,i) => { f.visible = i === mode })
    surface.color.set(['#1852f0', '#069e79', '#ef4434'][mode])
    badge.rotation.y = -.16 + Math.sin(time * 1.3) * .12
  }
}

function product(root) {
  root.scale.setScalar(.965)
  const artwork = sailingWindow()
  const host = laptop(root, artwork)
  const guest = attach(root, new T.Group(), 1.93, -.34, 3.42)
  guest.rotation.set(-.07, -.34, -.045)
  box(guest, [3.54,2.32,.21], .105, finish('#b2c9f2', .46))
  box(guest, [3.47,2.26,.14], .07, finish('#10172e'), 0,0,.066)
  panel(guest, artwork, 3.24, 2.025, 0, 0, .14)
  const flow = beam(root, [
    point(-.46,1.88,-.8), point(.3,2.39,.05), point(1.58,2.32,.48),
    point(2.14,1.81,.29), point(2.47,1.28,.52), point(2.34,.71,3.31)
  ], '#2764ff', .046, 7)
  const permission = handoff(root)
  const source = pointer(host, .61, '#155ae9')
  const remote = pointer(guest, .52, '#155ae9')
  softLight(root, '#4564aa', 6.3, 1.52, -1.05, -1.93, .65)
  softLight(root, '#274794', 4.1, 1.09, 1.92, -1.57, 3.25)
  const click = mesh(host, new T.TorusGeometry(.19,.024,10,52),paint('#fff6c3'))
  return (mode, t) => {
    flow(t)
    permission(mode, t)
    const u = .63 + .15 * Math.sin(1.04*t)
    const v = .53 + .115 * Math.sin(1.6*t)
    source.cursor.position.set((u-.5)*3.84, (v-.5)*2.4+.15,.21)
    remote.cursor.position.set((u-.5)*3.24, (v-.5)*2.025,.21)
    const control = mode === 1
    source.face.material.color.set(control ? '#009e78' : '#155ae9')
    remote.face.material.color.copy(source.face.material.color)
    click.visible = control
    click.position.copy(source.cursor.position)
    click.scale.setScalar(1 + .4*Math.sin(t*5))
  }
}

function viewport(root, isHost) {
  const frame = attach(root, new T.Group())
  const accent = isHost ? '#ba99ff' : '#5fe6ff'
  const w = isHost ? 4.15 : 3.4, h = isHost ? 3.12 : 2.84
  const rim = paint(accent)
  box(frame, [w,h,.21], .105, finish(isHost?'#6635e3':'#2856ad'))
  box(frame, [w-.04,h-.04,.095], .047, rim, 0,0,.084)
  box(frame, [w-.107,h-.107,.105], .052, finish('#0e1235'), 0,0,.107)
  const texture = illustration(1024,800,ctx => {
    const fill = ctx.createLinearGradient(0,0,930,850)
    fill.addColorStop(0, isHost ? '#473482' : '#143b75')
    fill.addColorStop(1,'#101231')
    rect(ctx,fill,0,0,1024,800)
    if (isHost) {
      rect(ctx,'#7e5ade',0,0,1024,90)
      ;['#ffaabb','#ffde98','#6cf2d3'].forEach((c,i) => dot(ctx,c,56+52*i,46,15))
      rect(ctx,'#b89cfa',290,28,500,36,15)
      rect(ctx,'#292154',0,90,180,710)
      for (let i=0;i<6;++i) {
        rect(ctx, i===2?'#a587ff':'#73649f',32,158+69*i,116,20,8)
      }
      const gradient = ctx.createLinearGradient(185,100,865,480)
      gradient.addColorStop(0,'#8766ff')
      gradient.addColorStop(.46,'#c86fff')
      gradient.addColorStop(1,'#5629db')
      rect(ctx,gradient,222,142,755,375,24)
      ctx.save()
      ctx.clip()
      for (let i=0;i<15;++i) {
        ctx.lineWidth=6
        ctx.strokeStyle='#ffebff88'
        ctx.stroke(new Path2D('M144 '+(365+i*21)+' C478 '+(18+i*18)+' 661 '+(585+i*13)+' 1030 '+(165+i*11)))
      }
      ctx.restore()
      for (let i=0;i<3;++i) {
        rect(ctx,'#523c8f',222+260*i,555,236,199,18)
        rect(ctx,'#a58bfe',244+260*i,612,130,21,9)
        rect(ctx,'#8572cc',244+260*i,663,160,14,7)
      }
    } else {
      for (let i=0;i<17;i++) rect(ctx,'#528bcb6b',30+60*i,40,2,720)
      for (let i=0;i<13;i++) rect(ctx,'#528bcb6b',30,40+60*i,960,2)
      const coords = [[30,40],[990,40],[30,760],[990,760]]
      for (const [x,y] of coords) {
        rect(ctx,accent,x,y,x===30?76:-76,9)
        rect(ctx,accent,x,y,9,y===40?76:-76)
      }
      ctx.fillStyle='#95dcff'
      ctx.font='bold 64px monospace'
      ctx.fillText('x',912,704)
      ctx.fillText('y',76,136)
    }
  })
  panel(frame,texture,w-.2,h-.2,0,0,.166)
  const target = attach(frame, new T.Group())
  const spot = paint(isHost?'#fff2bc':'#6bfaff')
  const ring = mesh(target,new T.TorusGeometry(.23,.027,12,64),spot)
  mesh(target,new T.CircleGeometry(.078,32),spot)
  let updatePoint
  if (isHost) {
    const { cursor } = pointer(target, .72, '#7834f2')
    cursor.position.set(.036,-.036,.04)
    cursor.rotation.z = .12
  } else {
    mesh(target, new T.CylinderGeometry(.018, .028, .87, 16), spot, 0,0,.435).rotation.x = PI/2
    const pin = mesh(target, new T.SphereGeometry(.114,28,18), finish('#59efff', .12), 0,0,.86)
    const halo = mesh(target, new T.TorusGeometry(.43,.01,12,64), spot)
    const readout = illustration(360,82, () => {})
    const coords = panel(target, readout, 1.55, .35, .36,.08,1.36)
    coords.rotation.x = .73
    const ctx = readout.image.getContext('2d')
    let last
    updatePoint = (u, v, active, t) => {
      halo.scale.setScalar(active ? 1+.18*Math.sin(4*t) : .88)
      pin.scale.setScalar(active ? 1.4 : 1)
      const label = '('+u.toFixed(2)+', '+(1-v).toFixed(2)+')'
      if (last === label) return
      last = label
      ctx.clearRect(0,0,360,82)
      rect(ctx,'#92f2ff',0,0,360,82,18)
      ctx.font='bold 41px monospace'
      ctx.fillStyle='#0a2149'
      ctx.fillText(label,30,56)
      readout.needsUpdate = true
    }
  }
  const horizontal = box(frame, [1,.014,.015], .005, spot)
  const vertical = box(frame, [.014,1,.015], .005, spot)
  horizontal.visible = vertical.visible = !isHost
  const glow = softLight(frame, isHost?'#7744ff':'#198aff',w*1.25,h*1.29,0,0,-.2)
  function draw(active, u, v, t) {
    rim.color.set(accent).multiplyScalar(active ? 1.6 : .62)
    glow.material.opacity = active ? .87 : .32
    const x = (u-.5)*(w-.2)
    const y = (v-.5)*(h-.2)
    target.position.set(x,y,.21)
    updatePoint?.(u,v,active,t)
    ring.scale.setScalar(active ? 1.1+.17*Math.sin(t*4) : .82)
    horizontal.position.set(0,y,.19)
    vertical.position.set(x,0,.19)
    horizontal.scale.x = w-.42
    vertical.scale.y = h-.44
  }
  return { frame, draw }
}

function token(root) {
  const badge = attach(root,new T.Group(),.074,-.18,1.42)
  const shield = path => {
    path.moveTo(0,.86)
    path.quadraticCurveTo(.51,.55,.81,.55)
    path.bezierCurveTo(.81,-.29,.58,-.63,0,-.94)
    path.bezierCurveTo(-.58,-.63,-.81,-.29,-.81,.55)
    path.quadraticCurveTo(-.51,.55,0,.86)
  }
  extrude(badge,shield,finish('#9358ff'),.078,.15)
  extrude(badge,shield,paint('#eddcff'),.04,.06,0,0,.19)
  extrude(badge,shield,finish('#8335fb'),.04,.06,0,0,.26).scale.set(.91,.91,1)
  const gold=paint('#fff5c2')
  mesh(badge,new T.TorusGeometry(.208,.057,12,40,PI),gold,0,.1,.39)
  box(badge,[.62,.46,.16],.068,gold,0,-.113,.405)
  const ink = paint('#6630bd')
  mesh(badge,new T.CircleGeometry(.075,24),ink,0,-.078,.495)
  box(badge,[.06,.16,.018],.009,ink,0,-.145,.496)
  softLight(badge,'#ad61ff',3.52,3.52,0,0,-.075)
  return (active,t)=>{
    badge.rotation.set(.03, .09+.14*Math.sin(t),-.06)
    badge.scale.setScalar(active ? 1.08 : .91)
  }
}

function developer(root) {
  const browser = viewport(root, true)
  const mapped = viewport(root, false)
  browser.frame.position.set(-1.56,.58,-.33)
  browser.frame.rotation.set(.015,.4,.06)
  mapped.frame.position.set(1.67,-.985,.037)
  mapped.frame.rotation.set(-.88,-.22,-.24)
  const authorize = token(root)
  const packets = [
    beam(root, [point(.03,1.24,-1.2),point(1.57,1.92,-.38),point(3.05,1.58,-.22),point(3.22,-.54,-.49)],'#a570ff',.028,6),
    beam(root, [point(3.06,-.64,-.6),point(2.87,1.1,-.13),point(1.34,1.28,.07),point(.49,.33,1.35)],'#79edff',.022,4),
    beam(root, [point(.06,-.24,1.19),point(-1.08,-1.72,.66),point(-2.34,-1.7,.24),point(-2.72,-.61,-.46)],'#f7b3fe',.023,4)
  ]
  return (mode,t) => {
    const u = .615+.095*Math.sin(t*.85)
    const v = .59+.105*Math.cos(t*1.04)
    browser.draw(mode===0,u,v,t)
    mapped.draw(mode===2,u,v,t)
    browser.frame.position.z = mode === 0 ? .06 : -.38
    mapped.frame.position.z = mode === 2 ? .64 : .05
    authorize(mode===1,t)
    for(const play of packets)play(t)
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
  function render(t = performance.now()){
    if(!visible||lost||document.hidden) return
    const time=reduce.matches?0:t/1000
    if (t-last>=33){
      animate(step,time)
      group.rotation.set((__KIT__ ? .12 : .235)+pitch,yaw+.045*Math.sin(time*.63),0)
      // Give the tilted devices and the projected pin room at steep angles.
      group.scale.setScalar(1 / (1 + .28*Math.abs(Math.sin(yaw)) + .54*Math.abs(pitch)))
      renderer.render(scene,camera)
      last=t
    }
    if(!reduce.matches)frame=requestAnimationFrame(render)
  }
  function restart() {
    cancelAnimationFrame(frame)
    last = -Infinity
    render()
  }
  stage.append(canvas)
  function change(value){
    lost=value
    stage.classList.toggle('active',!lost)
    restart();refresh()
  }
  canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();change(true)})
  canvas.addEventListener('webglcontextrestored',()=>change(false))
  new ResizeObserver(()=>{
    renderer.setPixelRatio(T.MathUtils.clamp(devicePixelRatio,1.5,2))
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
