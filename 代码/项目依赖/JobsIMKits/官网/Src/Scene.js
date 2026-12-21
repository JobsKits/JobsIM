import {
  AmbientLight, Color, DirectionalLight, ExtrudeGeometry, Group, Mesh,
  MeshStandardMaterial, OrthographicCamera, Scene, Shape, SphereGeometry, WebGLRenderer
} from 'three'

function conversation(canvas) {
  const context = canvas.getContext('webgl2', { antialias: true, alpha: true })
  if (!context) return
  const renderer = new WebGLRenderer({ canvas, context, alpha: true, antialias: true })
  const scene = new Scene()
  const camera = new OrthographicCamera(-5.6, 5.6, 1.8, -1.8, 0.1, 40)
  camera.position.z = 12
  const light = new DirectionalLight(0xffffff, 2.6)
  light.position.set(-3, 6, 8)
  scene.add(light, new AmbientLight(0xffffff, 1.75))

  const orbit = new Group()
  scene.add(orbit)
  const shape = new Shape()
  shape.moveTo(-1, -0.65)
  shape.lineTo(-0.83, -0.65)
  shape.lineTo(-0.85, -1)
  shape.lineTo(-0.32, -0.65)
  shape.lineTo(1, -0.65)
  shape.quadraticCurveTo(1.3, -0.65, 1.3, -0.32)
  shape.lineTo(1.3, 0.36)
  shape.quadraticCurveTo(1.3, 0.7, 0.95, 0.7)
  shape.lineTo(-0.95, 0.7)
  shape.quadraticCurveTo(-1.3, 0.7, -1.3, 0.36)
  shape.lineTo(-1.3, -0.32)
  shape.quadraticCurveTo(-1.3, -0.65, -1, -0.65)
  const geometry = new ExtrudeGeometry(shape, { depth: 0.25, bevelThickness: 0.1, bevelSize: 0.1, bevelSegments: 5 })
  const bead = new SphereGeometry(0.11, 18, 12)
  const white = new MeshStandardMaterial({ color: 0xffffff })
  const bubbles = [0x2260d5, 0x008b7c, 0x7754de].map((color, index) => {
    const bubble = new Mesh(geometry, new MeshStandardMaterial({ color, roughness: 0.28 }))
    for (const x of [-0.46, 0, 0.46]) {
      const dot = new Mesh(bead, white)
      dot.position.set(x, 0.05, 0.36)
      bubble.add(dot)
    }
    bubble.rotation.set(-0.2, index === 1 ? -0.4 : 0.35, index === 0 ? 0.09 : -0.08)
    orbit.add(bubble)
    return bubble
  })
  const packets = Array.from({ length: 9 }, () => {
    const dot = new Mesh(bead, new MeshStandardMaterial({ color: new Color(0x6996ff) }))
    orbit.add(dot)
    return dot
  })
  let group, yaw = 0, frame = 0, visible = false, start, pulse = 0
  const reduced = matchMedia('(prefers-reduced-motion: reduce)')
  const draw = time => {
    const phase = reduced.matches ? 0 : time / 1000
    orbit.rotation.y = yaw + Math.sin(phase * 0.9) * 0.09
    packets.forEach((dot, index) => {
      const t = (index / packets.length + phase * 0.18 + pulse) % 1
      dot.position.set((t - 0.5) * 4.3, Math.sin(t * Math.PI * 2) * 0.32, Math.sin(t * Math.PI) - 0.6)
      dot.scale.setScalar(0.78 + 0.4 * Math.sin(t * Math.PI))
    })
    renderer.render(scene, camera)
  }
  function loop(time) {
    draw(time)
    if (visible && !document.hidden && !reduced.matches) frame = requestAnimationFrame(loop)
  }
  function refresh() {
    cancelAnimationFrame(frame)
    loop(performance.now())
  }
  function layout() {
    group = document.documentElement.dataset.chat === 'group'
    bubbles[0].position.set(-3.2, 0.12, 0)
    bubbles[1].position.set(3.25, group ? -0.55 : 0, 0)
    bubbles[1].scale.setScalar(group ? 0.75 : 1)
    bubbles[2].visible = group
    bubbles[2].scale.setScalar(0.72)
    bubbles[2].position.set(2.6, 0.94, -0.9)
    refresh()
  }
  new MutationObserver(layout).observe(document.documentElement, { attributes: true, attributeFilter: ['data-chat'] })
  new ResizeObserver(() => {
    renderer.setPixelRatio(Math.min(2, devicePixelRatio))
    renderer.setSize(canvas.clientWidth, canvas.clientHeight, false)
    refresh()
  }).observe(canvas)
  new IntersectionObserver(([entry]) => { visible = entry.isIntersecting; refresh() }).observe(canvas)
  document.addEventListener('visibilitychange', refresh)
  reduced.addEventListener('change', refresh)
  document.querySelector('form').addEventListener('submit', () => { pulse += 0.06; refresh() })
  function rotate(angle) {
    yaw = Math.max(-0.9, Math.min(0.9, angle))
    canvas.setAttribute('aria-valuenow', String(Math.round(yaw * 100)))
    refresh()
  }
  canvas.onpointerdown = event => {
    start = { x: event.clientX, angle: yaw }
    canvas.setPointerCapture(event.pointerId)
  }
  canvas.onpointermove = event => {
    if (start && canvas.hasPointerCapture(event.pointerId)) rotate(start.angle + (event.clientX - start.x) / 130)
  }
  canvas.onlostpointercapture = () => { start = undefined }
  canvas.onkeydown = event => {
    if (!['ArrowLeft', 'ArrowRight', 'Home'].includes(event.key)) return
    event.preventDefault()
    rotate(event.key === 'Home' ? 0 : yaw + (event.key === 'ArrowLeft' ? -0.2 : 0.2))
  }
  canvas.ondblclick = () => rotate(0)
  canvas.addEventListener('webglcontextlost', () => { canvas.hidden = true })
  canvas.addEventListener('webglcontextrestored', () => { canvas.hidden = false; refresh() })
  canvas.hidden = false
  layout()
}
conversation(document.querySelector('#conversation'))
