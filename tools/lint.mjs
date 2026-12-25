// Finds one-line GDScript traps: a body that starts on the line of its "func/if/for/match arm" and then carries on underneath,
// and a statement after a ";" that was meant to run once and is caught in the "for" in front of it.
import { readFileSync, readdirSync, statSync } from 'node:fs';
const files = []; const walk = d => { for (const f of readdirSync(d)) { const p = d + '/' + f; if (statSync(p).isDirectory()) { if (!f.startsWith('.')) walk(p); } else if (f.endsWith('.gd')) files.push(p); } };
walk('project/src'); walk('project/tests');
const depth = s => s.match(/^\t*/)[0].length;
// index of the colon that opens the block, ignoring strings, brackets and :=
function opener(s) { let q = '', b = 0; for (let i = 0; i < s.length; i++) { const c = s[i]; if (q) { if (c === '\\') i++; else if (c === q) q = ''; continue; } if (c === '"' || c === "'") q = c; else if (c === '#') return -1; else if ('([{'.includes(c)) b++; else if (')]}'.includes(c)) b--; else if (c === ':' && b === 0 && s[i + 1] !== '=' ) { if (/^\s*var\b/.test(s.slice(0, i)) || /^\s*for \w+$/.test(s.slice(0, i))) continue; return i; } } return -1; }
// a line without what stands in quotes and remarks, just as long
const bare = (s) => { let o = '', q = ''; for (let i = 0; i < s.length; i++) { const c = s[i]; if (q) { if (c === '\\') { o += '  '; i++; } else if (c === q) { q = ''; o += c; } else o += ' '; continue; } if (c === '#') break; if (c === '"' || c === "'") q = c; o += c; } return o; };
const level = (c) => '([{'.includes(c) ? 1 : ')]}'.includes(c) ? -1 : 0;
const parts = (s) => { const o = []; let b = 0, a = 0; for (let i = 0; i < s.length && b >= 0; i++) { b += level(s[i]); if (s[i] === ';' && b === 0) { o.push(s.slice(a, i)); a = i + 1; } } o.push(s.slice(a)); return o; };
const says = (s, w) => new RegExp('(?<![\\w.])' + w + '(?!\\w)').test(s), LOOP = /(?<![\w.])for (\w+)(?:\s*:\s*[\w.[\]]+)? in /g;
// Everything after the first ";" of a one-line loop should have to do with its variable, or with something set inside it. Not meant: counting, what stands between push and pop, and loops that only repeat.
function caught(line) {
  const s = bare(line), out = [];
  for (const g of s.matchAll(LOOP)) {
    let k = g.index + g[0].length, b = 0; while (k < s.length && !(s[k] === ':' && b === 0)) b += level(s[k++]);
    const all = parts(s.slice(k + 1)), mine = [g[1]]; if (!all.some((p) => says(p, g[1]))) continue;
    let held = 0;
    for (const [j, p] of all.entries()) {
      const near = mine.some((w) => says(p, w)), push = (p.match(/\.push\(/g) || []).length, set = p.match(/^\s*var\s+(\w+)/)?.[1];
      if (j && p.trim() && !near && !held && !push && !/\.pop\(/.test(p) && !/^\s*[\w.]+\s*[-+]=/.test(p) && !/^\s*(break|continue|return|pass)\b/.test(p) && !(set && all.slice(j + 1).some((q) => says(q, set)))) out.push([g[1], p.trim()]);
      held = Math.max(0, held + push - (/\.pop\(/.test(p) ? Number(p.match(/\.pop\((\d*)/)[1] || 1) : 0));
      for (const v of p.matchAll(/(?:var\s+(\w+)|(?<![\w.])(\w+)(?:\.\w+|\[[^\]]*\])*\s*(?:[-+*\/%|&]|<<|>>)?=(?!=))/g)) mine.push(v[1] || v[2]);
      if (new RegExp(LOOP.source + '[^;]*:').test(p)) break; // the loop inside is looked at by itself
    }
  }
  return out;
}
let n = 0;
for (const f of files) {
  const L = readFileSync(f, 'utf8').split(/\r?\n/);
  L.forEach((s, i) => { for (const [v, p] of caught(s)) { console.log(`${f}:${i + 1} runs again for every ${v}: ${p.slice(0, 110)}`); n++; } });
  for (let i = 0; i < L.length - 1; i++) {
    const s = L[i]; if (!s.trim() || s.trim().startsWith('#')) continue;
    const k = opener(s); if (k < 0) continue; const rest = s.slice(k + 1).replace(/#.*$/, '').trim(); if (!rest) continue;
    let j = i + 1; while (j < L.length && (!L[j].trim() || L[j].trim().startsWith('#'))) j++;
    if (j < L.length && depth(L[j]) > depth(s) && !/[({\[,]$/.test(s.trim())) { console.log(`${f}:${i + 1} carries on underneath: ${s.trim().slice(0, 110)}`); n++; }
    // an inline if/for that swallows what comes after a semicolon
    const inner = s.match(/;\s*(return|break|continue)\b[^;]*$/); const cond = s.match(/^\s*(if|for|while)\b[^"]*?:.*:.*;\s*(return|break|continue)/);
    if (cond && process.argv[2] === 'all') console.log(`${f}:${i + 1} check nesting: ${s.trim().slice(0, 140)}`);
    // else after a line that ends in an if of its own belongs to that one
    if (/^\s*(else|elif)\b/.test(L[j] || '') && depth(L[j]) === depth(s) && /[:;]\s*if\b[^;]*:\s/.test(bare(s).slice(k))) { console.log(`${f}:${i + 1} the else below belongs to the if inside: ${s.trim().slice(0, 110)}`); n++; }
  }
}
console.log(n, 'broken');
