import * as THREE from 'three';
import { VRButton } from 'three/addons/webxr/VRButton.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { generateLevel, bfs, mulberry32 } from './maze.js';
import * as TEX from './textures.js';
import { GameAudio } from './audio.js';

// ---------------------------------------------------------------- constants
const TS = 2.5; // tile size (m)
const WH = 3.2; // wall height (m)
const EYE = 1.6; // desktop eye height
const PLAYER_R = 0.28;
const WALK = 2.2;
const SPRINT = 3.6;
const FUEL_DRAIN = 0.5; // per second
const FLARE_COST = 20;
const FLARE_RADIUS = 7;
const FLARE_COOLDOWN = 2.5;
const LIGHT_POOL = 3; // wall-sconce lights that follow the player
const DIRS = [
  [1, 0],
  [-1, 0],
  [0, 1],
  [0, -1],
];

const $ = (s) => document.querySelector(s);
const ui = {
  menu: $('#menu'),
  start: $('#start-btn'),
  vrSlot: $('#vr-slot'),
  hud: $('#hud'),
  health: $('#health-fill'),
  fuel: $('#fuel-fill'),
  relics: $('#relic-count'),
  level: $('#level-num'),
  pause: $('#pause'),
  end: $('#end'),
  endTitle: $('#end-title'),
  endText: $('#end-text'),
  endBtn: $('#end-btn'),
};

// ---------------------------------------------------------------- renderer / scene
const renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.1;
renderer.xr.enabled = true;
renderer.xr.setReferenceSpaceType('local-floor');
renderer.xr.setFoveation(1);
document.getElementById('app').appendChild(renderer.domElement);

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x020101);
scene.fog = new THREE.FogExp2(0x030201, 0.085);
scene.add(new THREE.HemisphereLight(0x40342a, 0x0a0806, 0.6));

const rig = new THREE.Group();
scene.add(rig);
const camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.05, 80);
camera.position.set(0, EYE, 0);
rig.add(camera);

const listener = new THREE.AudioListener();
camera.add(listener);
const audio = new GameAudio(listener);

// ---------------------------------------------------------------- shared assets
const tex = {
  wall: TEX.wallTextures(),
  floor: TEX.floorTextures(),
  ceil: TEX.ceilingTextures(),
  bone: TEX.boneWallTextures(),
  flame: TEX.flameTexture(),
  glow: TEX.glowTexture(),
  seal: TEX.sealTexture(),
  beam: TEX.beamTexture(),
};
tex.wall.map.repeat.set(1, 1.28);
tex.wall.bump.repeat.set(1, 1.28);

const MAT = {
  wall: new THREE.MeshStandardMaterial({ map: tex.wall.map, bumpMap: tex.wall.bump, bumpScale: 2.5, roughness: 0.95, color: 0xb8aa98 }),
  floor: new THREE.MeshStandardMaterial({ map: tex.floor.map, bumpMap: tex.floor.bump, bumpScale: 2, roughness: 0.9, color: 0xa09080 }),
  ceil: new THREE.MeshStandardMaterial({ map: tex.ceil.map, bumpMap: tex.ceil.bump, bumpScale: 3, roughness: 1, color: 0x9a8a78 }),
  bone: new THREE.MeshStandardMaterial({ map: tex.bone.map, bumpMap: tex.bone.bump, bumpScale: 4, roughness: 0.85 }),
  stone: new THREE.MeshStandardMaterial({ color: 0x5d544a, roughness: 0.95, map: tex.wall.map, bumpMap: tex.wall.bump, bumpScale: 1.5 }),
  darkStone: new THREE.MeshStandardMaterial({ color: 0x3f3830, roughness: 0.9, map: tex.floor.map }),
  skull: new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.75 }),
  iron: new THREE.MeshStandardMaterial({ color: 0x2a2624, roughness: 0.6, metalness: 0.7 }),
  wax: new THREE.MeshStandardMaterial({ color: 0xe8dcc0, roughness: 0.6, emissive: 0x331a00, emissiveIntensity: 0.4 }),
  gold: new THREE.MeshStandardMaterial({ color: 0xffc860, metalness: 0.65, roughness: 0.25, emissive: 0x6a3c00, emissiveIntensity: 0.9 }),
  clay: new THREE.MeshStandardMaterial({ color: 0x7a4a2a, roughness: 0.8, emissive: 0x2a1000, emissiveIntensity: 0.6 }),
  wood: new THREE.MeshStandardMaterial({ color: 0x4a2e18, roughness: 0.9 }),
  cloth: new THREE.MeshBasicMaterial({ color: 0x3a1a0a }), // unlit: the flame sits right on it
  glove: new THREE.MeshStandardMaterial({ color: 0x3a2a1e, roughness: 0.9 }),
};

function spriteMat(color, opacity = 1, map = tex.flame) {
  return new THREE.SpriteMaterial({ map, color, transparent: true, opacity, blending: THREE.AdditiveBlending, depthWrite: false });
}
const SPR = {
  flame: spriteMat(0xffa040),
  core: spriteMat(0xfff0c0),
  glow: spriteMat(0xff7722, 0.35, tex.glow),
  gold: spriteMat(0xffcc55, 0.6, tex.glow),
  oil: spriteMat(0xff8833, 0.3, tex.glow),
};

function withColor(geo, color) {
  const c = new THREE.Color(color);
  const n = geo.attributes.position.count;
  const arr = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) arr.set([c.r, c.g, c.b], i * 3);
  geo.setAttribute('color', new THREE.BufferAttribute(arr, 3));
  return geo;
}

function makeSkullGeometry() {
  const bone = 0xd8cba8;
  const dark = 0x0c0806;
  const cran = new THREE.SphereGeometry(0.1, 12, 9);
  cran.scale(1, 0.95, 1.15);
  cran.translate(0, 0.11, -0.01);
  const face = new THREE.SphereGeometry(0.07, 10, 6);
  face.scale(1, 0.8, 0.9);
  face.translate(0, 0.05, 0.06);
  const jaw = new THREE.BoxGeometry(0.09, 0.03, 0.07);
  jaw.translate(0, 0.012, 0.07);
  const eyeL = new THREE.CircleGeometry(0.026, 10);
  eyeL.rotateX(-0.25);
  eyeL.translate(-0.038, 0.086, 0.117);
  const eyeR = eyeL.clone();
  eyeR.translate(0.076, 0, 0);
  const nose = new THREE.CircleGeometry(0.014, 3);
  nose.rotateZ(-Math.PI / 2);
  nose.translate(0, 0.052, 0.126);
  const teeth = new THREE.PlaneGeometry(0.06, 0.012);
  teeth.translate(0, 0.028, 0.115);
  const geo = mergeGeometries([
    withColor(cran, bone),
    withColor(face, bone),
    withColor(jaw, 0xc8b998),
    withColor(eyeL, dark),
    withColor(eyeR, dark),
    withColor(nose, dark),
    withColor(teeth, 0x3a3024),
  ]);
  return geo;
}

function makeChaliceGeometry() {
  const pts = [
    [0, 0],
    [0.075, 0],
    [0.078, 0.012],
    [0.03, 0.03],
    [0.016, 0.06],
    [0.028, 0.1],
    [0.016, 0.13],
    [0.03, 0.15],
    [0.07, 0.18],
    [0.085, 0.24],
    [0.08, 0.25],
    [0.065, 0.19],
    [0.02, 0.16],
  ].map(([x, y]) => new THREE.Vector2(x, y));
  return new THREE.LatheGeometry(pts, 20);
}

function makeJugGeometry() {
  const pts = [
    [0, 0],
    [0.06, 0],
    [0.09, 0.05],
    [0.095, 0.11],
    [0.07, 0.17],
    [0.03, 0.21],
    [0.028, 0.26],
    [0.04, 0.27],
    [0.035, 0.28],
  ].map(([x, y]) => new THREE.Vector2(x, y));
  return new THREE.LatheGeometry(pts, 14);
}

