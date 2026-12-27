import * as T from "three";
import { createGlow, earth, paperPlane } from "./globe.js";

// 屏幕沿用可聚焦的 HTML 控件，模型按实际屏幕边界定位，缩放时仍可打字和滚动。
export function demoScene(stage) {
  const canvas = stage.querySelector("canvas");
  const phone = stage.querySelector('[data-end="phone"]');
  const desk = stage.querySelector('[data-end="desk"]');
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  let renderer, view, camera, plane, arc, pulse, frame, start, direction, visible, dirty = true;
  const glow = createGlow();
  const target = stage.querySelector(".demo-plane");
  const units = {value:80};
  let globe, angle=-1.7, drag;
  // 拖动旋转地球，轻点播放飞行动画。两种操作都不触碰消息和草稿。
  target.addEventListener("pointerdown", e => {
    if (e.isPrimary && e.button===0) {
      target.setPointerCapture(e.pointerId);
      drag={x:e.clientX, initial:angle};
    }
  });
  target.addEventListener("pointermove", e => {
    if (!drag || !e.isPrimary) return;
    if (Math.abs(e.clientX-drag.x)>5) {
      drag.moved=true;
      angle=drag.initial+(e.clientX-drag.x)*.04;
      request();
    }
  });
  target.addEventListener("pointercancel",()=>{drag=null;});
  target.addEventListener("click",e => {
    if (drag?.moved && e.detail) e.stopPropagation();
    drag=null;
  });

  function plate(x, y, w, h, r, z, color, depth = 1) {
    const shape = new T.Shape();
    const l = x - w / 2, b = y - h / 2;
    shape.moveTo(l + r, b);
    for (const [cx, cy, a] of [[l+w-r,b+r,-1],[l+w-r,b+h-r,0],[l+r,b+h-r,1],[l+r,b+r,2]]) {
      shape.absarc(cx, cy, r, a * Math.PI / 2, (a+1) * Math.PI / 2);
    }
    shape.closePath();
    const mesh = new T.Mesh(new T.ExtrudeGeometry(shape, {
      depth, bevelSize: 1.2, bevelThickness: 1.2, bevelSegments: 3, curveSegments: 8,
    }), new T.MeshPhongMaterial({ color, shininess: 66, specular: 0x829ebd }));
    mesh.position.z = z;
    view.add(mesh);
    return mesh;
  }

  function device({ x, y, w, h }, mobile) {
    const screen = mobile && phone.dataset.screen;
    const r = mobile ? screen==="unfolded" ? 24 : 32 : 13;
    plate(x, y, w+18, h+18, r+8, -13, 0x7f91aa, 6);
    plate(x, y, w+14, h+14, r+6, -6, 0x080c16, 3);
    if (mobile) {
      if (screen==="folded") plate(x-w/2-9,y,6,h-16,3,-8,0x64768a,5);
      if (screen==="unfolded") {
        for (const edge of [-1,1]) plate(x,y+edge*(h/2+6),7,9,2,-3,0x5c6878,2);
      }
      for (const [side, dy, height] of [[-1,104,22],[-1,57,35],[-1,12,35],[1,27,56]]) {
        plate(x + side*(w/2+11), y+dy, 2.2, height, 1, -7, 0xa7b7c8);
      }
      return;
    }
    const hinge = y - h/2 - 10;
    const deck = plate(0, 0, w+20, 144, 9, 0, 0x93a7bb, 5);
    deck.rotation.x = 1.25;
    deck.position.set(x, hinge-24, 70);
    // 键盘和触控板跟随铰链，所有键帽共用一次实例绘制。
    const keys = new T.InstancedMesh(new T.BoxGeometry(1, 1, 3), new T.MeshPhongMaterial({color:0x172136}), 60);
    const step = w*.86/15;
    for (let i=0; i<60; i++) {
      const col = i%15, row = Math.floor(i/15);
      keys.setMatrixAt(i,new T.Matrix4().makeScale(step-2.6,14,1).setPosition((col-7)*step,49-row*18,8));
    }
    deck.add(keys);
    const pad = plate(0,0,w*.29,42,4,6,0x798fa8);
    deck.add(pad);
    pad.position.y = -41;
    plate(x,hinge-50,w+20,5,2,144,0x73869c);
  }

  function layout() {
    const bounds = stage.getBoundingClientRect();
    const {width, height} = bounds;
    if (!width || !height) return;
    globe?.removeFromParent();
    if (view) view.traverse(node => {
      if (node.isInstancedMesh) node.dispose();
      if (node.isSprite) return;
      node.geometry?.dispose();
      node.material?.dispose();
    });
    const box = el => {
      const rect = el.getBoundingClientRect();
      return { x:rect.left-bounds.left+rect.width/2, y:bounds.bottom-rect.bottom+rect.height/2,
        w:rect.width, h:rect.height };
    };
    const a=box(phone), b=box(desk);
    renderer.setPixelRatio(Math.min(devicePixelRatio, 2, Math.sqrt(1800000/(width*height))));
    renderer.setSize(width,height,false);
    camera = new T.OrthographicCamera(0,width,height,0,.1,1200);
    camera.position.z = 600;
    view = new T.Scene();
    const key = new T.DirectionalLight(0xe6f3ff,2.2);
    key.position.set(-1,2,2);
    view.add(key,new T.HemisphereLight(0xf4ffff,0x697590,1.75));
    if (a.w) device(a,true);
    if (b.w) device(b,false);
    const pair = a.w && b.w;
    const left = pair ? a.x+a.w/2+8 : 23, right = pair ? b.x-b.w/2-8 : width-23;
    const y = pair ? height*.5 : height-27;
    const radius = pair ? Math.min(62,(right-left)*.29) : 0;
    target.style.left=((left+right)/2)+"px";
    target.style.top=(height-y-(pair ? 16 : 7))+"px";
    target.style.width=target.style.height=Math.max(44,radius*2.3)+"px";
    if (pair && radius>12) {
      globe ??= earth(units);
      units.value=radius*renderer.getPixelRatio();
      globe.position.set((left+right)/2,y,-radius-6);
      globe.scale.setScalar(radius);
      view.add(globe);
    }
    const v = (x,y,z) => new T.Vector3(x,y,z);
    arc = new T.QuadraticBezierCurve3(v(left,y,0), v((left+right)/2,y+(pair ? radius*1.4 : 14),65), v(right,y,0));
    const path = new T.Line(new T.BufferGeometry().setFromPoints(arc.getPoints(80)),
      new T.LineDashedMaterial({color:0x529bf8, dashSize:5, gapSize:4, transparent:true, opacity:.82}));
    path.computeLineDistances();
    view.add(path);
    for (const x of [left,right]) {
      const node=glow(42,0x3197ff);
      node.position.set(x,y,1);
      view.add(node);
    }
    plane = paperPlane();
    plane.scale.setScalar(pair ? Math.min(64,(right-left)*.48) : 34);
    pulse=glow(pair ? 106 : 60,0x2e95ff);
    view.add(pulse,plane);
    dirty=false;
  }

  function draw(now) {
    frame=0;
    if (!visible || document.hidden || !renderer || renderer.getContext().isContextLost()) return;
    if (dirty) layout();
    if (globe) globe.rotation.set(.26,angle,-.21);
    if (!view) return;
    const t = start != null && !reduced.matches ? T.MathUtils.clamp((now-start)/860,0,1) : 1;
    if (t===1) start=null;
    const sign = direction==="desk" ? -1 : 1;
    if (globe && t<1) globe.rotation.y+=Math.sin(t*Math.PI)*sign*.9;
    const at = t===1 ? .5 : sign===1 ? t : 1-t;
    const dir = arc.getTangent(at);
    plane.position.copy(arc.getPoint(at));
    // 左飞时水平镜像机翼。按 paperPlane 的机头投影校正航向，停靠后仍面向接收端。
    const bank = t===1 ? 0 : sign*Math.sin(t*Math.PI)*.35;
    const heading = t===1 ? .38 : Math.atan2(.34,.47*Math.cos(bank));
    plane.scale.x=sign*plane.scale.y;
    plane.rotation.set(0,bank,Math.atan2(dir.y,dir.x)-sign*heading,"ZYX");
    pulse.position.copy(plane.position);
    pulse.visible = plane.visible = stage.dataset.offline !== "true";
    target.hidden = !plane.visible;
    renderer.render(view,camera);
    if (t<1) request();
  }
  function request() {
    if (!frame && visible && !document.hidden) frame=requestAnimationFrame(draw);
  }
  function resize() { dirty=true; request(); }
  canvas.addEventListener("webglcontextlost",event => {
    event.preventDefault();
    target.hidden=true;
    stage.classList.remove("has-model");
  });
  canvas.addEventListener("webglcontextrestored",() => {
    stage.classList.add("has-model");
    resize();
  });
  new IntersectionObserver(([entry]) => {
    visible=entry.isIntersecting;
    if (!visible) return;
    if (!renderer) {
      const context=canvas.getContext("webgl2",{alpha:true,antialias:true});
      if (!context) return;
      renderer=new T.WebGLRenderer({canvas,context,alpha:true,antialias:true});
      stage.classList.add("has-model");
    }
    request();
  }).observe(stage);
  const observer=new ResizeObserver(resize);
  for (const element of [stage,phone,desk]) observer.observe(element);
  document.addEventListener("visibilitychange",request);
  reduced.addEventListener("change",request);
  return (from, animate=true) => {
    direction=from;
    start=from && animate ? performance.now() : null;
    request();
  };
}
