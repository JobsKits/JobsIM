import * as T from "three";
import { feature } from "topojson-client";
import world from "world-atlas/land-110m.json";

const rad = Math.PI / 180;
export function position(lon, lat, radius = 1) {
  const parallel = radius * Math.cos(lat * rad);
  return new T.Vector3(parallel * Math.sin(lon * rad), radius * Math.sin(lat * rad), parallel * Math.cos(lon * rad));
}

// Rasterise once so the particle rows use equal distances, even at the poles.
function landMask() {
  const map = document.createElement("canvas");
  map.width = 1440;
  map.height = 720;
  const ctx = map.getContext("2d");
  for (const { geometry } of feature(world, world.objects.land).features) {
    for (const polygon of geometry.type === "Polygon" ? [geometry.coordinates] : geometry.coordinates) {
      ctx.beginPath();
      for (const ring of polygon) {
        ring.forEach(([lon, lat], i) => ctx[i ? "lineTo" : "moveTo"]((180 + lon) * 4, (90 - lat) * 4));
        ctx.closePath();
      }
      ctx.fill("evenodd");
    }
  }
  const data = ctx.getImageData(0, 0, 1440, 720).data;
  return (lon, lat) => data[4 * (Math.floor((90 - lat) * 4) * 1440 + Math.floor((lon + 180) * 4)) + 3] > 75;
}

export function earth(units) {
  const group = new T.Group();
  const sphere = new T.Mesh(new T.SphereGeometry(1, 128, 96), new T.ShaderMaterial({
    vertexShader: `
      varying vec3 n;
      varying vec2 surface;
      void main() {
        n = normalMatrix * normal;
        surface = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
      }`,
    fragmentShader: `
      varying vec3 n;
      varying vec2 surface;
      void main() {
        vec3 v = normalize(n);
        float rim = 1. - max(0., v.z);
        float light = smoothstep(-.9, .85, dot(v, normalize(vec3(-.6, .95, .2))));
        vec3 ink = mix(vec3(.008, .031, .104), vec3(.015, .125, .32), light);
        vec2 lines = surface * vec2(24.,12.);
        vec2 grid = abs(fract(lines-.5)-.5) / max(fwidth(lines),vec2(.0001));
        ink += vec3(.04,.2,.36) * (1.-min(min(grid.x,grid.y),1.)) * .5;
        ink += vec3(.04, .24, .65) * pow(rim, 2.) * (.35 + .85 * light);
        ink += vec3(.32, .83, 1.) * pow(rim, 8.) * (.45 + .7 * light);
        ink += vec3(.62,.8,1.) * pow(rim,32.);
        gl_FragColor = vec4(ink,1.);
      }`,
  }));
  group.add(sphere);

  const contains = landMask();
  const vertices = [], seeds = [];
  for (let i = 1; i < 232; i++) {
    const lat = 90 - i * 180 / 232;
    const count = Math.floor(464 * Math.cos(lat * rad));
    for (let j = 0; j < count; j++) {
      const lon = -180 + (j + (i % 2) / 2) * 360 / count;
      if (!contains(lon, lat)) continue;
      vertices.push(...position(lon, lat, 1.003).toArray());
      seeds.push(Math.random());
    }
  }
  const geometry = new T.BufferGeometry();
  geometry.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
  geometry.setAttribute("seed", new T.Float32BufferAttribute(seeds, 1));
  const dots = new T.Points(geometry, new T.ShaderMaterial({
    transparent: true, depthWrite: false, uniforms: { units },
    vertexShader: `
      attribute float seed;
      uniform float units;
      varying vec4 tint;
      void main(){
        vec3 p = (modelViewMatrix * vec4(position,1.)).xyz;
        gl_Position = projectionMatrix * vec4(p, 1.);
        vec3 unit = normalize(normalMatrix * position);
        float front = smoothstep(-.04, .45, unit.z);
        float light = clamp(.65+unit.y*.43-unit.x*.22,0.,1.);
        float noise = .56 + .44 * seed;
        vec3 blue = mix(vec3(.07,.29,.85), vec3(.27,.84,1.), light);
        tint = vec4(blue + .16 * step(.965,seed), noise * (.42+.58*front));
        gl_PointSize = max(1.45, units * (.0065+.004*seed) * (.64+.36*front));
      }`,
    fragmentShader: `
      varying vec4 tint;
      void main(){
        float edge = length(gl_PointCoord - .5);
        gl_FragColor = vec4(tint.rgb, tint.a * (1.-smoothstep(.28,.5,edge)));
      }`,
  }));
  group.add(dots);
  return group;
}

