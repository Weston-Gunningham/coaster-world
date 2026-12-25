// Every tune and every sound of the game, worked out from the notes and recipes below. Nothing is sampled or borrowed.
// node tools/audio.mjs [names...]  ->  project/audio/*.wav
import { mkdirSync, writeFileSync, readdirSync, statSync, existsSync } from 'node:fs';
import { Worker, isMainThread, workerData, parentPort } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';

const OUT = 'project/audio';
const SR = 22050;
const TAU = Math.PI * 2;
const hz = (m) => 440 * 2 ** ((m - 69) / 12);
let seed = 7;
const rnd = () => ((seed = (Math.imul(seed, 1103515245) + 12345) & 0x7fffffff) / 0x7fffffff);
const noise = () => rnd() * 2 - 1;
const mix = (a, b, t) => a + (b - a) * t;

function wav(name, a, loop = false, loud = 0.9) {
  let peak = 0;
  for (const v of a) peak = Math.max(peak, Math.abs(v));
  const g = peak > 0 ? loud / peak : 1, n = a.length, x = loop ? 68 : 0, b = Buffer.alloc(44 + n * 2 + x);
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * 2 + x, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, a[i] * g)) * 32000), 44 + i * 2);
  if (loop) {
    const o = 44 + n * 2;
    b.write('smpl', o); b.writeUInt32LE(60, o + 4); b.writeUInt32LE(Math.round(1e9 / SR), o + 16); b.writeUInt32LE(60, o + 20);
    b.writeUInt32LE(1, o + 36); b.writeUInt32LE(0, o + 52); b.writeUInt32LE(n - 1, o + 56);
  }
  writeFileSync(`${OUT}/${name}.wav`, b);
}

// ---- filters
function band(f, q) { // one resonance, as a function that eats samples
  const w = TAU * Math.min(f, SR * 0.47) / SR, al = Math.sin(w) / (2 * q), a0 = 1 + al, b0 = al / a0, a1 = -2 * Math.cos(w) / a0, a2 = (1 - al) / a0;
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  return (x) => { const y = b0 * x - b0 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; return y; };
}
function low(f) { const k = 1 - Math.exp(-TAU * f / SR); let y = 0; return (x) => (y += (x - y) * k); }
function high(f) { const l = low(f); return (x) => x - l(x); }
/** A small room. Goes round the loop twice so that the end rings into the start. */
function room(a, wet = 0.22, size = 1, loop = true) {
  const n = a.length, out = new Float32Array(n), combs = [1116, 1277, 1422, 1617].map((d) => ({ b: new Float32Array(Math.round(d * size * SR / 44100 * 1.6)), i: 0, l: 0 })), alls = [556, 341].map((d) => ({ b: new Float32Array(Math.round(d * SR / 44100)), i: 0 }));
  for (let pass = loop ? 0 : 1; pass < 2; pass++) for (let k = 0; k < n; k++) {
    let s = 0;
    for (const c of combs) { const v = c.b[c.i]; c.l += (v - c.l) * 0.55; c.b[c.i] = a[k] * 0.25 + c.l * 0.80; c.i = (c.i + 1) % c.b.length; s += v; }
    for (const c of alls) { const v = c.b[c.i], y = v - s * 0.5; c.b[c.i] = s + v * 0.5; c.i = (c.i + 1) % c.b.length; s = y; }
    if (pass) out[k] = a[k] + s * wet;
  }
  return out;
}