function makeBracketGeometry() {
  const plate = new THREE.BoxGeometry(0.1, 0.22, 0.03);
  plate.translate(0, 0, -0.14);
  const arm = new THREE.BoxGeometry(0.025, 0.025, 0.16);
  arm.translate(0, -0.04, -0.07);
  const cup = new THREE.CylinderGeometry(0.06, 0.035, 0.07, 10);
  cup.translate(0, -0.01, 0);
  return mergeGeometries([plate.toNonIndexed(), arm.toNonIndexed(), cup.toNonIndexed()]);
}

const GEO = {
  wall: new THREE.BoxGeometry(TS, WH, TS),
  skull: makeSkullGeometry(),
  chalice: makeChaliceGeometry(),
  jug: makeJugGeometry(),
  bracket: makeBracketGeometry(),
  bonePlane: new THREE.PlaneGeometry(TS * 0.94, 1.5),
  ledge: new THREE.BoxGeometry(TS * 0.94, 0.07, 0.3),
  rock: new THREE.DodecahedronGeometry(0.13, 0),
  pedestal: new THREE.CylinderGeometry(0.2, 0.26, 1.0, 8),
  sarcBase: new THREE.BoxGeometry(1.0, 0.8, 2.1),
  sarcLid: new THREE.BoxGeometry(1.12, 0.14, 2.24),
  candle: new THREE.CylinderGeometry(0.03, 0.035, 1, 8),
  seal: new THREE.CircleGeometry(1.05, 48),
  beam: new THREE.CylinderGeometry(0.85, 1.05, WH, 24, 1, true),
};
GEO.seal.rotateX(-Math.PI / 2);
const SHARED_GEOS = new Set(Object.values(GEO));

// ---------------------------------------------------------------- torch
function makeTorch() {
  const group = new THREE.Group();
  const handle = new THREE.Mesh(new THREE.CylinderGeometry(0.017, 0.024, 0.44, 8), MAT.wood);
  const wrap = new THREE.Mesh(new THREE.CylinderGeometry(0.036, 0.026, 0.1, 8), MAT.cloth);
  wrap.position.y = 0.24;
  const flame = new THREE.Group();
  flame.position.y = 0.3;
  const f1 = new THREE.Sprite(SPR.flame);
  f1.scale.set(0.15, 0.26, 1);
  f1.position.y = 0.07;
  const f2 = new THREE.Sprite(SPR.core);
  f2.scale.set(0.07, 0.14, 1);
  f2.position.y = 0.04;
  const glow = new THREE.Sprite(SPR.glow);
  glow.scale.setScalar(0.8);
  glow.position.y = 0.06;
  flame.add(glow, f1, f2);
  const light = new THREE.PointLight(0xff9a3c, 30, 22, 2);
  light.position.y = 0.55;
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

// ---------------------------------------------------------------- canvas panels (VR text + wrist HUD)
class CanvasPanel {
  constructor(pw, ph, worldW) {
    this.canvas = document.createElement('canvas');
    this.canvas.width = pw;
    this.canvas.height = ph;
    this.ctx = this.canvas.getContext('2d');
    this.texture = new THREE.CanvasTexture(this.canvas);
    this.texture.colorSpace = THREE.SRGBColorSpace;
    this.material = new THREE.MeshBasicMaterial({ map: this.texture, transparent: true, depthTest: false, depthWrite: false, fog: false, toneMapped: false });
    this.mesh = new THREE.Mesh(new THREE.PlaneGeometry(worldW, (worldW * ph) / pw), this.material);
    this.mesh.renderOrder = 1000;
  }
}

const msgPanel = new CanvasPanel(1024, 300, 1.25);
msgPanel.mesh.position.set(0, -0.05, -1.4);
msgPanel.mesh.visible = false;
camera.add(msgPanel.mesh);
const msg = { timer: 0, sticky: false };

function showMessage(title, sub = '', duration = 3, color = '#f3d9a4') {
  const { ctx, canvas } = msgPanel;
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = 'rgba(10,6,3,0.62)';
  ctx.beginPath();
  ctx.roundRect(40, 30, canvas.width - 80, canvas.height - 60, 28);
  ctx.fill();
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillStyle = color;
  ctx.font = '600 64px Georgia, serif';
  ctx.fillText(title, canvas.width / 2, sub ? 120 : canvas.height / 2);
  if (sub) {
    ctx.fillStyle = '#cbb894';
    ctx.font = '40px Georgia, serif';
    ctx.fillText(sub, canvas.width / 2, 200);
  }
  msgPanel.texture.needsUpdate = true;
  msgPanel.mesh.visible = true;
  msgPanel.material.opacity = 1;
  msg.sticky = !isFinite(duration);
  msg.timer = duration;
}

const wristHud = new CanvasPanel(512, 256, 0.15);
wristHud.material.depthTest = true;
wristHud.mesh.renderOrder = 0;
wristHud.mesh.position.set(0, 0.035, 0.1);
wristHud.mesh.rotation.set(-1.0, 0, 0);
let wristKey = '';
function drawWristHud() {
  const key = `${Math.ceil(game.health)}|${Math.ceil(game.fuel)}|${game.relics}|${game.relicsNeeded}|${game.level}`;
  if (key === wristKey) return;
  wristKey = key;
  const { ctx, canvas } = wristHud;
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = 'rgba(15,9,4,0.85)';
  ctx.beginPath();
  ctx.roundRect(4, 4, canvas.width - 8, canvas.height - 8, 24);
  ctx.fill();
  ctx.strokeStyle = '#7a5a2a';
  ctx.lineWidth = 4;
  ctx.stroke();
  ctx.fillStyle = '#f3d9a4';
  ctx.font = '600 40px Georgia, serif';
  ctx.textBaseline = 'middle';
  ctx.fillText(`Relics ${game.relics}/${game.relicsNeeded}`, 28, 50);
  ctx.textAlign = 'right';
  ctx.fillStyle = '#a89070';
  ctx.font = '32px Georgia, serif';
  ctx.fillText(`Depth ${game.level}`, canvas.width - 28, 50);
  ctx.textAlign = 'left';
  const bar = (y, label, v, col) => {
    ctx.fillStyle = '#cbb894';
    ctx.font = '28px Georgia, serif';
    ctx.fillText(label, 28, y);
    ctx.fillStyle = '#2a1a10';
    ctx.fillRect(120, y - 16, 360, 32);
    ctx.fillStyle = col;
    ctx.fillRect(120, y - 16, 360 * Math.max(0, v / 100), 32);
  };
  bar(125, 'Life', game.health, '#b3261e');
  bar(190, 'Oil', game.fuel, '#e08a2a');
  wristHud.texture.needsUpdate = true;
}

// Full-view tint spheres around the head (damage flash + fades); work in VR and on desktop.
function tintSphere(color) {
  const m = new THREE.Mesh(
    new THREE.SphereGeometry(0.2, 16, 8),
    new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0, side: THREE.BackSide, depthTest: false, depthWrite: false, fog: false, toneMapped: false })
  );
  m.renderOrder = 999;
  m.visible = false;
  camera.add(m);
  return m;
}
const hurtSphere = tintSphere(0x8a0000);
const fadeSphere = tintSphere(0x000000);
let fadeLevel = 1;

// ---------------------------------------------------------------- particles
const dust = (() => {
  const N = 350;
  const pos = new Float32Array(N * 3);
  for (let i = 0; i < N; i++) pos.set([(Math.random() - 0.5) * 16, Math.random() * WH, (Math.random() - 0.5) * 16], i * 3);
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const pts = new THREE.Points(geo, new THREE.PointsMaterial({ color: 0x8a7458, size: 0.018, map: tex.glow, transparent: true, opacity: 0.6, depthWrite: false }));
  pts.frustumCulled = false;
  scene.add(pts);
  return pts;
})();