export function createGlow() {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 128;
  const ctx = canvas.getContext("2d");
  const gradient = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
  for (const [r, a] of [[0, 1], [.08, .95], [.18, .52], [.34, .2], [.62, .064], [1, 0]]) {
    gradient.addColorStop(r, `rgba(255,255,255,${a})`);
  }
  ctx.fillStyle = gradient;
  ctx.fillRect(0, 0, 128, 128);
  const map = new T.CanvasTexture(canvas);
  const materials = new Map();
  return (size, color) => {
    if (!materials.has(color)) {
      materials.set(color, new T.SpriteMaterial({ map, color, transparent: true, depthWrite: false, blending: T.AdditiveBlending }));
    }
    const sprite = new T.Sprite(materials.get(color));
    sprite.scale.set(size, size, 1);
    sprite.renderOrder = 3;
    return sprite;
  };
}

export function addAtmosphere(scene) {
  const aura = new T.Mesh(new T.PlaneGeometry(4, 4), new T.ShaderMaterial({
    transparent: true, depthWrite: false,
    vertexShader: `
      varying vec2 plane;
      void main() {
        plane = position.xy;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.);
      }`,
    fragmentShader: `
      varying vec2 plane;
      void main() {
        float d = max(0.,length(plane)-1.);
        float light = .74+.26*dot(normalize(plane), vec2(-.52,.85));
        float strength = .21*exp(-d*5.) + .32*exp(-d*19.) + .59*exp(-d*110.);
        vec3 blue = mix(vec3(.04,.33,1.),vec3(.42,.9,1.),exp(-d*46.));
        gl_FragColor = vec4(blue, min(1., strength * light));
      }`,
  }));
  aura.position.z = -1.65;
  scene.add(aura);
}

export function network(globe, glow) {
  const cities = [[121,31],[139,36],[114,22],[103,1],[77,29],[55,25],[37,55],[2,49],[-74,41],[-122,37],
    [151,-34],[127,38],[117,40],[100,14],[19,-34],[31,30],[-46,-24],[-99,19],[-1,51],[87,44],[174,-37]];
  const links = [[0,1],[0,4],[0,9],[0,3],[1,10],[1,9],[2,10],[2,5],[2,11],[3,4],[3,10],[4,6],[4,7],
    [5,7],[5,14],[6,12],[6,8],[7,8],[7,15],[8,9],[8,16],[9,17],[11,12],[12,19],[13,19],[15,4],[16,17],[18,14],[20,10]];
  const points = cities.map(([lon, lat]) => position(lon, lat, 1.01));
  const pulseGeometry = new T.RingGeometry(.025, .028, 40);
  const pulseMaterial = new T.MeshBasicMaterial({ color: 0x7adaff, transparent: true, opacity: .68, depthWrite: false });
  const nodes = points.map((v, i) => {
    const light = glow(i % 4 === 0 ? .19 : .112, 0x39baff);
    light.position.copy(v);
    const pin = glow(.05, 0xffffff);
    pin.position.copy(v);
    globe.add(light, pin);
    if (i % 2) return;
    const pulse = new T.Mesh(pulseGeometry, pulseMaterial);
    pulse.position.copy(v);
    pulse.lookAt(v.clone().multiplyScalar(2));
    globe.add(pulse);
    return pulse;
  });
  const routes = links.map(([a,b], i) => {
    const start = points[a], end = points[b];
    const length = start.distanceTo(end);
    const path = new T.CatmullRomCurve3(Array.from({ length: 33 }, (_, j) => {
      const t = j / 32;
      return start.clone().lerp(end, t).normalize().multiplyScalar(1.01 + Math.sin(t * Math.PI) * (.045 + length * .16));
    }));
    const arc = new T.Line(new T.BufferGeometry().setFromPoints(path.getPoints(80)),
      new T.LineBasicMaterial({ color: i % 3 === 1 ? 0x88ecff : 0x469dff, transparent: true, opacity: .76, depthWrite: false }));
    const spark = glow(.078, 0x90eaff);
    globe.add(arc, spark);
    return { spark, path, speed: .24 / (.35 + length) };
  });
  return t => {
    routes.forEach(({ spark, path, speed }, i) => path.getPoint((t * speed + i * .318) % 1, spark.position));
    nodes.forEach((pulse, i) => pulse?.scale.setScalar(1.24 + .38 * Math.sin(2.6 * t + i)));
  };
}

