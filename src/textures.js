// All textures are painted procedurally on canvases, so the game ships with no image assets.
import * as THREE from 'three';

function makeCanvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  return [c, c.getContext('2d')];
}

const rnd = (a, b) => a + Math.random() * (b - a);

function toTexture(canvas, { srgb = true, repeat = true } = {}) {
  const t = new THREE.CanvasTexture(canvas);
  if (srgb) t.colorSpace = THREE.SRGBColorSpace;
  if (repeat) t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.anisotropy = 4;
  return t;
}

function blotches(ctx, x, y, w, h, n, alpha) {
  for (let k = 0; k < n; k++) {
    const cx = x + Math.random() * w;
    const cy = y + Math.random() * h;
    const r = rnd(4, Math.max(6, Math.min(w, h) * 0.5));
    const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
    const light = Math.random() < 0.5;
    const a = rnd(0, alpha);
    g.addColorStop(0, light ? `rgba(255,240,220,${a})` : `rgba(0,0,0,${a})`);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.fillRect(cx - r, cy - r, r * 2, r * 2);
  }
}

function speckle(ctx, w, h, n, alpha) {
  for (let k = 0; k < n; k++) {
    ctx.fillStyle = Math.random() < 0.5 ? `rgba(255,255,255,${rnd(0, alpha)})` : `rgba(0,0,0,${rnd(0, alpha)})`;
    ctx.fillRect(Math.random() * w, Math.random() * h, rnd(1, 3), rnd(1, 3));
  }
}

// Running-bond stone blocks, tileable in both directions.
function stoneBlocks({ size = 512, rowH = 64, minW = 80, maxW = 170, mortar = 5, hue = [22, 38], sat = [8, 18], light = [22, 34], grout = '#120e0b' }) {
  const [c, ctx] = makeCanvas(size, size);
  const [b, bx] = makeCanvas(size, size);
  ctx.fillStyle = grout;
  ctx.fillRect(0, 0, size, size);
  bx.fillStyle = '#000';
  bx.fillRect(0, 0, size, size);

  for (let y = 0; y < size; y += rowH) {
    let x = -rnd(0, maxW);
    while (x < size) {
      const w = rnd(minW, maxW);
      const color = `hsl(${rnd(...hue)},${rnd(...sat)}%,${rnd(...light)}%)`;
      const grey = Math.floor(rnd(150, 225));
      for (const off of [0, -size, size]) {
        const bx0 = x + off + mortar / 2;
        if (bx0 > size || bx0 + w < 0) continue;
        const bw = w - mortar;
        const bh = rowH - mortar;
        const by = y + mortar / 2;
        ctx.fillStyle = color;
        ctx.fillRect(bx0, by, bw, bh);
        blotches(ctx, bx0, by, bw, bh, 5, 0.18);
        // chipped edges
        ctx.fillStyle = 'rgba(0,0,0,0.25)';
        ctx.fillRect(bx0, by + bh - 3, bw, 3);
        ctx.fillStyle = 'rgba(255,230,200,0.06)';
        ctx.fillRect(bx0, by, bw, 2);

        bx.fillStyle = `rgb(${grey},${grey},${grey})`;
        bx.fillRect(bx0, by, bw, bh);
        bx.fillStyle = 'rgba(0,0,0,0.35)';
        bx.fillRect(bx0, by + bh - 4, bw, 4);
        blotches(bx, bx0, by, bw, bh, 4, 0.3);
      }
      x += w;
    }
  }
  // cracks
  ctx.strokeStyle = 'rgba(0,0,0,0.45)';
  bx.strokeStyle = 'rgba(0,0,0,0.8)';
  for (let k = 0; k < 14; k++) {
    let px = Math.random() * size;
    let py = Math.random() * size;
    ctx.beginPath();
    bx.beginPath();
    ctx.moveTo(px, py);
    bx.moveTo(px, py);
    for (let s = 0; s < 6; s++) {
      px += rnd(-14, 14);
      py += rnd(-14, 14);
      ctx.lineTo(px, py);
      bx.lineTo(px, py);
    }
    ctx.lineWidth = bx.lineWidth = rnd(0.5, 1.6);
    ctx.stroke();
    bx.stroke();
  }
  speckle(ctx, size, size, 5000, 0.12);
  speckle(bx, size, size, 4000, 0.25);
  return { map: toTexture(c), bump: toTexture(b, { srgb: false }) };
}

export function wallTextures() {
  return stoneBlocks({});
}