const embers = (() => {
  const N = 60;
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(N * 3), 3));
  geo.setAttribute('color', new THREE.BufferAttribute(new Float32Array(N * 3), 3));
  const pts = new THREE.Points(geo, new THREE.PointsMaterial({ size: 0.022, map: tex.glow, vertexColors: true, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false }));
  pts.frustumCulled = false;
  scene.add(pts);
  const parts = Array.from({ length: N }, () => ({ life: 0, max: 1, p: new THREE.Vector3(), v: new THREE.Vector3() }));
  let cursor = 0;
  return {
    emit(origin, n, speed = 0.4) {
      for (let k = 0; k < n; k++) {
        const e = parts[cursor];
        cursor = (cursor + 1) % N;
        e.p.copy(origin);
        e.v.set((Math.random() - 0.5) * speed, 0.3 + Math.random() * speed, (Math.random() - 0.5) * speed);
        e.max = e.life = 0.6 + Math.random() * 0.9;
      }
    },
    update(dt) {
      const P = geo.attributes.position.array;
      const C = geo.attributes.color.array;
      parts.forEach((e, i) => {
        if (e.life > 0) {
          e.life -= dt;
          e.v.x += (Math.random() - 0.5) * dt;
          e.v.z += (Math.random() - 0.5) * dt;
          e.p.addScaledVector(e.v, dt);
        }
        const a = Math.max(0, e.life / e.max);
        P[i * 3] = e.p.x;
        P[i * 3 + 1] = e.p.y;
        P[i * 3 + 2] = e.p.z;
        C[i * 3] = a;
        C[i * 3 + 1] = a * 0.45;
        C[i * 3 + 2] = a * 0.1;
      });
      geo.attributes.position.needsUpdate = true;
      geo.attributes.color.needsUpdate = true;
    },
  };
})();

// Pooled lights that jump to the nearest wall sconces
const poolLights = Array.from({ length: LIGHT_POOL }, () => {
  const l = new THREE.PointLight(0xff8a30, 0, 12, 2);
  scene.add(l);
  return l;
});

// ---------------------------------------------------------------- game state
const game = {
  state: 'menu', // menu | playing | dead | won
  level: 1,
  health: 100,
  fuel: 100,
  relics: 0,
  relicsNeeded: 4,
  time: 0,
  flareCd: 0,
  flareT: 0,
  torchOut: false,
  hurtFlash: 0,
  lastHurtSound: 0,
  heartbeatT: 0,
  chaseMsgCd: 0,
  exitMsgCd: 0,
  lowFuelWarned: false,
  stepAccum: 0,
  bob: 0,
};

let L = null; // level layout
let levelGroup = null;
let flow = null;
let flowTimer = 0;
const playerTile = { i: -1, j: -1 };
const dyn = { relics: [], flasks: [], wraiths: [], sconces: [], exit: null, obstacles: [] };

const isWall = (i, j) => i < 0 || j < 0 || i >= L.GW || j >= L.GH || L.grid[j * L.GW + i] === 1;
const tileOf = (x, z) => ({ i: Math.round(x / TS), j: Math.round(z / TS) });

// ---------------------------------------------------------------- level construction
const _m = new THREE.Matrix4();
const _q = new THREE.Quaternion();
const _e = new THREE.Euler();
const _p = new THREE.Vector3();
const _s = new THREE.Vector3();
const _c = new THREE.Color();

function compose(x, y, z, ry, scale = 1, rx = 0, rz = 0) {
  _e.set(rx, ry, rz, 'YXZ');
  _q.setFromEuler(_e);
  _p.set(x, y, z);
  _s.setScalar(scale);
  return _m.compose(_p, _q, _s);
}

function instanced(geo, mat, list, colors) {
  if (!list.length) return null;
  const mesh = new THREE.InstancedMesh(geo, mat, list.length);
  list.forEach((m, k) => mesh.setMatrixAt(k, m));
  if (colors) colors.forEach((c, k) => mesh.setColorAt(k, c));
  mesh.instanceMatrix.needsUpdate = true;
  mesh.computeBoundingSphere();
  levelGroup.add(mesh);
  return mesh;
}

function disposeLevel() {
  dyn.wraiths.forEach((w) => w.voice.stop());
  if (levelGroup) {
    levelGroup.traverse((o) => {
      if (o.isInstancedMesh) o.dispose();
      if (o.geometry && !SHARED_GEOS.has(o.geometry)) o.geometry.dispose();
      if (o.material && o.userData.ownMaterial) o.material.dispose();
    });
    scene.remove(levelGroup);
  }
  dyn.relics = [];
  dyn.flasks = [];
  dyn.wraiths = [];
  dyn.sconces = [];
  dyn.obstacles = [];
  dyn.exit = null;
}

function buildLevel() {
  disposeLevel();
  const lv = game.level;
  const cells = Math.min(6 + lv * 2, 16);
  const rng = mulberry32((Math.random() * 2 ** 32) >>> 0);
  game.relicsNeeded = Math.min(3 + lv, 8);
  L = generateLevel(cells, cells, rng, {
    loopChance: 0.1,
    rooms: 1 + Math.floor(cells / 5),
    relics: game.relicsNeeded,
    flasks: 3 + lv,
  });
  game.relicsNeeded = Math.min(game.relicsNeeded, L.relics.length);
  levelGroup = new THREE.Group();
  scene.add(levelGroup);

  buildArchitecture();
  buildDecor(rng);
  buildRooms(rng);
  buildItems();
  buildExit();
  spawnWraiths(rng, Math.min(1 + lv, 7));
  flow = new Int32Array(L.GW * L.GH);
  playerTile.i = -1;

  // place the player facing down the open corridor
  const s = L.start;
  const [dx, dz] = DIRS.find(([dx, dz]) => !isWall(s.i + dx, s.j + dz)) || [1, 0];
  rig.position.set(s.i * TS, 0, s.j * TS);
  rig.rotation.set(0, Math.atan2(-dx, -dz), 0);
  look.pitch = 0;
  camera.rotation.set(0, 0, 0);

  Object.assign(game, {
    health: 100,
    fuel: 100,
    relics: 0,
    time: 0,
    flareCd: 0,
    flareT: 0,
    torchOut: false,
    hurtFlash: 0,
    chaseMsgCd: 0,
    exitMsgCd: 0,
    lowFuelWarned: false,
  });
  setTorchLit(true);
  fadeLevel = 1;
  updateHud(true);
}

function buildArchitecture() {
  const { GW, GH } = L;
  const walls = [];
  for (let j = 0; j < GH; j++) {
    for (let i = 0; i < GW; i++) {
      if (!isWall(i, j)) continue;
      let exposed = false;
      for (let dj = -1; dj <= 1 && !exposed; dj++)
        for (let di = -1; di <= 1; di++) {
          const ni = i + di;
          const nj = j + dj;
          if (ni >= 0 && nj >= 0 && ni < GW && nj < GH && L.grid[nj * GW + ni] === 0) exposed = true;
        }
      if (exposed) walls.push(compose(i * TS, WH / 2, j * TS, 0).clone());
    }
  }
  instanced(GEO.wall, MAT.wall, walls);

  const w = GW * TS;
  const h = GH * TS;
  for (const t of [tex.floor.map, tex.floor.bump]) t.repeat.set(GW / 1.5, GH / 1.5);
  for (const t of [tex.ceil.map, tex.ceil.bump]) t.repeat.set(GW, GH);
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(w, h), MAT.floor);
  floor.rotation.x = -Math.PI / 2;
  floor.position.set(((GW - 1) * TS) / 2, 0, ((GH - 1) * TS) / 2);
  const ceil = new THREE.Mesh(new THREE.PlaneGeometry(w, h), MAT.ceil);
  ceil.rotation.x = Math.PI / 2;
  ceil.position.set(floor.position.x, WH, floor.position.z);
  levelGroup.add(floor, ceil);
}