export function paperPlane() {
  const paper = new T.Group();
  const tip = [.47,.34,0], left = [-.5,.004,.025], fold = [-.188,-.13,.068];
  const base = [-.145,-.38,-.036], crease = [-.07,-.17,.146], right = [.16,-.436,.16];
  function face(points, colors) {
    const shape = new T.BufferGeometry();
    shape.setAttribute("position", new T.Float32BufferAttribute(points.flat(), 3));
    shape.setAttribute("color", new T.Float32BufferAttribute(colors.flatMap(color => new T.Color(color).toArray()), 3));
    paper.add(new T.Mesh(shape, new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })));
  }
  face([tip, left, fold], [0xffffff, 0xa0e8ff, 0x589bff]);
  face([tip, fold, base], [0xb4e6ff, 0x2469f1, 0x1944b6]);
  face([tip, base, crease], [0xf1ffff, 0x659aff, 0x287bff]);
  face([tip, crease, right], [0xd0f5ff, 0xffffff, 0x73c7ff]);
  return paper;
}

export function orbit(scene, glow) {
  const paper = paperPlane();
  const tip = [.47, .34];
  const center = new T.Vector3(.613, .438, 1.54);
  paper.position.copy(center);
  paper.renderOrder = 5;
  scene.add(paper);
  // An inclined ellipse curls behind the globe before rejoining the folded tail.
  const ellipse = (angle, offset = 0) => new T.Vector3(
    1.38 * Math.sin(angle), .76 * Math.sin(angle) - (.325 + offset) * Math.cos(angle) + .03, 1.39 * Math.cos(angle)
  );
  const tail = new T.CatmullRomCurve3(Array.from({ length: 121 }, (_, i) => {
    const t = i / 120;
    const v = ellipse(-4.86 + t * 5.255);
    v.y += .205 * Math.pow(t, 10);
    return v;
  }));
  // Close the visible trail through the parked plane and the far side of the turn.
  const lap = new T.CatmullRomCurve3([
    center, new T.Vector3(.92, .64, 1.18), new T.Vector3(1.26, .66, .68),
    ...tail.points,
  ], true);
  const heading = Math.atan2(tip[1], tip[0]);
  const tangent = new T.Vector3();
  const core = new T.Mesh(new T.TubeGeometry(tail, 192, .0033, 5, false), new T.MeshBasicMaterial({
    color: 0x9feeff, transparent: true, opacity: .9, depthWrite: false,
  }));
  scene.add(core);
  for (const offset of [.06, .18, -.12]) {
    const path = Array.from({ length: 200 }, (_, i) => ellipse(-4.5 + i / 199 * 4.79, offset));
    const line = new T.Line(new T.BufferGeometry().setFromPoints(path), new T.LineDashedMaterial({
      color: 0x5eaeff, transparent: true, opacity: offset === .06 ? .74 : .35, dashSize: offset === .06 ? .19 : .016,
      gapSize: offset === .06 ? .002 : .016,
    }));
    line.computeLineDistances();
    scene.add(line);
  }
  const dust = new T.BufferGeometry();
  const grains = [];
  for (let i = 0; i < 900; i++) {
    const t = Math.random();
    const v = tail.getPoint(t);
    for (const axis of ["x","y","z"]) v[axis] += (Math.random() - .5) * (.025 + Math.random() ** 4 * .23);
    grains.push(...v.toArray());
  }
  dust.setAttribute("position", new T.Float32BufferAttribute(grains,3));
  scene.add(new T.Points(dust, new T.PointsMaterial({ size: .005, color: 0x6eefff, transparent: true, opacity: .67, depthWrite: false })));
  const glints = [.24,.65,.83,.92].map(at => {
    const star = glow(.194, 0x38afff);
    const center = glow(.06, 0xffffff);
    scene.add(star, center);
    return t => {
      tail.getPoint((at + .052 * t) % 1, star.position);
      center.position.copy(star.position);
    };
  });
  return (t, flight) => {
    if (flight < 1) {
      const progress = T.MathUtils.smoothstep(flight, 0, 1);
      lap.getPointAt(progress, paper.position);
      lap.getTangentAt(progress, tangent);
      const turn = T.MathUtils.smoothstep(Math.min(progress, 1 - progress), 0, .12);
      // Point along the projected track, banking without turning the wings edge-on.
      const direction = Math.atan2(tangent.y, tangent.x) - heading;
      paper.rotation.set(0, -.7 * tangent.z * turn, direction * turn, "ZYX");
      paper.scale.setScalar(.26 + .74 * T.MathUtils.smoothstep(paper.position.z, .25, center.z));
    } else {
      paper.position.copy(center);
      paper.rotation.set(0, 0, 0);
      paper.scale.setScalar(1);
    }
    glints.forEach(move => move(t));
  };
}
