import {
  AmbientLight, BoxGeometry, CylinderGeometry, DirectionalLight, Group, Mesh, MeshStandardMaterial,
  OrthographicCamera, Scene, WebGLRenderer
} from 'three'
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js'

const model = document.querySelector('.model')
const canvas = model.querySelector('canvas')
const fallback = model.querySelector('.stack')
const gl = canvas.getContext('webgl2', {alpha: true, antialias: true})
if (gl) mount()

function mount() {
  const renderer = new WebGLRenderer({canvas, context: gl, alpha: true, antialias: true})
  const scene = new Scene()
  const camera = new OrthographicCamera(-3, 3, 2.3, -2.3, 0.1, 40)
  camera.position.set(7, 7, 10)
  camera.lookAt(0, 0, 0)
  scene.add(new AmbientLight(0xf2f9ff, 1.55))
  const key = new DirectionalLight(0xfffbeb, 2.15)
  key.position.set(2, 6, 5)
  const rim = new DirectionalLight(0xd3fff8, 2.5)
  rim.position.set(-5, 1, -4)
  scene.add(key, rim)

  const assembly = new Group()
  scene.add(assembly)
  const material = color => new MeshStandardMaterial({color, roughness: .42, metalness: .12})
  const ink = material(0x123232)
  const silver = material(0xa9c4c0)
  const paper = material(0xf3fbfa)
  const orange = material(0xff8942)
  const mint = material(0x59fbc4)
  const rail = new CylinderGeometry(.026, .026, 2.46, 16)
  function part(parent, geometry, finish, x, y, z) {
    const mesh = new Mesh(geometry, finish)
    mesh.position.set(x, y, z)
    parent.add(mesh)
    return mesh
  }
  for (const x of [-1.38, 1.38]) {
    for (const z of [-.96, .96]) part(assembly, rail, silver, x, 0, z)
  }
  const tray = new RoundedBoxGeometry(3.2, .31, 2.38, 4, .12)
  const border = new RoundedBoxGeometry(3.11, .095, 2.29, 3, .047)
  const pad = new RoundedBoxGeometry(.13, .024, .13, 3, .012)
  const port = new BoxGeometry(.068, .084, .018)
  const led = new RoundedBoxGeometry(.19, .052, .02, 2, .01)
  const plates = [0, 1, 2].map(index => {
    const layer = new Group()
    assembly.add(layer)
    layer.position.y = (1 - index) * 1.015
    const finish = material(0x396265)
    part(layer, tray, finish, 0, 0, 0)
    part(layer, border, ink, 0, -.143, 0)
    for (let i = 0; i < 12; i++) part(layer, port, ink, -.16 + i * .119, 0, 1.19)
    for (let i = 0; i < 3; i++) part(layer, led, i === index ? orange : silver, -1.26 + i * .285, 0, 1.19)
    for (const x of [-1.38, 1.38]) {
      for (const z of [-.96, .96]) part(layer, pad, silver, x, .16, z)
    }
    part(layer, new RoundedBoxGeometry(2.23, .057, 1.58, 3, .028), paper, 0, .175, 0)
    for (const [i, width] of [1.08, 1.67, 1.28, 1.5].entries()) {
      part(layer, new BoxGeometry(width, .02, i === 0 ? .13 : .07), i ? silver : ink, -.83 + width / 2, .213, -.48 + i * .31)
    }
    part(layer, new BoxGeometry(.17, .02, .13), orange, .744, .213, -.48)
    for (let i = 0; i < 4; i++) part(layer, pad, mint, 1.32, .157, -.42 + .28 * i)
    return {layer, finish}
  })

  let active = 0
  let visible = false
  let lost = false
  let frame
  const motion = matchMedia('(prefers-reduced-motion: reduce)')
  function draw() {
    frame = null
    if (lost || !visible || document.hidden) return
    let moving = false
    for (const [index, {layer, finish}] of plates.entries()) {
      finish.color.setHex(index === active ? 0x13be99 : [0x51848b, 0x305e68, 0x1c4049][index])
      const delta = (index === active ? .38 : -.13) - layer.position.z
      const done = motion.matches || Math.abs(delta) < .001
      layer.position.z += done ? delta : delta * .19
      if (!done) moving = true
    }
    renderer.render(scene, camera)
    fallback.hidden = true
    if (moving) schedule()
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
  model.addEventListener('layer', e => {
    active = e.detail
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
