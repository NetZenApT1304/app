// Procedural catacomb layout on a tile grid.
// A maze of cw x ch cells becomes a (2cw+1) x (2ch+1) tile grid where 1 = wall, 0 = open.

export function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const DIRS = [
  [1, 0],
  [-1, 0],
  [0, 1],
  [0, -1],
];

export function bfs(grid, GW, GH, si, sj, out) {
  const dist = out || new Int32Array(GW * GH);
  dist.fill(-1);
  const queue = new Int32Array(GW * GH);
  let head = 0;
  let tail = 0;
  const s = sj * GW + si;
  if (grid[s] !== 0) return dist;
  dist[s] = 0;
  queue[tail++] = s;
  while (head < tail) {
    const c = queue[head++];
    const ci = c % GW;
    const cj = (c - ci) / GW;
    for (const [dx, dy] of DIRS) {
      const ni = ci + dx;
      const nj = cj + dy;
      if (ni < 0 || nj < 0 || ni >= GW || nj >= GH) continue;
      const n = nj * GW + ni;
      if (grid[n] !== 0 || dist[n] !== -1) continue;
      dist[n] = dist[c] + 1;
      queue[tail++] = n;
    }
  }
  return dist;
}

export function generateLevel(cw, ch, rng, opts = {}) {
  const { loopChance = 0.1, rooms = 1, relics = 4, flasks = 4 } = opts;
  const GW = 2 * cw + 1;
  const GH = 2 * ch + 1;
  const grid = new Uint8Array(GW * GH).fill(1);
  const id = (i, j) => j * GW + i;

  // Recursive backtracker
  const visited = new Uint8Array(cw * ch);
  const stack = [[0, 0]];
  visited[0] = 1;
  grid[id(1, 1)] = 0;
  while (stack.length) {
    const [cx, cy] = stack[stack.length - 1];
    const options = DIRS.filter(([dx, dy]) => {
      const nx = cx + dx;
      const ny = cy + dy;
      return nx >= 0 && ny >= 0 && nx < cw && ny < ch && !visited[ny * cw + nx];
    });
    if (!options.length) {
      stack.pop();
      continue;
    }
    const [dx, dy] = options[Math.floor(rng() * options.length)];
    const nx = cx + dx;
    const ny = cy + dy;
    visited[ny * cw + nx] = 1;
    grid[id(2 * cx + 1 + dx, 2 * cy + 1 + dy)] = 0;
    grid[id(2 * nx + 1, 2 * ny + 1)] = 0;
    stack.push([nx, ny]);
  }

  // Knock out a few extra walls so there are loops (escape routes from wraiths)
  for (let j = 1; j < GH - 1; j++) {
    for (let i = 1; i < GW - 1; i++) {
      if (grid[id(i, j)] !== 1) continue;
      const between = (i % 2 === 0 && j % 2 === 1) || (i % 2 === 1 && j % 2 === 0);
      if (between && rng() < loopChance) grid[id(i, j)] = 0;
    }
  }

  // Burial chambers: 2x2 cell blocks fully opened into a 3x3 tile room
  const roomList = [];
  for (let r = 0, tries = 0; r < rooms && tries < 60; tries++) {
    const cx = Math.floor(rng() * (cw - 1));
    const cy = Math.floor(rng() * (ch - 1));
    if (cx <= 1 && cy <= 1) continue; // keep the start corridor
    const ci = 2 * cx + 2;
    const cj = 2 * cy + 2;
    if (roomList.some((o) => Math.abs(o.ci - ci) < 6 && Math.abs(o.cj - cj) < 6)) continue;
    for (let j = cj - 1; j <= cj + 1; j++) for (let i = ci - 1; i <= ci + 1; i++) grid[id(i, j)] = 0;
    roomList.push({ ci, cj });
    r++;
  }

  const start = { i: 1, j: 1 };
  const dist = bfs(grid, GW, GH, start.i, start.j);

  const isRoomTile = (i, j) => roomList.some((o) => Math.abs(o.ci - i) <= 1 && Math.abs(o.cj - j) <= 1);
  const openNeighbours = (i, j) =>
    DIRS.reduce((n, [dx, dy]) => n + (grid[id(i + dx, j + dy)] === 0 ? 1 : 0), 0);

  const cellTiles = [];
  const deadEnds = [];
  for (let cy = 0; cy < ch; cy++) {
    for (let cx = 0; cx < cw; cx++) {
      const i = 2 * cx + 1;
      const j = 2 * cy + 1;
      if (grid[id(i, j)] !== 0 || isRoomTile(i, j)) continue;
      const t = { i, j, d: dist[id(i, j)] };
      cellTiles.push(t);
      if (openNeighbours(i, j) === 1 && !(i === start.i && j === start.j)) deadEnds.push(t);
    }
  }

  // Exit: the furthest dead end (or furthest cell)
  const byDist = (a, b) => b.d - a.d;
  deadEnds.sort(byDist);
  cellTiles.sort(byDist);
  const exit = deadEnds[0] || cellTiles[0];
  const used = new Set([id(exit.i, exit.j), id(start.i, start.j)]);
  const far = (a, b, min) => Math.abs(a.i - b.i) + Math.abs(a.j - b.j) >= min;

  const relicSpots = [];
  const pickFrom = (list, count, minSep, minDist, out) => {
    for (const t of list) {
      if (out.length >= count) break;
      if (used.has(id(t.i, t.j)) || t.d < minDist) continue;
      if (!out.every((o) => far(o, t, minSep)) || !far(t, exit, 3)) continue;
      out.push(t);
      used.add(id(t.i, t.j));
    }
  };
  pickFrom(deadEnds, relics, 6, 4, relicSpots);
  pickFrom(deadEnds, relics, 3, 3, relicSpots);
  pickFrom(cellTiles, relics, 4, 3, relicSpots);
  pickFrom(cellTiles, relics, 0, 1, relicSpots);

  const flaskSpots = [];
  const shuffled = cellTiles.slice().sort(() => rng() - 0.5);
  pickFrom(shuffled, flasks, 4, 4, flaskSpots);
  pickFrom(shuffled, flasks, 0, 2, flaskSpots);

  const spareDeadEnds = deadEnds.filter((t) => !used.has(id(t.i, t.j)));

  return { GW, GH, grid, start, exit, relics: relicSpots, flasks: flaskSpots, rooms: roomList, dist, deadEnds: spareDeadEnds };
}
