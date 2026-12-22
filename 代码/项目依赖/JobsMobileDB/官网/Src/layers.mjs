import * as T from 'three'
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js'

const model = document.querySelector('.model')
const canvas = model.querySelector('canvas')
const fallback = model.querySelector('.stack')
const gl = canvas.getContext('webgl2', { alpha: true, antialias: true })
if (gl) mount()

// 用本地矢量笔画生成屏幕和纸面的纹理，不在图上重复网页的翻译文案。
function texture(w, h, paint) {
  const surface = document.createElement('canvas')
  surface.width = w
  surface.height = h
  const ctx = surface.getContext('2d')
  ctx.lineCap = ctx.lineJoin = 'round'
  const rect = (x, y, a, b, r, color) => {
    ctx.fillStyle = color
    ctx.beginPath()
    ctx.roundRect(x, y, a, b, r)
    ctx.fill()
  }
  const line = (points, color, size) => {
    ctx.beginPath()
    for (const [x, y] of points) ctx.lineTo(x, y)
    ctx.lineWidth = size
    ctx.strokeStyle = color
    ctx.stroke()
  }
  paint(ctx, rect, line)
  const map = new T.CanvasTexture(surface)
  map.colorSpace = T.SRGBColorSpace
  map.anisotropy = 4
  return map
}

function display() {
  return texture(500, 1040, (ctx, rect, line) => {
    const gradient = ctx.createLinearGradient(0, 100, 380, 950)
    gradient.addColorStop(0, '#235c57')
    gradient.addColorStop(.57, '#052e30')
    gradient.addColorStop(1, '#03191f')
    rect(0, 0, 500, 1040, 65, gradient)
    rect(174, 20, 152, 39, 20, '#061419')
    rect(286, 31, 15, 15, 10, '#183b42')
    rect(424, 36, 36, 16, 5, '#e2fff8')
    for (let i = 0; i < 4; i++) rect(367 + i * 11, 47 - i * 5, 7, 6 + i * 5, 3, '#e2fff8')
    for (let i = 0; i < 3; i++) rect(44, 119 + i * 16, 47, 6, 3, '#dbfff6')
    rect(405, 113, 48, 48, 24, '#97f9da')
    line([[419, 137], [430, 148], [442, 127]], '#005343', 6)
    for (let i = 0; i < 3; i++) {
      ctx.beginPath()
      ctx.arc(250, 461, 161 + i * 24, 0, 2 * Math.PI)
      ctx.strokeStyle = ['#5ee5bd80','#5ee5bd40','#5ee5bd20'][i]
      ctx.lineWidth = 3
      ctx.stroke()
    }
    for (const [i, color] of ['#6af1be','#ffad62','#8bc8ff'].entries()) {
      const y = 737 + i * 77
      rect(38, y, 424, 64, 17, '#ffffff13')
      rect(61, y + 22, 20, 20, 10, color)
      rect(109, y + 27, [190, 143, 168][i], 10, 5, '#ccece6')
      line([[398, y + 32], [408, y + 42], [427, y + 21]], '#80f4cd', 5)
    }
    rect(164, 1004, 172, 9, 5, '#bdede2')
  })
}

function record(index) {
  return texture(700, 274, (ctx, rect, line) => {
    const color = ['#008569','#bd5b10','#2458a0'][index]
    const pale = ['#c9f8e9','#ffe9cf','#daeaff'][index]
    rect(0, 0, 700, 274, 35, '#fbfffe')
    rect(34, 32, 208, 210, 29, pale)
    if (index === 0) {
      rect(83, 68, 105, 141, 12, color)
      rect(96, 80, 80, 117, 5, '#f9fffd')
      for (let i = 0; i < 3; i++) rect(110, 98 + i * 22, 50 - i * 8, 8, 5, color)
      line([[143, 181], [204, 110]], '#fff', 28)
      line([[143, 181], [204, 110]], color, 16)
    } else if (index === 1) {
      ctx.strokeStyle = color
      ctx.lineWidth = 13
      ctx.beginPath()
      ctx.arc(137, 137, 64, -1.6, 3.84)
      ctx.stroke()
      line([[73, 81], [86, 105], [112, 94]], color, 12)
      line([[137, 100], [137, 137], [166, 154]], color, 13)
    } else {
      rect(73, 71, 132, 132, 68, color)
      line([[105, 137], [130, 161], [175, 113]], '#fff', 16)
    }
    rect(284, 52, 186, 25, 10, '#173d40')
    rect(284, 108, 354, 15, 8, '#96b6b4')
    if (index === 2) {
      for (let x = 284, i = 0; x < 635; i++) {
        const width = [4, 12, 7, 3, 10, 5, 8][i % 7]
        rect(x, 155, width, 64, 1, '#28505e')
        x += width + (i % 3 === 0 ? 9 : 6)
      }
    } else if (index === 1) {
      for (let i = 0; i < 9; i++) rect(284 + 40 * i, 168, 31, 36, 6, i < 4 ? '#f89d47' : '#e7eae7')
    } else {
      rect(284, 150, 298, 15, 7, '#96b6b4')
      rect(284, 192, 199, 15, 7, '#96b6b4')
      rect(580, 0, 56, 57, [0, 0, 9, 9], '#0b9974')
    }
  })
}

