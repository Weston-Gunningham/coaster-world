// Draws the title: the letters of COASTER ride a track like cars of a train, WORLD stands below with a globe for its O.
// node tools/logo.mjs -> project/art/logo.png
import { writeFileSync } from 'node:fs';
import { deflateSync, crc32 } from 'node:zlib';
const W = 248, H = 117, px = new Uint8Array(W * H * 4);
const hex = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
const put = (x, y, c, a = 255) => { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x >= W || y >= H) return; const i = (y * W + x) * 4, q = hex(c); px[i] = q[0]; px[i + 1] = q[1]; px[i + 2] = q[2]; px[i + 3] = a; };
const INK = '#2b2b44';
// strokes in a box from -1..1 (x) and -1..1 (y, up is negative)
const arc = (cx, cy, rx, ry, a0, a1, n = 14) => Array.from({ length: n + 1 }, (_, i) => { const a = (a0 + (a1 - a0) * i / n) * Math.PI / 180; return [cx + Math.cos(a) * rx, cy + Math.sin(a) * ry]; });
const L = {
  C: [arc(0.1, 0, 0.95, 1, -48, -312)], O: [arc(0, 0, 1, 1, 0, 360, 22)],
  A: [[[-1, 1], [0, -1], [1, 1]], [[-0.55, 0.38], [0.55, 0.38]]],
  S: [[...arc(0, -0.5, 0.86, 0.5, -28, -180, 9), ...arc(0, -0.5, 0.86, 0.5, 180, 90, 5), ...arc(0, 0.5, 0.9, 0.5, -90, 0, 5), ...arc(0, 0.5, 0.9, 0.5, 0, 152, 9)]],
  T: [[[-1, -1], [1, -1]], [[0, -1], [0, 1]]], E: [[[0.85, -1], [-0.8, -1], [-0.8, 1], [0.85, 1]], [[-0.8, 0], [0.6, 0]]],
  R: [[[-0.8, 1], [-0.8, -1], [0.2, -1], ...arc(0.2, -0.45, 0.68, 0.55, -90, 90, 8), [-0.8, 0.1]], [[0.1, 0.1], [0.9, 1]]],
  W: [[[-1, -1], [-0.55, 1], [0, -0.45], [0.55, 1], [1, -1]]], L: [[[-0.75, -1], [-0.75, 1], [0.8, 1]]],
  D: [[[-0.8, 1], [-0.8, -1], [0, -1], ...arc(0, 0, 0.9, 1, -90, 90, 12), [-0.8, 1]]],
};
const near = (p, segs) => { let b = 1e9; for (const s of segs) for (let i = 1; i < s.length; i++) { const [ax, ay] = s[i - 1], [bx, by] = s[i], dx = bx - ax, dy = by - ay, t = Math.max(0, Math.min(1, ((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy || 1))); b = Math.min(b, Math.hypot(p[0] - ax - dx * t, p[1] - ay - dy * t)); } return b; };
function letter(ch, cx, cy, hw, hh, r, turn, deep, top, low, side) {
  const segs = L[ch].map((s) => s.map(([x, y]) => [x * (hw - r), y * (hh - r)])), ca = Math.cos(turn), sa = Math.sin(turn);
  const d = (x, y) => { const u = x - cx, v = y - cy; return near([u * ca + v * sa, -u * sa + v * ca], segs); };
  const box = []; for (let y = Math.floor(cy - hh - 9); y < cy + hh + deep + 9; y++) for (let x = Math.floor(cx - hw - 9); x < cx + hw + 9; x++) box.push([x, y]);
  for (const [x, y] of box) { let m = 1e9; for (let k = 0; k <= deep; k++) m = Math.min(m, d(x, y - k)); if (m < r + 1.9) put(x, y, INK); }
  for (const [x, y] of box) { let m = 1e9; for (let k = 1; k <= deep; k++) m = Math.min(m, d(x, y - k)); if (m < r) put(x, y, side); }
  for (const [x, y] of box) {
    const m = d(x, y); if (m >= r) continue;
    const lit = d(x - 1.5, y - 1.8) >= r, dim = d(x + 1.2, y + 1.6) >= r, t = (y - cy + hh) / (2 * hh);
    put(x, y, lit ? '#fff6e2' : dim ? side : (t < 0.52 || (t < 0.6 && (x + y) % 2)) ? top : low);
  }
}
const hill = (x) => 65 - 25 * Math.pow(Math.sin(Math.PI * Math.max(0, Math.min(1, (x + 4) / 256))), 1.15);
const slope = (x) => Math.atan2(hill(x + 2) - hill(x - 2), 4);
// legs, then rails
for (let x = 8; x < W - 4; x += 11) { const y0 = hill(x); for (let y = y0; y < 105; y++) { put(x - 1, y, INK); put(x + 1, y, INK); put(x, y, (y | 0) % 9 === 0 ? INK : '#8a7fb0'); } }
for (let x = 1; x < W - 1; x++) { const y = hill(x); for (let k = -2; k <= 4; k++) put(x, y + k, INK); put(x, y - 1, '#7fe0d4'); put(x, y, '#3cb8b4'); put(x, y + 2, '#1f9aa3'); if (x % 5 === 0) put(x, y + 1, '#fff6e2'); }
// COASTER, one letter a car
const word = 'COASTER', gap = 32.5, x0 = 124 - gap * 3;
[...word].forEach((c, i) => {
  const x = x0 + i * gap, a = slope(x), y = hill(x), nx = Math.sin(a), ny = -Math.cos(a);
  if (i < 6) for (let k = 0; k <= 10; k++) { const u = x + 12 + k; put(u, hill(u) - 6, INK); put(u, hill(u) - 5, INK); }
  for (const s of [-8, 8]) { const wx = x + Math.cos(a) * s, wy = hill(wx) - 4; for (let j = -4; j <= 4; j++) for (let k = -4; k <= 4; k++) { const r = Math.hypot(j, k); if (r < 4.2) put(wx + j, wy + k, r > 2.6 ? INK : r > 1.2 ? '#f2bc52' : '#fff6e2'); } }
  letter(c, x + nx * 21.5, y + ny * 21.5, 14.5, 14.5, 4.3, a, 3, '#f0705f', '#d8443f', '#8f2a3f');
});
// WORLD
const wy = 91, big = [['W', 46, 24], ['O', 96, 19], ['R', 138, 17.5], ['L', 174, 15.5], ['D', 208, 18]];
for (const [c, x, hw] of big) if (c !== 'O') letter(c, x, wy, hw, 19, 5.6, 0, 4, '#ffd76a', '#f0a03c', '#a8552c');
// the globe
{ const cx = 96, cy = wy, R = 20;
  for (let y = -R - 3; y <= R + 7; y++) for (let x = -R - 3; x <= R + 3; x++) { let m = 1e9; for (let k = 0; k <= 4; k++) m = Math.min(m, Math.hypot(x, y - k)); if (m < R + 1.9) put(cx + x, cy + y, INK); }
  for (let y = -R; y <= R + 4; y++) for (let x = -R; x <= R; x++) { let m = 1e9; for (let k = 1; k <= 4; k++) m = Math.min(m, Math.hypot(x, y - k)); if (m < R) put(cx + x, cy + y, '#1d5a86'); }
  const land = (u, v) => Math.sin(u * 2.7 + 1.0) * Math.cos(v * 2.9 - 0.4) + Math.sin(u * 5.2 + v * 3.1 + 0.5) * 0.45 + Math.cos(v * 6.0 + u * 1.4) * 0.25 > 0.18;
  for (let y = -R; y <= R; y++) for (let x = -R; x <= R; x++) { const m = Math.hypot(x, y); if (m >= R) continue; const z = Math.sqrt(R * R - m * m) / R, u = Math.atan2(x / R, z), v = y / R * 1.4, g = land(u, v), s = (-x * 0.5 - y * 0.75) / R + z * 0.55, e = ((x + y) & 1) * 0.12;
    put(cx + x, cy + y, g ? (s + e > 0.62 ? '#a8dc6a' : s + e > 0.1 ? '#6cac4c' : '#3b7f3a') : (s + e > 0.7 ? '#9be4ee' : s + e > 0.1 ? '#3fa8d8' : '#2a78b4')); }
  for (let a = 150; a < 262; a += 2) put(cx + Math.cos(a * Math.PI / 180) * 16.5, cy + Math.sin(a * Math.PI / 180) * 16.5, '#fff6e2'); }
const chunk = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4, 'latin1'); d.copy(b, 8); b.writeUInt32BE(crc32(b.subarray(4, 8 + d.length)) >>> 0, 8 + d.length); return b; };
const raw = Buffer.alloc((W * 4 + 1) * H); for (let y = 0; y < H; y++) { Buffer.from(px.buffer, y * W * 4, W * 4).copy(raw, y * (W * 4 + 1) + 1); }
const ih = Buffer.alloc(13); ih.writeUInt32BE(W, 0); ih.writeUInt32BE(H, 4); ih[8] = 8; ih[9] = 6;
writeFileSync('project/art/logo.png', Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
console.log('logo', W, H);
