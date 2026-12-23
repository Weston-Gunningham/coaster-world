// Tiny pixel-art kit: draw into RGBA buffers and save PNGs. No dependencies.
import zlib from 'node:zlib'; import fs from 'node:fs';
export const hex = (h) => { if (Array.isArray(h)) return h; const n = parseInt(h.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255, 255]; };
export const mix = (a, b, t) => { a = hex(a); b = hex(b); return [0, 1, 2].map((i) => Math.round(a[i] + (b[i] - a[i]) * t)).concat(255); };
export const rng = (a) => () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
export class Img {
  constructor(w, h, fill) { this.w = w; this.h = h; this.d = new Uint8Array(w * h * 4); if (fill) this.rect(0, 0, w, h, fill); }
  set(x, y, c) { x |= 0; y |= 0; if (x < 0 || y < 0 || x >= this.w || y >= this.h || !c) return this; c = hex(c); const i = (y * this.w + x) * 4; this.d[i] = c[0]; this.d[i + 1] = c[1]; this.d[i + 2] = c[2]; this.d[i + 3] = c[3] ?? 255; return this; }
  get(x, y) { if (x < 0 || y < 0 || x >= this.w || y >= this.h) return [0, 0, 0, 0]; const i = (y * this.w + x) * 4; return [...this.d.subarray(i, i + 4)]; }
  a(x, y) { return x < 0 || y < 0 || x >= this.w || y >= this.h ? 0 : this.d[(y * this.w + x) * 4 + 3]; }
  clear(x, y) { const i = (y * this.w + x) * 4; this.d.fill(0, i, i + 4); return this; }
  rect(x, y, w, h, c) { c = hex(c); for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) this.set(i, j, c); return this; }
  box(x, y, w, h, c) { return this.rect(x, y, w, 1, c).rect(x, y + h - 1, w, 1, c).rect(x, y, 1, h, c).rect(x + w - 1, y, 1, h, c); }
  hl(x0, x1, y, c) { for (let x = Math.min(x0, x1); x <= Math.max(x0, x1); x++) this.set(x, y, c); return this; }
  vl(x, y0, y1, c) { for (let y = Math.min(y0, y1); y <= Math.max(y0, y1); y++) this.set(x, y, c); return this; }
  line(x0, y0, x1, y1, c, w = 1) { x0 |= 0; y0 |= 0; x1 |= 0; y1 |= 0; const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1; let e = dx + dy; for (;;) { if (w === 1) this.set(x0, y0, c); else this.rect(x0 - (w >> 1), y0 - (w >> 1), w, w, c); if (x0 === x1 && y0 === y1) break; const e2 = 2 * e; if (e2 >= dy) { e += dy; x0 += sx; } if (e2 <= dx) { e += dx; y0 += sy; } } return this; }
  // ellipse centred on (cx, cy); half-pixel centres allowed
  oval(cx, cy, rx, ry, c) { for (let y = Math.floor(cy - ry); y <= cy + ry + 1; y++) for (let x = Math.floor(cx - rx); x <= cx + rx + 1; x++) { const a = (x - cx) / rx, b = (y - cy) / ry; if (a * a + b * b <= 1.02) this.set(x, y, typeof c === 'function' ? c(x, y, a, b) : c); } return this; }
  poly(p, c) { let y0 = 1e9, y1 = -1e9; for (const q of p) { y0 = Math.min(y0, q[1]); y1 = Math.max(y1, q[1]); } for (let y = Math.floor(y0); y <= y1; y++) { const xs = []; for (let i = 0; i < p.length; i++) { const [ax, ay] = p[i], [bx, by] = p[(i + 1) % p.length], yy = y + 0.5; if ((ay <= yy) !== (by <= yy)) xs.push(ax + ((yy - ay) / (by - ay)) * (bx - ax)); } xs.sort((a, b) => a - b); for (let i = 0; i + 1 < xs.length; i += 2) for (let x = Math.ceil(xs[i] - 0.5); x <= xs[i + 1] - 0.5; x++) this.set(x, y, typeof c === 'function' ? c(x, y) : c); } return this; }
  blit(o, x, y, { flip = false, flipY = false, sx = 0, sy = 0, w = o.w, h = o.h } = {}) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const q = ((sy + (flipY ? h - 1 - j : j)) * o.w + sx + (flip ? w - 1 - i : i)) * 4; if (o.d[q + 3]) this.set(x + i, y + j, [o.d[q], o.d[q + 1], o.d[q + 2], o.d[q + 3]]); } return this; }
  // outline every opaque shape with one colour (4-neighbour)
  outline(c, diag = false) { const m = []; for (let y = 0; y < this.h; y++) for (let x = 0; x < this.w; x++) if (!this.a(x, y) && (this.a(x - 1, y) || this.a(x + 1, y) || this.a(x, y - 1) || this.a(x, y + 1) || (diag && (this.a(x - 1, y - 1) || this.a(x + 1, y - 1) || this.a(x - 1, y + 1) || this.a(x + 1, y + 1))))) m.push([x, y]); for (const [x, y] of m) this.set(x, y, c); return this; }
  swap(from, to) { from = hex(from); to = hex(to); for (let i = 0; i < this.d.length; i += 4) if (this.d[i + 3] && this.d[i] === from[0] && this.d[i + 1] === from[1] && this.d[i + 2] === from[2]) { this.d[i] = to[0]; this.d[i + 1] = to[1]; this.d[i + 2] = to[2]; } return this; }
  map(rows, pal, ox = 0, oy = 0) { rows.forEach((r, y) => { for (let x = 0; x < r.length; x++) { const c = pal[r[x]]; if (c) this.set(ox + x, oy + y, c); } }); return this; }
  dither(x, y, w, h, c, k = 2) { for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) if (this.a(i, j) && (k === 2 ? (i + j) % 2 === 0 : (i % 2 === 0 && j % 2 === 0))) this.set(i, j, c); return this; }
  copy() { const o = new Img(this.w, this.h); o.d.set(this.d); return o; }
  up(k, bg) { const o = new Img(this.w * k, this.h * k, bg); for (let y = 0; y < o.h; y++) for (let x = 0; x < o.w; x++) { const q = ((((y / k) | 0) * this.w + ((x / k) | 0)) * 4); if (this.d[q + 3]) { const p = (y * o.w + x) * 4; o.d.set(this.d.subarray(q, q + 4), p); } } return o; }
  save(f) { fs.writeFileSync(f, png(this)); return this; }
}
export const spr = (rows, pal) => new Img(Math.max(...rows.map((r) => r.length)), rows.length).map(rows, pal);
const T = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc = (b) => { let c = 0xffffffff; for (const v of b) c = T[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
function png(o) {
  const ch = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4, 'latin1'); Buffer.from(d).copy(b, 8); b.writeUInt32BE(crc(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
  const h = Buffer.alloc(13); h.writeUInt32BE(o.w, 0); h.writeUInt32BE(o.h, 4); h[8] = 8; h[9] = 6; const raw = Buffer.alloc((o.w * 4 + 1) * o.h);
  for (let y = 0; y < o.h; y++) Buffer.from(o.d.buffer, y * o.w * 4, o.w * 4).copy(raw, y * (o.w * 4 + 1) + 1);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), ch('IHDR', h), ch('IDAT', zlib.deflateSync(raw, { level: 9 })), ch('IEND', Buffer.alloc(0))]);
}
