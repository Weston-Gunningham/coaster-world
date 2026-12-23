// Draws the app icon: a small world with a coaster round it. node tools/icon.mjs -> project/art/icon.png (192), web/icon-512.png, project/art/icon.ico
import fs from 'node:fs';
import { Img, mix } from './px.mjs';
const N = 64, INK = '#2b2b44', im = new Img(N, N);
// evening sky in bands, with a few stars
const bands = ['#3a3f7a', '#4a5a9c', '#5f86c0', '#86b8d8', '#b8dce0'];
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  const t = y / N * (bands.length - 1), i = Math.min(bands.length - 2, Math.floor(t)), f = t - i, d = [0.12, 0.62, 0.87, 0.37][(x & 1) + (y & 1) * 2];
  im.set(x, y, f > d ? bands[i + 1] : bands[i]);
}
for (const [x, y] of [[6, 7], [17, 4], [54, 6], [59, 17], [9, 20], [46, 3], [4, 33]]) { im.set(x, y, '#fff6e2'); }
for (const [x, y] of [[57, 9], [12, 11]]) { im.set(x, y, '#fff6e2').set(x - 1, y, '#cfd8f0').set(x + 1, y, '#cfd8f0').set(x, y - 1, '#cfd8f0').set(x, y + 1, '#cfd8f0'); }
const cx = 31.5, cy = 33, R = 18.5, tilt = -0.36;
const ring = (a, up = 0) => { const u = Math.cos(a) * 28.5, v = Math.sin(a) * 9.5; return [cx + u * Math.cos(tilt) - v * Math.sin(tilt), cy + 1 + u * Math.sin(tilt) + v * Math.cos(tilt) - up]; };
function track(a0, a1) { // sleepers, then two rails
  const step = 0.006;
  for (let a = a0; a < a1; a += step) { const [x, y] = ring(a); for (let j = -3; j <= 4; j++) for (let i = -2; i <= 2; i++) if (Math.abs(i) + Math.abs(j - 0.5) < 5) im.set(Math.round(x + i), Math.round(y + j), INK); }
  for (let a = a0; a < a1; a += step) { const [x, y] = ring(a); im.set(Math.round(x), Math.round(y + 2), '#1f9aa3').set(Math.round(x), Math.round(y - 1), '#7fe0d4').set(Math.round(x), Math.round(y), '#3cb8b4'); }
  for (let a = Math.ceil(a0 / 0.17) * 0.17; a < a1; a += 0.17) { const [x, y] = ring(a); im.set(Math.round(x), Math.round(y + 1), '#fff6e2'); }
}
track(Math.PI, Math.PI * 2);
// the world
for (let y = -R - 2; y <= R + 2; y++) for (let x = -R - 2; x <= R + 2; x++) if (Math.hypot(x, y) < R + 1.6) im.set(Math.round(cx + x), Math.round(cy + y), INK);
const land = (u, v) => Math.sin(u * 2.7 + 1.0) * Math.cos(v * 2.9 - 0.4) + Math.sin(u * 5.2 + v * 3.1 + 0.5) * 0.45 + Math.cos(v * 6.0 + u * 1.4) * 0.25 > 0.18;
for (let y = Math.floor(cy - R); y <= cy + R; y++) for (let x = Math.floor(cx - R); x <= cx + R; x++) {
  const p = x - cx, q = y - cy, m = Math.hypot(p, q);
  if (m >= R) continue;
  const z = Math.sqrt(R * R - m * m) / R, u = Math.atan2(p / R, z), v = q / R * 1.4, s = (-p * 0.5 - q * 0.75) / R + z * 0.55, e = ((x + y) & 1) * 0.1;
  im.set(x, y, land(u, v) ? (s + e > 0.72 ? '#a8dc6a' : s + e > 0.15 ? '#6cac4c' : '#3b7f3a') : (s + e > 0.8 ? '#9be4ee' : s + e > 0.15 ? '#3fa8d8' : '#2a78b4'));
}
track(0, Math.PI);
// three cars coming round the front, hands up
[[1.72, '#f0a03c', '#ffd76a', '#a8552c'], [1.38, '#6cac4c', '#a8dc6a', '#3b7f3a'], [1.04, '#d8443f', '#f0705f', '#8f2a3f']].forEach(([a, mid, top, low], n) => {
  const [x0, y0] = ring(a, 4), x = Math.round(x0), y = Math.round(y0);
  for (const s of [-2, 2]) { // riders
    const hx = x + s, hy = y - 5;
    im.rect(hx - 2, hy - 2, 4, 5, INK).rect(hx - 1, hy - 1, 2, 2, n === 1 ? '#c98a5c' : '#f2c79c').rect(hx - 1, hy - 2, 2, 1, ['#5a3a2a', '#3a2a3a', '#f0a03c'][n]);
    im.set(hx + (s < 0 ? -2 : 1), hy - 3, '#f2c79c').set(hx + (s < 0 ? -2 : 1), hy - 4, '#f2c79c');
  }
  im.rect(x - 6, y - 3, 12, 8, INK).rect(x - 5, y - 2, 10, 2, top).rect(x - 5, y, 10, 2, mid).rect(x - 5, y + 2, 10, 2, low);
  im.set(x - 3, y, '#fff6e2').set(x + 2, y, '#fff6e2');
  if (n === 2) im.rect(x + 6, y - 1, 1, 5, INK).set(x + 5, y, '#fff6e2');
});
im.up(3).save('project/art/icon.png');
im.up(8).save('web/icon-512.png');
// Windows wants several sizes in one file; PNG inside ICO is fine since Vista
const half = (k) => { const s = 64 / k, o = new Img(s, s); for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) { const c = [0, 0, 0]; for (let j = 0; j < k; j++) for (let i = 0; i < k; i++) { const p = im.get(x * k + i, y * k + j); for (let h = 0; h < 3; h++) c[h] += p[h]; } o.set(x, y, [...c.map((v) => Math.round(v / k / k)), 255]); } return o; };
const parts = [[16, half(4)], [32, half(2)], [64, im.copy()], [128, im.up(2)], [256, im.up(4)]].map(([s, o]) => { const f = `${process.env.TEMP || '/tmp'}/cw-ico-${s}.png`; o.save(f); const b = fs.readFileSync(f); fs.rmSync(f); return [s, b]; });
const head = Buffer.alloc(6 + parts.length * 16); head.writeUInt16LE(1, 2); head.writeUInt16LE(parts.length, 4);
let at = head.length; parts.forEach(([s, b], i) => { const o = 6 + i * 16; head[o] = s & 255; head[o + 1] = s & 255; head.writeUInt16LE(1, o + 4); head.writeUInt16LE(32, o + 6); head.writeUInt32LE(b.length, o + 8); head.writeUInt32LE(at, o + 12); at += b.length; });
fs.writeFileSync('project/art/icon.ico', Buffer.concat([head, ...parts.map((p) => p[1])]));
console.log('icon drawn');
