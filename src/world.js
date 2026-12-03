// Infinite, deterministic catacomb layout.
//
// The world is an endless grid of chunks. Each chunk is a C x C cell maze laid out on an
// S x S tile grid (S = 2C). A chunk owns its west column (x = 0) and north row (z = 0) of tiles,
// so the wall between two chunks belongs to exactly one of them and no coordination is needed.
// Every chunk opens at least one door in its west and north walls, and every chunk's maze is
// internally connected, so the whole infinite network is connected.
//
// Everything is derived from (seed, chunk coords) so a chunk always regenerates identically:
// walk away, come back, and the same skulls are in the same places.

export const C = 5; // cells per chunk side
export const S = 2 * C; // tiles per chunk side
export const TS = 2.5; // tile size in metres
export const WH = 3.3; // height of the vault crown
export const SPRING = 2.55; // height where the vault springs from the walls
export const LOW_DROP = 0.95; // how far the vault sinks in a cramped chamber (crown 2.35 m, springing 1.6 m)

// Barrel-vault profile: ceiling height at lateral offset u from a corridor's centre line.
const VR = ((TS / 2) ** 2 + (WH - SPRING) ** 2) / (2 * (WH - SPRING));
const VCY = WH - VR;
export function vaultA(u) {
  const c = Math.min(Math.abs(u), TS / 2);
  return VCY + Math.sqrt(VR * VR - c * c);
}

export const STYLES = ['ossuary', 'quarry', 'roman', 'crypt'];

export const STYLE_PARAMS = {
  ossuary: { straight: 0.45, loops: 0.12, rooms: 0.6, roomTypes: ['rotunda', 'shrine', 'lamp', 'monument', 'rotunda'] },
  quarry: { straight: 0.75, loops: 0.2, rooms: 0.4, roomTypes: ['rubble', 'well', 'rubble', 'shrine'] },
  roman: { straight: 0.3, loops: 0.08, rooms: 0.5, roomTypes: ['chapel', 'shrine', 'well', 'sarcophagus'] },
  crypt: { straight: 0.55, loops: 0.1, rooms: 0.6, roomTypes: ['sarcophagus', 'chapel', 'monument', 'lamp', 'sarcophagus'] },
};

// Some chambers are cramped and low, others have filled with water. Odds per district style.
const MOODS = {
  ossuary: { tight: 0.25, flooded: 0.15 },
  quarry: { tight: 0.3, flooded: 0.35 },
  roman: { tight: 0.25, flooded: 0.25 },
  crypt: { tight: 0.22, flooded: 0.22 },
};

const DISTRICT_NAMES = {
  ossuary: ['Ossuary of Saint Éloi', 'Ossuary of the Innocents', 'Ossuary of Saint Laurent', 'Charnel of Saint Benoît', 'Ossuary of the Holy Martyrs', 'Bone Hall of Saint Médard'],
  quarry: ['Old Quarry of Montsouris', 'Gallery of the Quarrymen', 'Limestone Workings', 'The Flooded Drifts', 'Quarry of the Black Line', 'Galleries of Port-Mahon'],
  roman: ['Hypogeum of Aurelius', 'Galleries of the Faithful', 'Hypogeum of Saint Calixte', 'Niches of the Forgotten', 'Catacomb of Priscilla', 'Hypogeum of the Vine'],
  crypt: ['Crypt of the Valmont Family', 'Crypt of the Brothers', 'Undercroft of Saint Sulpice', 'Crypt of the Bishops', 'Vaults of the Order', 'Crypt of the Lost Abbey'],
};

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
  [0, 1],
  [-1, 0],
  [0, -1],
];

export class World {
  constructor(seed) {
    this.seed = seed >>> 0;
    this.cache = new Map();
  }

  hash(a, b, c = 0) {
    let h = this.seed ^ 0x9e3779b9;
    h = Math.imul(h ^ (a | 0), 0x85ebca6b);
    h ^= h >>> 13;
    h = Math.imul(h ^ (b | 0), 0xc2b2ae35);
    h ^= h >>> 16;
    h = Math.imul(h ^ (c | 0), 0x27d4eb2f);
    h ^= h >>> 15;
    h = Math.imul(h, 0x165667b1);
    h ^= h >>> 13;
    return h >>> 0;
  }

  // Districts span 2x2 chunks so each architectural style covers a sizeable area.
  district(cx, cz) {
    const dx = Math.floor(cx / 2);
    const dz = Math.floor(cz / 2);
    const h = this.hash(dx, dz, 99);
    const style = dx === 0 && dz === 0 ? 'ossuary' : STYLES[h % STYLES.length];
    const names = DISTRICT_NAMES[style];
    return { id: `${dx},${dz}`, style, name: names[(h >>> 8) % names.length] };
  }

  chunk(cx, cz) {
    const key = `${cx},${cz}`;
    let c = this.cache.get(key);
    if (!c) {
      c = this._generate(cx, cz);
      this.cache.set(key, c);
      if (this.cache.size > 4000) {
        // forget the oldest layouts; they regenerate identically if needed
        let n = 0;
        for (const k of this.cache.keys()) {
          this.cache.delete(k);
          if (++n > 1500) break;
        }
      }
    }
    return c;
  }

  isWall(gx, gz) {
    const cx = Math.floor(gx / S);
    const cz = Math.floor(gz / S);
    const c = this.chunk(cx, cz);
    return c.grid[(gz - cz * S) * S + (gx - cx * S)] === 1;
  }

