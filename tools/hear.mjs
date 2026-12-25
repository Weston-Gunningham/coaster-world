// Looks at sounds instead of listening: one row each, pitch upwards (60 Hz to 9 kHz), loudness as brightness, level under it.
// node tools/hear.mjs out.png a b c   (names from project/audio)
import { existsSync, readFileSync } from 'node:fs';
import { Img } from './px.mjs';
function load(n) { // finds the pieces of any 16-bit wav and adds its two ears together
  const b = readFileSync(existsSync(`project/audio/${n}.wav`) ? `project/audio/${n}.wav` : `shots/${n}.wav`);
  let p = 12, ch = 1, sr = 22050;
  while (p < b.length - 8) {
    const id = b.toString('latin1', p, p + 4), size = b.readUInt32LE(p + 4);
    if (id === 'fmt ') { ch = b.readUInt16LE(p + 10); sr = b.readUInt32LE(p + 12); }
    if (id === 'data') { const n2 = Math.floor(Math.min(size, b.length - p - 8) / 2 / ch), a = new Float32Array(n2); for (let i = 0; i < n2; i++) { for (let c = 0; c < ch; c++) a[i] += b.readInt16LE(p + 8 + (i * ch + c) * 2) / 32768 / ch; } return [a, sr]; }
    p += 8 + size + (size & 1);
  }
  throw new Error('no sound in ' + n);
}
if (!process.argv[2]?.endsWith('.png') || !process.argv[3]) { console.log('node tools/hear.mjs out.png a b c   (first the picture to write, then names from project/audio)'); process.exit(1); } // it once wrote its picture over a sound
const [out, ...names] = process.argv.slice(2), W = 900, H = 110, pic = new Img(W, (H + 26) * names.length);
names.forEach((n, row) => {
  const [a, sr] = load(n), len = a.length;
  let peak = 0, sum = 0;
  for (let i = 0; i < len; i++) { peak = Math.max(peak, Math.abs(a[i])); sum += a[i] * a[i]; }
  const y0 = row * (H + 26), N = 1024;
  let heavy = 0, all = 0;
  for (let x = 0; x < W; x++) {
    const at = Math.min(len - N, Math.floor(x / W * len));
    if (at < 0) break;
    let lv = 0;
    for (let i = 0; i < N; i++) lv += a[at + i] ** 2;
    lv = Math.sqrt(lv / N);
    for (let k = 0; k < H; k++) { // one tone at a time: slow but tiny
      const f = 60 * (9000 / 60) ** (k / H), w = 2 * Math.PI * f / sr, c = 2 * Math.cos(w), step = Math.max(1, Math.floor(sr / f / 10));
      let s1 = 0, s2 = 0;
      const m = Math.min(N, Math.round(sr / f * 12));
      for (let i = 0; i < m; i++) { const h = 0.5 - 0.5 * Math.cos(2 * Math.PI * i / m), s = a[at + i] * h + c * s1 - s2; s2 = s1; s1 = s; }
      const p = Math.sqrt(Math.max(0, s1 * s1 + s2 * s2 - c * s1 * s2)) / m * 4, d = Math.max(0, Math.min(1, (20 * Math.log10(p + 1e-6) + 58) / 52));
      heavy += p * f; all += p;
      const q = Math.round(d * 255);
      pic.set(x, y0 + H - 1 - k, `#${[q, Math.round(q * q / 255), Math.round(80 + q * 0.3)].map((v) => Math.min(255, v).toString(16).padStart(2, '0')).join('')}`);
    }
    for (let k = 0; k < Math.round(lv * 40); k++) pic.set(x, y0 + H + 22 - k, '#7fe08a');
  }
  console.log(`${n.padEnd(10)} ${(len / sr).toFixed(1)} s  peak ${peak.toFixed(2)}  average ${(20 * Math.log10(Math.sqrt(sum / len))).toFixed(1)} dB  middle ${Math.round(heavy / all)} Hz`);
});
pic.save(out);
