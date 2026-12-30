// Testers that tap everything, several at once: node tools/taps.mjs [seconds] [testers] [first seed] [together]
// "together" puts them all into one shared park on a real server, and at the end their parks must be the same.
// Each is a real copy of the game without a window (project/tests/taps.gd). Odd ones use fingers, even ones a mouse and keys.
// Every mistake the game reports is printed once with the way to it, and makes this fail: the finished game may stop dead where a test copy only complains.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { start } from '../server.mjs';
import { openStore } from '../store.mjs';

const [secs = 40, many = 3, first = Date.now() % 90000] = process.argv.slice(2, 5).map(Number), together = process.argv.includes('together');
const root = path.resolve(import.meta.dirname, '..');
const kill = (p) => process.platform === 'win32' ? spawnSync('taskkill', ['/PID', String(p.pid), '/T', '/F']) : p.kill('SIGKILL');
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'cwt-'));
const server = together ? await start({ port: 0, store: await openStore({ DATA_DIR: path.join(tmp, 'data') }), wait: 1500, quiet: 5000, linger: 400, flushEvery: 500 }) : null;
const run = (seed) => new Promise((ok) => {
  let s = '';
  const more = together ? [`server=http://localhost:${server.port}`, `code=${path.join(tmp, 'code.txt').replaceAll('\\', '/')}`, ...(seed === first ? ['host=1'] : [])] : [];
  // With a debugger that never waits, calls on things that are gone are reported too.
  const p = spawn('sh', ['g.sh', '-d', '--ignore-error-breaks', '--headless', '--audio-driver', 'Dummy', '--path', 'project', '-s', 'res://tests/taps.gd', '--', `seed=${seed}`, `phone=${seed % 2}`, `secs=${secs}`, ...more], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
  p.stdout.on('data', (d) => { s += d; });
  p.stderr.on('data', (d) => { s += d; });
  const late = setTimeout(() => { s += '\nERROR: it stood still\n'; kill(p); }, (secs + 150) * 1000); // a computer without much memory left needs a minute to start them
  p.on('exit', () => { clearTimeout(late); ok({ seed, s }); });
});
const t = Date.now();
const all = await Promise.all(Array.from({ length: many }, (_, i) => run(first + i)));
await server?.stop();
fs.rmSync(tmp, { recursive: true, force: true });
const found = new Map(), pressed = new Map(), did = new Map();
for (const { seed, s } of all) {
  const l = s.split(/\r?\n/);
  if (!l.includes('taps ended well')) l.push('ERROR: it did not come to its end');
  for (let i = 0; i < l.length; i++) {
    if (!/^(SCRIPT ERROR|USER ERROR|ERROR|Parse Error)/.test(l[i]) || /leaked|still in use at exit/.test(l[i])) continue;
    const way = [l[i]];
    for (let j = i + 1; j < l.length && /^\s+(at:|\[|GDScript)/.test(l[j]); j++) if (!l[j].includes('GDScript')) way.push(l[j].trimEnd());
    const key = way.slice(0, 2).join('|').replace(/\d{5,}/g, 'N').replace(/@\w+@\d+/g, '@');
    const f = found.get(key) ?? { n: 0, seeds: new Set(), way };
    f.n++; f.seeds.add(seed); found.set(key, f);
  }
  for (const [tag, m] of [['done: ', did], ['buttons: ', pressed]]) {
    const q = l.find((x) => x.startsWith(tag));
    for (const [, k, n] of (q ?? '').matchAll(/"((?:[^"\\]|\\.)*)": (\d+)/g)) m.set(k, (m.get(k) ?? 0) + Number(n));
  }
}
for (const { seed } of all) fs.rmSync(path.join(process.env.APPDATA ?? '', 'Godot/app_userdata/Coaster World', 'test_taps' + seed), { recursive: true, force: true });
console.log(`${many} testers, ${Math.round((Date.now() - t) / 1000)} s, seeds ${first} to ${first + many - 1}`);
console.log([...did].map(([k, n]) => `${k} ${n}`).join(', '));
console.log(`${pressed.size} different buttons`);
if (together) {
  const ends = all.map(({ s }) => new Set([...s.matchAll(/^park: (\d+)/gm)].map((m) => m[1])));
  for (const { seed, s } of all) console.log(`seed ${seed} ${/^ends with.*/m.exec(s)?.[0] ?? 'never came back'}`);
  const one = [...ends[0]].find((m) => ends.every((e) => e.has(m)));
  if (one) console.log('all have the same park');
  else found.set('differ', { n: 1, seeds: new Set(all.map((a) => a.seed)), way: ['The parks differ: ' + ends.map((e) => [...e].join(' ')).join(' / ')] });
}
if (process.env.ALL) console.log([...pressed].sort((a, b) => a[1] - b[1]).map(([k, n]) => `${k} ${n}`).join(' | '));
for (const f of [...found.values()].sort((a, b) => b.n - a.n)) console.log(`\n${f.n} x, seed ${[...f.seeds].join(' ')}\n${f.way.slice(0, 12).join('\n')}`);
console.log(found.size ? `\n${found.size} mistakes` : 'no mistakes');
process.exitCode = found.size ? 1 : 0;
