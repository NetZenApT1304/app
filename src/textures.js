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