// ---- instruments: (seconds since the note began, frequency, how long it is held) -> sample
const env = (x, d, at, re) => Math.min(1, x / at) * (x > d ? Math.max(0, 1 - (x - d) / re) : 1);
const sines = (x, f, ...h) => { let s = 0; for (let i = 0; i < h.length; i += 2) if (f * h[i] < SR * 0.46) s += Math.sin(TAU * f * h[i] * x) * h[i + 1]; return s; };
const I = {
  organ: { tail: 0.09, f: (x, f, d) => { const t = 1 + 0.10 * Math.sin(TAU * 6.1 * x); return (sines(x, f, 1, 0.55, 2, 0.42, 3, 0.16, 4, 0.22, 6, 0.08, 8, 0.07) + 0.3 * Math.sin(TAU * f * 1.004 * x)) * t * env(x, d, 0.014, 0.08) * 0.42; } },
  pipes: { tail: 0.12, f: (x, f, d) => (sines(x, f, 1, 0.8, 2, 0.12, 3, 0.10) + 0.18 * Math.sin(TAU * f * 0.997 * x)) * (1 + 0.14 * Math.sin(TAU * 5.4 * x)) * env(x, d, 0.03, 0.11) * 0.4 },
  bells: { tail: 1.0, f: (x, f) => (Math.sin(TAU * f * x) * Math.exp(-x * 3.2) + 0.5 * Math.sin(TAU * f * 2.76 * x) * Math.exp(-x * 6) + 0.25 * Math.sin(TAU * f * 5.4 * x) * Math.exp(-x * 11)) * Math.min(1, x / 0.002) * 0.34 },
  vibes: { tail: 1.1, f: (x, f, d) => (Math.sin(TAU * f * x) * Math.exp(-x * 1.7) + 0.32 * Math.sin(TAU * f * 4 * x) * Math.exp(-x * 7) + 0.10 * Math.sin(TAU * f * 10 * x) * Math.exp(-x * 16)) * (1 + 0.16 * Math.sin(TAU * 4.8 * x)) * Math.min(1, x / 0.003) * (x > d ? Math.exp(-(x - d) * 5) : 1) * 0.46 },
  pluck: { tail: 0.5, f: (x, f, d) => { let s = 0; for (let h = 1; h < 7; h++) if (f * h < SR * 0.45) s += Math.sin(TAU * f * h * x + h) / h * Math.exp(-x * (2.6 + h * 2.4)); return s * Math.min(1, x / 0.003) * (x > d ? Math.exp(-(x - d) * 14) : 1) * 0.34; } },
  bass: { tail: 0.12, f: (x, f, d) => sines(x, f, 1, 1, 2, 0.38, 3, 0.14) * Math.exp(-x * 1.9) * env(x, d, 0.006, 0.10) * 0.62 },
  tuba: { tail: 0.07, f: (x, f, d) => sines(x, f, 1, 0.9, 2, 0.5, 3, 0.26, 4, 0.12, 5, 0.05) * Math.exp(-x * 1.2) * env(x, d, 0.022, 0.06) * 0.46 },
  reed: { tail: 0.07, f: (x, f, d) => { const v = x + 0.0006 * Math.sin(TAU * 5.2 * x) * Math.min(1, x * 4); return sines(v, f, 1, 0.8, 2, 0.06, 3, 0.34, 5, 0.15, 7, 0.08, 9, 0.03) * env(x, d, 0.024, 0.06) * 0.36; } },
  box: { tail: 1.6, f: (x, f) => (Math.sin(TAU * f * x) * Math.exp(-x * 2.0) + 0.42 * Math.sin(TAU * f * 3.01 * x) * Math.exp(-x * 5) + 0.20 * Math.sin(TAU * f * 6.27 * x) * Math.exp(-x * 12)) * Math.min(1, x / 0.002) * 0.4 },
  pad: { tail: 0.9, f: (x, f, d) => (sines(x, f, 1, 0.5, 2, 0.20, 3, 0.10, 4, 0.04) + sines(x, f * 1.005, 1, 0.4, 2, 0.16, 3, 0.07)) * env(x, d, 0.5, 0.85) * 0.26 },
};
const D = { // drums: one letter each
  k: [0.18, () => (x) => Math.sin(TAU * (118 * x - 210 * x * x)) * Math.exp(-x * 19) * 0.62],
  b: [0.24, () => { const f = band(1900, 0.7); return (x) => f(noise()) * Math.exp(-x * 15) * 0.55; }],
  s: [0.16, () => { const f = high(1500); return (x) => (f(noise()) * 0.30 + Math.sin(TAU * 190 * x) * 0.22) * Math.exp(-x * 24); }],
  h: [0.06, () => { const f = high(5200); return (x) => f(noise()) * Math.exp(-x * 60) * 0.34; }],
  t: [0.5, () => (x) => (Math.sin(TAU * 4180 * x) + 0.6 * Math.sin(TAU * 6930 * x)) * Math.exp(-x * 9) * 0.07],
  w: [0.08, () => (x) => Math.sin(TAU * 940 * x) * Math.exp(-x * 60) * 0.34],
  c: [0.6, () => { const f = high(3500); return (x) => f(noise()) * Math.exp(-x * 7) * 0.26; }],
};
const SCALE = { major: [0, 2, 4, 5, 7, 9, 11], lydian: [0, 2, 4, 6, 7, 9, 11], mixo: [0, 2, 4, 5, 7, 9, 10] };
const deg = (t, sc) => { const d = parseInt(t, 10) - 1; let o = 0; for (const c of t) { if (c === "'") o += 12; if (c === ',') o -= 12; if (c === '#') o += 1; if (c === 'b') o -= 1; } return sc[d % 7] + 12 * Math.floor(d / 7) + o; };

/* A tune. steps: eighths in a bar. lead: one token a step, "-" holds and "." rests. chords: one scale step a bar (7 adds the seventh).
   back: how the chord is strummed, bass: which chord notes the bass plays, drums: letters from D, "." rests, one bar each, the last one every fourth bar. */