function addSconce(x, y, z, kind = 'wall') {
  const g = new THREE.Group();
  g.position.set(x, y, z);
  const f1 = new THREE.Sprite(SPR.flame);
  f1.scale.set(0.16, 0.28, 1);
  f1.position.y = 0.12;
  const f2 = new THREE.Sprite(SPR.core);
  f2.scale.set(0.07, 0.14, 1);
  f2.position.y = 0.08;
  const glow = new THREE.Sprite(SPR.glow);
  glow.scale.setScalar(kind === 'room' ? 0.4 : 0.9);
  glow.position.y = 0.1;
  g.add(glow, f1, f2);
  levelGroup.add(g);
  const s = { pos: new THREE.Vector3(x, y + 0.2, z), group: g, f1, f2, phase: Math.random() * 100, kind };
  dyn.sconces.push(s);
  return s;
}

function buildDecor(rng) {
  const { GW, GH } = L;
  const bonePlanes = [];
  const skulls = [];
  const skullColors = [];
  const ledges = [];
  const rocks = [];
  const brackets = [];
  const special = new Set([L.exit, ...L.relics].map((t) => `${t.i},${t.j}`));

  const addSkull = (x, y, z, ry, scale, tilt = 0) => {
    skulls.push(compose(x, y, z, ry + (rng() - 0.5) * 0.5, scale, tilt + (rng() - 0.5) * 0.2, (rng() - 0.5) * 0.25).clone());
    const shade = 0.75 + rng() * 0.3;
    skullColors.push(new THREE.Color(shade, shade * (0.95 + rng() * 0.05), shade * (0.85 + rng() * 0.1)));
  };

  for (let j = 0; j < GH; j++) {
    for (let i = 0; i < GW; i++) {
      if (isWall(i, j)) continue;
      const cx = i * TS;
      const cz = j * TS;
      for (const [dx, dz] of DIRS) {
        if (!isWall(i + dx, j + dz)) continue;
        const fx = cx + dx * (TS / 2);
        const fz = cz + dz * (TS / 2);
        const ry = Math.atan2(-dx, -dz); // faces into the corridor
        const tx = -dz;
        const tz = dx;
        const r = rng();
        if (r < 0.4 && !special.has(`${i},${j}`)) {
          // ossuary wall: stacked femurs, a ledge, rows of skulls
          bonePlanes.push(compose(fx - dx * 0.012, 0.75, fz - dz * 0.012, ry).clone());
          ledges.push(compose(fx - dx * 0.15, 1.535, fz - dz * 0.15, ry).clone());
          for (let s = -1.02; s <= 1.03; s += 0.255) {
            if (rng() < 0.12) continue;
            addSkull(fx + tx * s - dx * 0.13, 1.57, fz + tz * s - dz * 0.13, ry, 0.9 + rng() * 0.2);
          }
          for (let s = -0.9; s <= 0.91; s += 0.3) {
            if (rng() < 0.3) continue;
            addSkull(fx + tx * s - dx * 0.05, 0.7, fz + tz * s - dz * 0.05, ry, 0.85 + rng() * 0.15);
          }
        } else if (r < 0.52) {
          const sx = fx - dx * 0.18;
          const sz = fz - dz * 0.18;
          if (dyn.sconces.every((s) => Math.hypot(s.pos.x - sx, s.pos.z - sz) > 7)) {
            brackets.push(compose(sx, 2.0, sz, ry).clone());
            addSconce(sx, 2.02, sz);
          }
        }
      }
      if (rng() < 0.2) {
        const n = 1 + Math.floor(rng() * 3);
        for (let k = 0; k < n; k++) {
          rocks.push(compose(cx + (rng() - 0.5) * TS * 0.8, 0.04, cz + (rng() - 0.5) * TS * 0.8, rng() * 6, 0.4 + rng() * 0.9, rng(), rng()).clone());
        }
      }
    }
  }

  // skull piles in spare dead ends
  for (const t of L.deadEnds) {
    if (rng() < 0.4) continue;
    const n = 4 + Math.floor(rng() * 6);
    const [dx, dz] = DIRS.find(([dx, dz]) => !isWall(t.i + dx, t.j + dz)) || [0, 0];
    const bx = t.i * TS - dx * 0.7;
    const bz = t.j * TS - dz * 0.7;
    for (let k = 0; k < n; k++) {
      const layer = k < 5 ? 0 : 1;
      addSkull(bx + (rng() - 0.5) * 0.9, layer * 0.17, bz + (rng() - 0.5) * 0.9, rng() * Math.PI * 2, 0.9 + rng() * 0.2, (rng() - 0.5) * 0.8);
    }
  }

  instanced(GEO.bonePlane, MAT.bone, bonePlanes);
  instanced(GEO.ledge, MAT.stone, ledges);
  instanced(GEO.skull, MAT.skull, skulls, skullColors);
  instanced(GEO.rock, MAT.stone, rocks);
  instanced(GEO.bracket, MAT.iron, brackets);
}

function buildRooms(rng) {
  const candles = [];
  for (const room of L.rooms) {
    const x = room.ci * TS;
    const z = room.cj * TS;
    const turned = rng() < 0.5;
    const ry = turned ? Math.PI / 2 : 0;
    const base = new THREE.Mesh(GEO.sarcBase, MAT.stone);
    base.position.set(x, 0.4, z);
    base.rotation.y = ry;
    const lid = new THREE.Mesh(GEO.sarcLid, MAT.darkStone);
    lid.position.set(x, 0.87, z);
    lid.rotation.y = ry + (rng() - 0.5) * 0.15;
    levelGroup.add(base, lid);
    // a skull resting on the lid
    const sk = new THREE.Mesh(GEO.skull, MAT.skull);
    sk.position.set(x, 0.94, z);
    sk.rotation.y = rng() * Math.PI * 2;
    levelGroup.add(sk);
    const hx = turned ? 1.15 : 0.6;
    const hz = turned ? 0.6 : 1.15;
    dyn.obstacles.push({ minX: x - hx, maxX: x + hx, minZ: z - hz, maxZ: z + hz });

    // candle clusters at the four corners
    for (const [sx, sz] of [
      [-1, -1],
      [1, -1],
      [-1, 1],
      [1, 1],
    ]) {
      const ox = x + sx * (turned ? 1.6 : 1.0);
      const oz = z + sz * (turned ? 1.0 : 1.6);
      for (let k = 0; k < 3; k++) {
        const hgt = 0.12 + rng() * 0.25;
        const px = ox + (rng() - 0.5) * 0.18;
        const pz = oz + (rng() - 0.5) * 0.18;
        candles.push(new THREE.Matrix4().compose(new THREE.Vector3(px, hgt / 2, pz), new THREE.Quaternion(), new THREE.Vector3(1, hgt, 1)));
        if (k === 0) {
          const s = addSconce(px, hgt - 0.05, pz, 'room');
          s.group.scale.setScalar(0.45);
        }
      }
    }
    const light = addSconce(x, 1.4, z, 'room');
    light.group.visible = false;
  }
  instanced(GEO.candle, MAT.wax, candles);
}

