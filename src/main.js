import * as THREE from 'three';
import { VRButton } from 'three/addons/webxr/VRButton.js';
import { World, S, TS, WH, mulberry32 } from './world.js';
import { createAssets } from './assets.js';
import { buildChunk } from './builder.js';
import { GameAudio } from './audio.js';

// ---------------------------------------------------------------- constants
const params = new URLSearchParams(location.search);
// Standalone headsets (Quest 2 etc.) get a lighter profile. Override with ?quality=low|high.
const LOW = params.has('quality') ? params.get('quality') === 'low' : /OculusBrowser|Quest|Pico|Wolvic/i.test(navigator.userAgent);
const EYE = 1.6;
const PLAYER_R = 0.28;
const WALK = 1.9;
const SPRINT = 3.4;
const FOG = LOW ? 0.1 : 0.085;
const LOAD_DIST = LOW ? 18 : 24; // build chunks whose bounds are this close
const UNLOAD_DIST = LOW ? 27 : 36;
const LIGHT_POOL = LOW ? 2 : 4;
const LIGHT_KINDS = {
  wall: { color: 0xff8a30, intensity: 9, flicker: 1 },
  room: { color: 0xff9440, intensity: 11, flicker: 1 },
  candle: { color: 0xffa050, intensity: 5, flicker: 1.4 },
  shaft: { color: 0x8fb0d0, intensity: 16, flicker: 0 },
};
const STYLE_LABEL = {
  ossuary: 'Ossuary',
  quarry: 'Abandoned limestone quarry',
  roman: 'Early Christian hypogeum',
  crypt: 'Crypt',
};

const seed = params.has('seed') ? parseInt(params.get('seed'), 10) >>> 0 : Math.floor(Math.random() * 1e6);
const world = new World(seed);

const $ = (s) => document.querySelector(s);
const ui = {
  menu: $('#menu'),
  start: $('#start-btn'),
  vrSlot: $('#vr-slot'),
  pause: $('#pause'),
  stats: $('#stats'),
  seed: $('#seed'),
  newSeed: $('#new-seed'),
};
ui.seed.textContent = seed;
ui.newSeed.href = `?seed=${Math.floor(Math.random() * 1e6)}`;

// ---------------------------------------------------------------- renderer / scene
const renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, LOW ? 1 : 2));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.1;
renderer.xr.enabled = true;
renderer.xr.setReferenceSpaceType('local-floor');
renderer.xr.setFoveation(1);
renderer.xr.setFramebufferScaleFactor(LOW ? 0.85 : 1);
renderer.shadowMap.enabled = !LOW;
renderer.shadowMap.type = THREE.PCFShadowMap;
document.getElementById('app').appendChild(renderer.domElement);

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x020101);
scene.fog = new THREE.FogExp2(0x030201, FOG);
scene.add(new THREE.HemisphereLight(0x40342a, 0x0a0806, LOW ? 0.7 : 0.55));

const rig = new THREE.Group();
scene.add(rig);
const camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.05, LOW ? 35 : 60);
camera.position.set(0, EYE, 0);
rig.add(camera);

const listener = new THREE.AudioListener();
camera.add(listener);
const audio = new GameAudio(listener);

const A = createAssets(FOG, { low: LOW });

// ---------------------------------------------------------------- torch
function makeTorch() {
  const group = new THREE.Group();
  const handle = new THREE.Mesh(new THREE.CylinderGeometry(0.017, 0.024, 0.44, 8), new THREE.MeshStandardMaterial({ color: 0x4a2e18, roughness: 0.9 }));
  const wrap = new THREE.Mesh(new THREE.CylinderGeometry(0.036, 0.026, 0.1, 8), new THREE.MeshBasicMaterial({ color: 0x3a1a0a }));
  wrap.position.y = 0.24;
  const sprite = (color, opacity, map) => new THREE.Sprite(new THREE.SpriteMaterial({ map, color, transparent: true, opacity, blending: THREE.AdditiveBlending, depthWrite: false }));
  const flame = new THREE.Group();
  flame.position.y = 0.3;
  const f1 = sprite(0xffa040, 1, A.tex.flame);
  f1.position.y = 0.07;
  const f2 = sprite(0xfff0c0, 1, A.tex.flame);
  f2.position.y = 0.04;
  const glow = sprite(0xff7722, 0.35, A.tex.glow);
  glow.position.y = 0.06;
  flame.add(glow, f1, f2);
  const light = new THREE.PointLight(0xff9a3c, 26, 20, 2);
  light.position.y = 0.55;
  // Desktop only: real shadows from the torch. Turned off in VR to keep the frame rate up.
  light.castShadow = !LOW;
  light.shadow.mapSize.set(512, 512);
  light.shadow.camera.near = 0.05;
  light.shadow.camera.far = 16;
  light.shadow.bias = -0.004;
  light.shadow.normalBias = 0.02;
  group.add(handle, wrap, flame, light);
  return { group, flame, f1, f2, glow, light };
}
const torch = makeTorch();
function attachTorch(parent) {
  parent.add(torch.group);
  if (parent === camera) {
    torch.group.position.set(0.3, -0.36, -0.55);
    torch.group.rotation.set(0.25, 0, -0.18);
  } else {
    torch.group.position.set(0, 0, -0.04);
    torch.group.rotation.set(-Math.PI / 2 + 0.25, 0, 0);
  }
}
attachTorch(camera);