  // Height of the vaulted ceiling at a world position. Each open tile takes the highest of the
  // barrel vaults running through its open sides, which keeps neighbouring tiles seamless.
  ceilingAt(x, z) {
    const i = Math.round(x / TS);
    const j = Math.round(z / TS);
    return this.vaultHeight(i, j, x - i * TS, z - j * TS);
  }

  // The chamber (if any) that contains tile (i, j).
  roomAt(i, j) {
    const cx = Math.floor(i / S);
    const cz = Math.floor(j / S);
    const r = this.chunk(cx, cz).rooms[0];
    if (!r) return null;
    const lx = i - cx * S - r.x0;
    const lz = j - cz * S - r.z0;
    return lx >= 0 && lz >= 0 && lx < r.size && lz < r.size ? r : null;
  }

  ceilDrop(i, j) {
    const r = this.roomAt(i, j);
    return r && r.mood === 'tight' ? LOW_DROP : 0;
  }

  // Water surface height at a world position (0 where the floor is dry).
  waterAt(x, z) {
    const r = this.roomAt(Math.round(x / TS), Math.round(z / TS));
    return r && r.mood === 'flooded' ? r.water : 0;
  }

  vaultHeight(i, j, u, v) {
    return this._vault(i, j, u, v) - this.ceilDrop(i, j);
  }

  _vault(i, j, u, v) {
    const alongZ = !this.isWall(i, j - 1) || !this.isWall(i, j + 1);
    const alongX = !this.isWall(i - 1, j) || !this.isWall(i + 1, j);
    let h = -Infinity;
    if (alongZ) h = vaultA(u);
    if (alongX) h = Math.max(h, vaultA(v));
    return h === -Infinity ? vaultA(u) : h;
  }

  tileOf(x, z) {
    return { i: Math.round(x / TS), j: Math.round(z / TS) };
  }

  _generate(cx, cz) {
    const rng = mulberry32(this.hash(cx, cz, 1));
    const district = this.district(cx, cz);
    const P = STYLE_PARAMS[district.style];
    const grid = new Uint8Array(S * S).fill(1);
    const id = (x, z) => z * S + x;

    // Recursive backtracker with a bias for carrying straight on (long galleries in quarries)
    const visited = new Uint8Array(C * C);
    const sa = Math.floor(rng() * C);
    const sb = Math.floor(rng() * C);
    const stack = [[sa, sb, -1]];
    visited[sb * C + sa] = 1;
    grid[id(2 * sa + 1, 2 * sb + 1)] = 0;
    while (stack.length) {
      const [a, b, last] = stack[stack.length - 1];
      const opts = [];
      for (let k = 0; k < 4; k++) {
        const na = a + DIRS[k][0];
        const nb = b + DIRS[k][1];
        if (na >= 0 && nb >= 0 && na < C && nb < C && !visited[nb * C + na]) opts.push(k);
      }
      if (!opts.length) {
        stack.pop();
        continue;
      }
      const k = last >= 0 && opts.includes(last) && rng() < P.straight ? last : opts[Math.floor(rng() * opts.length)];
      const na = a + DIRS[k][0];
      const nb = b + DIRS[k][1];
      visited[nb * C + na] = 1;
      grid[id(2 * a + 1 + DIRS[k][0], 2 * b + 1 + DIRS[k][1])] = 0;
      grid[id(2 * na + 1, 2 * nb + 1)] = 0;
      stack.push([na, nb, k]);
    }

    // Extra openings make loops, which is what makes a labyrinth confusing
    for (let z = 1; z < S; z++) {
      for (let x = 1; x < S; x++) {
        if (grid[id(x, z)] !== 1) continue;
        const between = (x % 2 === 0 && z % 2 === 1) || (x % 2 === 1 && z % 2 === 0);
        if (between && rng() < P.loops) grid[id(x, z)] = 0;
      }
    }

    // Doors through the west and north walls into neighbouring chunks
    const doors = (count) => {
      const picks = new Set();
      while (picks.size < count) picks.add(Math.floor(rng() * C));
      return [...picks];
    };
    for (const b of doors(1 + (rng() < 0.45 ? 1 : 0))) grid[id(0, 2 * b + 1)] = 0;
    for (const a of doors(1 + (rng() < 0.45 ? 1 : 0))) grid[id(2 * a + 1, 0)] = 0;

    // Chambers
    const rooms = [];
    if (rng() < P.rooms) {
      const n = rng() < 0.35 ? 3 : 2;
      const a = Math.floor(rng() * (C - n + 1));
      const b = Math.floor(rng() * (C - n + 1));
      const x0 = 2 * a + 1;
      const z0 = 2 * b + 1;
      const size = 2 * n - 1;
      for (let z = z0; z < z0 + size; z++) for (let x = x0; x < x0 + size; x++) grid[id(x, z)] = 0;
      const room = { x0, z0, size, type: P.roomTypes[Math.floor(rng() * P.roomTypes.length)], columns: n === 3, turned: rng() < 0.5, mood: 'normal', water: 0 };
      // Moods come from their own random stream so the maze itself is unchanged by them.
      const mr = mulberry32(this.hash(cx, cz, 5));
      const odds = MOODS[district.style];
      const floodOdds = district.name.includes('Flooded') ? 0.8 : odds.flooded;
      const roll = mr();
      if (roll < odds.tight) {
        room.mood = 'tight';
        room.type = 'cramped';
        room.columns = false;
      } else if (roll < odds.tight + floodOdds) {
        room.mood = 'flooded';
        room.water = 0.14 + mr() * 0.14;
      }
      rooms.push(room);
    }

    return { cx, cz, key: `${cx},${cz}`, style: district.style, district, grid, rooms };
  }
}