function buildItems() {
  for (const t of L.relics.slice(0, game.relicsNeeded)) {
    const g = new THREE.Group();
    g.position.set(t.i * TS, 0, t.j * TS);
    const ped = new THREE.Mesh(GEO.pedestal, MAT.stone);
    ped.position.y = 0.5;
    const chalice = new THREE.Mesh(GEO.chalice, MAT.gold);
    chalice.position.y = 1.08;
    chalice.scale.setScalar(1.5);
    const glow = new THREE.Sprite(SPR.gold);
    glow.scale.setScalar(1.4);
    glow.position.y = 1.25;
    g.add(ped, chalice, glow);
    levelGroup.add(g);
    dyn.obstacles.push({ minX: g.position.x - 0.24, maxX: g.position.x + 0.24, minZ: g.position.z - 0.24, maxZ: g.position.z + 0.24 });
    dyn.relics.push({ group: g, chalice, glow, taken: false, phase: Math.random() * 6 });
  }
  for (const t of L.flasks) {
    const g = new THREE.Group();
    g.position.set(t.i * TS + (Math.random() - 0.5) * 0.8, 0, t.j * TS + (Math.random() - 0.5) * 0.8);
    const jug = new THREE.Mesh(GEO.jug, MAT.clay);
    const glow = new THREE.Sprite(SPR.oil);
    glow.scale.setScalar(0.6);
    glow.position.y = 0.15;
    g.add(jug, glow);
    levelGroup.add(g);
    dyn.flasks.push({ group: g, taken: false });
  }
}

function buildExit() {
  const x = L.exit.i * TS;
  const z = L.exit.j * TS;
  const sealMat = new THREE.MeshBasicMaterial({ map: tex.seal, color: 0xff3020, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false });
  const seal = new THREE.Mesh(GEO.seal, sealMat);
  seal.userData.ownMaterial = true;
  seal.position.set(x, 0.02, z);
  const beamMat = new THREE.MeshBasicMaterial({ map: tex.beam, color: 0x802018, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide, opacity: 0.6 });
  const beam = new THREE.Mesh(GEO.beam, beamMat);
  beam.userData.ownMaterial = true;
  beam.position.set(x, WH / 2, z);
  levelGroup.add(seal, beam);
  const light = addSconce(x, 2.6, z, 'room');
  light.group.visible = false;
  dyn.exit = { seal, beam, sealMat, beamMat, x, z, open: false, light };
}

// ---------------------------------------------------------------- wraiths
function makeWraithMesh() {
  const g = new THREE.Group();
  const mat = new THREE.MeshBasicMaterial({ color: 0x7fb4d0, transparent: true, opacity: 0.32, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide });
  const bodyGeo = new THREE.ConeGeometry(0.48, 1.6, 14, 6, true);
  const body = new THREE.Mesh(bodyGeo, mat);
  body.position.y = 0.85;
  body.userData.ownMaterial = true;
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.2, 12, 8), mat);
  head.position.set(0, 1.6, 0.02);
  head.scale.set(1, 1.15, 1);
  const hood = new THREE.Mesh(new THREE.SphereGeometry(0.26, 12, 8, 0, Math.PI * 2, 0, Math.PI * 0.6), mat);
  hood.position.set(0, 1.62, -0.03);
  const eyeMat = new THREE.MeshBasicMaterial({ color: 0x9ff8ff, fog: false });
  const eyeGeo = new THREE.SphereGeometry(0.028, 8, 6);
  const eyeL = new THREE.Mesh(eyeGeo, eyeMat);
  eyeL.position.set(-0.07, 1.62, 0.18);
  const eyeR = eyeL.clone();
  eyeR.position.x = 0.07;
  eyeL.userData.ownMaterial = true;
  const armGeo = new THREE.ConeGeometry(0.08, 0.7, 6, 1, true);
  const armL = new THREE.Mesh(armGeo, mat);
  armL.position.set(-0.32, 1.1, 0.15);
  armL.rotation.set(-1.1, 0, 0.3);
  const armR = armL.clone();
  armR.position.x = 0.32;
  armR.rotation.z = -0.3;
  g.add(body, head, hood, eyeL, eyeR, armL, armR);
  const base = Float32Array.from(bodyGeo.attributes.position.array);
  return { group: g, mat, eyeMat, bodyGeo, base, armL, armR };
}

function randomFarTile(rng, minDist, from) {
  const dist = from ? bfs(L.grid, L.GW, L.GH, from.i, from.j) : L.dist;
  const candidates = [];
  for (let k = 0; k < dist.length; k++) if (dist[k] >= minDist) candidates.push(k);
  if (!candidates.length) for (let k = 0; k < dist.length; k++) if (dist[k] >= 2) candidates.push(k);
  const k = candidates[Math.floor(rng() * candidates.length)];
  return { i: k % L.GW, j: Math.floor(k / L.GW) };
}

function spawnWraiths(rng, count) {
  for (let n = 0; n < count; n++) {
    const t = randomFarTile(rng, 12);
    const m = makeWraithMesh();
    m.group.position.set(t.i * TS, 0, t.j * TS);
    levelGroup.add(m.group);
    const voice = audio.createWraithVoice();
    voice.audio.position.y = 1.4;
    m.group.add(voice.audio);
    dyn.wraiths.push({
      ...m,
      voice,
      ti: t.i,
      tj: t.j,
      pi: t.i,
      pj: t.j,
      state: 'wander',
      chasing: false,
      fade: 1,
      timer: 0,
      heading: rng() * Math.PI * 2,
      phase: rng() * 10,
    });
  }
}

function banishWraith(w) {
  w.state = 'banished';
  w.timer = 9 + Math.random() * 5;
  w.chasing = false;
}