// ---------------------------------------------------------------- text panel (district names)
const panel = (() => {
  const canvas = document.createElement('canvas');
  canvas.width = 1024;
  canvas.height = 256;
  const ctx = canvas.getContext('2d');
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const material = new THREE.MeshBasicMaterial({ map: texture, transparent: true, depthTest: false, depthWrite: false, fog: false, toneMapped: false, opacity: 0 });
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(1.4, 0.35), material);
  mesh.renderOrder = 1000;
  mesh.position.set(0, 0.12, -1.6);
  mesh.visible = false;
  camera.add(mesh);
  return { canvas, ctx, texture, material, mesh, t: 0, dur: 0 };
})();

function showMessage(title, sub = '', duration = 4.5) {
  const { ctx, canvas } = panel;
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  const g = ctx.createRadialGradient(512, 128, 0, 512, 128, 480);
  g.addColorStop(0, 'rgba(0,0,0,0.55)');
  g.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.shadowColor = 'rgba(255,150,50,0.6)';
  ctx.shadowBlur = 18;
  ctx.fillStyle = '#f3d9a4';
  ctx.font = 'italic 64px Georgia, serif';
  ctx.fillText(title, 512, sub ? 105 : 128);
  if (sub) {
    ctx.shadowBlur = 0;
    ctx.fillStyle = '#b9a37e';
    ctx.font = '30px Georgia, serif';
    ctx.fillText(sub.toUpperCase().split('').join(' '), 512, 178);
  }
  panel.texture.needsUpdate = true;
  panel.mesh.visible = true;
  panel.t = 0;
  panel.dur = duration;
}

const fadeSphere = new THREE.Mesh(
  new THREE.SphereGeometry(0.2, 16, 8),
  new THREE.MeshBasicMaterial({ color: 0, transparent: true, opacity: 1, side: THREE.BackSide, depthTest: false, depthWrite: false, fog: false })
);
fadeSphere.renderOrder = 999;
fadeSphere.visible = false;
camera.add(fadeSphere);
let fade = 0;

// ---------------------------------------------------------------- particles
const dust = (() => {
  const N = LOW ? 200 : 400;
  const pos = new Float32Array(N * 3);
  for (let i = 0; i < N; i++) pos.set([(Math.random() - 0.5) * 16, Math.random() * WH, (Math.random() - 0.5) * 16], i * 3);
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const pts = new THREE.Points(geo, new THREE.PointsMaterial({ color: 0x8a7458, size: 0.018, map: A.tex.glow, transparent: true, opacity: 0.6, depthWrite: false }));
  pts.frustumCulled = false;
  scene.add(pts);
  return pts;
})();

const embers = (() => {
  const N = 40;
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(N * 3), 3));
  geo.setAttribute('color', new THREE.BufferAttribute(new Float32Array(N * 3), 3));
  const pts = new THREE.Points(geo, new THREE.PointsMaterial({ size: 0.022, map: A.tex.glow, vertexColors: true, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }));
  pts.frustumCulled = false;
  scene.add(pts);
  const parts = Array.from({ length: N }, () => ({ life: 0, max: 1, p: new THREE.Vector3(), v: new THREE.Vector3() }));
  let cursor = 0;
  return {
    emit(origin) {
      const e = parts[cursor];
      cursor = (cursor + 1) % N;
      e.p.copy(origin);
      e.v.set((Math.random() - 0.5) * 0.2, 0.3 + Math.random() * 0.25, (Math.random() - 0.5) * 0.2);
      e.max = e.life = 0.6 + Math.random() * 0.9;
    },
    update(dt) {
      const P = geo.attributes.position.array;
      const Cc = geo.attributes.color.array;
      parts.forEach((e, i) => {
        if (e.life > 0) {
          e.life -= dt;
          e.v.x += (Math.random() - 0.5) * dt;
          e.v.z += (Math.random() - 0.5) * dt;
          e.p.addScaledVector(e.v, dt);
        }
        const a = Math.max(0, e.life / e.max);
        P.set([e.p.x, e.p.y, e.p.z], i * 3);
        Cc.set([a, a * 0.45, a * 0.1], i * 3);
      });
      geo.attributes.position.needsUpdate = true;
      geo.attributes.color.needsUpdate = true;
    },
  };
})();

