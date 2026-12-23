// Draws the surface patterns (bricks, planks, leaves...) and the game's own palette. node tools/patterns.mjs
// Patterns are grey: 128 leaves the paint as it is, lighter and darker shade it.
import path from 'node:path'; import fs from 'node:fs'; import { fileURLToPath } from 'node:url'; import { Img, rng } from './px.mjs';
const ART = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'project/art'); fs.mkdirSync(ART, { recursive: true });
const S = 32, sheet = new Img(S * 8, S * 8, '#808080');
const g = (v) => { v = Math.max(0, Math.min(255, Math.round(v))); return [v, v, v, 255]; };
const cell = (id, f) => { const R = rng(id * 977 + 5), ox = (id % 8) * S, oy = Math.floor(id / 8) * S, a = Array.from({ length: S }, () => new Array(S).fill(128));
  f((x, y, v) => { a[((y % S) + S) % S][((x % S) + S) % S] = v; }, R, (x, y) => a[((y % S) + S) % S][((x % S) + S) % S]); for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) sheet.set(ox + x, oy + y, g(a[y][x])); };
const each = (f) => { for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) f(x, y); };
// 1 bricks
cell(1, (p, R) => { each((x, y) => { const row = y >> 2, off = row % 2 ? 4 : 0, bx = (x + off) >> 3; const s = Math.sin(row * 12.9 + bx * 78.2) * 14; p(x, y, y % 4 === 3 ? 92 : (x + off) % 8 === 7 ? 96 : (y % 4 === 0 ? 142 : 128) + s); }); });
// 2 planks lying down
cell(2, (p, R) => { const t = Array.from({ length: 8 }, () => R() * 26 - 13); each((x, y) => { const k = y >> 2; p(x, y, y % 4 === 3 ? 88 : y % 4 === 0 ? 146 + t[k] : 128 + t[k] + (R() < 0.08 ? -18 : 0)); }); for (let k = 0; k < 8; k++) { const x = Math.floor(R() * 32); for (let j = 0; j < 3; j++) p(x, k * 4 + j, 90); } });
// 3 planks standing up
cell(3, (p, R) => { const t = Array.from({ length: 8 }, () => R() * 26 - 13); each((x, y) => { const k = x >> 2; p(x, y, x % 4 === 3 ? 86 : x % 4 === 0 ? 144 + t[k] : 128 + t[k] + (R() < 0.07 ? -16 : 0)); }); });
// 4 roof tiles, scalloped
cell(4, (p) => { each((x, y) => { const row = y >> 2, xx = (x + (row % 2 ? 2 : 0)) % 4, yy = y % 4; p(x, y, yy === 3 ? 84 : yy === 0 ? (xx === 0 ? 100 : 150) : xx === 0 ? 112 : 132); }); });
// 5 canvas stripes, up and down
cell(5, (p) => { each((x, y) => p(x, y, (x >> 2) % 2 ? 128 : 218)); });
// 6 wide canvas stripes
cell(6, (p) => { each((x, y) => p(x, y, (x >> 3) % 2 ? 128 : 214)); });
// 7 leaves
cell(7, (p, R) => { each((x, y) => p(x, y, 118 + R() * 14)); for (let i = 0; i < 90; i++) { const x = (R() * S) | 0, y = (R() * S) | 0; p(x, y, 168); p(x + 1, y, 160); p(x, y + 1, 128); p(x + 1, y + 1, 78); p(x + 2, y + 1, 84); } });
// 8 needles
cell(8, (p, R) => { each((x, y) => p(x, y, 116 + R() * 12)); for (let i = 0; i < 70; i++) { const x = (R() * S) | 0, y = (R() * S) | 0; for (let j = 0; j < 4; j++) p(x, y + j, 158 - j * 22); p(x + 1, y + 3, 82); } });
// 9 bark
cell(9, (p, R) => { each((x, y) => p(x, y, x % 4 === 0 ? 96 : 124 + R() * 18)); });
// 10 rough stone
cell(10, (p, R) => { each((x, y) => p(x, y, 120 + R() * 16)); for (let i = 0; i < 26; i++) { const x = (R() * S) | 0, y = (R() * S) | 0, w = 2 + ((R() * 4) | 0); for (let j = 0; j < w; j++) { p(x + j, y, 154); p(x + j, y + 2, 92); } } });
// 11 stone blocks
cell(11, (p) => { each((x, y) => { const row = y >> 3, off = row % 2 ? 8 : 0, bx = (x + off) >> 4, s = Math.sin(row * 7.7 + bx * 31.3) * 12; p(x, y, y % 8 === 7 || (x + off) % 16 === 15 ? 88 : y % 8 === 0 || (x + off) % 16 === 0 ? 148 + s : 128 + s); }); });
// 12 small square tiles
cell(12, (p) => { each((x, y) => p(x, y, x % 8 === 7 || y % 8 === 7 ? 104 : x % 8 === 0 || y % 8 === 0 ? 142 : 130)); });
// 13 checks
cell(13, (p) => { each((x, y) => p(x, y, ((x >> 3) + (y >> 3)) % 2 ? 128 : 206)); });
// 14 ribbed metal
cell(14, (p) => { each((x, y) => p(x, y, [104, 124, 146, 138][x % 4])); });
// 15 riveted plate
cell(15, (p) => { each((x, y) => p(x, y, x % 16 === 15 || y % 16 === 15 ? 98 : x % 16 === 0 || y % 16 === 0 ? 146 : (x % 16 === 2 || x % 16 === 12) && (y % 16 === 2 || y % 16 === 12) ? 164 : 128)); });
// 16 lattice
cell(16, (p) => { each((x, y) => p(x, y, (x + y) % 8 < 2 || (x - y + 64) % 8 < 2 ? 158 : 96)); });
// 17 dots
cell(17, (p) => { each((x, y) => { const a = x % 16 - 7.5, b = y % 16 - 7.5, c = (x + 8) % 16 - 7.5, d = (y + 8) % 16 - 7.5; p(x, y, a * a + b * b < 11 || c * c + d * d < 11 ? 214 : 128); }); });
// 18 thatch
cell(18, (p, R) => { each((x, y) => p(x, y, 122 + R() * 26 - (y % 8 === 7 ? 34 : 0))); for (let i = 0; i < 60; i++) { const x = (R() * S) | 0, y = (R() * S) | 0; for (let j = 0; j < 4; j++) p(x, y + j, 98); } });
// 19 lit windows in a wall
cell(19, (p) => { each((x, y) => { const a = x % 16, b = y % 16; p(x, y, a >= 4 && a < 12 && b >= 3 && b < 13 ? (a === 8 || b === 8 ? 90 : 196) : a >= 3 && a < 13 && b >= 2 && b < 14 ? 84 : 128); }); });
// 20 cobbles
cell(20, (p, R) => { each((x, y) => p(x, y, 98)); for (let j = 0; j < 8; j++) for (let i = 0; i < 8; i++) { const ox = i * 4 + (j % 2 ? 2 : 0), oy = j * 4, s = R() * 22 - 11; for (let y = 0; y < 3; y++) for (let x = 0; x < 3; x++) p(ox + x, oy + y, (y === 0 ? 146 : 130) + s); } });
// 21 brushed (soft streaks)
cell(21, (p, R) => { for (let y = 0; y < S; y++) { const s = R() * 16 - 8; for (let x = 0; x < S; x++) p(x, y, 128 + s); } });
// 22 fur or grass tufts
cell(22, (p, R) => { each((x, y) => p(x, y, 124 + R() * 10)); for (let i = 0; i < 46; i++) { const x = (R() * S) | 0, y = (R() * S) | 0; p(x, y, 152); p(x, y + 1, 146); p(x + 1, y + 1, 104); } });
// 23 petals
cell(23, (p, R) => { each((x, y) => p(x, y, 92)); for (let i = 0; i < 70; i++) { const x = (R() * S) | 0, y = (R() * S) | 0; p(x, y, 186); p(x + 1, y, 210); p(x, y + 1, 210); p(x + 1, y + 1, 150); } });
// 24 wavy bands
cell(24, (p) => { each((x, y) => p(x, y, (y + Math.round(Math.sin((x / S) * Math.PI * 4) * 1.6) + 32) % 8 < 3 ? 158 : 120)); });
// 25 diamonds
cell(25, (p) => { each((x, y) => p(x, y, Math.abs((x % 16) - 7.5) + Math.abs((y % 16) - 7.5) < 7 ? 128 : 204)); });
// 26 hazard slashes
cell(26, (p) => { each((x, y) => p(x, y, (x + y) % 16 < 8 ? 128 : 44)); });
// 27 rope or chain
cell(27, (p) => { each((x, y) => p(x, y, (x + (y >> 1)) % 4 < 2 ? 156 : 92)); });
// 28 ice cracks
cell(28, (p, R) => { each((x, y) => p(x, y, 130 + (R() < 0.05 ? 34 : 0))); for (let i = 0; i < 7; i++) { let x = R() * S, y = R() * S; for (let j = 0; j < 9; j++) { p(x | 0, y | 0, 104); x += R() * 3 - 1; y += R() * 2; } } });
// 29 sweets
cell(29, (p, R) => { each((x, y) => p(x, y, 128)); for (let i = 0; i < 40; i++) { const x = (R() * S) | 0, y = (R() * S) | 0, v = R() < 0.5 ? 220 : 60; p(x, y, v); p(x + 1, y, v); if (R() < 0.5) p(x + 1, y + 1, v); } });
sheet.save(path.join(ART, 'patterns.png'));