const SONGS = {
  m_title: { bpm: 176, steps: 6, key: 67, scale: 'major', lead_: 'organ', also: ['pipes', -12, 0.5], back_: ['organ', 0.34], bass_: ['tuba', 1], wet: 0.24, swing: 0,
    chords: '1 1 4 1 2 5 1 5 1 1 3 6 4 1 5 1 1 5 6 1 4 1 2 5 1 5 4 6 1 5 1 1', back: '. . x . x .', bass: '1 . . . . . ', drums: ['k.t.h.', 'k.h.h.', 'k.t.h.', 'k.h.bh'], bells: 1,
    lead: `1 - 3 - 5 - | 1' - - - 7 - | 6 - 5 - 4 - | 3 - - - - . | 2 - 4 - 6 - | 5 - - - 4 - | 3 - 2 - 1 - | 2 - - - - . |
           1 - 3 - 5 - | 1' - - - 2' - | 3' - 2' - 1' - | 6 - - - - . | 4 - 6 - 1' - | 3 - 5 - 1' - | 7 - 2' - 7 - | 1' - - - . . |
           3' - - 2' 1' - | 7 - 1' - 2' - | 1' - - 7 6 - | 5 - - - - . | 4 - - 5 6 - | 3 - 5 - 1' - | 2' - 1' - 6 - | 7 - - - 5 - |
           3' - - 2' 1' - | 7 - 1' - 2' - | 4' - 3' - 2' - | 1' - - - 6 - | 5 - 1' - 3' - | 2' - 7 - 5 - | 1' - 5 - 3 - | 1 - - - . .` },
  m_day: { bpm: 112, steps: 8, key: 65, scale: 'major', lead_: 'vibes', back_: ['pluck', 0.55], bass_: ['bass', 1], wet: 0.26, swing: 0.14, seven: 1,
    chords: '1 6 2 5 1 6 2 5 1 6 2 5 1 6 2 1 4 3 2 5 4 6 2 5 1 6 2 5 1 6 2 1', back: '. x . x . . x .', bass: '1 . . 5 1 . 5 .', drums: ['k.h.b.h.', 'k.hhb.h.', 'k.h.b.h.', 'k.h.b.hw'],
    lead: `5 - 3 5 - - 6 - | 5 - 3 - 1 - - . | 2 - 4 6 - - 5 4 | 5 - - - . . . . | 5 - 3 5 - - 1' - | 7 - 6 5 - - 3 - | 4 - 6 - 2 - 4 - | 3 - - - . . . . |
           . 3 5 6 1' - - 6 | 1' - 6 - 5 - 3 - | . 2 4 6 7 - - 6 | 5 - - 4 3 - 2 - | . 3 5 6 1' - - 2' | 3' - 1' - 6 - - - | 2' - 1' 6 4 - 2 - | 1 - - - . . . . |
           6 - - 1' - - 6 - | 5 - - 3 - - - - | 4 - - 6 - - 4 - | 3 - - 2 - - - - | 6 - - 1' - - 2' - | 3' - - 1' - - - - | 2' - 1' - 7 - 6 - | 5 - - - . . 5 5 |
           5 - 3 5 - - 6 - | 5 - 3 - 1 - - . | 2 - 4 6 - - 5 4 | 5 - - - . . . . | 5 - 3 5 - - 1' - | 3' - 2' 1' - - 6 - | 5 - 4 - 2 - 7, - | 1 - - - . . . .` },
  m_day2: { bpm: 132, steps: 8, key: 72, scale: 'major', lead_: 'reed', also: ['bells', 12, 0.18], back_: ['pluck', 0.62], bass_: ['tuba', 0.9], wet: 0.18, swing: 0.10,
    chords: '1 1 5 5 5 5 1 1 1 1 4 4 2 1 5 1 4 4 1 1 5 5 1 1 4 4 1 1 2 5 1 1', back: '. . x . . . x .', bass: '1 . . . 5 . . .', drums: ['k.h.s.h.', 'k.h.s.hh', 'k.h.s.h.', 'k.hws.w.'],
    lead: `5 - 5 6 5 - 3 - | 1 - 3 - 5 - - . | 2 - 2 3 2 - 7, - | 5, - 7, - 2 - - . | 4 - 4 5 4 - 2 - | 7, - 2 - 4 - - . | 3 - 5 - 1' - 5 - | 3 - - - . . 3 4 |
           5 - 5 6 5 - 3 - | 1 - 3 - 5 - 6 7 | 1' - 6 - 4 - 6 - | 1' - - - . . 1' 1' | 2' - 1' 6 4 - 6 - | 1' - 5 - 3 - 5 - | 4 - 2 - 7, - 2 - | 1 - 1 - 1 - . . |
           6 - - 5 4 - 6 - | 1' - - 6 4 - - . | 5 - - 4 3 - 5 - | 1' - - 5 3 - - . | 4 - - 3 2 - 4 - | 7 - - 6 5 - 4 - | 3 - 5 - 1' - 3' - | 1' - - - . . . . |
           6 - - 5 4 - 6 - | 1' - 2' - 1' - 6 - | 5 - - 4 3 - 5 - | 1' - 3' - 1' - 5 - | 4 - 6 - 2' - 1' - | 7 - 6 - 5 - 4 - | 3 - 2 - 1 - 7, - | 1 - - - 1' - . .` },
  m_night: { bpm: 80, steps: 8, key: 74, scale: 'major', lead_: 'box', back_: ['box', 0.26], bass_: ['bass', 0.6], pad: 1, wet: 0.42, swing: 0, seven: 1,
    chords: '1 5 6 4 1 5 4 5 6 3 4 1 2 5 1 1', back: 'x x x x x x x x', roll: 1, bass: '1 . . . . . . .', drums: ['........', '........', '........', '....t...'],
    lead: `3 - 5 - 1' - 7 - | 5 - - - 2 - - - | 1 - 3 - 6 - 5 - | 4 - - - 6 - - - | 5 - 1' - 3' - 2' - | 7 - - - 5 - - - | 6 - 5 - 4 - 1 - | 2 - - - - - . . |
           3' - - - 1' - 6 - | 7 - - - 5 - 3 - | 6 - - - 4 - 1 - | 5 - - - 3 - - - | 4 - 6 - 2' - 1' - | 7 - 5 - 2 - 4 - | 3 - - - 5 - 1' - | 1' - - - - - . .` },
  a_organ: { bpm: 158, steps: 6, key: 72, scale: 'major', lead_: 'organ', also: ['pipes', 12, 0.3], back_: ['pipes', 0.5], bass_: ['tuba', 0.8], wet: 0.2, swing: 0, bells: 1,
    chords: '1 1 5 5 5 5 1 1 1 4 5 1 4 1 5 1', back: '. . x . x .', bass: '1 . . . . .', drums: ['k.t.t.', 'k.t.t.', 'k.t.t.', 'k.t.tt'],
    lead: `3 - 4 - 5 - | 5 - 6 - 5 - | 2 - 3 - 4 - | 4 - 5 - 4 - | 7, - 2 - 4 - | 6 - 5 - 4 - | 3 - 5 - 1' - | 5 - - - - . | 1' - 7 - 1' - | 2' - 1' - 6 - | 5 - 4 - 5 - | 1' - - - - . | 4 - 6 - 1' - | 3 - 5 - 1' - | 2 - 4 - 7 - | 1' - - - . .` },
};
function song(name, S) {
  const sc = SCALE[S.scale], st = 60 / S.bpm / 2, bars = S.lead.split('|').map((b) => b.trim().split(/\s+/)), ch = S.chords.split(' ').map(Number), N = bars.length, len = Math.round(N * S.steps * st * SR);
  if (ch.length !== N) throw new Error(`${name}: ${ch.length} chords for ${N} bars`);
  bars.forEach((b, i) => { if (b.length !== S.steps) throw new Error(`${name} bar ${i + 1}: ${b.join(' ')}`); });
  const a = new Float32Array(len), at = (k) => (k + (k % 2 ? S.swing : 0)) * st;
  const note = (ins, k, held, midi, vol) => { const t = at(k), q = I[ins], f = hz(midi), d = held * st * 0.94, o = Math.round(t * SR), m = Math.round((d + q.tail) * SR); for (let i = 0; i < m; i++) a[(o + i) % len] += q.f(i / SR, f, d) * vol; };
  const all = bars.flat();
  for (let i = 0; i < all.length;) {
    let k = 1;
    while (i + k < all.length && all[i + k] === '-') k++;
    if (all[i] !== '.') {
      const m = S.key + deg(all[i], sc), v = 0.92 + 0.08 * Math.sin(i * 1.7) + (i % S.steps === 0 ? 0.08 : 0);
      note(S.lead_, i, k, m, v);
      if (S.also) note(S.also[0], i, k, m + S.also[1], S.also[2]);
    }
    i += k;
  }
  const back = S.back.trim().split(/\s+/), bass = S.bass.trim().split(/\s+/);
  for (let b = 0; b < N; b++) {
    const root = ch[b], tone = (j) => S.key + deg(String(root), sc) + 0 * j, third = (n) => { const i = root - 1 + n; return S.key + sc[i % 7] + 12 * Math.floor(i / 7); };
    let notes = [third(0), third(2), third(4)];
    if (S.seven) notes.push(third(6));
    notes = notes.map((m) => { while (m > S.key + 2) m -= 12; while (m < S.key - 10) m += 12; return m; }).sort((x, y) => x - y); // close together, under the tune
    back.forEach((c, j) => { if (c !== 'x') return; if (S.roll) note(S.back_[0], b * S.steps + j, 1.5, notes[(j * 2 + (j >> 2)) % notes.length] - (j % 4 === 0 ? 12 : 0), S.back_[1]); else notes.forEach((m, q) => note(S.back_[0], b * S.steps + j + q * 0.03, 1, m, S.back_[1])); });
    bass.forEach((c, j) => { if (c === '.') return; let m = c === '1' ? tone(0) : third(4); while (m > 50) m -= 12; while (m < 36) m += 12; let k = 1; while (j + k < bass.length && bass[j + k] === '.') k++; note(S.bass_[0], b * S.steps + j, Math.min(k, 3.2), m, S.bass_[1]); });
    if (S.pad) notes.forEach((m) => note('pad', b * S.steps, S.steps, m - 12, 0.5));
    if (S.bells && b % 4 === 3) [0, 2, 4, 7].forEach((n, q) => note('bells', b * S.steps + 2 + q, 1, third(n) + 12, 0.28));
    [...S.drums[b % 4]].forEach((c, j) => { if (!D[c]) return; const [d, make] = D[c], f = make(), o = Math.round(at(b * S.steps + j) * SR); for (let i = 0; i < d * SR; i++) a[(o + i) % len] += f(i / SR) * 0.7; });
  }
  const out = room(a, S.wet), l = low(8200);
  for (let i = 0; i < len; i++) out[i] = Math.tanh(l(out[i]) * 0.85);
  wav(name, out, true, 0.86);
  return `${name} ${(len / SR).toFixed(0)}s`;
}

