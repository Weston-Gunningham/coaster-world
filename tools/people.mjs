// Little people, drawn once for every zoom level. A tiny ray caster looks at a doll made of balls and sausages and writes which part each pixel is,
// and how light it is; the game paints the parts in. Bodies and heads are kept apart so that hats and hair do not multiply the sheet.
import { writeFileSync } from 'node:fs';
import { Img } from './px.mjs';
const TILES = [10, 16, 24, 32, 48, 64, 96], TALL = 0.60, P = Math.PI / 6, C = Math.cos(P), S = Math.sin(P);
const SKIN = 1, HAIR = 2, SHIRT = 3, LEGS = 4, SHOE = 5, HAT = 6, ITEM = 7, EYE = 8, PALE = 9, BAND = 10;
const L = (() => { const v = [-0.41, 0.86, 0.58], n = Math.hypot(...v); return v.map(a => a / n); })();
// parts: [kind, id, ax,ay,az, bx,by,bz, r] sausage | ball with squash
const cap = (id, a, b, r) => ({ id, a, b, r }), ball = (id, p, r, k = [1, 1, 1]) => ({ id, p, r, k });
function dist(q, x, y, z) {
  if (q.p) { const dx = (x - q.p[0]) / q.k[0], dy = (y - q.p[1]) / q.k[1], dz = (z - q.p[2]) / q.k[2]; return (Math.sqrt(dx * dx + dy * dy + dz * dz) - q.r) * Math.min(q.k[0], q.k[1], q.k[2]); }
  const [ax, ay, az] = q.a, ux = q.b[0] - ax, uy = q.b[1] - ay, uz = q.b[2] - az, vx = x - ax, vy = y - ay, vz = z - az; let t = (vx * ux + vy * uy + vz * uz) / (ux * ux + uy * uy + uz * uz + 1e-9); t = t < 0 ? 0 : t > 1 ? 1 : t;
  const dx = vx - ux * t, dy = vy - uy * t, dz = vz - uz * t; return Math.sqrt(dx * dx + dy * dy + dz * dz) - q.r;
}
// a doll. fat: thickens thin limbs when pixels are large
function doll(f, fat, child) {
  const o = [], k = child ? 0.80 : 1, hip = 0.30 * k, sh = 0.60 * k, m = { bob: 0, legs: [0, 0], arms: [[0, 0], [0, 0]], lean: 0, sit: 0, item: null, sway: 0, ...f };
  const y0 = m.bob - (m.sit ? 0.10 * k : 0), sx = m.sway, lz = m.lean;
  for (const s of [-1, 1]) {
    const a = m.legs[(s + 1) / 2], x = s * 0.068; let foot = m.sit ? [x, 0.06, 0.20 * k] : [x, 0.055 + Math.max(0, -Math.cos(a.ph ?? 0)) * (a.lift ?? 0), Math.sin(a.sw ?? 0) * 0.24 * k];
    if (m.sit) { o.push(cap(LEGS, [x, hip + y0, 0], [x, hip + y0 - 0.02, 0.17 * k], 0.058 + fat), cap(LEGS, [x, hip + y0 - 0.02, 0.17 * k], [x, 0.06, 0.18 * k], 0.052 + fat)); }
    else o.push(cap(LEGS, [x, hip + y0, 0], foot, 0.060 + fat));
    o.push(ball(SHOE, [foot[0], foot[1] - 0.012, foot[2] + 0.03], 0.062 + fat * 0.7, [0.9, 0.72, 1.35]));
    // arms: swing forward, and how far up at the side
    const [sw, up] = m.arms[(s + 1) / 2], len = 0.25 * k, sx0 = s * (0.150 + fat * 0.4), ax = Math.sin(up) * s, ay = -Math.cos(up) * Math.cos(sw), az = Math.sin(sw) * Math.cos(up * 0.6);
    const a0 = [sx0 + sx * 0.8, sh + y0 - 0.05, lz * 0.8], h = [a0[0] + ax * len, a0[1] + ay * len, a0[2] + az * len], mid = [a0[0] + ax * len * 0.62, a0[1] + ay * len * 0.62, a0[2] + az * len * 0.62];
    o.push(cap(SHIRT, a0, mid, 0.047 + fat * 0.7), cap(SKIN, mid, h, 0.042 + fat * 0.7));
    if (m.item && m.item.hand === s) for (const q of m.item.make(h)) o.push(q);
  }
  o.push(cap(SHIRT, [sx * 0.2, hip + y0 + 0.045, 0], [sx * 0.8, sh + y0 - 0.075, lz * 0.8], 0.118 + fat * 0.6));
  return { parts: o, head: [sx, sh + y0 + 0.155, lz * 1.1 + 0.012] };
}
const walk = (n, extra = {}) => Array.from({ length: 6 }, (_, i) => { const t = i / 6 * Math.PI * 2, a = Math.sin(t) * 0.75; return { bob: Math.abs(Math.cos(t)) * 0.022, legs: [{ sw: a, ph: t + Math.PI / 2, lift: 0.05 }, { sw: -a, ph: t - Math.PI / 2, lift: 0.05 }], arms: [[-a * 0.9, 0.12], [extra.item ? 1.5 : a * 0.9, 0.12]], ...extra }; });
const up = Math.PI * 0.86, stick = (id, x, y, z, r) => h => [cap(id, [h[0], h[1] - y * 0.3, h[2]], [h[0] + x, h[1] + y, h[2] + z], r)];
const broom = (s) => ({ hand: 1, make: h => [cap(BAND, [h[0], h[1] + 0.16, h[2] - 0.05], [h[0] + 0.02, 0.10, h[2] + s], 0.020), ball(ITEM, [h[0] + 0.02, 0.06, h[2] + s + 0.03], 0.085, [1.2, 0.6, 0.7])] });
const FRAMES = [
  { arms: [[0.05, 0.10], [0.05, 0.10]] }, ...walk(6),
  { sit: 1, arms: [[0.7, 0.1], [0.7, 0.1]] },
  { arms: [[0, up], [0, up]] }, { bob: 0.05, arms: [[0, up - 0.35], [0, up - 0.35]], legs: [{ sw: 0.2 }, { sw: -0.2 }] },
  { lean: 0.16, bob: -0.05, arms: [[0.9, 0.1], [0.9, 0.1]] },
  { arms: [[1.0, 0.05], [0.8, 0.05]], item: broom(0.16), lean: 0.03 }, { arms: [[0.8, 0.05], [1.1, 0.05]], item: broom(0.30), lean: 0.05 },
  { bob: -0.05, lean: 0.08, arms: [[0.6, 0.2], [2.0, 0.1]], item: { hand: 1, make: stick(BAND, 0.03, 0.17, 0.05, 0.032) } }, { bob: -0.05, lean: 0.10, arms: [[0.6, 0.2], [1.1, 0.1]], item: { hand: 1, make: stick(BAND, 0.02, 0.06, 0.18, 0.032) } },
  { sway: 0.05, arms: [[0, up], [0, 0.7]], legs: [{ sw: 0 }, { sw: 0.5 }] }, { bob: 0.05, arms: [[0, 1.5], [0, 1.5]] }, { sway: -0.05, arms: [[0, 0.7], [0, up]], legs: [{ sw: 0.5 }, { sw: 0 }] }, { bob: 0.05, arms: [[1.2, 0.8], [1.2, 0.8]] },
  ...walk(6, { item: { hand: 1, make: h => [ball(ITEM, [h[0] - 0.02, h[1] + 0.055, h[2] + 0.02], 0.062)] } }),
];
const HR = 0.178; // heads: short hair, long hair, cap, sun hat, party hat, sweeper's cap, mechanic's helmet, jester, guard
const base = [ball(SKIN, [0, 0, 0], HR, [1, 1.02, 0.98]), ball(EYE, [-0.066, 0.012, HR * 0.93], 0.026), ball(EYE, [0.066, 0.012, HR * 0.93], 0.026)];
const short = [ball(HAIR, [0, 0.040, -0.030], HR * 1.06, [1, 1, 0.98])], long = [...short, ball(HAIR, [0, -0.09, -0.085], HR * 0.92, [1.02, 1.1, 0.62])];
const HEADS = [short, long,
  [...short, ball(HAT, [0, 0.075, -0.01], HR * 1.03, [1.02, 0.86, 1.02]), ball(HAT, [0, 0.055, 0.15], 0.105, [1.1, 0.3, 1.1])],
  [...short, ball(HAT, [0, 0.085, 0], 0.285, [1, 0.17, 1]), ball(HAT, [0, 0.12, 0], HR * 0.86, [1, 0.85, 1]), ball(BAND, [0, 0.105, 0], HR * 0.95, [1.02, 0.3, 1.02])],
  [...short, cap(HAT, [0, 0.13, 0], [0, 0.19, 0], 0.105), cap(HAT, [0, 0.19, 0], [0, 0.27, 0], 0.062), ball(PALE, [0, 0.32, 0], 0.048)],
  [...short, ball(HAT, [0, 0.075, -0.01], HR * 1.03, [1.02, 0.86, 1.02]), ball(HAT, [0, 0.055, 0.15], 0.105, [1.1, 0.3, 1.1])],
  [ball(HAT, [0, 0.065, 0], HR * 1.14, [1, 0.95, 1.05]), ball(HAT, [0, 0.03, 0.05], 0.235, [1, 0.2, 1.05])],
  [cap(HAT, [-0.05, 0.10, 0], [-0.20, 0.20, 0], 0.085), cap(BAND, [0.05, 0.10, 0], [0.20, 0.20, 0], 0.085), ball(PALE, [-0.27, 0.17, 0], 0.048), ball(PALE, [0.27, 0.17, 0], 0.048), ball(HAIR, [0, 0.03, -0.04], HR * 1.02)],
  [...short, ball(HAT, [0, 0.10, 0], HR * 1.05, [1.08, 0.66, 1.08]), ball(BAND, [0, 0.055, 0.14], 0.11, [1.2, 0.3, 1.0])],
].map(h => [...h, ...base]);
function shoot(parts, turn, w, h, foot, ppu, ss) {
  const px = new Uint8Array(w * h * 2), ct = Math.cos(turn), st = Math.sin(turn);
  const bound = 0.75;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const n = {}; let hit = 0, light = 0;
    for (let j = 0; j < ss; j++) for (let i = 0; i < ss; i++) {
      const u = (x + (i + 0.5) / ss - w / 2) / ppu / TALL, v = (h - foot - y - (j + 0.5) / ss) / ppu / TALL;
      // start of the ray, then turn the doll instead of the camera
      let ox = u, oy = v * C + 2 * S, oz = -v * S + 2 * C, dy = -S, dz = -C; let t = 2 - bound - 0.3, id = 0;
      const X = (ox) * ct - 0, Z0 = -ox * st; // x' = x cos - z sin, z' = x sin + z cos with the sign that faces the front to +z at turn 0
      for (let k = 0; k < 26; k++) {
        const wx = ox, wy = oy + dy * t, wz = oz + dz * t, lx = wx * ct - wz * st, lz = wx * st + wz * ct; let m = 9;
        for (const q of parts) { const d = dist(q, lx, wy, lz); if (d < m) { m = d; id = q.id; } }
        if (m < 0.006) { const e = 0.012, f = (a, b, c) => { let m2 = 9; for (const q of parts) { const d = dist(q, a, b, c); if (d < m2) m2 = d; } return m2; };
          let nx = f(lx + e, wy, lz) - f(lx - e, wy, lz), ny = f(lx, wy + e, lz) - f(lx, wy - e, lz), nz = f(lx, wy, lz + e) - f(lx, wy, lz - e); const l = Math.hypot(nx, ny, nz) || 1; nx /= l; ny /= l; nz /= l;
          const rx = nx * ct + nz * st, rz = -nx * st + nz * ct; light += rx * L[0] + ny * L[1] + rz * L[2]; hit++; n[id] = (n[id] || 0) + (id === EYE ? 1.7 : 1); id = -1; break; }
        t += m; if (t > 2 + bound + 0.4) break;
      }
    }
    if (hit < ss * ss * 0.42) continue;
    let best = 0, top = 0; for (const k in n) if (n[k] > top) { top = n[k]; best = +k; }
    const a = light / hit, sh = a > 0.80 ? 3 : a > 0.42 ? 2 : a > 0.05 ? 1 : 0; px[(y * w + x) * 2] = best; px[(y * w + x) * 2 + 1] = sh + 1;
  }
  // a darker right and lower edge makes them stand off the ground
  if (ppu > 14) { const c = px.slice(); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = (y * w + x) * 2; if (!c[i]) continue; const r = x + 1 < w ? c[i + 2] : 0, d = y + 1 < h ? c[i + w * 2] : 0; if (!r || !d) px[i + 1] = Math.max(1, px[i + 1] - 1); } }
  return px;
}
const W = 1024, sheet = new Uint8Array(W * 2048 * 4), info = { frames: FRAMES.length, sizes: [], head: [] }; let Y = 0;
const put = (c, w, h, x0, y0) => { for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = (y * w + x) * 2; if (!c[i]) continue; const o = ((y0 + y) * W + x0 + x) * 4; sheet[o] = c[i] * 16; sheet[o + 1] = c[i + 1] * 48; sheet[o + 2] = 0; sheet[o + 3] = 255; } };
for (const child of [0, 1]) for (const f of FRAMES) info.head.push(doll(f, 0, child).head.map(v => +(v * TALL).toFixed(4)));
for (const T of TILES) {
  const ppu = T / Math.SQRT2, unit = ppu * TALL, ss = T >= 64 ? 3 : 4, fat = Math.max(0, 0.16 / unit - 0.008), w = Math.ceil(unit * 0.84 / 2) * 2 + 2, h = Math.ceil(unit * 0.92) + 2, foot = Math.ceil(unit * 0.10) + 1;
  const hw = Math.ceil(unit * 0.66 / 2) * 2 + 1, hh = Math.ceil(unit * 0.66), hf = Math.floor(hh * 0.40), per = Math.floor(W / w), row = { T, w, h, foot, hw, hh, hf, y: Y, per, hy: 0 }; let n = 0;
  for (const child of [0, 1]) for (let f = 0; f < FRAMES.length; f++) for (let d = 0; d < 4; d++) { const c = shoot(doll(FRAMES[f], fat, child).parts, (45 + d * 90) * Math.PI / 180, w, h, foot, ppu, ss); put(c, w, h, (n % per) * w, Y + Math.floor(n / per) * h); n++; }
  Y += Math.ceil(n / per) * h; row.hy = Y; n = 0; row.hper = Math.floor(W / hw);
  for (const H of HEADS) for (let d = 0; d < 4; d++) { const c = shoot(H, (45 + d * 90) * Math.PI / 180, hw, hh, hf, ppu, ss); put(c, hw, hh, (n % row.hper) * hw, Y + Math.floor(n / row.hper) * hh); n++; }
  Y += Math.ceil(n / row.hper) * hh; info.sizes.push(row);
}
const H = 1 << Math.ceil(Math.log2(Y)); const out = new Img(W, H); out.d.set(sheet.subarray(0, W * H * 4)); out.save('project/art/people.png');
writeFileSync('project/art/people.json', JSON.stringify(info)); console.log('people', W, 'x', H, 'used', Y, info.sizes.map(s => `${s.T}:${s.w}x${s.h}`).join(' '));

