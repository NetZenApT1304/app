// Shared textures, materials and geometries. Created once; chunks reference them.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import * as TEX from './textures.js';
import { S, TS, WH, SPRING } from './world.js';

function withColor(geo, color) {
  const c = new THREE.Color(color);
  const n = geo.attributes.position.count;
  const arr = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) arr.set([c.r, c.g, c.b], i * 3);
  geo.setAttribute('color', new THREE.BufferAttribute(arr, 3));
  return geo;
}

function skullGeometry(low) {
  const bone = 0xd8cba8;
  const dark = 0x0c0806;
  const cran = new THREE.SphereGeometry(0.1, low ? 7 : 10, low ? 5 : 7);
  cran.scale(1, 0.95, 1.15);
  cran.translate(0, 0.11, -0.01);
  const face = new THREE.SphereGeometry(0.07, low ? 6 : 8, low ? 4 : 5);
  face.scale(1, 0.8, 0.9);
  face.translate(0, 0.05, 0.06);
  const jaw = new THREE.BoxGeometry(0.09, 0.03, 0.07);
  jaw.translate(0, 0.012, 0.07);
  const eyeL = new THREE.CircleGeometry(0.026, 8);
  eyeL.rotateX(-0.25);
  eyeL.translate(-0.038, 0.086, 0.118);
  const eyeR = eyeL.clone();
  eyeR.translate(0.076, 0, 0);
  const nose = new THREE.CircleGeometry(0.014, 3);
  nose.rotateZ(-Math.PI / 2);
  nose.translate(0, 0.052, 0.127);
  const teeth = new THREE.PlaneGeometry(0.06, 0.012);
  teeth.translate(0, 0.028, 0.116);
  return mergeGeometries([
    withColor(cran, bone),
    withColor(face, bone),
    withColor(jaw, 0xc8b998),
    withColor(eyeL, dark),
    withColor(eyeR, dark),
    withColor(nose, dark),
    withColor(teeth, 0x3a3024),
  ]);
}

function longBoneGeometry() {
  const parts = [];
  const shaft = new THREE.CylinderGeometry(0.02, 0.022, 0.4, 6);
  shaft.rotateZ(Math.PI / 2);
  parts.push(shaft);
  for (const x of [-0.2, 0.2])
    for (const y of [-0.014, 0.014]) {
      const k = new THREE.SphereGeometry(0.03, 6, 4);
      k.translate(x, y, 0);
      parts.push(k);
    }
  return mergeGeometries(parts);
}

function bracketGeometry() {
  const plate = new THREE.BoxGeometry(0.1, 0.22, 0.03);
  plate.translate(0, 0, -0.14);
  const arm = new THREE.BoxGeometry(0.025, 0.025, 0.16);
  arm.translate(0, -0.04, -0.07);
  const cup = new THREE.CylinderGeometry(0.06, 0.035, 0.07, 10);
  cup.translate(0, -0.01, 0);
  return mergeGeometries([plate.toNonIndexed(), arm.toNonIndexed(), cup.toNonIndexed()]);
}

// Pilasters plus a segmental arch spanning one corridor (X), extruded along Z.
function archGeometry() {
  const w = TS / 2;
  const t = 0.2;
  const spring = SPRING;
  const top = WH - 0.01;
  const depth = 0.32;
  const h = top - spring;
  const R = (w * w + h * h) / (2 * h);
  const cy = top - R;
  const shape = new THREE.Shape();
  shape.moveTo(-w, 0);
  shape.lineTo(-w, spring);
  shape.absarc(0, cy, R, Math.atan2(spring - cy, -w), Math.atan2(spring - cy, w), true);
  shape.lineTo(w, 0);
  shape.lineTo(w - t, 0);
  const Ri = R - t;
  const yi = cy + Math.sqrt(Ri * Ri - (w - t) * (w - t));
  shape.lineTo(w - t, yi);
  shape.absarc(0, cy, Ri, Math.atan2(yi - cy, w - t), Math.atan2(yi - cy, -(w - t)), false);
  shape.lineTo(-w + t, 0);
  shape.closePath();
  const geo = new THREE.ExtrudeGeometry(shape, { depth, bevelEnabled: false, curveSegments: 14 });
  geo.translate(0, 0, -depth / 2);
  return geo;
}