// ---- voices: a buzz through three resonances
const VOWEL = { a: [850, 1350, 2800], e: [560, 1850, 2600], i: [320, 2300, 3000], o: [520, 950, 2500], u: [340, 850, 2300], y: [430, 1500, 2550] };
function voice(a, start, dur, pitch, vowel, vol, up = 1, breath = 0.05, loop = false) { // pitch: function of 0..1, up: size of the head
  const o = Math.round(start * SR), m = Math.round(dur * SR), F = VOWEL[vowel].map((f, i) => [band(f * up, [7, 9, 10][i]), [1, 0.75, 0.4][i]]);
  let p = rnd();
  for (let i = 0; i < m; i++) {
    const u = i / m, f = pitch(u, i / SR);
    p += f / SR;
    p -= Math.floor(p);
    const src = (p * 2 - 1) - (p < f / SR ? 1 - p * SR / f : 0) + noise() * breath, e = Math.min(1, u * 9) * Math.min(1, (1 - u) * 5);
    let s = 0;
    for (const [b, g] of F) s += b(src) * g;
    const k = loop ? (o + i) % a.length : o + i;
    if (k < a.length) a[k] += s * e * vol;
  }
}
const FX = {
  // people
  scream: (n) => { seed = 40 + n * 13; const a = new Float32Array(SR * 1.9); for (let i = 0; i < 9; i++) { const t0 = rnd() * 0.32, d = 0.75 + rnd() * 0.75, p = 520 + rnd() * 420, top = p * (1.25 + rnd() * 0.45), vib = 5 + rnd() * 3; voice(a, t0, d, (u, t) => (u < 0.18 ? mix(p, top, u / 0.18) : mix(top, p * 0.8, ((u - 0.18) / 0.82) ** 1.7)) * (1 + 0.035 * Math.sin(TAU * vib * t)), 'aaeai'[i % 5], 0.5 + rnd() * 0.5, 1.12 + rnd() * 0.2, 0.22); } return room(a, 0.25, 1, false); },
  cheer: () => { seed = 91; const a = new Float32Array(SR * 1.7); for (let i = 0; i < 14; i++) { const p = 200 + rnd() * 330; voice(a, rnd() * 0.3, 0.7 + rnd() * 0.6, (u, t) => p * (1 + 0.35 * Math.sin(u * Math.PI)) * (1 + 0.02 * Math.sin(TAU * 6 * t)), 'eayoi'[i % 5], 0.6, 1.05 + rnd() * 0.15, 0.2); } return room(a, 0.3, 1, false); },
  laugh: () => { seed = 5; const a = new Float32Array(SR * 0.9); for (let i = 0; i < 5; i++) voice(a, i * 0.145, 0.11, (u) => (520 - i * 34) * (1.1 - u * 0.25), 'a', 1 - i * 0.12, 1.2, 0.3); return room(a, 0.2, 1, false); },
  hum: () => { // a crowd that talks, eight seconds round
    seed = 77; const a = new Float32Array(SR * 9), v = Object.keys(VOWEL);
    for (let who = 0; who < 26; who++) { const base = 105 + rnd() * 190, up = base > 190 ? 1.16 : 1.0; let t = rnd() * 0.5; while (t < 9) { const words = 2 + Math.floor(rnd() * 7); for (let w = 0; w < words; w++) { const d = 0.09 + rnd() * 0.16, p = base * (0.92 + rnd() * 0.3); voice(a, t % 9, d, (u) => p * (1.06 - u * 0.12), v[Math.floor(rnd() * v.length)], 0.3 + rnd() * 0.3, up, 0.08, true); t += d + 0.015; } t += 0.3 + rnd() * 1.7; } }
    const l = low(2300), h = high(170); for (let k = 0; k < 2; k++) for (let i = 0; i < a.length; i++) if (k) a[i] = h(l(a[i])); else h(l(a[i])); return room(a, 0.5, 1.2); },
  // menus and building
  click: () => blip([[0, 0.018, 1500, 1100, 0.5, 't'], [0, 0.008, 3000, 2000, 0.3, 'n']]),
  tick: () => blip([[0, 0.02, 2100, 1700, 0.4, 't']]),
  open: () => blip([[0, 0.09, 300, 900, 0.25, 'n'], [0.02, 0.07, 620, 930, 0.35, 't']]),
  no: () => blip([[0, 0.09, 196, 185, 0.5, 'r'], [0.11, 0.14, 147, 138, 0.5, 'r']]),
  piece: () => blip([[0, 0.05, 420, 260, 0.6, 't'], [0.035, 0.09, 1250, 1240, 0.35, 'm'], [0, 0.02, 2600, 1200, 0.4, 'n']]),
  unpiece: () => blip([[0, 0.05, 900, 880, 0.3, 'm'], [0.04, 0.07, 320, 180, 0.6, 't']]),
  thud: () => blip([[0, 0.2, 130, 52, 1, 't'], [0, 0.09, 900, 200, 0.5, 'n'], [0.05, 0.12, 640, 636, 0.2, 'm']]),
  path: () => blip([[0, 0.06, 1500, 500, 0.5, 'n'], [0.0, 0.05, 260, 170, 0.6, 't'], [0.07, 0.05, 1300, 450, 0.4, 'n'], [0.07, 0.05, 300, 190, 0.5, 't']]),
  plant: () => blip([[0, 0.13, 2600, 900, 0.35, 'n'], [0.03, 0.08, 380, 620, 0.35, 't'], [0.10, 0.10, 760, 1010, 0.22, 't']]),
  put: () => blip([[0, 0.07, 480, 220, 0.7, 't'], [0, 0.03, 2200, 900, 0.35, 'n']]),
  dig: () => blip([[0, 0.17, 700, 260, 0.8, 'n'], [0.03, 0.11, 120, 70, 0.6, 't']]),
  sweep: () => blip([[0, 0.20, 4200, 1600, 0.4, 'n'], [0.05, 0.12, 900, 1500, 0.12, 't']]),
  crash: () => blip([[0, 0.45, 1600, 160, 1, 'n'], [0, 0.22, 150, 45, 0.9, 't'], [0.06, 0.25, 830, 822, 0.25, 'm'], [0.14, 0.25, 1210, 1202, 0.2, 'm']]),
  splash: (n = 0) => { seed = 60 + n; const L = 1.15, a = new Float32Array(SR * L), f = band(900, 0.5), h = high(500); for (let i = 0; i < a.length; i++) { const x = i / SR; a[i] = (f(noise()) * 1.6 + h(noise()) * 0.28) * Math.min(1, x / 0.03) * Math.exp(-x * 4.6); } for (let k = 0; k < 26; k++) { const t0 = 0.1 + rnd() * 0.8, p = 500 + rnd() * 1300; for (let i = 0; i < SR * 0.045; i++) { const x = i / SR, q = Math.round(t0 * SR) + i; if (q < a.length) a[q] += Math.sin(TAU * (p * x + p * 5 * x * x)) * Math.exp(-x * 70) * 0.16; } } return a; },
  hammer: () => blip([[0, 0.05, 210, 150, 0.7, 't'], [0, 0.035, 2400, 2380, 0.4, 'm'], [0, 0.012, 3000, 1500, 0.6, 'n'], [0.16, 0.05, 220, 155, 0.6, 't'], [0.16, 0.035, 2480, 2460, 0.35, 'm'], [0.16, 0.012, 3000, 1500, 0.5, 'n'], [0.36, 0.06, 200, 140, 0.8, 't'], [0.36, 0.04, 2360, 2340, 0.45, 'm']]),
  break: () => blip([[0, 0.12, 740, 730, 0.5, 'm'], [0.09, 0.3, 420, 90, 0.7, 'r'], [0, 0.3, 1200, 200, 0.5, 'n'], [0.36, 0.09, 300, 120, 0.6, 'r']]),
  pop: () => blip([[0, 0.05, 900, 200, 0.8, 'n'], [0, 0.03, 1400, 500, 0.5, 't']]),
  // little tunes
  cash: () => ring([[0, 88], [0.07, 93], [0.07, 100]], 'bells', 0.9),
  hire: () => ring([[0, 67], [0.10, 71], [0.20, 74]], 'reed', 0.10),
  idea: () => ring([[0, 76], [0.08, 81], [0.16, 85], [0.24, 88]], 'vibes', 0.5),
  land: () => ring([[0, 60], [0.12, 64], [0.24, 67], [0.24, 72]], 'pluck', 0.4),
  wand: () => ring(Array.from({ length: 12 }, (_, i) => [i * 0.032, 72 + [0, 4, 7, 11, 12, 16, 19, 23, 24, 28, 31, 35][i]]), 'bells', 0.3),
  fanfare: () => ring([[0, 67, 0.12], [0.13, 67, 0.06], [0.20, 72, 0.16], [0.38, 76, 0.16], [0.56, 79, 0.5], [0, 60, 0.12], [0.20, 64, 0.16], [0.38, 67, 0.16], [0.56, 72, 0.5], [0.56, 64, 0.5]], 'organ', 0.2),
  rank: () => ring([[0, 60, 0.16], [0, 67, 0.16], [0.18, 64, 0.16], [0.18, 72, 0.16], [0.36, 67, 0.16], [0.36, 76, 0.16], [0.54, 72, 0.3], [0.54, 79, 0.3], [0.90, 74, 0.14], [0.90, 81, 0.14], [1.06, 76, 0.9], [1.06, 84, 0.9], [1.06, 67, 0.9], [1.06, 72, 0.9], [1.06, 48, 0.9]], 'organ', 0.2),
  title: () => ring([[0, 74], [0.1, 79], [0.2, 83], [0.3, 86]], 'bells', 0.8),
  bell: () => ring([[0, 86], [0.16, 86], [0.32, 86]], 'bells', 0.7),
  whistle: () => { seed = 8; const a = new Float32Array(SR * 1.3), f = band(1100, 2); for (const [t0, d] of [[0, 0.32], [0.42, 0.75]]) for (let i = 0; i < d * SR; i++) { const x = i / SR, e = Math.min(1, x / 0.05) * Math.min(1, (d - x) / 0.12), w = 1 - 0.05 * Math.exp(-x * 14); a[Math.round(t0 * SR) + i] += (sines(x * w, 660, 1, 0.5, 1.26, 0.45, 1.5, 0.4, 2, 0.2) + f(noise()) * 0.6) * e * 0.4; } return room(a, 0.3, 1, false); },
  // things that go on and on
  lift: () => { seed = 12; const a = new Float32Array(Math.round(SR * 0.96)), n = a.length; for (let k = 0; k < 8; k++) { const o = Math.round(k * n / 8), v = 0.8 + rnd() * 0.3, b1 = band(1250 + rnd() * 120, 9), b2 = band(2350 + rnd() * 200, 8); for (let i = 0; i < SR * 0.07; i++) { const x = i / SR, s = noise() * Math.exp(-x * 130); a[(o + i) % n] += (b1(s) * 2.2 + b2(s) * 1.6 + Math.sin(TAU * 170 * x) * Math.exp(-x * 70) * 0.6 + s * 0.3) * v; } } return a; },
  steel: () => wash(2.4, 21, [[260, 0.8, 1.2], [620, 1.4, 0.8], [1500, 2.5, 0.35]], (t) => 0.8 + 0.2 * Math.sin(TAU * 5 / 2.4 * t)),
  wood: () => { const a = wash(2.4, 22, [[130, 0.9, 1.8], [330, 1.2, 1.1], [900, 1.5, 0.35]], () => 0.7), n = a.length; for (let k = 0; k < 16; k++) { const o = Math.round((k + (k % 2 ? -0.28 : 0)) * n / 16); for (let i = 0; i < SR * 0.09; i++) { const x = i / SR; a[(o + i + n) % n] += Math.sin(TAU * (150 - 380 * x) * x) * Math.exp(-x * 42) * 0.55; } } return a; },
  stream: () => { const a = wash(3.2, 23, [[500, 0.6, 0.8], [1700, 0.9, 0.8], [3600, 1.2, 0.4]], (t) => 0.85 + 0.15 * Math.sin(TAU * 3 / 3.2 * t)), n = a.length; for (let k = 0; k < 60; k++) { const o = Math.floor(rnd() * n), p = 500 + rnd() * 1000; for (let i = 0; i < SR * 0.05; i++) { const x = i / SR; a[(o + i) % n] += Math.sin(TAU * (p * x + p * 4 * x * x)) * Math.exp(-x * 60) * 0.10; } } return a; },
  wind: () => wash(4.2, 25, [[240, 0.6, 1.5], [620, 1.1, 0.9], [1500, 1.6, 0.30]], (t) => 0.72 + 0.17 * Math.sin(TAU * 3 / 4.2 * t) + 0.11 * Math.sin(TAU * 8 / 4.2 * t + 1)),
  rain: () => { const a = wash(3.0, 24, [[2600, 0.5, 1], [5200, 0.8, 0.9]], () => 1), n = a.length; for (let k = 0; k < 220; k++) { const o = Math.floor(rnd() * n), v = 0.1 + rnd() * 0.25; for (let i = 0; i < SR * 0.006; i++) a[(o + i) % n] += noise() * v * (1 - i / (SR * 0.006)); } return a; },
  birds: () => { seed = 31; const a = new Float32Array(SR * 11), n = a.length; for (let k = 0; k < 15; k++) { const t0 = rnd() * 11, p = 2300 + rnd() * 1900, many = 2 + Math.floor(rnd() * 5), v = 0.25 + rnd() * 0.75, kind = Math.floor(rnd() * 3), gap = 0.09 + rnd() * 0.08; for (let j = 0; j < many; j++) { const d = 0.05 + rnd() * 0.05, o = Math.round((t0 + j * gap) * SR); let ph = 0; for (let i = 0; i < d * SR; i++) { const u = i / (d * SR), f = p * (kind === 0 ? 1.25 - u * 0.45 : kind === 1 ? 0.9 + u * 0.35 : 1 + 0.16 * Math.sin(u * 19)); ph += f / SR; a[(o + i) % n] += Math.sin(TAU * ph) * Math.sin(u * Math.PI) * v * 0.5; } } } return room(a, 0.7, 1.3); },
  crickets: () => { seed = 32; const a = new Float32Array(SR * 6), n = a.length; for (let who = 0; who < 5; who++) { const p = 3900 + who * 210, v = 0.25 + rnd() * 0.5, off = rnd() * 6, each = [0.5, 0.75, 0.6, 1.0, 0.75][who]; for (let k = 0; k < Math.round(6 / each); k++) for (let j = 0; j < 3; j++) { const o = Math.round((off + k * each + j * 0.045) * SR); for (let i = 0; i < SR * 0.03; i++) { const u = i / (SR * 0.03); a[(o + i) % n] += Math.sin(TAU * p * i / SR) * Math.sin(u * Math.PI) * v * 0.3; } } } return room(a, 0.4, 1.2); },
};
const LOOPS = ['hum', 'lift', 'steel', 'wood', 'stream', 'rain', 'wind', 'birds', 'crickets'], TWICE = { scream: 3, splash: 2 };
/** Noise that never repeats itself audibly and joins up at the ends. */
function wash(len, s, bands, swell) {
  seed = s;
  const n = Math.round(len * SR), src = Float32Array.from({ length: n }, noise), a = new Float32Array(n);
  for (const [f, q, v] of bands) { const b = band(f, q); for (let i = 0; i < 4000; i++) b(src[n - 4000 + i]); for (let i = 0; i < n; i++) a[i] += b(src[i]) * v; }
  for (let i = 0; i < n; i++) a[i] *= swell(i / SR);
  return a;
}
/** [start, length, from, to, volume, t triangle | r rough | m metal | n noise] */
function blip(list) {
  seed = 3;
  const a = new Float32Array(Math.ceil((Math.max(...list.map((l) => l[0] + l[1])) + 0.03) * SR));
  for (const [t0, d, f0, f1, v, w] of list) {
    let p = 0;
    const o = Math.round(t0 * SR), m = Math.round(d * SR), b = w === 'n' ? band(Math.sqrt(f0 * f1), 0.6) : null;
    for (let i = 0; i < m; i++) {
      const u = i / m, x = i / SR, f = f0 * (f1 / f0) ** u;
      p += f / SR;
      const q = p - Math.floor(p), s = w === 'n' ? b(noise()) * 2.4 : w === 'm' ? (Math.sin(TAU * p) + 0.6 * Math.sin(TAU * p * 2.76) + 0.3 * Math.sin(TAU * p * 5.4)) * 0.6 : w === 'r' ? (q < 0.5 ? 1 : -1) * 0.6 + (q * 2 - 1) * 0.3 : (q < 0.5 ? 4 * q - 1 : 3 - 4 * q);
      a[o + i] += s * v * Math.min(1, x / 0.002) * (1 - u) ** 1.6;
    }
  }
  return a;
}
function ring(list, ins, held) {
  const q = I[ins], a = new Float32Array(Math.ceil((Math.max(...list.map((l) => l[0] + (l[2] ?? held))) + q.tail) * SR));
  for (const [t0, m, d] of list) { const o = Math.round(t0 * SR), n = Math.round(((d ?? held) + q.tail) * SR); for (let i = 0; i < n && o + i < a.length; i++) a[o + i] += q.f(i / SR, hz(m), d ?? held); }
  return room(a, 0.25, 1, false);
}
function make(n) {
  if (SONGS[n]) return song(n, SONGS[n]);
  const many = TWICE[n] ?? 1;
  for (let i = 0; i < many; i++) wav(many > 1 ? n + (i + 1) : n, FX[n](i), LOOPS.includes(n), LOOPS.includes(n) ? 0.8 : 0.9);
  return n;
}
const IMPORT = (loop) => `[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]\n\nforce/8_bit=false\nforce/mono=true\nforce/max_rate=false\nforce/max_rate_hz=44100\nedit/trim=false\nedit/normalize=false\nedit/loop_mode=${loop ? 1 : 0}\nedit/loop_begin=0\nedit/loop_end=-1\ncompress/mode=2\n`;
if (isMainThread) {
  mkdirSync(OUT, { recursive: true });
  const t = Date.now(), want = process.argv.slice(2), jobs = (want.length ? want : [...Object.keys(SONGS), ...Object.keys(FX)]), hands = 4;
  // four workers share the list
  await Promise.all(Array.from({ length: Math.min(hands, jobs.length) }, () => new Promise((ok, bad) => {
    const w = new Worker(fileURLToPath(import.meta.url), { workerData: 1 });
    const next = () => { const j = jobs.shift(); if (j) w.postMessage(j); else w.terminate().then(ok); };
    w.on('message', (m) => { if (m.error) bad(new Error(m.error)); else { if (SONGS[m.name]) console.log(m.said); next(); } });
    w.on('error', bad);
    next();
  })));
  for (const f of readdirSync(OUT).filter((q) => q.endsWith('.wav'))) if (!existsSync(`${OUT}/${f}.import`)) writeFileSync(`${OUT}/${f}.import`, IMPORT(SONGS[f.slice(0, -4)] || LOOPS.includes(f.slice(0, -4))));
  const l = readdirSync(OUT).filter((q) => q.endsWith('.wav'));
  console.log(`${l.length} sounds, ${(l.reduce((s, f) => s + statSync(`${OUT}/${f}`).size, 0) / 1048576).toFixed(1)} MB before packing, ${((Date.now() - t) / 1000).toFixed(1)} s`);
} else parentPort.on('message', (n) => { try { parentPort.postMessage({ name: n, said: make(n) }); } catch (e) { parentPort.postMessage({ error: `${n}: ${e.stack}` }); } });