// ---- the palette: ramps mixed for this game. Light leans warm, shade leans to violet.
const lerp = (a, b, t) => a + (b - a) * t, H = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const ramps = { // darkest, middle, lightest
  meadow: ['#1d3a4a', '#4f9a4c', '#c4e07a'], lawn: ['#34764f', '#6cac4c', '#a9cf62'], turf: ['#3d6f45', '#7fa84a', '#cfd873'], fern: ['#17303f', '#2f7a5a', '#8fd08a'], moss: ['#2a3340', '#74843f', '#d9d47c'],
  clay: ['#40203a', '#b0573f', '#f2b27a'], coral: ['#4a1d3c', '#e2574f', '#ffb59a'], rose: ['#451f4a', '#d1568e', '#ffbfd2'],
  plum: ['#251b45', '#7a4a9c', '#d5a8e6'], ink: ['#17142e', '#3d3f6b', '#8b93b8'], sky: ['#1b2a57', '#3f86c9', '#b5e3f2'],
  lagoon: ['#14304f', '#1f9aa3', '#a5eedb'], honey: ['#4a2a34', '#e8a33a', '#ffeb9c'], bark: ['#2c1d30', '#80563f', '#cfa073'],
  bone: ['#584a5e', '#b9a998', '#fff6e2'], slate: ['#23233f', '#6f7690', '#dfe6ee'], sand: ['#553c4c', '#cfa572', '#fbe6b4'], skin: ['#42242c', '#a8694c', '#f7cda4'],
};
const pal = [[13, 11, 28], [255, 255, 250]]; for (const r of Object.values(ramps)) { const [a, b, c] = r.map(H); for (let i = 0; i < 9; i++) { const t = i / 8; pal.push(t < 0.5 ? a.map((v, k) => lerp(v, b[k], Math.pow(t * 2, 0.85))) : b.map((v, k) => lerp(v, c[k], (t - 0.5) * 2))); } }
// nearest colour in a space close to how we see (Oklab)
const lin = (v) => { v /= 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; };
const lab = ([r, g2, b]) => { r = lin(r); g2 = lin(g2); b = lin(b); const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g2 + 0.0514459929 * b), m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g2 + 0.1073969566 * b), s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g2 + 0.6299787005 * b);
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s]; };
const L = pal.map(lab), lut = new Img(32 * 32, 32);
for (let b = 0; b < 32; b++) for (let gg = 0; gg < 32; gg++) for (let r = 0; r < 32; r++) { const q = lab([r, gg, b].map((v) => (v * 255) / 31)); let best = 0, bd = 1e9; for (let i = 0; i < L.length; i++) { const d = (q[0] - L[i][0]) ** 2 * 1.0 + ((q[1] - L[i][1]) ** 2 + (q[2] - L[i][2]) ** 2) * 1.6; if (d < bd) { bd = d; best = i; } } lut.set(b * 32 + r, gg, [...pal[best].map(Math.round), 255]); }
lut.save(path.join(ART, 'palette.png'));
const show = new Img(9 * 8, Object.keys(ramps).length * 8); pal.slice(2).forEach((q, i) => show.rect((i % 9) * 8, Math.floor(i / 9) * 8, 8, 8, [...q.map(Math.round), 255])); fs.mkdirSync(path.join(ART, '../../shots'), { recursive: true }); show.up(4).save(path.join(ART, '../../shots/palette.png')); sheet.up(3).save(path.join(ART, '../../shots/patterns.png'));
console.log('patterns and palette', pal.length, 'colours');
