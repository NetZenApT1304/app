// Turns a chunk layout into decorated geometry. Decoration uses its own seeded RNG, so a
// chunk rebuilt after being streamed out looks exactly as it did before.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { S, TS, WH, SPRING, LOW_DROP, mulberry32 } from './world.js';

const DIRS = [
  [1, 0],
  [-1, 0],
  [0, 1],
  [0, -1],
];

const _e = new THREE.Euler();
const _q = new THREE.Quaternion();
const _p = new THREE.Vector3();
const _s = new THREE.Vector3();
function M(x, y, z, ry = 0, sx = 1, sy = sx, sz = sx, rx = 0, rz = 0) {
  _e.set(rx, ry, rz, 'YXZ');
  _q.setFromEuler(_e);
  _p.set(x, y, z);
  _s.set(sx, sy, sz);
  return new THREE.Matrix4().compose(_p, _q, _s);
}

// Collects instances per (geometry, material) and merges decals per material.
class Batch {
  constructor() {
    this.inst = new Map();
    this.merged = new Map();
  }
  add(geo, mat, m, color) {
    const k = geo.uuid + mat.uuid;
    let e = this.inst.get(k);
    if (!e) this.inst.set(k, (e = { geo, mat, ms: [], cs: [] }));
    e.ms.push(m);
    if (color) e.cs.push(color);
  }
  decal(geo, mat, m) {
    let list = this.merged.get(mat);
    if (!list) this.merged.set(mat, (list = []));
    list.push(geo.clone().applyMatrix4(m));
  }
  build(group) {
    for (const e of this.inst.values()) {
      const mesh = new THREE.InstancedMesh(e.geo, e.mat, e.ms.length);
      e.ms.forEach((m, i) => mesh.setMatrixAt(i, m));
      if (e.cs.length === e.ms.length) e.cs.forEach((c, i) => mesh.setColorAt(i, c));
      mesh.computeBoundingSphere();
      mesh.castShadow = !e.mat.transparent;
      mesh.receiveShadow = true;
      group.add(mesh);
    }
    for (const [mat, list] of this.merged) {
      const g = mergeGeometries(list);
      list.forEach((x) => x.dispose());
      const mesh = new THREE.Mesh(g, mat);
      mesh.userData.ownGeometry = true;
      mesh.receiveShadow = true;
      group.add(mesh);
    }
  }
}

const FACE_TABLE = {
  ossuary: [
    ['bones', 0.6],
    ['sconce', 0.08],
    ['plaque', 0.04],
    ['niches', 0.04],
    ['grate', 0.03],
    ['door', 0.02],
    ['bricked', 0.02],
    ['skeleton', 0.012],
  ],
  quarry: [
    ['sconce', 0.045],
    ['plaque', 0.04],
    ['grate', 0.05],
    ['bones', 0.05],
    ['rubble', 0.12],
    ['niches', 0.02],
    ['door', 0.025],
    ['bricked', 0.03],
    ['skeleton', 0.02],
  ],
  roman: [
    ['niches', 0.5],
    ['sconce', 0.06],
    ['plaque', 0.04],
    ['candleNiche', 0.05],
    ['grate', 0.02],
    ['bricked', 0.03],
    ['skeleton', 0.01],
  ],
  crypt: [
    ['sconce', 0.12],
    ['bones', 0.2],
    ['plaque', 0.07],
    ['grate', 0.06],
    ['niches', 0.12],
    ['candleNiche', 0.03],
    ['door', 0.04],
    ['bricked', 0.02],
    ['skeleton', 0.01],
  ],
};
const GRAFFITI_CHANCE = { ossuary: 0.03, quarry: 0.17, roman: 0.05, crypt: 0.04 };
const FLOOR_BONES = { ossuary: 0.25, crypt: 0.15, quarry: 0.1, roman: 0.08 };
const PUDDLES = { ossuary: 0.03, crypt: 0.03, quarry: 0.08, roman: 0.05 };
const PEBBLES = { ossuary: 3, crypt: 3, quarry: 10, roman: 5 };
const ROOTS = { ossuary: 0.03, crypt: 0.02, quarry: 0.25, roman: 0.1 };
const TALL_BONES = { ossuary: 0.55, crypt: 0.3, quarry: 0, roman: 0 };
const DEAD_ENDS = {
  ossuary: ['skullPile', 'skullPile', 'shrine', 'explorer'],
  quarry: ['collapse', 'collapse', 'skullPile', 'explorer', 'explorer'],
  roman: ['shrine', 'skullPile', 'tomb', 'explorer'],
  crypt: ['tomb', 'tomb', 'skullPile', 'explorer'],
};
const STALACTITES = { ossuary: 0.04, crypt: 0.08, quarry: 0.3, roman: 0.06 };
const MIST = { ossuary: 0.3, crypt: 0.4, quarry: 0.7, roman: 0.5 };
const CURB = { ossuary: true, crypt: true, quarry: false, roman: true };