export function floorTextures() {
  return stoneBlocks({ rowH: 128, minW: 120, maxW: 260, mortar: 7, light: [16, 26], sat: [5, 12] });
}

export function ceilingTextures() {
  const size = 256;
  const [c, ctx] = makeCanvas(size, size);
  const [b, bx] = makeCanvas(size, size);
  ctx.fillStyle = '#2a231c';
  ctx.fillRect(0, 0, size, size);
  bx.fillStyle = '#808080';
  bx.fillRect(0, 0, size, size);
  blotches(ctx, 0, 0, size, size, 120, 0.25);
  blotches(bx, 0, 0, size, size, 160, 0.5);
  speckle(ctx, size, size, 3000, 0.15);
  speckle(bx, size, size, 3000, 0.3);
  // soot streaks
  for (let k = 0; k < 6; k++) {
    const g = ctx.createRadialGradient(rnd(0, size), rnd(0, size), 0, rnd(0, size), rnd(0, size), rnd(40, 90));
    g.addColorStop(0, 'rgba(0,0,0,0.35)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, size, size);
  }
  return { map: toTexture(c), bump: toTexture(b, { srgb: false }) };
}

// Stacked femur ends with bands of long bones: the classic ossuary wall.
export function boneWallTextures() {
  const W = 512;
  const H = 320;
  const [c, ctx] = makeCanvas(W, H);
  const [b, bx] = makeCanvas(W, H);
  ctx.fillStyle = '#110c08';
  ctx.fillRect(0, 0, W, H);
  bx.fillStyle = '#000';
  bx.fillRect(0, 0, W, H);

  const step = 21;
  let y = 10;
  let row = 0;
  while (y < H + 10) {
    if (row % 6 === 3) {
      // band of long bones seen from the side
      let x = -rnd(0, 60);
      while (x < W) {
        const len = rnd(80, 140);
        const hgt = rnd(11, 15);
        const l = rnd(52, 70);
        ctx.fillStyle = `hsl(40,${rnd(18, 30)}%,${l}%)`;
        ctx.beginPath();
        ctx.roundRect(x, y - hgt / 2, len, hgt, hgt / 2);
        ctx.fill();
        // knobbly ends
        ctx.beginPath();
        ctx.arc(x + 4, y - 3, hgt * 0.45, 0, Math.PI * 2);
        ctx.arc(x + 4, y + 3, hgt * 0.45, 0, Math.PI * 2);
        ctx.arc(x + len - 4, y - 3, hgt * 0.45, 0, Math.PI * 2);
        ctx.arc(x + len - 4, y + 3, hgt * 0.45, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = 'rgba(255,250,230,0.15)';
        ctx.fillRect(x + 6, y - hgt / 2 + 2, len - 12, 2);
        bx.fillStyle = '#d0d0d0';
        bx.beginPath();
        bx.roundRect(x, y - hgt / 2, len, hgt, hgt / 2);
        bx.fill();
        x += len + rnd(2, 8);
      }
      y += 18;
    } else {
      for (let x = row % 2 ? step / 2 : 0; x < W + step; x += step) {
        const r = rnd(7.5, 10.5);
        const jx = x + rnd(-1.5, 1.5);
        const jy = y + rnd(-1.5, 1.5);
        const l = rnd(48, 72);
        ctx.fillStyle = `hsl(${rnd(34, 44)},${rnd(18, 34)}%,${l}%)`;
        ctx.beginPath();
        ctx.ellipse(jx, jy, r, r * rnd(0.8, 1), rnd(0, Math.PI), 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = `hsla(30,25%,${l - 25}%,0.8)`;
        ctx.beginPath();
        ctx.arc(jx + rnd(-1, 1), jy + rnd(-1, 1), r * rnd(0.25, 0.45), 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = 'rgba(255,248,225,0.25)';
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.arc(jx, jy, r * 0.8, Math.PI * 1.05, Math.PI * 1.6);
        ctx.stroke();

        bx.fillStyle = '#e0e0e0';
        bx.beginPath();
        bx.arc(jx, jy, r, 0, Math.PI * 2);
        bx.fill();
        bx.fillStyle = '#707070';
        bx.beginPath();
        bx.arc(jx, jy, r * 0.35, 0, Math.PI * 2);
        bx.fill();
      }
      y += step - 3;
    }
    row++;
  }
  blotches(ctx, 0, 0, W, H, 60, 0.2);
  speckle(ctx, W, H, 3000, 0.15);
  const map = toTexture(c, { repeat: false });
  const bump = toTexture(b, { srgb: false, repeat: false });
  return { map, bump };
}

export function flameTexture() {
  const [c, ctx] = makeCanvas(64, 128);
  ctx.save();
  ctx.translate(32, 84);
  ctx.scale(1, 1.9);
  const g = ctx.createRadialGradient(0, 0, 0, 0, 0, 30);
  g.addColorStop(0, 'rgba(255,255,240,1)');
  g.addColorStop(0.25, 'rgba(255,220,140,0.95)');
  g.addColorStop(0.55, 'rgba(255,120,30,0.55)');
  g.addColorStop(1, 'rgba(120,20,0,0)');
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(0, 0, 30, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
  return toTexture(c, { repeat: false });
}

export function glowTexture() {
  const [c, ctx] = makeCanvas(128, 128);
  const g = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
  g.addColorStop(0, 'rgba(255,255,255,1)');
  g.addColorStop(0.2, 'rgba(255,255,255,0.5)');
  g.addColorStop(0.5, 'rgba(255,255,255,0.12)');
  g.addColorStop(1, 'rgba(255,255,255,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 128, 128);
  return toTexture(c, { repeat: false });
}

export function sealTexture() {
  const S = 512;
  const [c, ctx] = makeCanvas(S, S);
  ctx.translate(S / 2, S / 2);
  ctx.strokeStyle = '#fff';
  ctx.fillStyle = '#fff';
  ctx.shadowColor = '#fff';
  ctx.shadowBlur = 12;
  for (const [r, w] of [
    [240, 6],
    [222, 3],
    [150, 4],
    [138, 2],
  ]) {
    ctx.lineWidth = w;
    ctx.beginPath();
    ctx.arc(0, 0, r, 0, Math.PI * 2);
    ctx.stroke();
  }
  // runes around the ring
  const runes = 24;
  for (let k = 0; k < runes; k++) {
    ctx.save();
    ctx.rotate((k / runes) * Math.PI * 2);
    ctx.translate(0, -186);
    ctx.lineWidth = 3.5;
    ctx.beginPath();
    const segs = 2 + Math.floor(Math.random() * 3);
    let px = rnd(-10, 10);
    let py = rnd(-16, 16);
    ctx.moveTo(px, py);
    for (let s = 0; s < segs; s++) {
      px = rnd(-12, 12);
      py = rnd(-18, 18);
      ctx.lineTo(px, py);
    }
    ctx.stroke();
    ctx.restore();
  }
  // inner star
  ctx.lineWidth = 3;
  ctx.beginPath();
  for (let k = 0; k <= 7; k++) {
    const a = (k * 3 * Math.PI * 2) / 7 - Math.PI / 2;
    const x = Math.cos(a) * 130;
    const y = Math.sin(a) * 130;
    if (k === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  }
  ctx.stroke();
  ctx.beginPath();
  ctx.arc(0, 0, 18, 0, Math.PI * 2);
  ctx.fill();
  return toTexture(c, { repeat: false });
}

export function beamTexture() {
  const [c, ctx] = makeCanvas(64, 256);
  const g = ctx.createLinearGradient(0, 256, 0, 0);
  g.addColorStop(0, 'rgba(255,255,255,0.9)');
  g.addColorStop(0.5, 'rgba(255,255,255,0.35)');
  g.addColorStop(1, 'rgba(255,255,255,0.0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 64, 256);
  // vertical streaks
  for (let k = 0; k < 10; k++) {
    ctx.fillStyle = `rgba(255,255,255,${rnd(0.05, 0.2)})`;
    ctx.fillRect(rnd(0, 64), 0, rnd(2, 6), 256);
  }
  const t = toTexture(c);
  t.wrapT = THREE.ClampToEdgeWrapping;
  return t;
}

// ---------------------------------------------------------------- additional surfaces

// Pale limestone hacked out by quarrymen: strata lines and pick marks.
export function roughRockTextures() {
  const S = 512;
  const [c, ctx] = makeCanvas(S, S);
  const [b, bx] = makeCanvas(S, S);
  ctx.fillStyle = '#8a7d66';
  ctx.fillRect(0, 0, S, S);
  bx.fillStyle = '#909090';
  bx.fillRect(0, 0, S, S);
  blotches(ctx, 0, 0, S, S, 220, 0.22);
  blotches(bx, 0, 0, S, S, 260, 0.45);
  // strata
  for (let y = 0; y < S; y += rnd(18, 50)) {
    ctx.fillStyle = `rgba(40,30,20,${rnd(0.08, 0.25)})`;
    bx.fillStyle = `rgba(0,0,0,${rnd(0.2, 0.5)})`;
    const h = rnd(1, 4);
    ctx.fillRect(0, y, S, h);
    bx.fillRect(0, y, S, h);
  }
  // pick marks in patches
  for (let p = 0; p < 40; p++) {
    const px = rnd(0, S);
    const py = rnd(0, S);
    const ang = rnd(0.5, 1.1) * (Math.random() < 0.5 ? 1 : -1);
    for (let k = 0; k < 14; k++) {
      const x = px + rnd(-30, 30);
      const y = py + rnd(-30, 30);
      const len = rnd(6, 16);
      for (const [g, col] of [
        [ctx, 'rgba(30,20,10,0.35)'],
        [bx, 'rgba(0,0,0,0.7)'],
      ]) {
        g.strokeStyle = col;
        g.lineWidth = rnd(1, 2.5);
        g.beginPath();
        g.moveTo(x, y);
        g.lineTo(x + Math.cos(ang) * len, y + Math.sin(ang) * len);
        g.stroke();
      }
    }
  }
  speckle(ctx, S, S, 6000, 0.15);
  speckle(bx, S, S, 6000, 0.3);
  return { map: toTexture(c), bump: toTexture(b, { srgb: false }) };
}

// Ochre plaster with water stains, flaking, cracks and a faded red painted band.
export function plasterTextures() {
  const S = 512;
  const [c, ctx] = makeCanvas(S, S);
  const [b, bx] = makeCanvas(S, S);
  ctx.fillStyle = '#a8946f';
  ctx.fillRect(0, 0, S, S);
  bx.fillStyle = '#b0b0b0';
  bx.fillRect(0, 0, S, S);
  blotches(ctx, 0, 0, S, S, 160, 0.15);
  // painted band (wall face spans 3 m, band about 1 m up)
  const bandY = S * (1 - 1.05 / 3);
  ctx.fillStyle = 'rgba(120,36,20,0.55)';
  ctx.fillRect(0, bandY - 14, S, 28);
  ctx.fillStyle = 'rgba(120,36,20,0.45)';
  ctx.fillRect(0, bandY - 30, S, 4);
  ctx.fillRect(0, bandY + 26, S, 4);
  // vine scroll on the band
  ctx.strokeStyle = 'rgba(60,70,30,0.5)';
  ctx.lineWidth = 2;
  ctx.beginPath();
  for (let x = 0; x <= S; x += 4) {
    const y = bandY + Math.sin((x / S) * Math.PI * 8) * 9;
    if (x === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  }
  ctx.stroke();
  // vertical water stains running down from the ceiling
  for (let k = 0; k < 18; k++) {
    const x = rnd(0, S);
    const w = rnd(8, 40);
    const h = rnd(60, S);
    const g = ctx.createLinearGradient(0, 0, 0, h);
    g.addColorStop(0, `rgba(50,35,20,${rnd(0.2, 0.45)})`);
    g.addColorStop(1, 'rgba(50,35,20,0)');
    ctx.fillStyle = g;
    ctx.fillRect(x, 0, w, h);
  }
  // flaked patches showing bricks beneath
  for (let k = 0; k < 9; k++) {
    const x = rnd(0, S);
    const y = rnd(0, S);
    const r = rnd(18, 55);
    ctx.save();
    ctx.beginPath();
    for (let a = 0; a < Math.PI * 2; a += 0.4) {
      const rr = r * rnd(0.6, 1.2);
      ctx.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr);
    }
    ctx.closePath();
    ctx.clip();
    ctx.fillStyle = '#4a3a2c';
    ctx.fillRect(x - r * 1.3, y - r * 1.3, r * 2.6, r * 2.6);
    ctx.strokeStyle = '#2a2018';
    ctx.lineWidth = 2;
    for (let yy = y - r * 1.3; yy < y + r * 1.3; yy += 12) {
      ctx.beginPath();
      ctx.moveTo(x - r * 1.3, yy);
      ctx.lineTo(x + r * 1.3, yy);
      ctx.stroke();
    }
    ctx.restore();
    bx.fillStyle = '#404040';
    bx.beginPath();
    bx.arc(x, y, r, 0, Math.PI * 2);
    bx.fill();
  }
  ctx.strokeStyle = 'rgba(30,20,10,0.6)';
  bx.strokeStyle = 'rgba(0,0,0,0.9)';
  for (let k = 0; k < 20; k++) {
    let px = rnd(0, S);
    let py = rnd(0, S);
    ctx.beginPath();
    bx.beginPath();
    ctx.moveTo(px, py);
    bx.moveTo(px, py);
    for (let s = 0; s < 8; s++) {
      px += rnd(-12, 12);
      py += rnd(-4, 16);
      ctx.lineTo(px, py);
      bx.lineTo(px, py);
    }
    ctx.lineWidth = bx.lineWidth = rnd(0.6, 1.4);
    ctx.stroke();
    bx.stroke();
  }
  speckle(ctx, S, S, 5000, 0.1);
  speckle(bx, S, S, 3000, 0.2);
  return { map: toTexture(c), bump: toTexture(b, { srgb: false }) };
}

export function dirtTextures() {
  const S = 512;
  const [c, ctx] = makeCanvas(S, S);
  const [b, bx] = makeCanvas(S, S);
  ctx.fillStyle = '#3a2f24';
  ctx.fillRect(0, 0, S, S);
  bx.fillStyle = '#707070';
  bx.fillRect(0, 0, S, S);
  blotches(ctx, 0, 0, S, S, 200, 0.25);
  blotches(bx, 0, 0, S, S, 200, 0.4);
  for (let k = 0; k < 900; k++) {
    const x = rnd(0, S);
    const y = rnd(0, S);
    const r = rnd(1, 5);
    const l = rnd(20, 50);
    ctx.fillStyle = `hsl(35,${rnd(5, 20)}%,${l}%)`;
    ctx.beginPath();
    ctx.ellipse(x, y, r, r * rnd(0.6, 1), rnd(0, 3), 0, Math.PI * 2);
    ctx.fill();
    bx.fillStyle = `rgb(${150 + l * 2},${150 + l * 2},${150 + l * 2})`;
    bx.beginPath();
    bx.arc(x, y, r, 0, Math.PI * 2);
    bx.fill();
  }
  speckle(ctx, S, S, 8000, 0.2);
  return { map: toTexture(c), bump: toTexture(b, { srgb: false }) };
}

export function woodTexture() {
  const [c, ctx] = makeCanvas(128, 512);
  ctx.fillStyle = '#4a3420';
  ctx.fillRect(0, 0, 128, 512);
  for (let k = 0; k < 60; k++) {
    ctx.strokeStyle = `rgba(${Math.random() < 0.5 ? '20,12,5' : '110,80,50'},${rnd(0.1, 0.4)})`;
    ctx.lineWidth = rnd(0.5, 2.5);
    ctx.beginPath();
    let x = rnd(0, 128);
    ctx.moveTo(x, 0);
    for (let y = 0; y <= 512; y += 32) {
      x += rnd(-3, 3);
      ctx.lineTo(x, y);
    }
    ctx.stroke();
  }
  for (let k = 0; k < 4; k++) {
    ctx.fillStyle = 'rgba(20,10,5,0.6)';
    ctx.beginPath();
    ctx.ellipse(rnd(10, 118), rnd(0, 512), rnd(3, 7), rnd(8, 16), 0, 0, Math.PI * 2);
    ctx.fill();
  }
  return toTexture(c);
}

// Flame plus halo in one texture, for batched billboard flames.
export function flameHaloTexture() {
  const [c, ctx] = makeCanvas(128, 256);
  const halo = ctx.createRadialGradient(64, 150, 0, 64, 150, 64);
  halo.addColorStop(0, 'rgba(255,140,50,0.55)');
  halo.addColorStop(0.4, 'rgba(255,100,30,0.18)');
  halo.addColorStop(1, 'rgba(255,80,20,0)');
  ctx.fillStyle = halo;
  ctx.fillRect(0, 0, 128, 256);
  ctx.save();
  ctx.translate(64, 160);
  ctx.scale(1, 2.1);
  const g = ctx.createRadialGradient(0, 0, 0, 0, 0, 26);
  g.addColorStop(0, 'rgba(255,255,235,1)');
  g.addColorStop(0.3, 'rgba(255,215,130,0.95)');
  g.addColorStop(0.6, 'rgba(255,120,30,0.6)');
  g.addColorStop(1, 'rgba(160,30,0,0)');
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(0, -6, 26, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
  return toTexture(c, { repeat: false });
}

function fitText(ctx, text, maxW, size, font) {
  let s = size;
  do {
    ctx.font = `${s}px ${font}`;
    s -= 2;
  } while (ctx.measureText(text).width > maxW && s > 10);
}

// Stone plaques with carved inscriptions, laid out in a 2 x 4 atlas.
export const PLAQUES = [
  ['MEMENTO MORI'],
  ['QUOD TU ES, EGO FUI', 'QUOD EGO SUM, TU ERIS'],
  ['OSSEMENTS DU CIMETIÈRE', 'DE ST. ÉLOI · 1787'],
  ['PULVIS ET UMBRA SUMUS'],
  ['RUE DES OMBRES', 'SOUS LE N° 37'],
  ['HIC REQUIESCUNT', 'IN SPE RESURRECTIONIS'],
  ['GALERIE DU SILENCE', '1811'],
  ['OMNIA MORS AEQUAT'],
];
export function plaqueAtlas() {
  const [c, ctx] = makeCanvas(1024, 1024);
  PLAQUES.forEach((lines, k) => {
    const x = (k % 2) * 512;
    const y = Math.floor(k / 2) * 256;
    const tone = rnd(55, 70);
    ctx.fillStyle = `hsl(35,8%,${tone}%)`;
    ctx.fillRect(x, y, 512, 256);
    blotches(ctx, x, y, 512, 256, 30, 0.2);
    for (let s = 0; s < 1500; s++) {
      ctx.fillStyle = `rgba(0,0,0,${rnd(0, 0.15)})`;
      ctx.fillRect(x + rnd(0, 512), y + rnd(0, 256), 2, 2);
    }
    // bevelled border
    ctx.strokeStyle = 'rgba(0,0,0,0.45)';
    ctx.lineWidth = 6;
    ctx.strokeRect(x + 16, y + 16, 480, 224);
    ctx.strokeStyle = 'rgba(255,250,240,0.25)';
    ctx.lineWidth = 2;
    ctx.strokeRect(x + 21, y + 21, 470, 214);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const n = lines.length;
    lines.forEach((t, i) => {
      fitText(ctx, t, 430, n > 1 ? 50 : 64, 'Georgia, "Times New Roman", serif');
      const ty = y + 128 + (i - (n - 1) / 2) * 62;
      ctx.fillStyle = 'rgba(255,250,235,0.35)';
      ctx.fillText(t, x + 257, ty + 2);
      ctx.fillStyle = 'rgba(25,18,12,0.85)';
      ctx.fillText(t, x + 256, ty);
    });
  });
  return toTexture(c, { repeat: false });
}

function roughen(ctx, x, y, w, h, n) {
  ctx.save();
  ctx.globalCompositeOperation = 'destination-out';
  for (let k = 0; k < n; k++) {
    ctx.fillStyle = `rgba(0,0,0,${rnd(0.3, 1)})`;
    ctx.fillRect(x + rnd(0, w), y + rnd(0, h), rnd(1, 3), rnd(1, 3));
  }
  ctx.restore();
}

// Chalk and soot graffiti left by quarrymen and lost visitors: a 4 x 4 atlas.
export const GRAFFITI_COUNT = 16;
export function graffitiAtlas() {
  const [c, ctx] = makeCanvas(1024, 1024);
  const marks = [
    (g) => text(g, 'SORTIE →', 46),
    (g) => text(g, '← SORTIE', 46),
    (g) => cross(g),
    (g) => text(g, 'PERDU', 58),
    (g) => tally(g),
    (g) => text(g, 'J.B. 1924', 44),
    (g) => arrow(g, -Math.PI / 2),
    (g) => text(g, '?', 120),
    (g) => skull(g),
    (g) => text(g, 'NE PAS|ENTRER', 46),
    (g) => text(g, '1871', 64),
    (g) => spiral(g),
    (g) => text(g, 'ICI', 70),
    (g) => arrow(g, 0),
    (g) => text(g, 'H.M.|1793', 52),
    (g) => text(g, '47', 90),
  ];
  function text(g, t, size) {
    const lines = t.split('|');
    g.font = `bold ${size}px "Comic Sans MS", "Segoe Print", cursive`;
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    lines.forEach((l, i) => {
      for (let j = 0; j < 3; j++) g.fillText(l, rnd(-1.5, 1.5), (i - (lines.length - 1) / 2) * size * 1.05 + rnd(-1.5, 1.5));
    });
  }
  function cross(g) {
    g.lineWidth = 9;
    g.beginPath();
    g.moveTo(-60, -60);
    g.lineTo(60, 60);
    g.moveTo(60, -60);
    g.lineTo(-60, 60);
    g.stroke();
    g.beginPath();
    g.arc(0, 0, 90, 0, Math.PI * 2);
    g.lineWidth = 5;
    g.stroke();
  }
  function tally(g) {
    g.lineWidth = 6;
    for (let gr = 0; gr < 2; gr++) {
      const ox = -80 + gr * 90;
      for (let k = 0; k < 4; k++) {
        g.beginPath();
        g.moveTo(ox + k * 16, -40 + rnd(-4, 4));
        g.lineTo(ox + k * 16 + rnd(-4, 4), 40);
        g.stroke();
      }
      g.beginPath();
      g.moveTo(ox - 10, 30);
      g.lineTo(ox + 60, -30);
      g.stroke();
    }
  }
  function arrow(g, ang) {
    g.rotate(ang);
    g.lineWidth = 10;
    g.beginPath();
    g.moveTo(-80, 0);
    g.lineTo(70, 0);
    g.moveTo(35, -35);
    g.lineTo(75, 0);
    g.lineTo(35, 35);
    g.stroke();
  }
  function skull(g) {
    g.lineWidth = 6;
    g.beginPath();
    g.arc(0, -15, 55, Math.PI * 0.8, Math.PI * 2.2);
    g.lineTo(30, 55);
    g.lineTo(-30, 55);
    g.closePath();
    g.stroke();
    g.beginPath();
    g.arc(-20, -10, 13, 0, Math.PI * 2);
    g.arc(20, -10, 13, 0, Math.PI * 2);
    g.fill();
  }
  function spiral(g) {
    g.lineWidth = 6;
    g.beginPath();
    for (let a = 0; a < Math.PI * 7; a += 0.1) g.lineTo(Math.cos(a) * a * 4.5, Math.sin(a) * a * 4.5);
    g.stroke();
  }
  marks.forEach((draw, k) => {
    const x = (k % 4) * 256;
    const y = Math.floor(k / 4) * 256;
    const soot = k % 3 === 1;
    ctx.save();
    ctx.translate(x + 128, y + 128);
    ctx.rotate(rnd(-0.12, 0.12));
    const col = soot ? 'rgba(10,8,6,0.85)' : 'rgba(235,230,215,0.8)';
    ctx.fillStyle = ctx.strokeStyle = col;
    ctx.lineCap = 'round';
    draw(ctx);
    ctx.restore();
    roughen(ctx, x, y, 256, 256, 2500);
  });
  return toTexture(c, { repeat: false });
}

export function cobwebTexture() {
  const S = 256;
  const [c, ctx] = makeCanvas(S, S);
  ctx.strokeStyle = 'rgba(230,230,220,0.55)';
  ctx.lineWidth = 1.2;
  const spokes = 9;
  const ends = [];
  for (let k = 0; k <= spokes; k++) {
    const a = (k / spokes) * (Math.PI / 2);
    const r = S * rnd(0.85, 1.0);
    ends.push([Math.cos(a), Math.sin(a), r]);
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
    ctx.stroke();
  }
  for (let ring = 1; ring < 12; ring++) {
    const rr = ring * 19 + rnd(-3, 3);
    ctx.beginPath();
    ends.forEach(([dx, dy], k) => {
      const x = dx * rr;
      const y = dy * rr;
      if (k === 0) ctx.moveTo(x, y);
      else {
        const [px, py] = ends[k - 1];
        const mx = ((px + dx) / 2) * rr * 0.9;
        const my = ((py + dy) / 2) * rr * 0.9;
        ctx.quadraticCurveTo(mx, my, x, y);
      }
    });
    ctx.lineWidth = 0.9;
    ctx.stroke();
  }
  // a few broken dangling strands
  for (let k = 0; k < 5; k++) {
    ctx.beginPath();
    const x = rnd(40, 200);
    const y = rnd(40, 200);
    ctx.moveTo(x, y);
    ctx.quadraticCurveTo(x + rnd(-20, 20), y + 30, x + rnd(-10, 10), y + rnd(40, 70));
    ctx.stroke();
  }
  return toTexture(c, { repeat: false });
}

// The black guide line quarrymen drew along the ceiling with candle smoke.
export function sootLineTexture() {
  const [c, ctx] = makeCanvas(64, 256);
  for (let y = 0; y < 256; y += 2) {
    const w = rnd(10, 18);
    const x = 32 + Math.sin(y * 0.05) * 3 + rnd(-1, 1);
    const g = ctx.createLinearGradient(x - w, 0, x + w, 0);
    g.addColorStop(0, 'rgba(0,0,0,0)');
    g.addColorStop(0.5, `rgba(0,0,0,${rnd(0.6, 0.9)})`);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.fillRect(x - w, y, w * 2, 2);
  }
  const t = toTexture(c);
  t.wrapS = THREE.ClampToEdgeWrapping;
  return t;
}

// A numbered chalk mark the player scratches onto a wall.
export function chalkMarkTexture(n) {
  const [c, ctx] = makeCanvas(256, 256);
  ctx.translate(128, 110);
  ctx.rotate(rnd(-0.15, 0.15));
  ctx.strokeStyle = ctx.fillStyle = 'rgba(245,242,230,0.95)';
  ctx.lineCap = 'round';
  ctx.lineWidth = 11;
  ctx.beginPath();
  ctx.moveTo(-55, -55);
  ctx.lineTo(55, 55);
  ctx.moveTo(55, -55);
  ctx.lineTo(-55, 55);
  ctx.stroke();
  ctx.font = 'bold 54px "Comic Sans MS", "Segoe Print", cursive';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(String(n), 0, 105);
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  roughen(ctx, 0, 0, 256, 256, 3000);
  return toTexture(c, { repeat: false });
}

export function brickTextures() {
  return stoneBlocks({ size: 256, rowH: 16, minW: 34, maxW: 40, mortar: 3, hue: [8, 20], sat: [25, 40], light: [20, 32], grout: '#1a1410' });
}

// Vertical oak planks for old doors.
export function doorTexture() {
  const [c, ctx] = makeCanvas(256, 512);
  const planks = 5;
  for (let k = 0; k < planks; k++) {
    const x = (k * 256) / planks;
    ctx.fillStyle = `hsl(28,${rnd(30, 45)}%,${rnd(14, 22)}%)`;
    ctx.fillRect(x, 0, 256 / planks, 512);
    for (let g = 0; g < 14; g++) {
      ctx.strokeStyle = `rgba(0,0,0,${rnd(0.1, 0.35)})`;
      ctx.lineWidth = rnd(0.5, 2);
      ctx.beginPath();
      let gx = x + rnd(2, 256 / planks - 2);
      ctx.moveTo(gx, 0);
      for (let y = 0; y <= 512; y += 32) {
        gx += rnd(-1.5, 1.5);
        ctx.lineTo(gx, y);
      }
      ctx.stroke();
    }
    ctx.fillStyle = 'rgba(0,0,0,0.6)';
    ctx.fillRect(x, 0, 3, 512);
  }
  blotches(ctx, 0, 0, 256, 512, 40, 0.3);
  // rot creeping up from the floor
  const g = ctx.createLinearGradient(0, 512, 0, 380);
  g.addColorStop(0, 'rgba(10,8,4,0.8)');
  g.addColorStop(1, 'rgba(10,8,4,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 380, 256, 132);
  return toTexture(c);
}

// Tileable normal map of small, overlapping ripples for still cave water.
export function waterNormalTexture() {
  const N = 256;
  const h = new Float32Array(N * N);
  const waves = Array.from({ length: 14 }, () => ({
    kx: Math.round(rnd(-6, 6)),
    kz: Math.round(rnd(-6, 6)) || 1,
    a: rnd(0.3, 1),
    p: rnd(0, Math.PI * 2),
  }));
  for (let z = 0; z < N; z++)
    for (let x = 0; x < N; x++) {
      let v = 0;
      for (const w of waves) v += (w.a * Math.sin(((w.kx * x + w.kz * z) / N) * Math.PI * 2 + w.p)) / (Math.abs(w.kx) + Math.abs(w.kz));
      h[z * N + x] = v;
    }
  const [c, ctx] = makeCanvas(N, N);
  const img = ctx.createImageData(N, N);
  for (let z = 0; z < N; z++)
    for (let x = 0; x < N; x++) {
      const dx = h[z * N + ((x + 1) % N)] - h[z * N + ((x + N - 1) % N)];
      const dz = h[((z + 1) % N) * N + x] - h[((z + N - 1) % N) * N + x];
      const nx = -dx * 6;
      const nz = -dz * 6;
      const l = Math.hypot(nx, nz, 1);
      const o = (z * N + x) * 4;
      img.data[o] = (nx / l) * 127 + 128;
      img.data[o + 1] = (nz / l) * 127 + 128;
      img.data[o + 2] = (1 / l) * 127 + 128;
      img.data[o + 3] = 255;
    }
  ctx.putImageData(img, 0, 0);
  return toTexture(c, { srgb: false });
}