const poolLights = Array.from({ length: LIGHT_POOL }, () => {
  const l = new THREE.PointLight(0xff8a30, 0, 12, 2);
  scene.add(l);
  return l;
});

// ---------------------------------------------------------------- optional frame-rate readout (?fps)
const fpsMeter = (() => {
  if (!params.has('fps')) return null;
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 64;
  const ctx = canvas.getContext('2d');
  const texture = new THREE.CanvasTexture(canvas);
  const mesh = new THREE.Mesh(
    new THREE.PlaneGeometry(0.24, 0.06),
    new THREE.MeshBasicMaterial({ map: texture, transparent: true, depthTest: false, depthWrite: false, fog: false, toneMapped: false })
  );
  mesh.renderOrder = 1001;
  mesh.position.set(0, -0.32, -0.9);
  camera.add(mesh);
  let frames = 0;
  let acc = 0;
  return {
    update(dt) {
      frames++;
      acc += dt;
      if (acc < 0.5) return;
      const fps = frames / acc;
      frames = 0;
      acc = 0;
      ctx.clearRect(0, 0, 256, 64);
      ctx.fillStyle = 'rgba(0,0,0,0.6)';
      ctx.fillRect(0, 0, 256, 64);
      ctx.fillStyle = fps > 68 ? '#8f8' : fps > 50 ? '#ff8' : '#f88';
      ctx.font = 'bold 36px monospace';
      ctx.fillText(`${fps.toFixed(0)} fps ${LOW ? 'L' : 'H'}`, 12, 45);
      texture.needsUpdate = true;
    },
  };
})();

// ---------------------------------------------------------------- water drips into puddles
const _right = new THREE.Vector3();
function panOf(x, z, head) {
  _right.setFromMatrixColumn(camera.matrixWorld, 0);
  const dx = x - head.x;
  const dz = z - head.z;
  const d = Math.hypot(dx, dz) || 1;
  return { pan: Math.max(-1, Math.min(1, (_right.x * dx + _right.z * dz) / d)), dist: d };
}

const drips = (() => {
  const dropMat = new THREE.SpriteMaterial({ map: A.tex.glow, color: 0xd8c8a8, transparent: true, depthWrite: false, opacity: 0.85 });
  const drops = Array.from({ length: 6 }, () => {
    const s = new THREE.Sprite(dropMat);
    s.scale.set(0.014, 0.04, 1);
    s.visible = false;
    scene.add(s);
    return { s, v: 0, active: false, target: null };
  });
  const ripples = Array.from({ length: 8 }, () => {
    const m = new THREE.Mesh(A.geo.ripple, A.mat.ripple.clone());
    m.visible = false;
    scene.add(m);
    return { m, t: 0 };
  });
  let timer = 1;
  let rc = 0;
  return {
    // rings spreading from your legs as you wade
    wake(x, y, z) {
      const r = ripples[rc++ % ripples.length];
      r.t = 0.15;
      r.m.position.set(x, y + 0.004, z);
      r.m.visible = true;
    },
    update(dt, head) {
      timer -= dt;
      if (timer <= 0) {
        timer = 0.35 + Math.random() * 1.3;
        const near = [];
        for (const e of loaded.values()) for (const p of e.built.puddles) if ((p.x - head.x) ** 2 + (p.z - head.z) ** 2 < 120) near.push(p);
        const d = drops.find((d) => !d.active);
        if (near.length && d) {
          const p = near[Math.floor(Math.random() * near.length)];
          d.active = true;
          d.v = 0;
          d.target = p;
          d.s.position.set(p.x, world.ceilingAt(p.x, p.z) - 0.03, p.z);
          d.s.visible = true;
        }
      }
      for (const d of drops) {
        if (!d.active) continue;
        d.v += 9.8 * dt;
        d.s.position.y -= d.v * dt;
        if (d.s.position.y <= d.target.y + 0.012) {
          d.active = false;
          d.s.visible = false;
          const r = ripples[rc++ % ripples.length];
          r.t = 0;
          r.m.position.copy(d.target);
          r.m.visible = true;
          const { pan, dist } = panOf(d.target.x, d.target.z, head);
          audio.dropAt(pan, 1 / (1 + dist * 0.35));
        }
      }
      for (const r of ripples) {
        if (!r.m.visible) continue;
        r.t += dt;
        const sc = 0.03 + r.t * 0.3;
        r.m.scale.set(sc, 1, sc);
        r.m.material.opacity = Math.max(0, 0.55 * (1 - r.t / 1.3));
        if (r.t > 1.3) r.m.visible = false;
      }
    },
  };
})();