export function buildChunk(world, ch, A, marks = []) {
  const { cx, cz, style } = ch;
  const rng = mulberry32(world.hash(cx, cz, 7));
  const rand = (a, b) => a + rng() * (b - a);
  const chance = (p) => rng() < p;
  const pick = (arr) => arr[Math.floor(rng() * arr.length)];
  const { geo: G, mat: MT } = A;

  const group = new THREE.Group();
  const B = new Batch();
  const flames = [];
  const lights = [];
  const obstacles = [];
  const puddles = [];
  const ox = cx * S;
  const oz = cz * S;
  const W = (gx, gz) => world.isWall(gx, gz);
  const room = ch.rooms[0];
  const inRoom = (gx, gz) => room && gx - ox >= room.x0 && gx - ox < room.x0 + room.size && gz - oz >= room.z0 && gz - oz < room.z0 + room.size;
  const tight = room && room.mood === 'tight';
  const flooded = room && room.mood === 'flooded';
  // Height drops land at: the water surface in flooded chambers, the floor elsewhere.
  const wetY = (x, z) => world.waterAt(x, z) + 0.008;

  // ---------------------------------------------------------------- helpers
  const flame = (x, y, z, w = 0.42, h = 0.6) => flames.push(x, y, z, w, h, rng() * 100);
  const light = (x, y, z, kind) => lights.push({ pos: new THREE.Vector3(x, y, z), kind, phase: rng() * 100 });
  const block = (x, z, hx, hz) => obstacles.push({ minX: x - hx, maxX: x + hx, minZ: z - hz, maxZ: z + hz });
  const skullTint = () => {
    const s = 0.72 + rng() * 0.32;
    return new THREE.Color(s, s * (0.94 + rng() * 0.06), s * (0.82 + rng() * 0.12));
  };
  const skull = (x, y, z, ry, sc = 1, tilt = 0, roll = 0) =>
    B.add(G.skull, MT.skull, M(x, y, z, ry + rand(-0.25, 0.25), sc, sc, sc, tilt + rand(-0.1, 0.1), roll + rand(-0.12, 0.12)), skullTint());
  const bone = (x, y, z, ry, sc = 1, tilt = 0) => B.add(G.longBone, MT.boneSolid, M(x, y, z, ry, sc, sc, sc, 0, tilt));
  const rock = (x, y, z, sc, mat = MT.stone) => B.add(G.rock, mat, M(x, y, z, rand(0, 6), sc, sc * rand(0.6, 1), sc, rand(0, 3), rand(0, 3)));
  const candles = (x, z, n, baseY = 0, spread = 0.18) => {
    const water = flooded ? world.waterAt(x, z) : 0;
    if (baseY < water) {
      // keep the flames dry: stand the candles on a stone poking out of the water
      const top = water + 0.05;
      B.add(G.block, MT.stone, M(x, top / 2, z, rand(0, 3), spread * 2 + 0.16, top, spread * 2 + 0.16));
      baseY = top;
    }
    let tallest = null;
    for (let k = 0; k < n; k++) {
      const h = rand(0.08, 0.3);
      const px = x + rand(-spread, spread);
      const pz = z + rand(-spread, spread);
      B.add(G.candle, MT.wax, M(px, baseY + h / 2, pz, 0, 1, h, 1));
      if (!tallest || h > tallest[3]) tallest = [px, baseY + h, pz, h];
    }
    flame(tallest[0], tallest[1] + 0.06, tallest[2], 0.2, 0.3);
  };

  // ---------------------------------------------------------------- floor + ceiling
  const midX = (ox + (S - 1) / 2) * TS;
  const midZ = (oz + (S - 1) / 2) * TS;
  const floor = new THREE.Mesh(G.floor, MT.floor[style]);
  floor.position.set(midX, 0, midZ);
  floor.receiveShadow = true;
  group.add(floor, buildVault(world, ox, oz, MT.vault[style], A.low ? 5 : 8));
  if (chance(MIST[style] * (A.low ? 0.6 : 1))) {
    const mist = new THREE.Mesh(A.mistGeo, A.mistMat);
    mist.position.set(midX, rand(0.12, 0.3), midZ);
    mist.renderOrder = 4;
    group.add(mist);
  }

  // ---------------------------------------------------------------- walls
  for (let lz = 0; lz < S; lz++) {
    for (let lx = 0; lx < S; lx++) {
      const gx = ox + lx;
      const gz = oz + lz;
      if (!W(gx, gz)) continue;
      let exposed = false;
      for (let dz = -1; dz <= 1 && !exposed; dz++) for (let dx = -1; dx <= 1; dx++) if (!W(gx + dx, gz + dz)) exposed = true;
      if (exposed) B.add(G.wall, MT.wall[style], M(gx * TS, WH / 2, gz * TS));
    }
  }

  // ---------------------------------------------------------------- wall-face decoration
  const facesWithLights = [];
  function decorateFace(gx, gz, dx, dz) {
    const fx = gx * TS + (dx * TS) / 2;
    const fz = gz * TS + (dz * TS) / 2;
    const ry = Math.atan2(-dx, -dz);
    const tx = -dz;
    const tz = dx;
    const P = (s, inward) => [fx + tx * s - dx * inward, fz + tz * s - dz * inward];
    const at = (s, y, inward, f) => {
      const [x, z] = P(s, inward);
      return f(x, y, z);
    };

    let r = rng();
    let kind = null;
    for (const [k, p] of FACE_TABLE[style]) {
      if (r < p) {
        kind = k;
        break;
      }
      r -= p;
    }

    if (kind === 'bones') {
      at(0, 0.75, 0.012, (x, y, z) => B.add(G.bonePlane, MT.bone, M(x, y, z, ry)));
      at(0, 1.535, 0.15, (x, y, z) => B.add(G.ledge, MT.stone, M(x, y, z, ry)));
      for (let s = -0.9; s <= 0.91; s += 0.225) if (!chance(0.1)) at(s, 1.57, 0.13, (x, y, z) => skull(x, y, z, ry, rand(0.9, 1.08)));
      const pattern = pick(['row', 'row', 'cross', 'band', 'arc']);
      if (pattern === 'row') {
        for (let s = -0.8; s <= 0.81; s += 0.27) if (!chance(0.2)) at(s, 0.72, 0.05, (x, y, z) => skull(x, y, z, ry, rand(0.85, 1)));
      } else if (pattern === 'cross') {
        for (let y = 0.2; y <= 1.25; y += 0.21) at(0, y, 0.05, (x, yy, z) => skull(x, yy, z, ry, 0.9));
        for (const s of [-0.42, -0.21, 0.21, 0.42]) at(s, 0.98, 0.05, (x, y, z) => skull(x, y, z, ry, 0.9));
      } else if (pattern === 'band') {
        for (const [y, off] of [
          [0.45, 0],
          [0.95, 0.11],
        ])
          for (let s = -0.85 + off; s <= 0.86; s += 0.22) at(s, y, 0.05, (x, yy, z) => skull(x, yy, z, ry, 0.88));
      } else {
        for (let a = 0; a <= Math.PI + 0.01; a += Math.PI / 8) at(Math.cos(a) * 0.62, 0.5 + Math.sin(a) * 0.62, 0.05, (x, y, z) => skull(x, y, z, ry, 0.82));
      }
      if (chance(TALL_BONES[style])) {
        at(0, 2.0, 0.012, (x, y, z) => B.add(G.boneUpper, MT.bone, M(x, y, z, ry)));
        at(0, 2.435, 0.15, (x, y, z) => B.add(G.ledge, MT.stone, M(x, y, z, ry)));
        for (let s = -0.9; s <= 0.91; s += 0.225) if (!chance(0.15)) at(s, 2.47, 0.13, (x, y, z) => skull(x, y, z, ry, rand(0.85, 1.0)));
        if (chance(0.5)) for (let s = -0.75; s <= 0.76; s += 0.3) at(s, 2.0, 0.05, (x, y, z) => skull(x, y, z, ry, 0.85));
      }
    } else if (kind === 'sconce') {
      const [sx, sz] = P(0, 0.18);
      if (facesWithLights.every(([x, z]) => Math.hypot(x - sx, z - sz) > 6.5)) {
        facesWithLights.push([sx, sz]);
        B.add(G.bracket, MT.iron, M(sx, 2.0, sz, ry));
        flame(sx, 2.12, sz, 0.45, 0.62);
        light(sx, 2.2, sz, 'wall');
      }
    } else if (kind === 'plaque') {
      const s = rand(-0.6, 0.6);
      const y = rand(1.45, 1.85);
      at(s, y, 0.025, (x, yy, z) => B.add(G.plaqueFrame, MT.darkStone, M(x, yy, z, ry)));
      at(s, y, 0.052, (x, yy, z) => B.decal(pick(G.plaques), MT.plaque, M(x, yy, z, ry)));
    } else if (kind === 'niches') {
      const rows = style === 'roman' ? [0.4, 0.95, 1.5, 2.05] : [0.95, 1.5];
      let candleUsed = false;
      for (const y of rows) {
        for (const s of [-0.52, 0.52]) {
          at(s, y, 0, (x, yy, z) => B.add(G.nicheFrame, MT.pale, M(x, yy, z, ry)));
          const c = rng();
          if (c < 0.12) {
            // sealed with a slab
            at(s, y, 0.02, (x, yy, z) => B.add(G.unitPlane, MT.stone, M(x, yy, z, ry, 0.9, 0.42, 1)));
            continue;
          }
          at(s, y, 0.004, (x, yy, z) => B.add(G.unitPlane, MT.void, M(x, yy, z, ry, 0.9, 0.42, 1)));
          const sill = y - 0.21;
          if (c < 0.42) at(s + rand(-0.2, 0.2), sill, 0.08, (x, yy, z) => skull(x, yy, z, ry + rand(-0.6, 0.6), 0.72));
          else if (c < 0.62) {
            at(s - 0.05, sill + 0.03, 0.07, (x, yy, z) => bone(x, yy, z, ry + rand(-0.2, 0.2), 0.95));
            at(s + 0.08, sill + 0.06, 0.09, (x, yy, z) => bone(x, yy, z, ry + rand(-0.3, 0.3), 0.85));
            if (chance(0.5)) at(s + 0.25, sill, 0.08, (x, yy, z) => skull(x, yy, z, ry, 0.68, 0, 1.4));
          } else if (c < 0.7 && !candleUsed) {
            candleUsed = true;
            at(s, sill, 0.08, (x, yy, z) => candles(x, z, 2, yy, 0.08));
          }
        }
      }
    } else if (kind === 'candleNiche') {
      at(0, 1.25, 0, (x, y, z) => B.add(G.nicheFrame, MT.pale, M(x, y, z, ry, 0.75, 1.55, 1.4)));
      at(0, 1.25, 0.004, (x, y, z) => B.add(G.unitPlane, MT.void, M(x, y, z, ry, 0.68, 0.65, 1)));
      at(0, 0.92, 0.1, (x, y, z) => {
        skull(x, y, z, ry, 0.85);
        candles(x + tx * 0.2, z + tz * 0.2, 3, y, 0.06);
        candles(x - tx * 0.2, z - tz * 0.2, 2, y, 0.06);
        light(x - dx * 0.2, 1.3, z - dz * 0.2, 'candle');
      });
    } else if (kind === 'grate') {
      const y = chance(0.5) ? 0.45 : 1.7;
      at(0, y, 0.004, (x, yy, z) => B.add(G.unitPlane, MT.void, M(x, yy, z, ry, 0.92, 0.74, 1)));
      at(0, y, 0, (x, yy, z) => B.add(G.grate, MT.iron, M(x, yy, z, ry)));
      at(0, y, 0.04, (x, yy, z) => B.add(G.block, MT.darkStone, M(x, yy - 0.4, z, ry, 1.02, 0.08, 0.1)));
    } else if (kind === 'door' || kind === 'bricked') {
      at(0, 0, 0.1, (x, y, z) => B.add(G.arch, MT.arch, M(x, y, z, ry, 0.5, 0.85, 0.6)));
      if (kind === 'door') {
        at(0, 1.15, 0.04, (x, y, z) => B.add(G.doorLeaf, MT.door, M(x, y, z, ry, 1, 2.3 / 2.1, 1)));
        at(0, 0, 0.04, (x, y, z) => B.add(G.doorIron, MT.iron, M(x, y, z, ry, 1, 1.1, 1)));
        at(0, 0.03, 0.12, (x, y, z) => B.add(G.block, MT.darkStone, M(x, y, z, ry, 1.2, 0.06, 0.2)));
      } else {
        at(0, 1.15, 0.03, (x, y, z) => B.add(G.unitPlane, MT.brick, M(x, y, z, ry, 1.06, 2.3, 1)));
        for (let k = 0; k < 4; k++) at(rand(-0.6, 0.6), 0.03, rand(0.2, 0.5), (x, y, z) => B.add(G.block, MT.brick, M(x, y, z, rand(0, 6), 0.2, 0.06, 0.1, rand(-0.3, 0.3))));
      }
    } else if (kind === 'skeleton') {
      const s = rand(-0.5, 0.5);
      at(s, 0, 0.08, (x, y, z) => B.add(G.skeleton, MT.skull, M(x, y, z, ry + rand(-0.2, 0.2))));
      if (chance(0.5)) at(s + 0.55, 0, 0.3, (x, y, z) => B.add(G.lantern, MT.iron, M(x, y, z, rand(0, 6), 1, 1, 1, 0, chance(0.5) ? Math.PI / 2 : 0)));
    } else if (kind === 'rubble') {
      const n = 5 + Math.floor(rng() * 7);
      for (let k = 0; k < n; k++) at(rand(-1, 1), 0.04, rand(0.1, 0.55), (x, y, z) => rock(x, y, z, rand(0.6, 2.4), MT.pale));
    }

    if ((!kind || kind === 'rubble' || kind === 'sconce') && chance(GRAFFITI_CHANCE[style])) {
      const sc = rand(0.55, 0.9);
      at(rand(-0.6, 0.6), rand(1.0, 1.8), 0.01, (x, y, z) => B.decal(pick(G.graffiti), MT.graffiti, M(x, y, z, ry, sc)));
    }
    if (CURB[style]) at(0, 0.07, 0.08, (x, y, z) => B.add(G.curb, MT.stone, M(x, y, z, ry)));
    // cobweb where the wall meets the vault
    if (chance(0.08)) at(rand(-0.8, 0.8), SPRING + 0.3, 0.3, (x, y, z) => B.add(G.unitPlane, MT.web, M(x, y, z, ry + Math.PI, rand(0.8, 1.2), rand(0.8, 1.2), 1, -Math.PI / 4)));
  }

  // ---------------------------------------------------------------- dead ends
  function decorateDeadEnd(gx, gz) {
    const [dx, dz] = DIRS.find(([dx, dz]) => !W(gx + dx, gz + dz));
    const bx = gx * TS - dx * 0.75;
    const bz = gz * TS - dz * 0.75;
    const ry = Math.atan2(dx, dz); // faces back out of the dead end
    const kind = pick(DEAD_ENDS[style]);
    if (kind === 'skullPile') {
      const n = 8 + Math.floor(rng() * 10);
      for (let k = 0; k < n; k++) {
        const layer = k < 8 ? 0 : k < 14 ? 1 : 2;
        const spread = 0.55 - layer * 0.15;
        skull(bx + rand(-spread, spread), layer * 0.15, bz + rand(-spread, spread), ry + rand(-1, 1), rand(0.85, 1.05), rand(-0.4, 0.4));
      }
      for (let k = 0; k < 6; k++) bone(bx + rand(-0.6, 0.6), 0.03, bz + rand(-0.6, 0.6), rand(0, 6), rand(0.8, 1.1), rand(-0.2, 0.2));
    } else if (kind === 'explorer') {
      // someone else who got lost, slumped against the back wall
      const kx = gx * TS - dx * 1.1;
      const kz = gz * TS - dz * 1.1;
      B.add(G.skeleton, MT.skull, M(kx, 0, kz, ry + rand(-0.25, 0.25)));
      const sx = dz;
      const sz = dx;
      B.add(G.lantern, MT.iron, M(bx + sx * 0.5 + dx * 0.3, 0, bz + sz * 0.5 + dz * 0.3, rand(0, 6), 1, 1, 1, 0, chance(0.6) ? Math.PI / 2 : 0));
      B.add(G.satchel, MT.leather, M(bx - sx * 0.5 + dx * 0.15, 0, bz - sz * 0.5 + dz * 0.15, ry + rand(-0.8, 0.8)));
      if (chance(0.6)) B.add(G.rope, MT.rope, M(bx - sx * 0.3 + dx * 0.9, 0, bz - sz * 0.3 + dz * 0.9, rand(0, 6)));
      // last words scratched on the wall
      const gi = pick([3, 4, 7, 9]);
      B.decal(G.graffiti[gi], MT.graffiti, M(gx * TS - dx * (TS / 2 - 0.012) + sx * rand(-0.5, 0.5), rand(1.0, 1.5), gz * TS - dz * (TS / 2 - 0.012) + sz * rand(-0.5, 0.5), ry, rand(0.6, 0.8)));
    } else if (kind === 'collapse') {
      for (let k = 0; k < 18; k++) {
        const a = rand(0, Math.PI * 2);
        const rr = rand(0, 0.9);
        const sc = rand(1.5, 4.5) * (1 - rr * 0.5);
        rock(bx + Math.cos(a) * rr, sc * 0.05, bz + Math.sin(a) * rr, sc, MT.pale);
      }
      B.add(G.block, MT.wood, M(bx + dx * 0.5, 0.5, bz + dz * 0.5, ry + 0.4, 0.16, 1.6, 0.16, 0.9, 0.3));
      block(bx, bz, 0.7, 0.7);
    } else if (kind === 'tomb') {
      const cxw = gx * TS - dx * 0.65;
      const czw = gz * TS - dz * 0.65;
      const along = ry + Math.PI / 2;
      B.add(G.sarcBase, MT.stone, M(cxw, 0.4, czw, along));
      B.add(G.sarcLid, MT.darkStone, M(cxw, 0.87, czw, along + rand(-0.06, 0.06)));
      B.add(G.cross, MT.iron, M(cxw, 0.95, czw, along, 1, 1, 1, Math.PI / 2));
      skull(cxw + dz * 0.6, 0.94, czw + dx * 0.6, ry, 0.9);
      candles(cxw - dz * 0.75 + dx * 0.55, czw - dx * 0.75 + dz * 0.55, 3);
      light(cxw + dx * 0.4, 1.2, czw + dz * 0.4, 'candle');
      const hx = dx !== 0 ? 0.5 : 1.06;
      const hz = dx !== 0 ? 1.06 : 0.5;
      block(cxw, czw, hx, hz);
    } else {
      // small shrine: a skull on a stone block surrounded by candles
      B.add(G.block, MT.stone, M(bx, 0.3, bz, ry, 0.55, 0.6, 0.45));
      skull(bx, 0.6, bz, ry, 1.0);
      candles(bx + 0.18 * dz + 0.0, bz + 0.18 * dx, 2, 0.6, 0.05);
      candles(bx - 0.4 * dz + dx * 0.4, bz - 0.4 * dx + dz * 0.4, 4, 0);
      candles(bx + 0.4 * dz + dx * 0.4, bz + 0.4 * dx + dz * 0.4, 3, 0);
      light(bx + dx * 0.5, 1.0, bz + dz * 0.5, 'candle');
      block(bx, bz, 0.35, 0.35);
    }
  }

  // ---------------------------------------------------------------- open tiles
  for (let lz = 0; lz < S; lz++) {
    for (let lx = 0; lx < S; lx++) {
      const gx = ox + lx;
      const gz = oz + lz;
      if (W(gx, gz)) continue;
      const x = gx * TS;
      const z = gz * TS;
      const wE = W(gx + 1, gz);
      const wW = W(gx - 1, gz);
      const wS = W(gx, gz + 1);
      const wN = W(gx, gz - 1);
      const nWalls = wE + wW + wS + wN;
      const roomTile = inRoom(gx, gz);
      const lowTile = tight && roomTile;
      const wetTile = flooded && roomTile;

      // arches / shoring across corridors, at the boundary with the next tile
      const support = (px, pz, ry) => {
        if (style === 'quarry') {
          if (chance(0.55)) B.add(G.timber, MT.wood, M(px, 0, pz, ry + rand(-0.03, 0.03), 1, 1, 1, 0, rand(-0.02, 0.02)));
        } else if (style !== 'roman' || chance(0.6)) B.add(G.arch, MT.arch, M(px, 0, pz, ry));
      };
      if (!wS && wE && wW && W(gx + 1, gz + 1) && W(gx - 1, gz + 1)) support(x, z + TS / 2, 0);
      if (!wE && wN && wS && W(gx + 1, gz - 1) && W(gx + 1, gz + 1)) support(x + TS / 2, z, Math.PI / 2);

      // cramped chambers get their own heaps instead (sconces and niches would poke through the low vault)
      if (!lowTile) for (const [dx, dz] of DIRS) if (W(gx + dx, gz + dz)) decorateFace(gx, gz, dx, dz);

      // floor clutter
      for (let k = 0; k < PEBBLES[style]; k++) {
        B.add(G.pebble, MT.pale, M(x + rand(-1.15, 1.15), 0.01, z + rand(-1.15, 1.15), rand(0, 6), rand(0.5, 1.8), rand(0.3, 0.8), rand(0.5, 1.5)));
      }
      if (chance(FLOOR_BONES[style])) {
        const n = 1 + Math.floor(rng() * 3);
        for (let k = 0; k < n; k++) bone(x + rand(-1, 1), 0.03, z + rand(-1, 1), rand(0, 6), rand(0.8, 1.1), rand(-0.1, 0.1));
        if (chance(0.3)) skull(x + rand(-0.9, 0.9), 0, z + rand(-0.9, 0.9), rand(0, 6), 0.95, rand(-0.5, 0.5), rand(-0.8, 0.8));
      }
      if (chance(PUDDLES[style]) && !wetTile) {
        const px = x + rand(-0.6, 0.6);
        const pz = z + rand(-0.6, 0.6);
        B.add(G.puddle, MT.puddle, M(px, 0.006, pz, rand(0, 3), rand(0.7, 1.6), 1, rand(0.5, 1.1)));
        puddles.push(new THREE.Vector3(px, 0.008, pz));
      }
      if (chance(STALACTITES[style])) {
        const n = 3 + Math.floor(rng() * 8);
        const sx0 = x + rand(-0.6, 0.6);
        const sz0 = z + rand(-0.6, 0.6);
        for (let k = 0; k < n; k++) {
          const px = sx0 + rand(-0.4, 0.4);
          const pz = sz0 + rand(-0.4, 0.4);
          const len = rand(0.04, 0.28);
          B.add(G.stalactite, MT.calcite, M(px, world.ceilingAt(px, pz) + 0.02, pz, 0, rand(0.6, 1.3), len, rand(0.6, 1.3)));
        }
        puddles.push(new THREE.Vector3(sx0, wetY(sx0, sz0), sz0));
      }
      if (chance(ROOTS[style])) {
        const n = 3 + Math.floor(rng() * 5);
        const rx = x + rand(-0.8, 0.8);
        const rz = z + rand(-0.8, 0.8);
        for (let k = 0; k < n; k++) B.add(G.root, MT.root, M(rx + rand(-0.3, 0.3), world.ceilingAt(rx, rz) + 0.05, rz + rand(-0.3, 0.3), rand(0, 6), rand(0.6, 1.4), rand(0.25, 1.1), rand(0.6, 1.4), rand(-0.15, 0.15), rand(-0.15, 0.15)));
      }
      if (style === 'quarry' && !roomTile) {
        if (wE && wW && !wN && !wS) B.decal(G.sootStrip, MT.soot, M(x, WH - 0.03, z, 0));
        else if (wN && wS && !wE && !wW) B.decal(G.sootStrip, MT.soot, M(x, WH - 0.03, z, Math.PI / 2));
      }
      if (nWalls === 3 && !roomTile) decorateDeadEnd(gx, gz);
    }
  }

  // ---------------------------------------------------------------- chamber
  if (room) {
    const mid = (room.size - 1) / 2;
    const rx = (ox + room.x0 + mid) * TS;
    const rz = (oz + room.z0 + mid) * TS;
    const turn = room.turned ? Math.PI / 2 : 0;
    const t = room.type;

    // Walk the chamber's edge: calls fn(gx, gz, dx, dz, wall) for every side facing out of it.
    const edges = (fn) => {
      for (let lz = 0; lz < room.size; lz++)
        for (let lx = 0; lx < room.size; lx++) {
          const gx = ox + room.x0 + lx;
          const gz = oz + room.z0 + lz;
          for (const [dx, dz] of DIRS) if (!inRoom(gx + dx, gz + dz)) fn(gx, gz, dx, dz, W(gx + dx, gz + dz));
        }
    };

    if (flooded) {
      const w = room.water;
      const span = room.size * TS;
      const geo = new THREE.PlaneGeometry(span, span, 1, 1);
      geo.rotateX(-Math.PI / 2);
      const uvs = geo.attributes.uv;
      for (let k = 0; k < uvs.count; k++) uvs.setXY(k, uvs.getX(k) * span * 0.35, uvs.getY(k) * span * 0.35);
      const water = new THREE.Mesh(geo, MT.water);
      water.position.set(rx, w, rz);
      water.userData.ownGeometry = true;
      water.renderOrder = 3;
      water.receiveShadow = true;
      group.add(water);
      edges((gx, gz, dx, dz, wall) => {
        const ex = gx * TS + (dx * TS) / 2;
        const ez = gz * TS + (dz * TS) / 2;
        if (!wall) {
          // a worn stone sill holds the water back from the passage
          const h = w + 0.06;
          B.add(G.block, MT.stone, M(ex, h / 2, ez, dx ? Math.PI / 2 : 0, TS - 0.02, h, 0.34));
        } else {
          // tide line and slime where the water meets the wall
          const tx = -dz;
          const tz = dx;
          for (let k = 0; k < 3; k++) {
            const o = rand(-0.9, 0.9);
            if (chance(0.5)) rock(ex - dx * 0.1 + tx * o, w - 0.04, ez - dz * 0.1 + tz * o, rand(1, 2.4), MT.darkStone);
          }
        }
      });
      // things that have drifted into the corners, and places where the roof drips into the pool
      for (let k = 0; k < room.size * 2; k++) {
        const px = rx + rand(-span / 2 + 0.4, span / 2 - 0.4);
        const pz = rz + rand(-span / 2 + 0.4, span / 2 - 0.4);
        puddles.push(new THREE.Vector3(px, w + 0.008, pz));
      }
      for (let k = 0; k < room.size; k++) {
        const px = rx + rand(-span / 2 + 0.5, span / 2 - 0.5);
        const pz = rz + rand(-span / 2 + 0.5, span / 2 - 0.5);
        const r = rng();
        if (r < 0.4) B.add(G.block, MT.wood, M(px, w + 0.01, pz, rand(0, 6), rand(0.12, 0.2), 0.05, rand(0.6, 1.3), 0, rand(-0.06, 0.06)));
        else if (r < 0.7) skull(px, w - 0.07, pz, rand(0, 6), 0.95, rand(-0.6, 0.6), rand(-0.9, 0.9));
        else bone(px, w - 0.01, pz, rand(0, 6), rand(0.8, 1.1), rand(-0.1, 0.1));
      }
    }

    if (tight) {
      // A low, cramped chamber: the vault sits 1 m lower than in the passages, rubble and bones are
      // heaped against every wall, and squat piers crowd the middle.
      const bony = style === 'ossuary' || style === 'crypt';
      const lo = SPRING - LOW_DROP;
      edges((gx, gz, dx, dz, wall) => {
        if (!wall) return;
        const fx = gx * TS + (dx * TS) / 2;
        const fz = gz * TS + (dz * TS) / 2;
        const tx = -dz;
        const tz = dx;
        const depth = rand(0.6, 0.8);
        for (let k = 0; k < 9; k++) {
          const o = rand(-1.3, 1.3);
          const d = rand(0.05, depth);
          const sc = rand(2.4, 5) * (1.1 - d / depth * 0.6);
          rock(fx - dx * d + tx * o, sc * 0.06 * (1 - d / depth) + 0.02, fz - dz * d + tz * o, sc, style === 'quarry' ? MT.pale : MT.stone);
        }
        const nb = bony ? 10 : 4;
        for (let k = 0; k < nb; k++) {
          const o = rand(-1.2, 1.2);
          const d = rand(0.1, depth);
          bone(fx - dx * d + tx * o, rand(0.04, 0.42) * (1 - d / depth), fz - dz * d + tz * o, rand(0, 6), rand(0.8, 1.1), rand(-0.5, 0.5));
        }
        const ns = bony ? 5 : 2;
        for (let k = 0; k < ns; k++) {
          const o = rand(-1.1, 1.1);
          const d = rand(0.15, depth);
          skull(fx - dx * d + tx * o, rand(0.05, 0.35) * (1 - d / depth), fz - dz * d + tz * o, Math.atan2(-dx, -dz) + rand(-1, 1), rand(0.85, 1.0), rand(-0.4, 0.4), rand(-0.5, 0.5));
        }
        if (bony && chance(0.6)) B.add(G.bonePlane, MT.bone, M(fx - dx * 0.02, 0.75 - 0.2, fz - dz * 0.02, Math.atan2(-dx, -dz), 1, 0.75));
        if (chance(0.35)) B.add(G.unitPlane, MT.web, M(fx - dx * 0.3 + tx * rand(-0.8, 0.8), lo + 0.2, fz - dz * 0.3 + tz * rand(-0.8, 0.8), Math.atan2(-dx, -dz) + Math.PI, rand(0.7, 1.1), rand(0.7, 1.1), 1, -Math.PI / 4));
        block(fx - (dx * depth) / 2, fz - (dz * depth) / 2, dx ? depth / 2 : TS / 2, dz ? depth / 2 : TS / 2);
      });

      // squat piers of rough masonry where the old roof needed propping
      const piers =
        room.size === 3
          ? [[1, 1]]
          : [
              [1, 1],
              [3, 1],
              [1, 3],
              [3, 3],
            ];
      for (const [ix, iz] of piers) {
        const px = (ox + room.x0 + ix) * TS + rand(-0.15, 0.15);
        const pz = (oz + room.z0 + iz) * TS + rand(-0.15, 0.15);
        const hw = room.size === 3 ? rand(0.8, 0.95) : rand(0.6, 0.8);
        const h = world.ceilingAt(px, pz) + 0.1;
        B.add(G.block, MT.wall[style], M(px, h / 2, pz, rand(-0.2, 0.2), hw * 2, h, hw * 2));
        for (let k = 0; k < 7; k++) {
          const a = rand(0, Math.PI * 2);
          rock(px + Math.cos(a) * (hw + 0.05), 0.04, pz + Math.sin(a) * (hw + 0.05), rand(1.5, 3.2), MT.pale);
        }
        if (style === 'quarry') B.add(G.block, MT.wood, M(px + hw + 0.12, h / 2, pz, 0, 0.16, h, 0.16));
        block(px, pz, hw + 0.08, hw + 0.08);
      }

      // a heap of the dead at the centre, with a single candle burning on it
      if (room.size === 5) {
        for (let k = 0; k < 14; k++) {
          const layer = k < 8 ? 0 : k < 12 ? 1 : 2;
          const spread = 0.5 - layer * 0.15;
          skull(rx + rand(-spread, spread), layer * 0.15, rz + rand(-spread, spread), rand(0, 6), rand(0.85, 1.05), rand(-0.4, 0.4));
        }
        for (let k = 0; k < 8; k++) bone(rx + rand(-0.6, 0.6), 0.03, rz + rand(-0.6, 0.6), rand(0, 6), rand(0.8, 1.1), rand(-0.2, 0.2));
        candles(rx + 0.05, rz + 0.05, 1, 0.42, 0.02);
        light(rx, 1.0, rz, 'candle');
        block(rx, rz, 0.55, 0.55);
      } else {
        // a candle stub on the pier's foot
        const px = (ox + room.x0 + 1) * TS;
        const pz = (oz + room.z0 + 1) * TS + 1.1;
        candles(px, pz, 2, 0, 0.08);
        light(px, 0.9, pz + 0.3, 'candle');
      }
      // roots and dust threads hanging close over your head
      for (let k = 0; k < room.size * 3; k++) {
        const qx = rx + rand(-room.size, room.size) * TS * 0.45;
        const qz = rz + rand(-room.size, room.size) * TS * 0.45;
        B.add(G.root, MT.root, M(qx, world.ceilingAt(qx, qz) + 0.04, qz, rand(0, 6), rand(0.6, 1.2), rand(0.15, 0.55), rand(0.6, 1.2), rand(-0.15, 0.15), rand(-0.15, 0.15)));
      }
    }

    if (room.columns) {
      for (const [ix, iz] of [
        [1, 1],
        [3, 1],
        [1, 3],
        [3, 3],
      ]) {
        const px = (ox + room.x0 + ix) * TS;
        const pz = (oz + room.z0 + iz) * TS;
        B.add(G.column, MT.stone, M(px, 0, pz, rand(0, 6)));
        block(px, pz, 0.32, 0.32);
      }
      // arches linking the columns
      const a = TS * 2;
      const c0 = (ox + room.x0 + 1) * TS;
      const r0 = (oz + room.z0 + 1) * TS;
      B.add(G.arch, MT.arch, M(c0 + a / 2, 0, r0, 0, 2, 1, 1));
      B.add(G.arch, MT.arch, M(c0 + a / 2, 0, r0 + a, 0, 2, 1, 1));
      B.add(G.arch, MT.arch, M(c0, 0, r0 + a / 2, Math.PI / 2, 2, 1, 1));
      B.add(G.arch, MT.arch, M(c0 + a, 0, r0 + a / 2, Math.PI / 2, 2, 1, 1));
    }

    if (t === 'sarcophagus') {
      B.add(G.sarcBase, MT.stone, M(rx, 0.4, rz, turn));
      B.add(G.sarcLid, MT.darkStone, M(rx, 0.87, rz, turn + rand(-0.12, 0.12)));
      B.add(G.cross, MT.iron, M(rx, 0.95, rz, turn, 1.4, 1.4, 1.4, -Math.PI / 2));
      skull(rx + Math.sin(turn) * 0.7, 0.94, rz + Math.cos(turn) * 0.7, turn, 0.95);
      for (const [sx, sz] of [
        [-1, -1],
        [1, -1],
        [-1, 1],
        [1, 1],
      ]) {
        const px = rx + sx * (room.turned ? 1.6 : 1.0);
        const pz = rz + sz * (room.turned ? 1.0 : 1.6);
        candles(px, pz, 4);
      }
      light(rx, 1.4, rz, 'room');
      block(rx, rz, room.turned ? 1.15 : 0.6, room.turned ? 0.6 : 1.15);
    } else if (t === 'rotunda') {
      B.add(G.pillar, MT.bonePillar, M(rx, WH / 2, rz, rand(0, 6)));
      for (const [y, n] of [
        [0.9, 14],
        [1.95, 14],
        [2.65, 12],
      ]) {
        for (let k = 0; k < n; k++) {
          const a = (k / n) * Math.PI * 2 + y;
          skull(rx + Math.sin(a) * 0.72, y, rz + Math.cos(a) * 0.72, a, 0.95);
        }
      }
      for (let k = 0; k < 4; k++) {
        const a = (k / 4) * Math.PI * 2 + Math.PI / 4;
        candles(rx + Math.sin(a) * 1.3, rz + Math.cos(a) * 1.3, 3);
      }
      light(rx + 1.2, 1.5, rz, 'room');
      block(rx, rz, 0.78, 0.78);
    } else if (t === 'chapel') {
      B.add(G.block, MT.stone, M(rx, 0.47, rz, turn, 1.5, 0.94, 0.72));
      B.add(G.block, MT.darkStone, M(rx, 0.99, rz, turn, 1.66, 0.1, 0.84));
      B.add(G.cross, MT.iron, M(rx, 1.04, rz, turn, 1.6));
      const tx = Math.cos(turn);
      const tz = -Math.sin(turn);
      for (const s of [-0.6, -0.35, 0.35, 0.6]) candles(rx + tx * s, rz + tz * s, 2, 1.04, 0.05);
      for (const s of [-1.3, 1.3]) {
        B.add(G.stand, MT.iron, M(rx + tx * s, 0, rz + tz * s));
        B.add(G.candle, MT.wax, M(rx + tx * s, 1.28 + 0.14, rz + tz * s, 0, 1.4, 0.28, 1.4));
        flame(rx + tx * s, 1.62, rz + tz * s, 0.3, 0.42);
      }
      for (let k = 0; k < 5; k++) skull(rx + tx * rand(-0.7, 0.7) + tz * 0.45, 0, rz + tz * rand(-0.7, 0.7) - tx * 0.45, rand(0, 6), 0.9, 0, rand(-0.5, 0.5));
      light(rx, 1.6, rz, 'room');
      block(rx, rz, room.turned ? 0.42 : 0.84, room.turned ? 0.84 : 0.42);
    } else if (t === 'well') {
      B.add(G.wellRim, MT.stone, M(rx, 0, rz));
      B.add(G.disc, MT.void, M(rx, 0.7, rz));
      const hole = new THREE.Mesh(G.disc, MT.void);
      hole.position.set(rx, WH - 0.24, rz);
      hole.rotation.x = Math.PI;
      const shaft = new THREE.Mesh(G.beam, MT.beam);
      shaft.position.set(rx, WH / 2, rz);
      group.add(hole, shaft);
      B.add(G.block, MT.wood, M(rx, 1.6, rz, turn, 2.2, 0.1, 0.1));
      for (const s of [-1.05, 1.05]) B.add(G.block, MT.wood, M(rx + Math.cos(turn) * s, 0.85, rz - Math.sin(turn) * s, turn, 0.1, 1.7, 0.1));
      light(rx, 2.6, rz, 'shaft');
      block(rx, rz, 0.98, 0.98);
    } else if (t === 'rubble') {
      for (let k = 0; k < 28; k++) {
        const a = rand(0, Math.PI * 2);
        const rr = Math.sqrt(rng()) * 1.3;
        const sc = rand(2, 5.5) * (1 - rr * 0.45);
        rock(rx + Math.cos(a) * rr, sc * 0.05, rz + Math.sin(a) * rr, sc, MT.pale);
      }
      for (let k = 0; k < 3; k++) B.add(G.columnDrum, MT.stone, M(rx + rand(-1.5, 1.5), 0.27, rz + rand(-1.5, 1.5), rand(0, 6), 1, 1, 1, Math.PI / 2));
      light(rx + 1.4, 2.2, rz, 'room');
      block(rx, rz, 1.1, 1.1);
    } else if (t === 'monument') {
      B.add(G.obelisk, MT.stone, M(rx, 0, rz, turn));
      for (let k = 0; k < 4; k++) {
        const a = turn + (k * Math.PI) / 2;
        B.decal(pick(G.plaques), MT.plaque, M(rx + Math.sin(a) * 0.556, 0.25, rz + Math.cos(a) * 0.556, a, 0.9));
        candles(rx + Math.sin(a + 0.785) * 0.95, rz + Math.cos(a + 0.785) * 0.95, 3);
      }
      for (let k = 0; k < 6; k++) skull(rx + rand(-0.5, 0.5), 0.5, rz + rand(-0.5, 0.5), rand(0, 6), 0.9);
      light(rx + 1.0, 1.6, rz + 0.5, 'room');
      block(rx, rz, 0.6, 0.6);
    } else if (t === 'lamp') {
      // a tall stone memorial lamp, burning in a basin
      B.add(G.lampPost, MT.stone, M(rx, 0, rz));
      flame(rx, 1.62, rz, 0.9, 1.1);
      flame(rx + 0.12, 1.55, rz - 0.08, 0.5, 0.7);
      for (let k = 0; k < 12; k++) {
        const a = (k / 12) * Math.PI * 2;
        skull(rx + Math.sin(a) * 0.95, 0, rz + Math.cos(a) * 0.95, a, 0.95);
      }
      light(rx, 1.9, rz, 'room');
      block(rx, rz, 0.34, 0.34);
    } else if (t === 'shrine') {
      B.add(G.block, MT.stone, M(rx, 0.15, rz, turn, 1.0, 0.3, 1.0));
      let y = 0.3;
      for (const n of [4, 3, 2, 1]) {
        for (let i = 0; i < n; i++)
          for (let j = 0; j < n; j++) {
            const px = (i - (n - 1) / 2) * 0.21;
            const pz = (j - (n - 1) / 2) * 0.21;
            const ry = Math.round(Math.atan2(px, pz) / (Math.PI / 2)) * (Math.PI / 2);
            skull(rx + px, y, rz + pz, n === 1 ? 0 : ry, 0.95);
          }
        y += 0.17;
      }
      for (let k = 0; k < 8; k++) {
        const a = (k / 8) * Math.PI * 2;
        if (k % 2 === 0) candles(rx + Math.sin(a) * 0.85, rz + Math.cos(a) * 0.85, 3);
        else B.add(G.candle, MT.wax, M(rx + Math.sin(a) * 0.85, 0.06, rz + Math.cos(a) * 0.85, 0, 1, 0.12, 1));
      }
      light(rx, 1.3, rz, 'room');
      block(rx, rz, 0.6, 0.6);
    }
  }

  // ---------------------------------------------------------------- player chalk marks
  for (const m of marks) {
    const mesh = new THREE.Mesh(G.unitPlane, A.chalkMaterial(m.n));
    mesh.position.set(m.x, m.y, m.z);
    mesh.rotation.y = m.ry;
    mesh.scale.setScalar(0.45);
    group.add(mesh);
  }

  B.build(group);

  if (flames.length) {
    const n = flames.length / 6;
    const base = new THREE.PlaneGeometry(1, 1);
    const g = new THREE.InstancedBufferGeometry();
    g.index = base.index;
    g.setAttribute('position', base.attributes.position);
    g.setAttribute('uv', base.attributes.uv);
    const off = new Float32Array(n * 3);
    const size = new Float32Array(n * 2);
    const phase = new Float32Array(n);
    for (let k = 0; k < n; k++) {
      off.set(flames.slice(k * 6, k * 6 + 3), k * 3);
      size.set(flames.slice(k * 6 + 3, k * 6 + 5), k * 2);
      phase[k] = flames[k * 6 + 5];
    }
    g.setAttribute('offset', new THREE.InstancedBufferAttribute(off, 3));
    g.setAttribute('fsize', new THREE.InstancedBufferAttribute(size, 2));
    g.setAttribute('phase', new THREE.InstancedBufferAttribute(phase, 1));
    g.instanceCount = n;
    g.boundingSphere = new THREE.Sphere(new THREE.Vector3(midX, WH / 2, midZ), (S * TS) / 1.3);
    const mesh = new THREE.Mesh(g, A.flameMat);
    mesh.userData.ownGeometry = true;
    mesh.renderOrder = 5;
    group.add(mesh);
  }

  return {
    group,
    lights,
    obstacles,
    puddles,
    dispose() {
      group.traverse((o) => {
        if (o.isInstancedMesh) o.dispose();
        if (o.userData.ownGeometry) o.geometry.dispose();
      });
    },
  };
}