if (process.argv[2]) { // a coloured look at them: every frame at one size, heads on
  const PAINT = [, "#f0b98c", "#6b4530", "#3f86c9", "#3d3f6b", "#4a4a58", "#e2574f", "#e8a33a", "#23233f", "#fff6e2", "#80563f"], K = [0, 0.62, 0.8, 1, 1.16], c = (id, l) => { const n = parseInt(PAINT[id].slice(1), 16); return [n >> 16, (n >> 8) & 255, n & 255].map(v => Math.min(255, Math.round(v * K[l]))).concat(255); };
  const v = new Img(860, 560, "#d08a68"); let y = 4;
  for (const s of [info.sizes[3], info.sizes[4], info.sizes[5], info.sizes[6]]) for (const child of s.T === 48 ? [0, 1] : [0]) for (let d = 0; d < 4; d++) { let x = 4;
    for (let f = 0; f < FRAMES.length; f++) { const n = child * FRAMES.length * 4 + f * 4 + d, ox = (n % s.per) * s.w, oy = s.y + Math.floor(n / s.per) * s.h, hn = (f % HEADS.length) * 4 + d, hx = (hn % s.hper) * s.hw, hy = s.hy + Math.floor(hn / s.hper) * s.hh, ppu = s.T / Math.SQRT2, a = (45 + d * 90) * Math.PI / 180, [px, py, pz] = info.head[child * FRAMES.length + f];
      const rx = px * Math.cos(a) + pz * Math.sin(a), rz = -px * Math.sin(a) + pz * Math.cos(a), dx = Math.round(rx * ppu), dy = Math.round((py * C - rz * S) * ppu);
      const draw = (sx, sy, w, h, X, Y0) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const o = ((sy + j) * W + sx + i) * 4; if (sheet[o + 3]) v.set(X + i, Y0 + j, c(sheet[o] / 16, sheet[o + 1] / 48)); } };
      draw(ox, oy, s.w, s.h, x, y + s.hh); draw(hx, hy, s.hw, s.hh, x + s.w / 2 + dx - (s.hw >> 1), y + s.hh + s.h - s.foot - dy - (s.hh - s.hf)); x += s.w + 3; if (x > 840) break; }
    y += s.h + Math.ceil(s.hh * 0.5) + 2; }
  v.up(2).save(process.argv[2]);
}