// ---------------------------------------------------------------- rats
const rats = (() => {
  const mat = new THREE.MeshStandardMaterial({ color: 0x3a3029, roughness: 0.7 });
  const eyeMat = new THREE.MeshStandardMaterial({ color: 0x050505, roughness: 0.1, metalness: 0.5 });
  const bodyGeo = new THREE.SphereGeometry(1, 8, 6);
  function makeRat() {
    const g = new THREE.Group();
    const body = new THREE.Mesh(bodyGeo, mat);
    body.scale.set(0.05, 0.042, 0.1);
    body.position.y = 0.045;
    const head = new THREE.Mesh(new THREE.ConeGeometry(0.032, 0.09, 6), mat);
    head.rotation.x = Math.PI / 2;
    head.position.set(0, 0.048, 0.13);
    const eyes = [-1, 1].map((s) => {
      const e = new THREE.Mesh(new THREE.SphereGeometry(0.007, 5, 4), eyeMat);
      e.position.set(s * 0.018, 0.062, 0.12);
      return e;
    });
    const ears = [-1, 1].map((s) => {
      const e = new THREE.Mesh(new THREE.SphereGeometry(0.014, 5, 4), mat);
      e.scale.set(1, 1, 0.4);
      e.position.set(s * 0.024, 0.075, 0.1);
      return e;
    });
    const tail = new THREE.Group();
    tail.position.set(0, 0.03, -0.09);
    const tailMesh = new THREE.Mesh(new THREE.ConeGeometry(0.007, 0.24, 4), new THREE.MeshStandardMaterial({ color: 0x8a6a5a, roughness: 0.6 }));
    tailMesh.rotation.x = -Math.PI / 2;
    tailMesh.position.z = -0.12;
    tail.add(tailMesh);
    g.add(body, head, ...eyes, ...ears, tail);
    g.visible = false;
    scene.add(g);
    return { g, body, tail, path: [], k: 0, side: 1, phase: 0, active: false };
  }
  const pool = [makeRat(), makeRat(), makeRat()];
  const dirs = [
    [1, 0],
    [-1, 0],
    [0, 1],
    [0, -1],
  ];
  let timer = 10;
  function walk(from, n, avoid) {
    const path = [];
    let cur = from;
    let prev = avoid;
    for (let k = 0; k < n; k++) {
      const opts = dirs.map(([dx, dz]) => ({ i: cur.i + dx, j: cur.j + dz })).filter((o) => !world.isWall(o.i, o.j) && !(prev && o.i === prev.i && o.j === prev.j));
      if (!opts.length) break;
      prev = cur;
      cur = opts[Math.floor(Math.random() * opts.length)];
      path.push(cur);
    }
    return path;
  }
  function spawn(head) {
    const r = pool.find((r) => !r.active);
    if (!r) return;
    const lead = walk(world.tileOf(head.x, head.z), 2 + Math.floor(Math.random() * 3));
    if (!lead.length) return;
    const start = lead[lead.length - 1];
    const run = walk(start, 6 + Math.floor(Math.random() * 4), lead[lead.length - 2]);
    if (run.length < 3) return;
    r.path = [start, ...run];
    r.k = 1;
    r.side = Math.random() < 0.5 ? 1 : -1;
    const [dx, dz] = [run[0].i - start.i, run[0].j - start.j];
    r.g.position.set(start.i * TS - dz * r.side * 0.85, 0, start.j * TS + dx * r.side * 0.85);
    r.g.visible = true;
    r.active = true;
    const { pan } = panOf(r.g.position.x, r.g.position.z, head);
    audio.squeak(pan);
  }
  return {
    update(dt, head) {
      timer -= dt;
      if (timer <= 0) {
        timer = 12 + Math.random() * 25;
        spawn(head);
      }
      for (const r of pool) {
        if (!r.active) continue;
        const a = r.path[r.k - 1];
        const b = r.path[r.k];
        const dx = b.i - a.i;
        const dz = b.j - a.j;
        const tx = b.i * TS - dz * r.side * 0.85;
        const tz = b.j * TS + dx * r.side * 0.85;
        const ox = tx - r.g.position.x;
        const oz = tz - r.g.position.z;
        const d = Math.hypot(ox, oz);
        const step = 3.2 * dt;
        if (d <= step) {
          r.g.position.x = tx;
          r.g.position.z = tz;
          if (++r.k >= r.path.length) {
            r.active = false;
            r.g.visible = false;
          }
        } else {
          r.g.position.x += (ox / d) * step;
          r.g.position.z += (oz / d) * step;
          r.g.rotation.y = Math.atan2(ox, oz);
        }
        r.phase += dt * 30;
        r.body.position.y = 0.045 + Math.abs(Math.sin(r.phase)) * 0.012;
        r.tail.rotation.y = Math.sin(r.phase * 0.5) * 0.5;
      }
    },
  };
})();

// ---------------------------------------------------------------- chunk streaming
const loaded = new Map(); // key -> { chunk, built }
const marks = new Map(); // chunk key -> chalk marks the player left
let markCount = 0;

const chunkOfWorld = (x, z) => ({ cx: Math.floor((x / TS + 0.5) / S), cz: Math.floor((z / TS + 0.5) / S) });