// Quarrymen's timber shoring: two posts, a cap beam and corner braces.
function timberGeometry() {
  const w = TS / 2 - 0.1;
  const parts = [];
  for (const sx of [-1, 1]) {
    const post = new THREE.BoxGeometry(0.18, 2.78, 0.18);
    post.translate(sx * w, 1.39, 0);
    parts.push(post);
    const brace = new THREE.BoxGeometry(0.09, 0.7, 0.09);
    brace.rotateZ(sx * 0.8);
    brace.translate(sx * (w - 0.22), 2.55, 0);
    parts.push(brace);
  }
  const beam = new THREE.BoxGeometry(TS - 0.02, 0.2, 0.22);
  beam.translate(0, 2.88, 0);
  parts.push(beam);
  return mergeGeometries(parts);
}

// Frame around a loculus (burial niche) protruding from the wall face (+Z).
function nicheFrameGeometry() {
  const w = 0.9;
  const h = 0.42;
  const b = 0.06;
  const d = 0.1;
  const top = new THREE.BoxGeometry(w + 2 * b, b, d);
  top.translate(0, h / 2 + b / 2, d / 2);
  const sill = new THREE.BoxGeometry(w + 2 * b, b, d + 0.06);
  sill.translate(0, -h / 2 - b / 2, (d + 0.06) / 2);
  const l = new THREE.BoxGeometry(b, h, d);
  l.translate(-w / 2 - b / 2, 0, d / 2);
  const r = l.clone();
  r.translate(w + b, 0, 0);
  return mergeGeometries([top, sill, l, r]);
}

function grateGeometry() {
  const parts = [];
  for (let k = 0; k < 7; k++) {
    const bar = new THREE.CylinderGeometry(0.014, 0.014, 0.72, 5);
    bar.translate(-0.4 + k * 0.1333, 0, 0.03);
    parts.push(bar);
  }
  for (const y of [-0.2, 0.2]) {
    const bar = new THREE.CylinderGeometry(0.016, 0.016, 0.92, 5);
    bar.rotateZ(Math.PI / 2);
    bar.translate(0, y, 0.035);
    parts.push(bar);
  }
  return mergeGeometries(parts);
}

function crossGeometry() {
  const v = new THREE.BoxGeometry(0.05, 0.55, 0.04);
  v.translate(0, 0.275, 0);
  const hz = new THREE.BoxGeometry(0.3, 0.05, 0.04);
  hz.translate(0, 0.38, 0);
  return mergeGeometries([v, hz]);
}

function lathe(points, segs) {
  return new THREE.LatheGeometry(
    points.map(([x, y]) => new THREE.Vector2(x, y)),
    segs
  );
}

function atlasPlane(w, h, cols, rows, k) {
  const g = new THREE.PlaneGeometry(w, h);
  const uv = g.attributes.uv;
  const col = k % cols;
  const row = Math.floor(k / cols);
  for (let i = 0; i < uv.count; i++) uv.setXY(i, (col + uv.getX(i)) / cols, 1 - (row + 1 - uv.getY(i)) / rows);
  return g;
}


// Cylinder "bone" between two points, with knobbly ends.
function bonePart(a, b, r, color = 0xd2c3a0) {
  const A = new THREE.Vector3(...a);
  const B = new THREE.Vector3(...b);
  const len = A.distanceTo(B);
  const parts = [new THREE.CylinderGeometry(r, r * 1.1, len, 6)];
  for (const y of [-len / 2, len / 2]) {
    const k = new THREE.SphereGeometry(r * 1.7, 6, 4);
    k.translate(0, y, 0);
    parts.push(k);
  }
  const g = mergeGeometries(parts);
  const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), B.clone().sub(A).normalize());
  g.applyQuaternion(q);
  g.translate((A.x + B.x) / 2, (A.y + B.y) / 2, (A.z + B.z) / 2);
  return withColor(g, color);
}

