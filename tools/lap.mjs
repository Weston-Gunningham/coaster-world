// What a lap sounds like, in numbers: node tools/lap.mjs name [other]   (from ./see.sh x "demo+shut+lap:looper:40:name" free=1)
// How loud it is at each speed, and how much of that is deep (below 200 Hz), in the middle, and high (above 1500 Hz). With a second name both stand side by side.
import { readFileSync } from 'node:fs';
function read(n) {
  const b = readFileSync(`shots/${n}.wav`), log = JSON.parse(readFileSync(`shots/${n}.json`, 'utf8'));
  let p = 12, ch = 2, sr = 44100, d = null;
  while (p < b.length - 8) { const id = b.toString('latin1', p, p + 4), size = b.readUInt32LE(p + 4); if (id === 'fmt ') { ch = b.readUInt16LE(p + 10); sr = b.readUInt32LE(p + 12); } if (id === 'data') d = [p + 8, Math.min(size, b.length - p - 8)]; p += 8 + size + (size & 1); }
  const N = Math.floor(d[1] / 2 / ch), ear = [new Float32Array(N), new Float32Array(N)];
  for (let i = 0; i < N; i++) for (const e of [0, 1]) ear[e][i] = b.readInt16LE(d[0] + (i * ch + Math.min(e, ch - 1)) * 2) / 32768;
  return { log, sr, N, ear };
}
const pole = (f, sr) => { const k = 1 - Math.exp(-2 * Math.PI * f / sr); let a = 0, c = 0; return (x) => { a += (x - a) * k; c += (a - c) * k; return c; }; };
const db = (x) => (10 * Math.log10(x + 1e-12)).toFixed(0).padStart(4);
const GROUPS = [['stands', (q) => q.v < 0.15], ['climbs', (q) => q.up > 0.12 && q.v < 2.6], ['to 30 km/h', (q) => q.v < 30 / 14.4], ['30 to 55', (q) => q.v < 55 / 14.4], ['55 to 80', (q) => q.v < 80 / 14.4], ['above 80', () => true]];
for (const n of process.argv.slice(2)) {
  const { log, sr, N, ear } = read(n), sum = GROUPS.map(() => ({ n: 0, all: 0, deep: 0, mid: 0, high: 0, side: 0, peak: 0 })), f1 = pole(200, sr), f2 = pole(1500, sr);
  let j = 0, over = 0;
  for (let i = 0; i < N; i++) {
    while (j < log.length - 1 && log[j + 1].t * sr <= i) j++;
    const m = (ear[0][i] + ear[1][i]) / 2, s = (ear[0][i] - ear[1][i]) / 2, d = f1(m), l = f2(m), g = sum[GROUPS.findIndex(([, is]) => is(log[j]))];
    g.n++; g.all += m * m; g.deep += d * d; g.mid += (l - d) ** 2; g.high += (m - l) ** 2; g.side += s * s; g.peak = Math.max(g.peak, Math.abs(ear[0][i]), Math.abs(ear[1][i]));
    if (Math.abs(ear[0][i]) > 0.999 || Math.abs(ear[1][i]) > 0.999) over++;
  }
  console.log(`${n}: ${(N / sr).toFixed(1)} s, fastest ${(Math.max(...log.map((q) => q.v)) * 14.4).toFixed(0)} km/h, ${over} places cut off at the top`);
  GROUPS.forEach(([t], i) => { const g = sum[i]; if (g.n > sr / 4) console.log(`  ${t.padEnd(11)} ${(g.n / sr).toFixed(1).padStart(5)} s  loud ${db(g.all / g.n)} dB  deep ${db(g.deep / g.n)}  middle ${db(g.mid / g.n)}  high ${db(g.high / g.n)}  wide ${db(g.side / g.n)}  peak ${g.peak.toFixed(2)}`); });
}