function chunkDistance(cx, cz, x, z) {
  const minX = (cx * S - 0.5) * TS;
  const maxX = ((cx + 1) * S - 0.5) * TS;
  const minZ = (cz * S - 0.5) * TS;
  const maxZ = ((cz + 1) * S - 0.5) * TS;
  const dx = Math.max(minX - x, 0, x - maxX);
  const dz = Math.max(minZ - z, 0, z - maxZ);
  return Math.hypot(dx, dz);
}

function updateStreaming(x, z, budget) {
  const { cx, cz } = chunkOfWorld(x, z);
  const want = [];
  for (let dz = -2; dz <= 2; dz++)
    for (let dx = -2; dx <= 2; dx++) {
      const k = `${cx + dx},${cz + dz}`;
      if (loaded.has(k)) continue;
      const d = chunkDistance(cx + dx, cz + dz, x, z);
      if (d < LOAD_DIST) want.push({ cx: cx + dx, cz: cz + dz, k, d });
    }
  want.sort((a, b) => a.d - b.d);
  for (const w of want.slice(0, budget)) {
    const chunk = world.chunk(w.cx, w.cz);
    const built = buildChunk(world, chunk, A, marks.get(w.k));
    scene.add(built.group);
    loaded.set(w.k, { chunk, built });
  }
  for (const [k, e] of loaded) {
    if (chunkDistance(e.chunk.cx, e.chunk.cz, x, z) > UNLOAD_DIST) {
      scene.remove(e.built.group);
      e.built.dispose();
      loaded.delete(k);
    }
  }
}

// ---------------------------------------------------------------- collision
function resolveBox(p, minX, maxX, minZ, maxZ, r) {
  const cx = Math.max(minX, Math.min(p.x, maxX));
  const cz = Math.max(minZ, Math.min(p.z, maxZ));
  const dx = p.x - cx;
  const dz = p.z - cz;
  const d2 = dx * dx + dz * dz;
  if (d2 >= r * r) return;
  if (d2 > 1e-10) {
    const d = Math.sqrt(d2);
    p.x += (dx / d) * (r - d);
    p.z += (dz / d) * (r - d);
  } else {
    const pens = [p.x - minX + r, maxX - p.x + r, p.z - minZ + r, maxZ - p.z + r];
    const k = pens.indexOf(Math.min(...pens));
    if (k === 0) p.x -= pens[0];
    else if (k === 1) p.x += pens[1];
    else if (k === 2) p.z -= pens[2];
    else p.z += pens[3];
  }
}

function collide(p) {
  const { cx, cz } = chunkOfWorld(p.x, p.z);
  for (let iter = 0; iter < 2; iter++) {
    const t = world.tileOf(p.x, p.z);
    for (let dj = -1; dj <= 1; dj++)
      for (let di = -1; di <= 1; di++) {
        const i = t.i + di;
        const j = t.j + dj;
        if (world.isWall(i, j)) resolveBox(p, i * TS - TS / 2, i * TS + TS / 2, j * TS - TS / 2, j * TS + TS / 2, PLAYER_R);
      }
    for (let dz = -1; dz <= 1; dz++)
      for (let dx = -1; dx <= 1; dx++) {
        const e = loaded.get(`${cx + dx},${cz + dz}`);
        if (e) for (const o of e.built.obstacles) resolveBox(p, o.minX, o.maxX, o.minZ, o.maxZ, PLAYER_R);
      }
  }
}

// ---------------------------------------------------------------- input
const keys = new Set();
const look = { pitch: 0 };
let markQueued = false;
const prev = { trigger: false, snapReady: true };

window.addEventListener('keydown', (e) => {
  keys.add(e.code);
  if (e.code === 'KeyF' || e.code === 'Space') markQueued = true;
  if (e.code === 'Space') e.preventDefault();
});
window.addEventListener('keyup', (e) => keys.delete(e.code));
window.addEventListener('blur', () => keys.clear());
const locked = () => document.pointerLockElement === renderer.domElement;
document.addEventListener('mousemove', (e) => {
  if (!locked() || renderer.xr.isPresenting) return;
  rig.rotation.y -= e.movementX * 0.0022;
  look.pitch = Math.max(-1.3, Math.min(1.3, look.pitch - e.movementY * 0.0022));
});
renderer.domElement.addEventListener('mousedown', () => {
  if (locked()) markQueued = true;
});
function lockPointer() {
  if (renderer.xr.isPresenting) return;
  const r = renderer.domElement.requestPointerLock?.();
  if (r && r.catch) r.catch(() => {});
}