// A skeleton slumped against a wall (its back to -Z), legs stretched out along +Z.
function skeletonGeometry(skull) {
  const parts = [];
  const head = skull.clone();
  head.rotateX(0.55);
  head.rotateZ(0.25);
  head.translate(0.02, 0.7, 0.1);
  parts.push(head);
  for (let k = 0; k < 7; k++) {
    const v = new THREE.BoxGeometry(0.045, 0.035, 0.045);
    v.translate(0, 0.27 + k * 0.055, 0.12 - k * 0.012);
    parts.push(withColor(v, 0xc8b894));
  }
  for (let k = 0; k < 5; k++) {
    const r = 0.12 - Math.abs(k - 1.5) * 0.012;
    const rib = new THREE.TorusGeometry(r, 0.009, 4, 10, Math.PI * 1.15);
    rib.rotateX(Math.PI / 2);
    rib.rotateY(-Math.PI * 0.07);
    rib.translate(0, 0.43 + k * 0.045, 0.11 + r * 0.25 - k * 0.012);
    parts.push(withColor(rib, 0xd2c3a0));
  }
  const pelvis = new THREE.SphereGeometry(0.12, 8, 5);
  pelvis.scale(1, 0.45, 0.7);
  pelvis.translate(0, 0.17, 0.15);
  parts.push(withColor(pelvis, 0xc8b894));
  for (const s of [-1, 1]) {
    parts.push(bonePart([s * 0.09, 0.12, 0.2], [s * 0.13, 0.11, 0.62], 0.022)); // femur
    parts.push(bonePart([s * 0.13, 0.1, 0.64], [s * 0.15 + 0.02, 0.05, 1.02], 0.018)); // shin
    const foot = new THREE.BoxGeometry(0.07, 0.04, 0.14);
    foot.rotateX(-0.6);
    foot.translate(s * 0.16 + 0.02, 0.06, 1.08);
    parts.push(withColor(foot, 0xc8b894));
    parts.push(bonePart([s * 0.17, 0.62, 0.08], [s * 0.21, 0.36, 0.14], 0.017)); // upper arm
    parts.push(bonePart([s * 0.21, 0.34, 0.15], [s * (s < 0 ? 0.26 : 0.08), 0.06, s < 0 ? 0.32 : 0.36], 0.013)); // forearm
  }
  const shoulders = bonePart([-0.17, 0.63, 0.08], [0.17, 0.63, 0.08], 0.012);
  parts.push(shoulders);
  return mergeGeometries(parts);
}

function lanternGeometry() {
  const base = new THREE.CylinderGeometry(0.07, 0.07, 0.03, 8);
  base.translate(0, 0.015, 0);
  const glass = new THREE.CylinderGeometry(0.055, 0.055, 0.14, 8, 1, true);
  glass.translate(0, 0.1, 0);
  const cap = new THREE.ConeGeometry(0.075, 0.06, 8);
  cap.translate(0, 0.2, 0);
  const ring = new THREE.TorusGeometry(0.035, 0.006, 4, 10);
  ring.translate(0, 0.25, 0);
  const bars = [];
  for (let k = 0; k < 4; k++) {
    const b = new THREE.CylinderGeometry(0.005, 0.005, 0.15, 4);
    const a = (k / 4) * Math.PI * 2;
    b.translate(Math.cos(a) * 0.06, 0.1, Math.sin(a) * 0.06);
    bars.push(b);
  }
  return mergeGeometries([base, glass, cap, ring, ...bars]);
}

function satchelGeometry() {
  const body = new THREE.BoxGeometry(0.32, 0.22, 0.1);
  body.translate(0, 0.11, 0);
  const flap = new THREE.BoxGeometry(0.33, 0.12, 0.11);
  flap.translate(0, 0.18, 0.005);
  const strap = new THREE.TorusGeometry(0.2, 0.012, 4, 16, Math.PI);
  strap.rotateX(-Math.PI / 2 + 0.2);
  strap.translate(0, 0.02, 0.2);
  return mergeGeometries([body, flap, strap]);
}

function ropeGeometry() {
  const loops = [];
  for (let k = 0; k < 4; k++) {
    const t = new THREE.TorusGeometry(0.16 - k * 0.012, 0.022, 5, 18);
    t.rotateX(Math.PI / 2);
    t.translate(0, 0.022 + k * 0.035, 0);
    loops.push(t);
  }
  return mergeGeometries(loops);
}

// Studded door leaf with iron straps, a ring pull and a keyhole plate, facing +Z.
function doorIronGeometry() {
  const parts = [];
  for (const y of [0.3, 1.05, 1.8]) {
    const band = new THREE.BoxGeometry(1.0, 0.07, 0.02);
    band.translate(0, y, 0.05);
    parts.push(band);
    for (let k = 0; k < 6; k++) {
      const stud = new THREE.SphereGeometry(0.014, 5, 3);
      stud.translate(-0.42 + k * 0.17, y, 0.06);
      parts.push(stud);
    }
  }
  const ring = new THREE.TorusGeometry(0.06, 0.009, 5, 12);
  ring.translate(0.3, 0.95, 0.07);
  const plate = new THREE.BoxGeometry(0.08, 0.14, 0.015);
  plate.translate(0.3, 1.1, 0.05);
  parts.push(ring, plate);
  return mergeGeometries(parts);
}