function updateWraiths(dt, t, head) {
  const lv = game.level;
  const chaseRange = (game.torchOut ? 11 : 6) + Math.min(lv, 4);
  const chaseSpeed = 1.55 + 0.12 * Math.min(lv, 6);
  const wanderSpeed = 0.8;
  let damage = 0;
  let anyChasing = false;

  for (const w of dyn.wraiths) {
    if (w.state === 'banished') {
      w.fade = Math.max(0, w.fade - dt * 2.5);
      w.timer -= dt;
      if (w.timer <= 0) {
        const tile = randomFarTile(Math.random, 10, playerTile);
        w.group.position.set(tile.i * TS, 0, tile.j * TS);
        w.ti = w.pi = tile.i;
        w.tj = w.pj = tile.j;
        w.state = 'wander';
      }
    } else {
      w.fade = Math.min(1, w.fade + dt * 0.7);
      const pos = w.group.position;
      const cur = tileOf(pos.x, pos.z);
      const fd = flow[cur.j * L.GW + cur.i];
      const chasing = fd >= 0 && fd <= chaseRange;
      if (chasing && !w.chasing && game.chaseMsgCd <= 0) {
        showMessage('Something stirs in the dark…', 'Flare your torch to drive it back', 3, '#9fd8ee');
        game.chaseMsgCd = 25;
      }
      w.chasing = chasing;
      anyChasing ||= chasing;
      const speed = (chasing ? chaseSpeed : wanderSpeed) * dt;
      const dxp = head.x - pos.x;
      const dzp = head.z - pos.z;
      const dp = Math.hypot(dxp, dzp);
      let mx = 0;
      let mz = 0;

      if (chasing && fd <= 1) {
        // same or neighbouring tile: drift straight at the player
        if (dp > 0.45) {
          mx = (dxp / dp) * Math.min(speed, dp - 0.45);
          mz = (dzp / dp) * Math.min(speed, dp - 0.45);
        }
        w.ti = w.pi = cur.i;
        w.tj = w.pj = cur.j;
      } else {
        const tx = w.ti * TS - pos.x;
        const tz = w.tj * TS - pos.z;
        const dt2 = Math.hypot(tx, tz);
        if (dt2 < 0.05) {
          // arrived: choose next tile
          const options = DIRS.map(([dx, dz]) => ({ i: w.ti + dx, j: w.tj + dz })).filter((o) => !isWall(o.i, o.j));
          let next;
          if (chasing) {
            next = options.reduce((best, o) => {
              const d = flow[o.j * L.GW + o.i];
              return d >= 0 && (!best || d < flow[best.j * L.GW + best.i]) ? o : best;
            }, null);
          } else {
            const fwd = options.filter((o) => o.i !== w.pi || o.j !== w.pj);
            const pool = fwd.length ? fwd : options;
            next = pool[Math.floor(Math.random() * pool.length)];
          }
          if (next) {
            w.pi = w.ti;
            w.pj = w.tj;
            w.ti = next.i;
            w.tj = next.j;
          }
        } else {
          mx = (tx / dt2) * Math.min(speed, dt2);
          mz = (tz / dt2) * Math.min(speed, dt2);
        }
      }
      pos.x += mx;
      pos.z += mz;
      const want = chasing && dp < 6 ? Math.atan2(dxp, dzp) : mx || mz ? Math.atan2(mx, mz) : w.heading;
      let diff = want - w.heading;
      diff = Math.atan2(Math.sin(diff), Math.cos(diff));
      w.heading += diff * Math.min(1, dt * 4);
      if (dp < 1.05 && w.fade > 0.6) damage += 30 * dt;
    }

    // visuals
    w.phase += dt;
    const g = w.group;
    g.visible = w.fade > 0.01;
    g.rotation.y = w.heading;
    g.position.y = 0.15 + Math.sin(w.phase * 1.7) * 0.08;
    w.mat.opacity = (w.chasing ? 0.42 : 0.3) * w.fade * (0.85 + Math.sin(w.phase * 9) * 0.08);
    w.eyeMat.color.setHex(w.chasing ? 0xff4a30 : 0x9ff8ff);
    w.armL.rotation.x = -1.1 + Math.sin(w.phase * 2.1) * (w.chasing ? 0.4 : 0.15);
    w.armR.rotation.x = -1.1 + Math.sin(w.phase * 2.1 + 1.5) * (w.chasing ? 0.4 : 0.15);
    const P = w.bodyGeo.attributes.position.array;
    for (let k = 0; k < P.length; k += 3) {
      const by = w.base[k + 1];
      const lowness = Math.max(0, -by / 0.8);
      const ang = Math.atan2(w.base[k + 2], w.base[k]);
      const wob = Math.sin(w.phase * 3 + ang * 4 + by * 3) * 0.09 * lowness;
      P[k] = w.base[k] * (1 + wob * 2);
      P[k + 2] = w.base[k + 2] * (1 + wob * 2) - lowness * 0.12 * (w.chasing ? 1 : 0.4);
    }
    w.bodyGeo.attributes.position.needsUpdate = true;
    w.voice.set(g.visible ? (w.chasing ? 0.9 : 0.35) * w.fade : 0, w.chasing);
  }
  return { damage, anyChasing };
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
    // centre inside the box: push out along the shallowest axis
    const pens = [p.x - minX + r, maxX - p.x + r, p.z - minZ + r, maxZ - p.z + r];
    const k = pens.indexOf(Math.min(...pens));
    if (k === 0) p.x -= pens[0];
    else if (k === 1) p.x += pens[1];
    else if (k === 2) p.z -= pens[2];
    else p.z += pens[3];
  }
}

function collide(p) {
  for (let iter = 0; iter < 2; iter++) {
    const t = tileOf(p.x, p.z);
    for (let dj = -1; dj <= 1; dj++)
      for (let di = -1; di <= 1; di++) {
        const i = t.i + di;
        const j = t.j + dj;
        if (!isWall(i, j)) continue;
        resolveBox(p, i * TS - TS / 2, i * TS + TS / 2, j * TS - TS / 2, j * TS + TS / 2, PLAYER_R);
      }
    for (const o of dyn.obstacles) resolveBox(p, o.minX, o.maxX, o.minZ, o.maxZ, PLAYER_R);
  }
}

// ---------------------------------------------------------------- input
const keys = new Set();
const look = { yaw: 0, pitch: 0 };
let flareQueued = false;
const prev = { flare: false, confirm: false, snapReady: true };

window.addEventListener('keydown', (e) => {
  keys.add(e.code);
  if (e.code === 'KeyF' || e.code === 'Space') flareQueued = true;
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
  if (locked()) flareQueued = true;
});
function lockPointer() {
  if (renderer.xr.isPresenting) return;
  const r = renderer.domElement.requestPointerLock?.();
  if (r && r.catch) r.catch(() => {});
}

function readInput() {
  const inp = { mx: 0, my: 0, sprint: false, flare: false, confirm: false, snap: 0 };
  if (renderer.xr.isPresenting) {
    const session = renderer.xr.getSession();
    let flareBtn = false;
    let confirmBtn = false;
    let turnX = 0;
    for (const src of session.inputSources) {
      const gp = src.gamepad;
      if (!gp) continue;
      const ax = gp.axes.length >= 4 ? [gp.axes[2], gp.axes[3]] : [gp.axes[0] || 0, gp.axes[1] || 0];
      const trig = !!gp.buttons[0]?.pressed;
      if (src.handedness === 'left') {
        inp.mx = ax[0];
        inp.my = ax[1];
        inp.sprint = !!(gp.buttons[1]?.pressed || gp.buttons[3]?.pressed);
        confirmBtn ||= trig || !!gp.buttons[4]?.pressed;
      } else {
        turnX = ax[0];
        flareBtn ||= trig || !!gp.buttons[4]?.pressed;
        confirmBtn ||= flareBtn;
      }
    }
    if (Math.abs(turnX) > 0.7 && prev.snapReady) {
      inp.snap = -Math.sign(turnX);
      prev.snapReady = false;
    } else if (Math.abs(turnX) < 0.3) prev.snapReady = true;
    inp.flare = flareBtn && !prev.flare;
    inp.confirm = confirmBtn && !prev.confirm;
    prev.flare = flareBtn;
    prev.confirm = confirmBtn;
  } else {
    const k = (...c) => c.some((x) => keys.has(x));
    inp.mx = (k('KeyD', 'ArrowRight') ? 1 : 0) - (k('KeyA', 'ArrowLeft') ? 1 : 0);
    inp.my = (k('KeyS', 'ArrowDown') ? 1 : 0) - (k('KeyW', 'ArrowUp') ? 1 : 0);
    inp.sprint = k('ShiftLeft', 'ShiftRight');
    inp.flare = flareQueued;
  }
  flareQueued = false;
  return inp;
}

// ---------------------------------------------------------------- gameplay
const _head = new THREE.Vector3();
const _fwd = new THREE.Vector3();
const _tmp = new THREE.Vector3();

function setTorchLit(lit) {
  torch.f1.visible = torch.f2.visible = lit;
  torch.glow.material = lit ? SPR.glow : SPR.oil;
}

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
  const speed = (inp.sprint ? SPRINT : WALK) * dt;
  const target = {
    x: _head.x + (_fwd.x * -my + -_fwd.z * mx) * speed,
    z: _head.z + (_fwd.z * -my + _fwd.x * mx) * speed,
  };
  collide(target);
  const ddx = target.x - _head.x;
  const ddz = target.z - _head.z;
  rig.position.x += ddx;
  rig.position.z += ddz;
  const moved = Math.hypot(ddx, ddz);
  if (len > 0.15 && moved > 0.001) {
    game.stepAccum += moved;
    game.bob += moved * 5.5;
    if (game.stepAccum > (inp.sprint ? 0.95 : 0.75)) {
      game.stepAccum = 0;
      audio.footstep(inp.sprint);
    }
  }
  if (!xr) camera.position.y = EYE + Math.sin(game.bob) * 0.035;
  _head.x = target.x;
  _head.z = target.z;
  return _head;
}