function readInput() {
  const inp = { mx: 0, my: 0, sprint: false, mark: false, snap: 0 };
  if (renderer.xr.isPresenting) {
    let trig = false;
    let turnX = 0;
    for (const src of renderer.xr.getSession().inputSources) {
      const gp = src.gamepad;
      if (!gp) continue;
      const ax = gp.axes.length >= 4 ? [gp.axes[2], gp.axes[3]] : [gp.axes[0] || 0, gp.axes[1] || 0];
      if (src.handedness === 'left') {
        inp.mx = ax[0];
        inp.my = ax[1];
        inp.sprint = !!(gp.buttons[1]?.pressed || gp.buttons[3]?.pressed);
      } else {
        turnX = ax[0];
        trig = !!(gp.buttons[0]?.pressed || gp.buttons[4]?.pressed);
      }
    }
    if (Math.abs(turnX) > 0.7 && prev.snapReady) {
      inp.snap = -Math.sign(turnX);
      prev.snapReady = false;
    } else if (Math.abs(turnX) < 0.3) prev.snapReady = true;
    inp.mark = trig && !prev.trigger;
    prev.trigger = trig;
  } else {
    const k = (...c) => c.some((x) => keys.has(x));
    inp.mx = (k('KeyD', 'ArrowRight') ? 1 : 0) - (k('KeyA', 'ArrowLeft') ? 1 : 0);
    inp.my = (k('KeyS', 'ArrowDown') ? 1 : 0) - (k('KeyW', 'ArrowUp') ? 1 : 0);
    inp.sprint = k('ShiftLeft', 'ShiftRight');
    inp.mark = markQueued;
  }
  markQueued = false;
  return inp;
}

// ---------------------------------------------------------------- player
const _head = new THREE.Vector3();
const _fwd = new THREE.Vector3();
const _tmp = new THREE.Vector3();
const stats = { distance: 0, chunks: new Set(), districts: new Set(), district: null, stepAccum: 0, bob: 0, eye: EYE };

function snapTurn(angle) {
  camera.getWorldPosition(_head);
  const ox = rig.position.x - _head.x;
  const oz = rig.position.z - _head.z;
  const c = Math.cos(angle);
  const s = Math.sin(angle);
  rig.position.x = _head.x + ox * c + oz * s;
  rig.position.z = _head.z - ox * s + oz * c;
  rig.rotation.y += angle;
}

function updatePlayer(dt, inp) {
  const xr = renderer.xr.isPresenting;
  if (inp.snap) snapTurn((inp.snap * Math.PI) / 6);
  if (!xr) camera.rotation.set(look.pitch, 0, 0);

  camera.getWorldPosition(_head);
  camera.getWorldDirection(_fwd);
  _fwd.y = 0;
  if (_fwd.lengthSq() < 1e-6) _fwd.set(-Math.sin(rig.rotation.y), 0, -Math.cos(rig.rotation.y));
  _fwd.normalize();
  let mx = Math.abs(inp.mx) > 0.15 ? inp.mx : 0;
  let my = Math.abs(inp.my) > 0.15 ? inp.my : 0;
  const len = Math.hypot(mx, my);
  if (len > 1) {
    mx /= len;
    my /= len;
  }
  const wading = world.waterAt(_head.x, _head.z);
  const speed = (inp.sprint ? SPRINT : WALK) * (wading ? 0.68 : 1) * dt;
  const target = {
    x: _head.x + (_fwd.x * -my - _fwd.z * mx) * speed,
    z: _head.z + (_fwd.z * -my + _fwd.x * mx) * speed,
  };
  collide(target);
  const ddx = target.x - _head.x;
  const ddz = target.z - _head.z;
  rig.position.x += ddx;
  rig.position.z += ddz;
  const moved = Math.hypot(ddx, ddz);
  stats.distance += moved;
  if (len > 0.15 && moved > 0.001) {
    stats.stepAccum += moved;
    stats.bob += moved * 5.5;
    if (stats.stepAccum > (inp.sprint ? 0.95 : 0.72)) {
      stats.stepAccum = 0;
      const water = world.waterAt(target.x, target.z);
      if (water) {
        audio.splash(inp.sprint);
        drips.wake(target.x + _fwd.x * 0.25, water, target.z + _fwd.z * 0.25);
      } else {
        const c = chunkOfWorld(target.x, target.z);
        const st = world.chunk(c.cx, c.cz).style;
        audio.footstep(inp.sprint, st === 'quarry' || st === 'roman');
      }
    }
  }
  // Duck under low vaults on desktop (in VR you duck yourself).
  const room = world.roomAt(Math.round(target.x / TS), Math.round(target.z / TS));
  audio.setCramped(!!room && room.mood === 'tight');
  if (!xr) {
    const eye = Math.min(EYE, world.ceilingAt(target.x, target.z) - 0.3);
    stats.eye += (eye - stats.eye) * Math.min(1, dt * 6);
    camera.position.y = stats.eye + Math.sin(stats.bob) * 0.03;
  }
  _head.x = target.x;
  _head.z = target.z;
  return _head;
}