// One merged mesh for every vaulted ceiling tile in the chunk (facing down).
function buildVault(world, ox, oz, material, VN) {
  const pos = [];
  const uv = [];
  const idx = [];
  for (let lz = 0; lz < S; lz++) {
    for (let lx = 0; lx < S; lx++) {
      const i = ox + lx;
      const j = oz + lz;
      if (world.isWall(i, j)) continue;
      const base = pos.length / 3;
      for (let b = 0; b <= VN; b++) {
        for (let a = 0; a <= VN; a++) {
          const u = (a / VN - 0.5) * TS;
          const v = (b / VN - 0.5) * TS;
          const x = i * TS + u;
          const z = j * TS + v;
          pos.push(x, world.vaultHeight(i, j, u, v), z);
          uv.push(x / TS, z / TS);
        }
      }
      for (let b = 0; b < VN; b++) {
        for (let a = 0; a < VN; a++) {
          const p0 = base + b * (VN + 1) + a;
          const p1 = p0 + 1;
          const p2 = p0 + VN + 1;
          const p3 = p2 + 1;
          idx.push(p0, p1, p2, p1, p3, p2);
        }
      }

      // Where a lowered chamber meets a full-height passage, close the step with a vertical band
      // of vault that follows both curves (visible from either side).
      if (world.ceilDrop(i, j) === 0) continue;
      for (const [dx, dz] of DIRS) {
        const ni = i + dx;
        const nj = j + dz;
        if (world.isWall(ni, nj) || world.ceilDrop(ni, nj) > 0) continue;
        for (const side of [1, -1]) {
          const sb = pos.length / 3;
          for (let a = 0; a <= VN; a++) {
            const t = (a / VN - 0.5) * TS;
            const eu = dx ? (dx * TS) / 2 : t;
            const ev = dz ? (dz * TS) / 2 : t;
            const x = i * TS + eu;
            const z = j * TS + ev;
            const lo = world.vaultHeight(i, j, eu, ev);
            const hi = world.vaultHeight(ni, nj, eu - dx * TS, ev - dz * TS) + 0.02;
            const w = dx ? z : x;
            pos.push(x, lo, z, x, hi, z);
            uv.push(w / TS, lo / TS, w / TS, hi / TS);
          }
          for (let a = 0; a < VN; a++) {
            const q0 = sb + a * 2;
            if (side > 0) idx.push(q0, q0 + 2, q0 + 1, q0 + 1, q0 + 2, q0 + 3);
            else idx.push(q0, q0 + 1, q0 + 2, q0 + 1, q0 + 3, q0 + 2);
          }
        }
      }
    }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  const mesh = new THREE.Mesh(g, material);
  mesh.userData.ownGeometry = true;
  mesh.receiveShadow = true;
  return mesh;
}