function obeliskGeometry() {
  const plinth = new THREE.BoxGeometry(1.1, 0.5, 1.1);
  plinth.translate(0, 0.25, 0);
  const step = new THREE.BoxGeometry(0.8, 0.2, 0.8);
  step.translate(0, 0.6, 0);
  const shaft = new THREE.CylinderGeometry(0.17, 0.3, 1.9, 4, 1);
  shaft.rotateY(Math.PI / 4);
  shaft.translate(0, 0.7 + 0.95, 0);
  const tip = new THREE.ConeGeometry(0.24, 0.3, 4);
  tip.rotateY(Math.PI / 4);
  tip.translate(0, 2.6 + 0.15, 0);
  return mergeGeometries([plinth.toNonIndexed(), step.toNonIndexed(), shaft.toNonIndexed(), tip.toNonIndexed()]);
}

export function createAssets(fogDensity, { low = false } = {}) {
  const tex = {
    masonry: TEX.wallTextures(),
    rough: TEX.roughRockTextures(),
    plaster: TEX.plasterTextures(),
    flag: TEX.floorTextures(),
    dirt: TEX.dirtTextures(),
    ceil: TEX.ceilingTextures(),
    bone: TEX.boneWallTextures(),
    wood: TEX.woodTexture(),
    flame: TEX.flameTexture(),
    flameHalo: TEX.flameHaloTexture(),
    glow: TEX.glowTexture(),
    beam: TEX.beamTexture(),
    plaques: TEX.plaqueAtlas(),
    graffiti: TEX.graffitiAtlas(),
    web: TEX.cobwebTexture(),
    soot: TEX.sootLineTexture(),
    brick: TEX.brickTextures(),
    door: TEX.doorTexture(),
    water: TEX.waterNormalTexture(),
  };
  tex.flameHalo.colorSpace = THREE.NoColorSpace;
  for (const t of [tex.masonry.map, tex.masonry.bump]) t.repeat.set(1, 1.2);
  for (const t of [tex.flag.map, tex.flag.bump, tex.dirt.map, tex.dirt.bump]) t.repeat.set(S / 1.5, S / 1.5);
  for (const t of [tex.ceil.map, tex.ceil.bump]) t.repeat.set(S, S);
  const bonePillar = tex.bone.map.clone();
  bonePillar.wrapS = bonePillar.wrapT = THREE.RepeatWrapping;
  bonePillar.repeat.set(3, 2);
  bonePillar.needsUpdate = true;

  // On low-end headsets, swap physically based shading for cheaper Lambert shading and drop
  // bump maps except on surfaces flagged keepBump (walls, bone stacks).
  const std = ({ keepBump, ...o }) => {
    if (!low) return new THREE.MeshStandardMaterial({ roughness: 0.9, ...o });
    const { roughness, metalness, ...rest } = o;
    if (!keepBump) {
      delete rest.bumpMap;
      delete rest.bumpScale;
    }
    return new THREE.MeshLambertMaterial(rest);
  };
  const decal = (o) => std({ polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2, ...o });

  const mat = {
    wall: {
      ossuary: std({ keepBump: true, map: tex.masonry.map, bumpMap: tex.masonry.bump, bumpScale: 2.5, color: 0x8f8272, roughness: 0.95 }),
      crypt: std({ keepBump: true, map: tex.masonry.map, bumpMap: tex.masonry.bump, bumpScale: 2.5, color: 0xb8aa98, roughness: 0.95 }),
      quarry: std({ keepBump: true, map: tex.rough.map, bumpMap: tex.rough.bump, bumpScale: 4, color: 0xc4b8a0, roughness: 1 }),
      roman: std({ keepBump: true, map: tex.plaster.map, bumpMap: tex.plaster.bump, bumpScale: 2, color: 0xc8b8a0, roughness: 0.95 }),
    },
    floor: {
      ossuary: std({ map: tex.flag.map, bumpMap: tex.flag.bump, bumpScale: 2, color: 0x9a8a7a }),
      crypt: std({ map: tex.flag.map, bumpMap: tex.flag.bump, bumpScale: 2, color: 0xa89888 }),
      quarry: std({ map: tex.dirt.map, bumpMap: tex.dirt.bump, bumpScale: 2, color: 0xc0b0a0, roughness: 1 }),
      roman: std({ map: tex.dirt.map, bumpMap: tex.dirt.bump, bumpScale: 2, color: 0xa08c78, roughness: 1 }),
    },
    vault: {
      ossuary: std({ map: tex.masonry.map, bumpMap: tex.masonry.bump, bumpScale: 2, color: 0x7a6e60, side: THREE.FrontSide }),
      crypt: std({ map: tex.masonry.map, bumpMap: tex.masonry.bump, bumpScale: 2, color: 0x9a8e7e }),
      quarry: std({ map: tex.rough.map, bumpMap: tex.rough.bump, bumpScale: 4, color: 0xa89c86, roughness: 1 }),
      roman: std({ map: tex.plaster.map, bumpMap: tex.plaster.bump, bumpScale: 2, color: 0xb0a088 }),
    },
    brick: std({ map: tex.brick.map, bumpMap: tex.brick.bump, bumpScale: 2, color: 0xb09080 }),
    door: std({ map: tex.door, roughness: 0.85 }),
    leather: std({ color: 0x3a2414, roughness: 0.7 }),
    rope: std({ color: 0x8a7450, roughness: 1 }),
    calcite: std({ color: 0xd8d0c0, roughness: 0.4 }),
    ripple: new THREE.MeshBasicMaterial({ color: 0x9a8a70, transparent: true, opacity: 0, depthWrite: false, side: THREE.DoubleSide }),
    ceil: std({ map: tex.ceil.map, bumpMap: tex.ceil.bump, bumpScale: 3, color: 0x9a8a78, roughness: 1 }),
    arch: std({ map: tex.masonry.map, bumpMap: tex.masonry.bump, bumpScale: 2, color: 0xa09482 }),
    bone: std({ keepBump: true, map: tex.bone.map, bumpMap: tex.bone.bump, bumpScale: 4, roughness: 0.85 }),
    bonePillar: std({ map: bonePillar, bumpMap: bonePillar, bumpScale: 3, roughness: 0.85 }),
    boneSolid: std({ color: 0xcdbd98, roughness: 0.75 }),
    stone: std({ color: 0x6a6054, map: tex.masonry.map, bumpMap: tex.masonry.bump, bumpScale: 1.5, roughness: 0.95 }),
    darkStone: std({ color: 0x4a4238, map: tex.flag.map, roughness: 0.9 }),
    pale: std({ color: 0x9a907e, map: tex.rough.map, roughness: 0.95 }),
    skull: std({ vertexColors: true, roughness: 0.75 }),
    iron: std({ color: 0x2a2624, roughness: 0.55, metalness: 0.75 }),
    wax: std({ color: 0xe8dcc0, roughness: 0.6, emissive: 0x3a1c00, emissiveIntensity: 0.5 }),
    wood: std({ map: tex.wood, color: 0xa08060 }),
    void: new THREE.MeshBasicMaterial({ color: 0x030201 }),
    puddle: low
      ? new THREE.MeshPhongMaterial({ color: 0x07060a, shininess: 90, specular: 0x8a7a60, polygonOffset: true, polygonOffsetFactor: -1 })
      : std({ color: 0x07060a, roughness: 0.04, metalness: 0.6, polygonOffset: true, polygonOffsetFactor: -1 }),
    // Dark standing water: mostly opaque, with sharp highlights from the torch moving across ripples.
    water: low
      ? new THREE.MeshPhongMaterial({ color: 0x121514, shininess: 70, specular: 0x9a8a6a, normalMap: tex.water, normalScale: new THREE.Vector2(0.5, 0.5), transparent: true, opacity: 0.86 })
      : new THREE.MeshStandardMaterial({ color: 0x111413, roughness: 0.1, metalness: 0.55, normalMap: tex.water, normalScale: new THREE.Vector2(0.4, 0.4), transparent: true, opacity: 0.84 }),
    root: std({ color: 0x3a2a1c, roughness: 1 }),
    plaque: decal({ map: tex.plaques, roughness: 0.85 }),
    graffiti: decal({ map: tex.graffiti, transparent: true, depthWrite: false, roughness: 1 }),
    soot: decal({ map: tex.soot, transparent: true, depthWrite: false, color: 0x000000, roughness: 1 }),
    web: std({ map: tex.web, transparent: true, depthWrite: false, side: THREE.DoubleSide, roughness: 1, alphaTest: 0.02 }),
    beam: new THREE.MeshBasicMaterial({ map: tex.beam, color: 0x7a92aa, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide, opacity: 0.5 }),
  };

  const floorGeo = new THREE.PlaneGeometry(S * TS, S * TS);
  floorGeo.rotateX(-Math.PI / 2);
  const ceilGeo = new THREE.PlaneGeometry(S * TS, S * TS);
  ceilGeo.rotateX(Math.PI / 2);
  const flat = (geo) => {
    geo.rotateX(-Math.PI / 2);
    return geo;
  };

  const geo = {
    floor: floorGeo,
    ceil: ceilGeo,
    wall: new THREE.BoxGeometry(TS, WH, TS),
    skull: skullGeometry(low),
    longBone: longBoneGeometry(),
    bracket: bracketGeometry(),
    arch: archGeometry(),
    timber: timberGeometry(),
    bonePlane: new THREE.PlaneGeometry(TS - 0.42, 1.5),
    boneUpper: new THREE.PlaneGeometry(TS - 0.42, 0.8),
    ledge: new THREE.BoxGeometry(TS - 0.42, 0.07, 0.3),
    rock: new THREE.DodecahedronGeometry(0.13, 0),
    pebble: new THREE.OctahedronGeometry(0.04, 0),
    nicheFrame: nicheFrameGeometry(),
    unitPlane: new THREE.PlaneGeometry(1, 1),
    grate: grateGeometry(),
    plaqueFrame: new THREE.BoxGeometry(0.8, 0.44, 0.05),
    candle: new THREE.CylinderGeometry(0.03, 0.035, 1, 8),
    sarcBase: new THREE.BoxGeometry(1.0, 0.8, 2.1),
    sarcLid: new THREE.BoxGeometry(1.12, 0.14, 2.24),
    block: new THREE.BoxGeometry(1, 1, 1),
    cross: crossGeometry(),
    column: lathe(
      [
        [0, 0],
        [0.42, 0],
        [0.42, 0.12],
        [0.34, 0.18],
        [0.3, 0.26],
        [0.27, 0.32],
        [0.25, WH - 0.42],
        [0.3, WH - 0.32],
        [0.42, WH - 0.18],
        [0.44, WH],
        [0, WH],
      ],
      14
    ),
    pillar: new THREE.CylinderGeometry(0.7, 0.7, WH, 20, 1, true),
    wellRim: lathe(
      [
        [0.72, 0],
        [0.98, 0],
        [0.98, 0.72],
        [0.93, 0.84],
        [0.72, 0.84],
        [0.72, 0],
      ],
      22
    ),
    disc: flat(new THREE.CircleGeometry(0.72, 22)),
    puddle: flat(new THREE.CircleGeometry(0.6, 16)),
    beam: new THREE.CylinderGeometry(0.7, 0.95, WH, 20, 1, true),
    root: (() => {
      const g = new THREE.ConeGeometry(0.025, 1, 4);
      g.rotateX(Math.PI);
      g.translate(0, -0.5, 0);
      return g;
    })(),
    stand: lathe(
      [
        [0, 0],
        [0.18, 0],
        [0.03, 0.06],
        [0.025, 1.2],
        [0.09, 1.24],
        [0.09, 1.28],
        [0, 1.28],
      ],
      8
    ),
    columnDrum: new THREE.CylinderGeometry(0.27, 0.27, 0.9, 12),
    skeleton: null,
    lantern: lanternGeometry(),
    satchel: satchelGeometry(),
    rope: ropeGeometry(),
    doorLeaf: new THREE.BoxGeometry(1.0, 2.1, 0.08),
    doorIron: doorIronGeometry(),
    obelisk: obeliskGeometry(),
    stalactite: (() => {
      const g = new THREE.ConeGeometry(0.03, 1, 5);
      g.rotateX(Math.PI);
      g.translate(0, -0.5, 0);
      return g;
    })(),
    curb: new THREE.BoxGeometry(TS - 0.02, 0.14, 0.16),
    lampPost: lathe(
      [
        [0, 0],
        [0.32, 0],
        [0.32, 0.12],
        [0.2, 0.2],
        [0.12, 0.35],
        [0.1, 1.1],
        [0.16, 1.2],
        [0.34, 1.32],
        [0.36, 1.42],
        [0.3, 1.42],
        [0.0, 1.38],
      ],
      14
    ),
    ripple: flat(new THREE.RingGeometry(0.8, 1, 20)),

    sootStrip: flat(new THREE.PlaneGeometry(0.4, TS)).rotateX(Math.PI),
    plaques: TEX.PLAQUES.map((_, k) => atlasPlane(0.7, 0.35, 2, 4, k)),
    graffiti: Array.from({ length: TEX.GRAFFITI_COUNT }, (_, k) => atlasPlane(1, 1, 4, 4, k)),
  };

  geo.skeleton = skeletonGeometry(geo.skull);

  // Billboarded, flickering flames drawn in one call per chunk.
  const flameMat = new THREE.ShaderMaterial({
    uniforms: { map: { value: tex.flameHalo }, time: { value: 0 }, fogDensity: { value: fogDensity } },
    vertexShader: /* glsl */ `
      attribute vec3 offset;
      attribute vec2 fsize;
      attribute float phase;
      uniform float time;
      uniform float fogDensity;
      varying vec2 vUv;
      varying float vShade;
      void main() {
        vUv = uv;
        float f = 0.88 + 0.08 * sin(time * 9.0 + phase) + 0.05 * sin(time * 23.0 + phase * 1.7);
        vec4 mv = modelViewMatrix * vec4(offset, 1.0);
        vec2 s = fsize * vec2(0.92 + 0.08 * sin(time * 13.0 + phase * 2.3), f);
        mv.xy += position.xy * s;
        gl_Position = projectionMatrix * mv;
        float d = length(mv.xyz) * fogDensity;
        vShade = exp(-d * d) * f;
      }`,
    fragmentShader: /* glsl */ `
      uniform sampler2D map;
      varying vec2 vUv;
      varying float vShade;
      void main() {
        vec4 c = texture2D(map, vUv);
        gl_FragColor = vec4(c.rgb * c.a * vShade * 1.25, 1.0);
      }`,
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
  });


  // Low mist drifting over the floor. Noise is in world space so it flows seamlessly between
  // chunks; brightness falls off from the viewer so it only shows near the torch.
  const mistMat = new THREE.ShaderMaterial({
    defines: low ? { OCTAVES: 3, CHEAP: 1 } : { OCTAVES: 4 },
    uniforms: { time: { value: 0 }, fogDensity: { value: fogDensity } },
    vertexShader: /* glsl */ `
      varying vec3 vWorld;
      varying float vDist;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vWorld = wp.xyz;
        vec4 mv = viewMatrix * wp;
        vDist = length(mv.xyz);
        gl_Position = projectionMatrix * mv;
      }`,
    fragmentShader: /* glsl */ `
      uniform float time;
      uniform float fogDensity;
      varying vec3 vWorld;
      varying float vDist;
      float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
      float noise(vec2 p) {
        vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
        return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
      }
      float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < OCTAVES; k++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
      void main() {
        vec2 p = vWorld.xz * 0.32;
        #ifdef CHEAP
        float n = fbm(p + vec2(time * 0.05, time * 0.03));
        #else
        float n = fbm(p + vec2(time * 0.05, time * 0.03)) * 0.6 + fbm(p * 1.7 - vec2(time * 0.04, -time * 0.02)) * 0.4;
        #endif
        n = smoothstep(0.42, 0.85, n);
        float lit = 1.0 / (1.0 + vDist * vDist * 0.12);
        float near = smoothstep(0.4, 1.6, vDist);
        float f = vDist * fogDensity;
        float a = n * lit * near * exp(-f * f) * 0.55;
        gl_FragColor = vec4(vec3(0.75, 0.62, 0.48) * a, a);
      }`,
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
  });
  const mistGeo = new THREE.PlaneGeometry(S * TS, S * TS, 1, 1);
  mistGeo.rotateX(-Math.PI / 2);

  const chalkCache = new Map();
  function chalkMaterial(n) {
    if (!chalkCache.has(n)) {
      chalkCache.set(n, std({ map: TEX.chalkMarkTexture(n), transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3 }));
    }
    return chalkCache.get(n);
  }

  return { tex, mat, geo, flameMat, mistMat, mistGeo, chalkMaterial, low };
}