// Scratch a numbered chalk X on the wall you're facing.
function placeChalk(head) {
  camera.getWorldDirection(_fwd);
  _fwd.y = 0;
  _fwd.normalize();
  let prevT = world.tileOf(head.x, head.z);
  for (let t = 0.05; t < 3; t += 0.04) {
    const px = head.x + _fwd.x * t;
    const pz = head.z + _fwd.z * t;
    const tl = world.tileOf(px, pz);
    if (tl.i === prevT.i && tl.j === prevT.j) continue;
    if (!world.isWall(tl.i, tl.j)) {
      prevT = tl;
      continue;
    }
    let dx = Math.sign(tl.i - prevT.i);
    let dz = Math.sign(tl.j - prevT.j);
    if (dx && dz) {
      if (Math.abs(_fwd.x) > Math.abs(_fwd.z)) dz = 0;
      else dx = 0;
      if (!world.isWall(prevT.i + dx, prevT.j + dz)) return false;
    }
    let x;
    let z;
    if (dx) {
      x = (prevT.i + dx * 0.5) * TS - dx * 0.035;
      z = head.z + _fwd.z * ((x - head.x) / _fwd.x);
    } else {
      z = (prevT.j + dz * 0.5) * TS - dz * 0.035;
      x = head.x + _fwd.x * ((z - head.z) / _fwd.z);
    }
    camera.getWorldPosition(_tmp);
    const y = Math.max(0.6, Math.min(2.3, _tmp.y - 0.1));
    const { cx, cz } = chunkOfWorld(prevT.i * TS, prevT.j * TS);
    const key = `${cx},${cz}`;
    const m = { x, y, z, ry: Math.atan2(-dx, -dz), n: ++markCount };
    if (!marks.has(key)) marks.set(key, []);
    marks.get(key).push(m);
    const e = loaded.get(key);
    if (e) {
      const mesh = new THREE.Mesh(A.geo.unitPlane, A.chalkMaterial(m.n));
      mesh.position.set(m.x, m.y, m.z);
      mesh.rotation.y = m.ry;
      mesh.scale.setScalar(0.45);
      e.built.group.add(mesh);
    }
    audio.chalk();
    return true;
  }
  return false;
}

// ---------------------------------------------------------------- per-frame world animation
let poolTimer = 0;
function animateWorld(dt, t) {
  camera.getWorldPosition(_head);
  A.flameMat.uniforms.time.value = t;
  A.mistMat.uniforms.time.value = t;
  A.tex.water.offset.set(t * 0.012, t * 0.007);

  const flick = 0.82 + Math.sin(t * 11.3) * 0.06 + Math.sin(t * 23.7) * 0.05 + Math.sin(t * 5.1) * 0.07;
  torch.light.intensity = 26 * flick;
  torch.f1.scale.set(0.15 * (0.9 + Math.sin(t * 17) * 0.1), 0.26 * flick, 1);
  torch.f2.scale.set(0.07, 0.14 * flick, 1);
  torch.glow.scale.setScalar(0.8);
  if (Math.random() < dt * 6) {
    torch.flame.getWorldPosition(_tmp);
    embers.emit(_tmp);
  }

  poolTimer -= dt;
  if (poolTimer <= 0) {
    poolTimer = 0.2;
    const all = [];
    for (const e of loaded.values()) for (const l of e.built.lights) all.push({ l, d: (l.pos.x - _head.x) ** 2 + (l.pos.z - _head.z) ** 2 });
    all.sort((a, b) => a.d - b.d);
    poolLights.forEach((pl, k) => {
      const o = all[k];
      pl.userData.l = o && o.d < 18 * 18 ? o.l : null;
      if (pl.userData.l) {
        pl.position.copy(pl.userData.l.pos);
        pl.color.setHex(LIGHT_KINDS[pl.userData.l.kind].color);
      }
    });
  }
  for (const pl of poolLights) {
    const l = pl.userData.l;
    if (!l) {
      pl.intensity = 0;
      continue;
    }
    const K = LIGHT_KINDS[l.kind];
    const f = 1 + K.flicker * (Math.sin(t * 9 + l.phase) * 0.1 + Math.sin(t * 21 + l.phase * 2) * 0.05);
    pl.intensity = K.intensity * f;
  }

  const P = dust.geometry.attributes.position.array;
  for (let k = 0; k < P.length; k += 3) {
    P[k] += Math.sin(t * 0.3 + k) * dt * 0.05;
    P[k + 1] -= dt * 0.03;
    if (P[k + 1] < 0) P[k + 1] += WH;
    const lx = P[k] - _head.x;
    const lz = P[k + 2] - _head.z;
    if (lx > 8) P[k] -= 16;
    else if (lx < -8) P[k] += 16;
    if (lz > 8) P[k + 2] -= 16;
    else if (lz < -8) P[k + 2] += 16;
  }
  dust.geometry.attributes.position.needsUpdate = true;
  embers.update(dt);

  if (panel.mesh.visible) {
    panel.t += dt;
    panel.material.opacity = Math.min(1, panel.t / 0.8, Math.max(0, (panel.dur - panel.t) / 1.2));
    if (panel.t > panel.dur) panel.mesh.visible = false;
  }

  fade = Math.max(0, fade - dt * 0.6);
  fadeSphere.material.opacity = fade;
  fadeSphere.visible = fade > 0.01;
}

