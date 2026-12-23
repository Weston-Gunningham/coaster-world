// Makes a picture of at most 256 colours smaller without changing a single pixel: node tools/slim.mjs web/share.png
// Messengers leave out the preview of a link when its picture is too big.
import fs from 'node:fs';
import zlib from 'node:zlib';

export function read(b) { // 8 bit, not interlaced -> { w, h, px: one number a pixel }
  let p = 8, w = 0, h = 0, kind = 0, pal = null, clear = null;
  const id = [];
  while (p < b.length) {
    const n = b.readUInt32BE(p), t = b.toString('latin1', p + 4, p + 8), d = b.subarray(p + 8, p + 8 + n);
    if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); kind = d[9]; if (d[8] !== 8 || d[12]) throw new Error('Only 8 bit pictures that are not interlaced'); }
    if (t === 'PLTE') pal = d;
    if (t === 'tRNS') clear = d;
    if (t === 'IDAT') id.push(d);
    p += n + 12;
  }
  const c = { 2: 3, 3: 1, 6: 4 }[kind], line = w * c, raw = zlib.inflateSync(Buffer.concat(id)), px = new Uint32Array(w * h);
  let up = Buffer.alloc(line);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (line + 1)], r = Buffer.from(raw.subarray(y * (line + 1) + 1, (y + 1) * (line + 1)));
    for (let i = 0; i < line; i++) {
      const a = i >= c ? r[i - c] : 0, u = up[i], q = i >= c ? up[i - c] : 0;
      let v = 0;
      if (f === 1) v = a; else if (f === 2) v = u; else if (f === 3) v = (a + u) >> 1;
      else if (f === 4) { const e = a + u - q, x = Math.abs(e - a), z = Math.abs(e - u), o = Math.abs(e - q); v = x <= z && x <= o ? a : z <= o ? u : q; }
      r[i] = (r[i] + v) & 255;
    }
    for (let x = 0; x < w; x++) {
      const i = x * c, [R, G, B, A] = kind === 3 ? [pal[r[i] * 3], pal[r[i] * 3 + 1], pal[r[i] * 3 + 2], clear?.[r[i]] ?? 255] : [r[i], r[i + 1], r[i + 2], c === 4 ? r[i + 3] : 255];
      px[y * w + x] = ((R << 24) | (G << 16) | (B << 8) | A) >>> 0;
    }
    up = r;
  }
  return { w, h, px };
}
export function write({ w, h, px }) {
  const seen = new Map();
  for (const c of px) seen.set(c, (seen.get(c) ?? 0) + 1);
  if (seen.size > 256) throw new Error(`${seen.size} colours are too many`);
  const list = [...seen.keys()].sort((a, b) => a - b), at = new Map(list.map((c, i) => [c, i])), pal = Buffer.alloc(list.length * 3), clear = Buffer.alloc(list.length), raw = Buffer.alloc((w + 1) * h);
  list.forEach((c, i) => { pal[i * 3] = c >>> 24; pal[i * 3 + 1] = (c >>> 16) & 255; pal[i * 3 + 2] = (c >>> 8) & 255; clear[i] = c & 255; });
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) raw[y * (w + 1) + 1 + x] = at.get(px[y * w + x]);
  const chunk = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4, 'latin1'); d.copy(b, 8); b.writeUInt32BE(zlib.crc32(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
  const head = Buffer.alloc(13);
  head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 3;
  const small = [0, 1, 3].map((strategy) => zlib.deflateSync(raw, { level: 9, memLevel: 9, strategy })).sort((a, b) => a.length - b.length)[0];
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('PLTE', pal), ...(clear.some((v) => v < 255) ? [chunk('tRNS', clear)] : []), chunk('IDAT', small), chunk('IEND', Buffer.alloc(0))]);
}

for (const f of process.argv.slice(2)) {
  const old = fs.readFileSync(f), pic = read(old);
  let b;
  try { b = write(pic); } catch (e) { console.log(f, e.message); continue; }
  const again = read(b).px;
  if (pic.px.some((c, i) => c !== again[i])) throw new Error(f + ': the small copy looks different');
  if (b.length < old.length) fs.writeFileSync(f, b);
  console.log(f, `${(old.length / 1024).toFixed(0)} KB -> ${(Math.min(old.length, b.length) / 1024).toFixed(0)} KB, ${new Set(pic.px).size} colours, every pixel the same`);
}
