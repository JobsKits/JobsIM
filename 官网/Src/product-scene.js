import * as T from "three";
import { paperPlane } from "./globe.js";

// Keep the SVG's 360 × 225 coordinate system so the silhouettes line up on entry.
function buildDevices(renderer) {
  const scene = new T.Scene();
  const camera = new T.OrthographicCamera(-180, 180, 112.5, -112.5, 1, 600);
  camera.position.z = 350;
  const devices = new T.Group();
  scene.add(devices);

  function tile(parent, x, y, z, width, height, radius, top, bottom = top, depth = 1) {
    const shape = new T.Shape();
    const w = width / 2, h = height / 2, r = Math.min(radius, w, h);
    shape.moveTo(-w+r, -h);
    shape.lineTo(w-r, -h);
    shape.quadraticCurveTo(w, -h, w, -h+r);
    shape.lineTo(w, h-r);
    shape.quadraticCurveTo(w, h, w-r, h);
    shape.lineTo(-w+r, h);
    shape.quadraticCurveTo(-w, h, -w, h-r);
    shape.lineTo(-w, -h+r);
    shape.quadraticCurveTo(-w, -h, -w+r, -h);
    const geometry = new T.ExtrudeGeometry(shape, { depth, bevelEnabled: false, curveSegments: 6 });
    const points = geometry.attributes.position, colors = [];
    const start = new T.Color(top), end = new T.Color(bottom);
    for (let i=0; i<points.count; i++) {
      const mix = .5 - .36*points.getY(i)/h + .14*points.getX(i)/w;
      const color = start.clone().lerp(end, mix);
      if (geometry.attributes.normal.getZ(i) < .5) color.multiplyScalar(.5);
      colors.push(...color.toArray());
    }
    geometry.setAttribute("color", new T.Float32BufferAttribute(colors, 3));
    const mesh = new T.Mesh(geometry, new T.MeshBasicMaterial({ vertexColors: true }));
    mesh.position.set(x+w-180, 112.5-y-h, z-depth);
    parent.add(mesh);
    return mesh;
  }

  function screen(x, y, width, height, radius, z, color) {
    const group = new T.Group();
    group.position.z = z;
    devices.add(group);
    tile(group, x,y,0,width,height,radius,0x99dfff,0x3886ed,7);
    tile(group, x+1.6,y+1.6,1,width-3.2,height-3.2,radius-1,color,0x081731);
    return group;
  }
  const ice = 0xb6e3ff, cyan = 0x73e9ff;
  const monitor = screen(42,18,276,154,10,0,0x1b5da4);
  tile(monitor,153,166,-8,54,26,2,0x2375b8,0x0c244e,5);
  tile(monitor,128,191,0,104,5,3,ice,0x3786f2,7);
  tile(monitor,44,39,2,272,1,0,0x416da0);
  tile(monitor,125,40,2,1,130,0,0x416da0);
  for (let i=0; i<3; i++) {
    tile(monitor,53+9*i,26,2,5,5,3,ice);
    tile(monitor,53,51+i*26,2,16,16,8,ice);
    tile(monitor,76,57+i*26,2,[35,26,31][i],4,2,ice);
  }
  const first = tile(monitor,141,55,4,98,23,12,ice,0x89bcff,3);
  const reply = tile(monitor,222,87,4,80,23,12,cyan,0x1952fb,3);
  tile(monitor,141,119,4,48,23,12,ice);
  const dots = [0,1,2].map(i => tile(monitor,153+i*9,128,5,5,5,3,0x1559a6));
  const phone = screen(11,84,68,128,13,23,0x215caa);
  tile(phone,38,91,2,14,3,2,ice);
  tile(phone,34,204,2,22,3,2,ice);
  tile(phone,24,126,3,42,40,20,cyan,0x104cf5);
  const logo = paperPlane();
  logo.scale.setScalar(27);
  logo.position.set(-135,-33,5);
  phone.add(logo);
  const terminal = screen(232,126,118,79,9,19,0x102956);
  tile(terminal,234,143,2,114,1,0,0x416da0);
  for (const sign of [-1,1]) {
    tile(terminal,246,162+sign*3,3,10,3,1.5,cyan).rotation.z = sign * Math.PI/4;
  }
  const cursor = tile(terminal,260,168,3,12,2.5,1,cyan);
  const plane = paperPlane();
  devices.add(plane);
  const path = new T.CatmullRomCurve3([
    [-135,-33,31], [-87,22,49], [-19,64,56], [54,56,51], [112,7,42], [127,-49,32],
  ].map(point => new T.Vector3(...point)));

  return (time, x, y) => {
    devices.rotation.y = T.MathUtils.lerp(devices.rotation.y, .17*x, .13);
    devices.rotation.x = T.MathUtils.lerp(devices.rotation.x, .12*y, .13);
    phone.position.y = 4*Math.sin(time*2.5);
    terminal.position.y = -3*Math.sin(time*2.5);
    const t = Math.min(1, (time % 3.4) / 2.5);
    const tangent = path.getTangentAt(t);
    path.getPointAt(t, plane.position);
    plane.rotation.set(0, .35*Math.sin(t*Math.PI*2), Math.atan2(tangent.y, tangent.x)-.6, "ZYX");
    plane.scale.setScalar(32*Math.min(1, t*8, (1-t)*8));
    first.position.z = 1 + 8*Math.sin(t*Math.PI);
    reply.position.z = 1 + 10*Math.sin(t*t*Math.PI);
    dots.forEach((dot, i) => { dot.position.y = -18 + 2*Math.sin(time*7-i); });
    cursor.visible = time%1 < .65;
    renderer.render(scene,camera);
  };
}

export function mountProductScene(reduce) {
  const art = document.querySelector(".product-devices");
  if (!art) return;
  const canvas = document.createElement("canvas");
  canvas.setAttribute("aria-hidden","true");
  let render, frame, start, x = 0, y = 0;
  function stop() {
    cancelAnimationFrame(frame);
    frame = 0;
    art.classList.remove("animating");
  }
  function tick(now) {
    render(Math.max(0,now-start)/1000,x,y);
    frame = requestAnimationFrame(tick);
  }
  function play() {
    if (frame || reduce.matches || document.hidden) return;
    if (!render) {
      const context = canvas.getContext("webgl2",{alpha:true,antialias:true});
      if (!context) return;
      const renderer = new T.WebGLRenderer({canvas,context,alpha:true,antialias:true});
      renderer.setPixelRatio(Math.min(devicePixelRatio,2));
      renderer.setSize(360,225,false);
      render = buildDevices(renderer);
      art.append(canvas);
    }
    if (render && !canvas.getContext("webgl2").isContextLost()) {
      start = performance.now();
      tick(start);
      art.classList.add("animating");
    }
  }
  art.addEventListener("pointerenter",play);
  art.addEventListener("pointermove",event => {
    const rect = art.getBoundingClientRect();
    x = (event.clientX-rect.left)*2/rect.width - 1;
    y = (event.clientY-rect.top)*2/rect.height - 1;
  });
  art.addEventListener("pointerleave",stop);
  art.addEventListener("pointercancel",stop);
  art.addEventListener("focus",play);
  art.addEventListener("blur",stop);
  canvas.addEventListener("webglcontextlost",event => { event.preventDefault(); stop(); });
  reduce.addEventListener("change",stop);
  document.addEventListener("visibilitychange",stop);
  new IntersectionObserver(([entry]) => { if (!entry.isIntersecting) stop(); }).observe(art);
}