function updateGame(dt, t, inp) {
  game.time += dt;
  game.chaseMsgCd -= dt;
  game.exitMsgCd -= dt;
  game.flareCd -= dt;
  const head = updatePlayer(dt, inp);

  // flow field towards the player for wraith pathing
  const pt = tileOf(head.x, head.z);
  flowTimer -= dt;
  if (pt.i !== playerTile.i || pt.j !== playerTile.j || flowTimer <= 0) {
    playerTile.i = pt.i;
    playerTile.j = pt.j;
    if (!isWall(pt.i, pt.j)) bfs(L.grid, L.GW, L.GH, pt.i, pt.j, flow);
    flowTimer = 0.5;
  }

  // torch fuel
  if (!game.torchOut) {
    game.fuel = Math.max(0, game.fuel - FUEL_DRAIN * dt);
    if (game.fuel < 25 && !game.lowFuelWarned) {
      game.lowFuelWarned = true;
      showMessage('Your torch is sputtering', 'Find oil jugs to keep it burning');
    }
    if (game.fuel <= 0) {
      game.torchOut = true;
      setTorchLit(false);
      audio.extinguish();
      showMessage('Your torch has gone out!', 'The dead grow bolder in the dark', 3.5, '#e08a6a');
    }
  }

  // flare
  if (inp.flare) {
    if (game.torchOut || game.fuel < FLARE_COST) {
      audio.fizzle();
      showMessage('Not enough oil to flare', '', 1.6, '#e0a070');
    } else if (game.flareCd <= 0) {
      game.fuel -= FLARE_COST;
      game.flareCd = FLARE_COOLDOWN;
      game.flareT = 1;
      audio.flare();
      torch.flame.getWorldPosition(_tmp);
      embers.emit(_tmp, 40, 2.5);
      let banished = 0;
      for (const w of dyn.wraiths) {
        if (w.state === 'banished') continue;
        if (Math.hypot(w.group.position.x - head.x, w.group.position.z - head.z) < FLARE_RADIUS) {
          banishWraith(w);
          banished++;
        }
      }
      if (banished) showMessage(banished > 1 ? `${banished} wraiths banished` : 'Wraith banished', '', 1.8, '#ffe0a0');
    }
  }

  // pickups
  for (const r of dyn.relics) {
    if (r.taken) continue;
    if (Math.hypot(r.group.position.x - head.x, r.group.position.z - head.z) < 1.0) {
      r.taken = true;
      r.chalice.visible = r.glow.visible = false;
      game.relics++;
      audio.pickup();
      r.chalice.getWorldPosition(_tmp);
      embers.emit(_tmp, 25, 1);
      if (game.relics >= game.relicsNeeded) {
        dyn.exit.open = true;
        audio.unlock();
        showMessage('All relics recovered!', 'The seal is broken. Follow the light to escape.', 4.5, '#ffe7a8');
      } else showMessage(`Relic recovered`, `${game.relics} of ${game.relicsNeeded}`, 2.5);
    }
  }
  for (const f of dyn.flasks) {
    if (f.taken) continue;
    if (Math.hypot(f.group.position.x - head.x, f.group.position.z - head.z) < 0.9) {
      f.taken = true;
      f.group.visible = false;
      game.fuel = Math.min(100, game.fuel + 45);
      if (game.fuel >= 25) game.lowFuelWarned = false;
      if (game.torchOut) {
        game.torchOut = false;
        setTorchLit(true);
        showMessage('Torch rekindled', '+ oil', 2);
      } else showMessage('+ Oil', '', 1.4, '#ffb060');
      audio.oil();
    }
  }

  // exit
  const ex = dyn.exit;
  if (Math.hypot(ex.x - head.x, ex.z - head.z) < 1.1) {
    if (ex.open) {
      endGame(true);
      return;
    } else if (game.exitMsgCd <= 0) {
      game.exitMsgCd = 4;
      showMessage('The seal will not yield', `Relics: ${game.relics} of ${game.relicsNeeded}`, 3, '#ff8a70');
    }
  }

  const { damage } = updateWraiths(dt, t, head);
  if (damage > 0) {
    game.health -= damage;
    game.hurtFlash = Math.min(1, game.hurtFlash + dt * 4);
    if (game.time - game.lastHurtSound > 0.6) {
      audio.hurt();
      game.lastHurtSound = game.time;
    }
  } else {
    game.health = Math.min(100, game.health + 2.5 * dt);
  }
  game.hurtFlash = Math.max(0, game.hurtFlash - dt * 1.5);
  if (game.health < 35) {
    game.heartbeatT -= dt;
    if (game.heartbeatT <= 0) {
      audio.heartbeat();
      game.heartbeatT = 0.6 + game.health / 50;
    }
  }
  if (game.health <= 0) {
    game.health = 0;
    endGame(false);
  }
  updateHud();
}

// ---------------------------------------------------------------- per-frame visuals (also run in menus)
let poolTimer = 0;
function animateWorld(dt, t) {
  camera.getWorldPosition(_head);

  // torch flicker
  const flick = 0.82 + Math.sin(t * 11.3) * 0.06 + Math.sin(t * 23.7) * 0.05 + Math.sin(t * 5.1) * 0.07;
  const fuelF = game.torchOut ? 0 : 0.35 + 0.65 * Math.min(1, game.fuel / 60);
  game.flareT = Math.max(0, game.flareT - dt * 1.6);
  torch.light.intensity = game.torchOut ? 1.2 + Math.sin(t * 3) * 0.4 : 30 * fuelF * flick + 140 * game.flareT * game.flareT;
  torch.light.color.setHex(game.torchOut ? 0xff3010 : 0xff9a3c);
  torch.light.distance = game.torchOut ? 3 : 22;
  const fs = (0.55 + 0.45 * fuelF) * (1 + game.flareT * 2);
  torch.f1.scale.set(0.15 * fs * (0.9 + Math.sin(t * 17) * 0.1), 0.26 * fs * flick, 1);
  torch.f2.scale.set(0.07 * fs, 0.14 * fs * flick, 1);
  torch.glow.scale.setScalar(game.torchOut ? 0.15 : 0.8 * fs);
  if (!game.torchOut && Math.random() < dt * 6) {
    torch.flame.getWorldPosition(_tmp);
    embers.emit(_tmp, 1, 0.2);
  }

  // sconce flames + pooled lights
  for (const s of dyn.sconces) {
    if (!s.group.visible) continue;
    const f = 0.85 + Math.sin(t * 9 + s.phase) * 0.1 + Math.sin(t * 21 + s.phase * 2) * 0.06;
    s.f1.scale.set(0.16 * (0.9 + Math.sin(t * 15 + s.phase) * 0.1), 0.28 * f, 1);
    s.f2.scale.y = 0.14 * f;
  }
  poolTimer -= dt;
  if (poolTimer <= 0) {
    poolTimer = 0.2;
    const sorted = dyn.sconces
      .map((s) => ({ s, d: (s.pos.x - _head.x) ** 2 + (s.pos.z - _head.z) ** 2 }))
      .filter((o) => o.s.kind === 'wall' || !o.s.group.visible)
      .sort((a, b) => a.d - b.d);
    poolLights.forEach((l, k) => {
      const o = sorted[k];
      l.userData.s = o && o.d < 16 * 16 ? o.s : null;
      if (l.userData.s) l.position.copy(l.userData.s.pos);
    });
  }
  for (const l of poolLights) {
    const s = l.userData.s;
    if (!s) {
      l.intensity = 0;
      continue;
    }
    const isExit = dyn.exit && s === dyn.exit.light;
    const f = 0.85 + Math.sin(t * 9 + s.phase) * 0.1 + Math.sin(t * 21 + s.phase * 2) * 0.05;
    if (isExit) {
      l.color.setHex(dyn.exit.open ? 0xffe2a0 : 0xff2a10);
      l.intensity = dyn.exit.open ? 22 : 9;
    } else {
      l.color.setHex(0xff8a30);
      l.intensity = (s.kind === 'room' ? 10 : 9) * f;
    }
  }

  for (const r of dyn.relics) {
    if (r.taken) continue;
    r.phase += dt;
    r.chalice.rotation.y += dt * 0.8;
    r.chalice.position.y = 1.08 + Math.sin(r.phase * 1.5) * 0.03;
    r.glow.material.opacity = 0.5 + Math.sin(r.phase * 2.3) * 0.15;
  }
  if (dyn.exit) {
    const e = dyn.exit;
    e.seal.rotation.y += dt * (e.open ? 0.6 : 0.15);
    e.sealMat.color.setHex(e.open ? 0xffd27a : 0xff3020);
    e.beamMat.color.setHex(e.open ? 0xffe8b0 : 0x802018);
    e.beamMat.opacity = (e.open ? 0.85 : 0.45) + Math.sin(t * 1.7) * 0.1;
  }
  if (game.state !== 'playing') {
    // keep wraith cloaks moving in menus
    for (const w of dyn.wraiths) {
      w.phase += dt;
      w.group.position.y = 0.15 + Math.sin(w.phase * 1.7) * 0.08;
    }
  }

  // dust follows the player, wrapping in a box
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

  // screen tints
  const lowPulse = game.state === 'playing' && game.health < 35 ? (0.5 + Math.sin(t * 6) * 0.5) * (1 - game.health / 35) * 0.25 : 0;
  hurtSphere.material.opacity = Math.min(0.7, game.hurtFlash * 0.5 + lowPulse);
  hurtSphere.visible = hurtSphere.material.opacity > 0.01;
  const fadeTarget = game.state === 'dead' ? 0.85 : 0;
  fadeLevel += (fadeTarget - fadeLevel) * Math.min(1, dt * (fadeTarget > fadeLevel ? 0.8 : 1.5));
  fadeSphere.material.opacity = fadeLevel;
  fadeSphere.visible = fadeLevel > 0.01;

  // message fade
  if (msgPanel.mesh.visible && !msg.sticky) {
    msg.timer -= dt;
    msgPanel.material.opacity = Math.min(1, Math.max(0, msg.timer / 0.6));
    if (msg.timer <= 0) msgPanel.mesh.visible = false;
  }
  if (renderer.xr.isPresenting && wristHud.mesh.parent) drawWristHud();
}

