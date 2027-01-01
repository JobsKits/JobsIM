import * as T from "three";
import { mountProductScene } from "./product-scene.js";
import { earth, network, orbit, addAtmosphere, createGlow } from "./globe.js";

const stage = document.querySelector(".stage");
const canvas = document.querySelector("#earth");
const hero = document.querySelector(".hero");
const reduce = matchMedia("(prefers-reduced-motion: reduce)");

function start(context) {
  const renderer = new T.WebGLRenderer({ canvas, context, alpha: true, antialias: true });
  const scene = new T.Scene();
  const camera = new T.OrthographicCamera(-2, 2, 1.3, -1.3, .1, 14);
  camera.position.z = 5;
  const units = { value: 240 };
  const tilt = new T.Group();
  const globe = earth(units);
  const glow = createGlow();
  const signals = network(globe, glow);
  const plane = orbit(scene, glow);
  addAtmosphere(scene);
  tilt.add(globe);
  scene.add(tilt);
  const rest = [[-1.79, .42], [-.78, .61], [-2.38, .2]];
  let [targetX, targetY] = rest[Number(hero.dataset.story) || 0];
  globe.rotation.y = targetX;
  tilt.rotation.x = targetY;
  tilt.rotation.z = -.14;
  let drag, frame, last = 0, time = 0, launch = null, visible = true, ready = true;

  function resize() {
    if (stage.hidden) return;
    const { clientWidth: w, clientHeight: h } = canvas;
    if (!w || !h) return;
    const density = Math.min(devicePixelRatio, 2, Math.sqrt(2200000 / (w * h)));
    // Leave room for both wingtips as the canvas extends past the viewport.
    const radius = Math.min(w / 3.28, h / 2.62);
    renderer.setPixelRatio(density);
    renderer.setSize(w, h, false);
    units.value = radius * density;
    camera.right = -(camera.left = -w / (radius * 2));
    camera.top = -(camera.bottom = -h / (radius * 2));
    camera.updateProjectionMatrix();
    request();
  }
  function request() {
    if (!frame && ready && !document.hidden && visible && !stage.hidden) frame = requestAnimationFrame(render);
  }
  function render(now) {
    frame = null;
    if (!ready || !visible || stage.hidden || document.hidden) return;
    const dt = Math.min(.05, (now - last) / 1000);
    last = now;
    const moving = !reduce.matches && !hero.hasAttribute("data-paused");
    if (moving) {
      time += dt;
      if (!drag) targetX += .039 * dt;
    }
    // Use elapsed time so a slow WebGL frame cannot stretch the lap.
    const flight = launch === null || reduce.matches ? 1 : Math.max(0, (now - launch) / 2200);
    if (flight >= 1) launch = null;
    const ease = !moving || drag ? 1 : 1 - Math.exp(-dt * 5.4);
    globe.rotation.y += (targetX - globe.rotation.y) * ease;
    tilt.rotation.x += (targetY - tilt.rotation.x) * ease;
    signals(time);
    plane(time, flight);
    renderer.render(scene, camera);
    const distance = Math.abs(targetX - globe.rotation.y) + Math.abs(targetY - tilt.rotation.x);
    if (moving || launch !== null || distance > .0001) request();
  }
  function reset() {
    [targetX, targetY] = rest[Number(hero.dataset.story) || 0];
    targetX += Math.round((globe.rotation.y - targetX) / (2 * Math.PI)) * 2 * Math.PI;
    request();
  }
  function send() {
    if (reduce.matches) targetX += Math.PI / 4;
    else if (launch === null) launch = performance.now();
    request();
  }
  function set3D(on) {
    stage.hidden = !on;
    hero.classList.toggle("is-3d", on);
    if (on) resize();
  }
  canvas.addEventListener("pointerenter", e => {
    if (e.pointerType !== "mouse" || e.buttons || drag || reduce.matches || hero.hasAttribute("data-paused")) return;
    send();
  });
  canvas.addEventListener("pointerdown", e => {
    if (e.button || !e.isPrimary) return;
    canvas.setPointerCapture(e.pointerId);
    drag = { id: e.pointerId, x: e.clientX, y: e.clientY, fromX: targetX, fromY: targetY, moved: false };
    hero.setAttribute("data-rotating", "");
    hero.dispatchEvent(new Event("motionchange"));
  });
  canvas.addEventListener("pointermove", e => {
    if (drag?.id !== e.pointerId) return;
    const x = e.clientX - drag.x, y = e.clientY - drag.y;
    if (!drag.moved && Math.hypot(x,y) < 4) return;
    drag.moved = true;
    targetX = drag.fromX + x * 5 / canvas.clientWidth;
    targetY = T.MathUtils.clamp(drag.fromY + y * 4 / canvas.clientHeight, -1.4, 1.4);
    request();
  });
  for (const event of ["pointercancel", "pointerup", "lostpointercapture"]) {
    canvas.addEventListener(event, e => {
      if (drag?.id !== e.pointerId) return;
      if (!drag.moved && event === "pointerup") send();
      drag = null;
      hero.removeAttribute("data-rotating");
      hero.dispatchEvent(new Event("motionchange"));
    });
  }
  canvas.addEventListener("keydown", event => {
    switch (event.key) {
      case "ArrowLeft": targetX -= .22; break;
      case "ArrowRight": targetX += .22; break;
      case "ArrowUp": targetY = Math.max(-1.4, targetY - .2); break;
      case "ArrowDown": targetY = Math.min(1.4, targetY + .2); break;
      case "Home": reset(); break;
      case "Enter": case " ": send(); break;
      default: return;
    }
    event.preventDefault();
    request();
  });
  new MutationObserver(reset).observe(hero, { attributes: true, attributeFilter: ["data-story"] });
  new ResizeObserver(resize).observe(stage);
  new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    request();
  }).observe(hero);
  document.addEventListener("visibilitychange", request);
  hero.addEventListener("motionchange", request);
  reduce.addEventListener("change", request);
  canvas.addEventListener("webglcontextlost", e => {
    e.preventDefault();
    ready = false;
    set3D(false);
  });
  canvas.addEventListener("webglcontextrestored", () => {
    ready = true;
    set3D(true);
  });
  set3D(true);
}

const context = canvas.getContext("webgl2", { antialias: true, alpha: true });
if (context) start(context);

// 独立于首页的 WebGL 上下文，保留无图形加速时的交互。
import { mountDemo } from "./demo.js";
import { demoScene } from "./demo-scene.js";
mountDemo({ scene:demoScene });
mountProductScene(reduce);
