// Finds one-line GDScript traps: a body that starts on the line of its "func/if/for/match arm" and then carries on underneath.
import { readFileSync, readdirSync, statSync } from 'node:fs';
const files = []; const walk = d => { for (const f of readdirSync(d)) { const p = d + '/' + f; if (statSync(p).isDirectory()) { if (!f.startsWith('.')) walk(p); } else if (f.endsWith('.gd')) files.push(p); } };
walk('project/src'); walk('project/tests');
const depth = s => s.match(/^\t*/)[0].length;
// index of the colon that opens the block, ignoring strings, brackets and :=
function opener(s) { let q = '', b = 0; for (let i = 0; i < s.length; i++) { const c = s[i]; if (q) { if (c === '\\') i++; else if (c === q) q = ''; continue; } if (c === '"' || c === "'") q = c; else if (c === '#') return -1; else if ('([{'.includes(c)) b++; else if (')]}'.includes(c)) b--; else if (c === ':' && b === 0 && s[i + 1] !== '=' ) { if (/^\s*var\b/.test(s.slice(0, i)) || /^\s*for \w+$/.test(s.slice(0, i))) continue; return i; } } return -1; }
let n = 0;
for (const f of files) {
  const L = readFileSync(f, 'utf8').split(/\r?\n/);
  for (let i = 0; i < L.length - 1; i++) {
    const s = L[i]; if (!s.trim() || s.trim().startsWith('#')) continue;
    const k = opener(s); if (k < 0) continue; const rest = s.slice(k + 1).replace(/#.*$/, '').trim(); if (!rest) continue;
    let j = i + 1; while (j < L.length && (!L[j].trim() || L[j].trim().startsWith('#'))) j++;
    if (j < L.length && depth(L[j]) > depth(s) && !/[({\[,]$/.test(s.trim())) { console.log(`${f}:${i + 1} carries on underneath: ${s.trim().slice(0, 110)}`); n++; }
    // an inline if/for that swallows what comes after a semicolon
    const inner = s.match(/;\s*(return|break|continue)\b[^;]*$/); const cond = s.match(/^\s*(if|for|while)\b[^"]*?:.*:.*;\s*(return|break|continue)/);
    if (cond && process.argv[2] === 'all') console.log(`${f}:${i + 1} check nesting: ${s.trim().slice(0, 140)}`);
    // else after a line with a nested inline if
    if (/^\s*(else|elif)\b/.test(L[j] || '') && depth(L[j]) === depth(s) && /:\s.*\b(if|for)\b[^"]*:\s/.test(s.slice(k)) ) console.log(`${f}:${i + 1} else may bind inside: ${s.trim().slice(0, 140)}`);
  }
}
console.log(n, 'broken');