// ---------------------------------------------------------------- HUD + flow
let hudKey = '';
function updateHud(force) {
  const key = `${Math.ceil(game.health)}|${Math.ceil(game.fuel)}|${game.relics}|${game.relicsNeeded}|${game.level}`;
  if (!force && key === hudKey) return;
  hudKey = key;
  ui.health.style.width = `${Math.max(0, game.health)}%`;
  ui.fuel.style.width = `${Math.max(0, game.fuel)}%`;
  ui.relics.textContent = `${game.relics} / ${game.relicsNeeded}`;
  ui.level.textContent = game.level;
}

function show(el, on) {
  el.classList.toggle('hidden', !on);
}

function startGame() {
  audio.start();
  game.level = 1;
  buildLevel();
  game.state = 'playing';
  show(ui.menu, false);
  show(ui.end, false);
  show(ui.hud, !renderer.xr.isPresenting);
  showMessage('Recover the relics', `Find ${game.relicsNeeded} golden chalices, then reach the seal`, 4.5);
  lockPointer();
  show(ui.pause, !renderer.xr.isPresenting && !locked());
}

function continueGame() {
  if (game.state === 'won') game.level++;
  buildLevel();
  game.state = 'playing';
  show(ui.end, false);
  show(ui.hud, !renderer.xr.isPresenting);
  showMessage(`Depth ${game.level}`, `Find ${game.relicsNeeded} relics. ${dyn.wraiths.length} wraiths roam these halls.`, 4);
  lockPointer();
}

function formatTime(s) {
  const m = Math.floor(s / 60);
  return `${m}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
}

function endGame(won) {
  game.state = won ? 'won' : 'dead';
  dyn.wraiths.forEach((w) => w.voice.set(0, false));
  const xr = renderer.xr.isPresenting;
  const action = xr ? 'Pull the trigger to continue' : 'Click to continue';
  if (won) {
    audio.win();
    if (xr) showMessage('You escaped!', `Depth ${game.level} cleared in ${formatTime(game.time)} · ${action}`, Infinity, '#ffe7a8');
    ui.endTitle.textContent = 'You escaped!';
    ui.endText.textContent = `Depth ${game.level} cleared in ${formatTime(game.time)}. Deeper halls await, with more wraiths.`;
    ui.endBtn.textContent = 'Descend deeper';
    if (!xr) msgPanel.mesh.visible = false;
  } else {
    audio.death();
    if (xr) showMessage('The darkness claims you', `${action} to try again`, Infinity, '#e08a6a');
    else msgPanel.mesh.visible = false;
    ui.endTitle.textContent = 'The darkness claims you';
    ui.endText.textContent = `You found ${game.relics} of ${game.relicsNeeded} relics at depth ${game.level}.`;
    ui.endBtn.textContent = 'Try again';
  }
  if (!xr) {
    document.exitPointerLock?.();
    show(ui.end, true);
    show(ui.hud, false);
  }
}

ui.start.addEventListener('click', startGame);
ui.endBtn.addEventListener('click', continueGame);
ui.pause.addEventListener('click', lockPointer);
renderer.domElement.addEventListener('click', () => {
  if (game.state === 'playing' && !locked()) lockPointer();
});
document.addEventListener('pointerlockchange', () => {
  show(ui.pause, game.state === 'playing' && !locked() && !renderer.xr.isPresenting);
});

// VR session handling
ui.vrSlot.appendChild(VRButton.createButton(renderer));
renderer.xr.addEventListener('sessionstart', () => {
  audio.start();
  show(ui.pause, false);
  show(ui.hud, false);
  show(ui.end, false);
  camera.rotation.set(0, 0, 0);
  if (game.state === 'menu') startGame();
});
renderer.xr.addEventListener('sessionend', () => {
  camera.position.set(0, EYE, 0);
  camera.rotation.set(0, 0, 0);
  look.pitch = 0;
  attachTorch(camera);
  if (wristHud.mesh.parent) wristHud.mesh.parent.remove(wristHud.mesh);
  if (game.state === 'playing') {
    show(ui.hud, true);
    show(ui.pause, true);
  } else if (game.state === 'won' || game.state === 'dead') show(ui.end, true);
});

const leftHand = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.04, 0.11), MAT.glove);
for (let i = 0; i < 2; i++) {
  const grip = renderer.xr.getControllerGrip(i);
  rig.add(grip);
  grip.addEventListener('connected', (e) => {
    grip.userData.hand = e.data.handedness;
    if (e.data.handedness === 'right') attachTorch(grip);
    else if (e.data.handedness === 'left') {
      grip.add(wristHud.mesh);
      grip.add(leftHand);
      wristKey = '';
    }
  });
  grip.addEventListener('disconnected', () => {
    if (torch.group.parent === grip) attachTorch(camera);
    if (wristHud.mesh.parent === grip) grip.remove(wristHud.mesh);
    if (leftHand.parent === grip) grip.remove(leftHand);
  });
}

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

// ---------------------------------------------------------------- main loop
const clock = new THREE.Clock();
function tick() {
  const dt = Math.min(clock.getDelta(), 0.05);
  const t = clock.elapsedTime;
  const inp = readInput();
  const xr = renderer.xr.isPresenting;

  if (game.state === 'playing' && (xr || locked() || window.__autoplay)) {
    updateGame(dt, t, inp);
  } else if (game.state === 'menu') {
    rig.rotation.y += dt * 0.08;
  } else if ((game.state === 'won' || game.state === 'dead') && xr && inp.confirm) {
    continueGame();
  }
  audio.update();
  animateWorld(dt, t);
  renderer.render(scene, camera);
}

buildLevel(); // a backdrop behind the title screen
fadeLevel = 0;
renderer.setAnimationLoop(tick);

// exposed for automated smoke tests
window.__game = { game, dyn, rig, camera, startGame, continueGame, get level() { return L; } };