function trackDistrict(head) {
  const { cx, cz } = chunkOfWorld(head.x, head.z);
  stats.chunks.add(`${cx},${cz}`);
  const d = world.district(cx, cz);
  if (d.id !== stats.district) {
    stats.district = d.id;
    stats.districts.add(d.id);
    showMessage(d.name, STYLE_LABEL[d.style]);
  }
}

// ---------------------------------------------------------------- flow
let state = 'menu';

function start() {
  audio.start();
  if (state === 'menu') {
    state = 'playing';
    fade = 1;
    ui.menu.classList.add('hidden');
    stats.district = null;
  }
  lockPointer();
  updatePause();
}

function updatePause() {
  const paused = state === 'playing' && !locked() && !renderer.xr.isPresenting && !window.__autoplay;
  ui.pause.classList.toggle('hidden', !paused);
  if (paused) {
    const d = stats.districts.size;
    ui.stats.textContent = `You have wandered ${Math.round(stats.distance)} m through ${stats.chunks.size} galleries and ${d} ${d === 1 ? 'district' : 'districts'}, and left ${markCount} chalk ${markCount === 1 ? 'mark' : 'marks'}.`;
  }
}

ui.start.addEventListener('click', start);
ui.pause.addEventListener('click', lockPointer);
renderer.domElement.addEventListener('click', () => {
  if (state === 'playing' && !locked()) lockPointer();
});
document.addEventListener('pointerlockchange', updatePause);

ui.vrSlot.appendChild(VRButton.createButton(renderer));
renderer.xr.addEventListener('sessionstart', () => {
  camera.rotation.set(0, 0, 0);
  torch.light.castShadow = false;
  start();
});
renderer.xr.addEventListener('sessionend', () => {
  camera.position.set(0, EYE, 0);
  camera.rotation.set(0, 0, 0);
  look.pitch = 0;
  torch.light.castShadow = !LOW;
  attachTorch(camera);
  updatePause();
});

const leftHand = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.04, 0.11), new THREE.MeshStandardMaterial({ color: 0x3a2a1e, roughness: 0.9 }));
for (let i = 0; i < 2; i++) {
  const grip = renderer.xr.getControllerGrip(i);
  rig.add(grip);
  grip.addEventListener('connected', (e) => {
    if (e.data.handedness === 'right') attachTorch(grip);
    else if (e.data.handedness === 'left') grip.add(leftHand);
  });
  grip.addEventListener('disconnected', () => {
    if (torch.group.parent === grip) attachTorch(camera);
    if (leftHand.parent === grip) grip.remove(leftHand);
  });
}

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

// ---------------------------------------------------------------- start position + loop
(function placeStart() {
  const rng = mulberry32(seed);
  let gx = 1;
  let gz = 1;
  for (let k = 0; k < 50 && world.isWall(gx, gz); k++) {
    gx = 1 + 2 * Math.floor(rng() * (S / 2));
    gz = 1 + 2 * Math.floor(rng() * (S / 2));
  }
  const dirs = [
    [1, 0],
    [0, 1],
    [-1, 0],
    [0, -1],
  ];
  const [dx, dz] = dirs.find(([dx, dz]) => !world.isWall(gx + dx, gz + dz)) || [1, 0];
  rig.position.set(gx * TS, 0, gz * TS);
  rig.rotation.y = Math.atan2(-dx, -dz);
})();
updateStreaming(rig.position.x, rig.position.z, Infinity);

const clock = new THREE.Clock();
function tick() {
  const rawDt = clock.getDelta();
  fpsMeter?.update(rawDt);
  const dt = Math.min(rawDt, 0.05);
  const t = clock.elapsedTime;
  const inp = readInput();
  const xr = renderer.xr.isPresenting;

  if (state === 'playing' && (xr || locked() || window.__autoplay)) {
    const head = updatePlayer(dt, inp);
    if (inp.mark) placeChalk(head);
    trackDistrict(head);
    rats.update(dt, head);
  } else if (state === 'menu') {
    rig.rotation.y += dt * 0.06;
  }
  camera.getWorldPosition(_head);
  updateStreaming(_head.x, _head.z, 1);
  drips.update(dt, _head);
  audio.update();
  animateWorld(dt, t);
  renderer.render(scene, camera);
}
renderer.setAnimationLoop(tick);

// exposed for automated smoke tests
window.__game = {
  world,
  rig,
  camera,
  loaded,
  stats,
  start,
  marks,
  renderer,
  placeChalk: () => placeChalk(camera.getWorldPosition(new THREE.Vector3())),
};