function mount() {
  const renderer = new T.WebGLRenderer({canvas, context: gl, alpha: true, antialias: true})
  const scene = new T.Scene()
  const camera = new T.OrthographicCamera(-5, 5, 3.82, -3.82, .1, 50)
  camera.position.set(0, 0, 15)
  const assembly = new T.Group()
  scene.add(assembly, new T.HemisphereLight(0xffffff, 0x80a3ac, 1.9))
  for (const [x, y, z, intensity, color] of [[-4, 7, 5, 2.6, 0xfff9ec], [5, 2, -3, 3.7, 0xc6fff3]]) {
    const light = new T.DirectionalLight(color, intensity)
    light.position.set(x, y, z)
    scene.add(light)
  }
  const finish = (color, metalness = .15) => new T.MeshStandardMaterial({color, metalness, roughness: .28})
  const solid = color => new T.MeshBasicMaterial({color})
  const ink = finish(0x0f2a2d), steel = finish(0x96b8b4, .55), silver = finish(0xbfe7df)
  const emerald = finish(0x009476), edge = solid(0x72ffd2)
  const group = (x, y, z) => {
    const g = new T.Group()
    assembly.add(g)
    g.position.set(x, y, z)
    return g
  }
  function mesh(parent, geo, mat, x, y, z) {
    const part = new T.Mesh(geo, mat)
    part.position.set(x, y, z)
    parent.add(part)
    return part
  }
  const box = (parent, mat, x, y, z, w, h, d, r) =>
    mesh(parent, new RoundedBoxGeometry(w, h, d, 3, r), mat, x, y, z)
  const face = (parent, map, x, y, z, width, height) =>
    mesh(parent, new T.PlaneGeometry(width, height), new T.MeshBasicMaterial({
      map, transparent: true, depthWrite: false, side: T.FrontSide
    }), x, y, z)
  const shadow = texture(128, 128, ctx => {
    const gradient = ctx.createRadialGradient(64, 64, 0, 64, 64, 64)
    gradient.addColorStop(0, '#052e2bc0')
    gradient.addColorStop(.6, '#052e2b50')
    gradient.addColorStop(1, '#052e2b00')
    ctx.fillStyle = gradient
    ctx.fillRect(0, 0, 128, 128)
  })
  const phone = group(-2.34, .05, 0)
  phone.rotation.set(-.21, -.36, .115)
  face(assembly, shadow, -2.08, -3.19, -1.8, 5.1, .89)
  box(phone, steel, 0, 0, 0, 3.26, 6.4, .52, .26)
  box(phone, ink, 0, 0, .13, 3.23, 6.34, .37, .19)
  face(phone, display(), 0, 0, .321, 3.02, 6.12)
  for (const y of [1.5, .81]) box(phone, steel, 1.634, y, 0, .06, .5, .15, .03)
  box(phone, ink, 0, -3.2, .02, .52, .019, .119, .01)
  for (const sign of [-1, 1]) {
    for (let i = 0; i < 5; i++) box(phone, ink, sign * (.6 + i * .13), -3.194, .02, .069, .021, .076, .01)
  }
  // 同一事务中的三个记录从同一数据库引出，共用一次提交动画。
  const db = new T.Group()
  phone.add(db)
  db.position.set(0, .37, .75)
  db.rotation.x = .61
  const disks = [.47, 0, -.47].map(y => {
    const disk = mesh(db, new T.CylinderGeometry(.74, .74, .39, 64), emerald, 0, y, 0)
    mesh(db, new T.CylinderGeometry(.74, .74, .045, 64), edge, 0, y + .198, 0)
    mesh(db, new T.CylinderGeometry(.75, .75, .046, 64), ink, 0, y - .177, 0)
    box(db, edge, .165, y, .736, .19, .054, .021, .01)
    return disk
  })
  mesh(db, new T.CylinderGeometry(.68, .68, .018, 64), silver, 0, .696, 0)
  const cards = disks.map((disk, i) => {
    const dy = 1 - i
    const y = 2.12 * dy
    const card = group(2.4, y, .17)
    card.rotation.set(-.1, .21, -.043)
    const color = [0x00ac84, 0xff9536, 0x4484db][i]
    const mat = finish(color)
    // 两端都在 assembly 坐标系内，整体旋转时无需重新布线。
    const socket = mesh(disk, new T.SphereGeometry(.095, 20, 14), mat, .66, 0, .27)
    const start = assembly.worldToLocal(socket.getWorldPosition(new T.Vector3()))
    // 将线缆引到屏幕前方，避开手机下沿的倾斜边框。
    const bend = new T.Vector3(start.x + 1.22, start.y, 2.55)
    const path = new T.CubicBezierCurve3(start, bend)
    const wire = mesh(assembly, new T.BufferGeometry(), solid(color), 0, 0, 0)
    const bead = mesh(assembly, new T.SphereGeometry(.105, 16, 12), solid(color), 0, 0, 0)
    face(card, shadow, .07, -.29, -.42, 5.05, 2.24)
    box(card, mat, 0, 0, -.095, 3.76, 1.57, .27, .135)
    box(card, silver, .025, .01, .069, 3.68, 1.49, .168, .083)
    face(card, record(i), .025, .01, .16, 3.66, 1.474)
    const connector = mesh(card, new T.CylinderGeometry(.128,.128,.31,24), mat, -1.945, 0, -.055)
    connector.rotation.z = Math.PI/2
    return {card, connector, bead, path, wire, color}
  })

  function positionCard({card, connector, path, wire, color}, amount) {
    card.scale.setScalar(.93 + .16 * amount)
    card.position.z = .12 + .34 * amount
    card.position.x = 2.48 - .04 * amount
    card.rotation.y = .27 - amount * .2
    card.updateMatrix()

    // 沿插头轴线进入圆柱中心，缩放和转动过程中也保留一段重叠。
    path.v2.copy(connector.position)
    path.v2.x -= .96
    path.v2.applyMatrix4(card.matrix)
    path.v3.copy(connector.position).applyMatrix4(card.matrix)
    path.updateArcLengths()
    wire.geometry.dispose()
    wire.geometry = new T.TubeGeometry(path, 48, .044, 8)
    wire.material.color.setHex(color).lerp(steel.color, .48 * (1 - amount))
  }

  let active = 0, visible = false, lost = false, frame, last = 0, elapsed = 0
  const motion = matchMedia('(prefers-reduced-motion: reduce)')
  function draw(ms) {
    frame = null
    if (lost || !visible || document.hidden) return
    const delta = Math.min(.06, (ms - (last || ms)) / 1000)
    last = ms
    elapsed = motion.matches ? 1 : Math.min(1, elapsed + delta / .87)
    for (const [i, item] of cards.entries()) {
      const {bead, path} = item
      const target = i === active ? 1 : 0
      const amount = elapsed === 1 ? target :
        T.MathUtils.lerp(item.amount ?? 0, target, 1 - Math.exp(-13 * delta))
      if (item.amount !== amount) {
        positionCard(item, amount)
        item.amount = amount
      }
      path.getPointAt(.34 + .47 * elapsed, bead.position)
      bead.visible = elapsed < 1 || i === active
    }
    renderer.render(scene, camera)
    fallback.hidden = true
    if (elapsed < 1) schedule()
  }
  function schedule() {
    if (!frame && !lost && visible && !document.hidden) frame = requestAnimationFrame(draw)
  }
  new ResizeObserver(() => {
    renderer.setPixelRatio(Math.min(2, devicePixelRatio))
    renderer.setSize(canvas.clientWidth, canvas.clientHeight, false)
    schedule()
  }).observe(canvas)
  new IntersectionObserver(entries => {
    visible = entries[0].isIntersecting
    schedule()
  }).observe(canvas)
  document.addEventListener('visibilitychange', schedule)
  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault()
    lost = true
    fallback.hidden = false
  })
  canvas.addEventListener('webglcontextrestored', () => {
    lost = false
    schedule()
  })
  motion.addEventListener('change', schedule)
  model.addEventListener('layer', e => {
    active = e.detail
    last = elapsed = 0
    schedule()
  })
  model.addEventListener('keydown', event => {
    if (event.key === 'ArrowRight') assembly.rotation.y += .23
    else if (event.key === 'ArrowLeft') assembly.rotation.y -= .23
    else if (event.key === 'Home') assembly.rotation.y = 0
    else return
    event.preventDefault()
    schedule()
  })
  let start
  model.addEventListener('pointerdown', event => {
    if (event.button !== 0) return
    model.setPointerCapture(event.pointerId)
    start = {x: event.clientX, y: assembly.rotation.y, drag: false}
  })
  model.addEventListener('pointermove', event => {
    if (!start || !model.hasPointerCapture(event.pointerId)) return
    const dx = event.clientX - start.x
    if (!start.drag && Math.abs(dx) < 6) return
    start.drag = true
    assembly.rotation.y = start.y + dx * .012
    schedule()
  })
  model.addEventListener('pointercancel', () => { start = null })
  model.addEventListener('click', event => {
    if (start?.drag && event.detail) event.stopImmediatePropagation()
    start = null
  }, true)
}
