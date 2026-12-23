// Three weights of the game's own lettering, written as BMFonts that Godot reads directly: text (7 px capitals), bold, and big (14 px, corners smoothed).
import { writeFileSync } from 'node:fs'; import { Img } from './px.mjs'; import { G, BOLD } from './glyphs.mjs';
const rows = (g) => g.split('|').map((r) => [...r].map((c) => c === '#'));
const bold = (m, c) => BOLD[c] ? rows(BOLD[c]) : m.map((r) => Array.from({ length: r.length + 1 }, (_, x) => !!(r[x] || r[x - 1])));
const twice = (m) => { // scale2x: doubles without jagged steps
  const h = m.length, w = m[0].length, at = (x, y) => (y >= 0 && y < h && x >= 0 && x < w ? m[y][x] : false), o = Array.from({ length: h * 2 }, () => Array(w * 2).fill(false));
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const p = at(x, y), a = at(x, y - 1), b = at(x + 1, y), c = at(x - 1, y), d = at(x, y + 1);
    o[y * 2][x * 2] = c === a && c !== d && a !== b ? a : p; o[y * 2][x * 2 + 1] = a === b && a !== c && b !== d ? b : p; o[y * 2 + 1][x * 2] = d === c && d !== b && c !== a ? c : p; o[y * 2 + 1][x * 2 + 1] = b === d && b !== a && d !== c ? d : p; }
  return o; };
function make(name, size, line, base, gap, f) {
  const cs = Object.entries(G).map(([c, g]) => [c, f(rows(g), c)]); const cw = Math.max(...cs.map(([, m]) => m[0].length)) + 1, ch = Math.max(...cs.map(([, m]) => m.length)) + 1, o = new Img(cw * 16, ch * Math.ceil(cs.length / 16));
  let t = `info face="${name}" size=${size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=0 padding=0,0,0,0 spacing=0,0\ncommon lineHeight=${line} base=${base} scaleW=${o.w} scaleH=${o.h} pages=1 packed=0\npage id=0 file="${name}.png"\nchars count=${cs.length}\n`;
  cs.forEach(([c, m], i) => { const x = (i % 16) * cw, y = (i >> 4) * ch; m.forEach((r, j) => r.forEach((b, k) => b && o.set(x + k, y + j, '#ffffff'))); t += `char id=${c.codePointAt(0)} x=${x} y=${y} width=${m[0].length} height=${m.length} xoffset=0 yoffset=0 xadvance=${m[0].length + gap} page=0 chnl=15\n`; });
  o.save(`project/art/${name}.png`); writeFileSync(`project/art/${name}.fnt`, t); }
make('text', 8, 10, 7, 1, (m) => m); make('bold', 8, 10, 7, 1, bold); make('big', 16, 19, 14, 1, (m, c) => twice(bold(m, c)));
console.log('fonts', Object.keys(G).length, 'letters');
