// Exports the game with the installed Godot. node tools/build.mjs [web|windows|all] [debug] [quick] [server=https://...]
// quick leaves out the small copies, for trying something. web -> build/web, ready for server.mjs. windows -> build/windows/CoasterWorld.exe, one file that runs without installing.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { squeeze } from './squeeze.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const args = process.argv.slice(2), debug = args.includes('debug'), quick = args.includes('quick'), what = ['web', 'windows', 'all'].find((k) => args.includes(k)) || 'web';
const server = args.find((a) => a.startsWith('server='))?.slice(7);
if (server !== undefined) fs.writeFileSync(path.join(ROOT, 'project/server.txt'), server + '\n'); // where a copy that did not come from the web finds the server

function godot(preset) {
  const r = spawnSync('bash', ['g.sh', '--headless', '--path', 'project', debug ? '--export-debug' : '--export-release', preset], { cwd: ROOT, encoding: 'utf8' });
  const bad = (r.stdout + r.stderr).split('\n').filter((l) => /SCRIPT ERROR|Parse Error|ERROR: (?!.*(leaked|in use|still being used))/.test(l));
  if (bad.length) console.log(bad.join('\n'));
  if (r.status) { console.error('Export failed', r.status, r.stderr.slice(-900)); process.exit(1); }
}

if (what !== 'windows') {
  const out = path.join(ROOT, 'build/web'), t = Date.now();
  fs.mkdirSync(out, { recursive: true });
  godot('Web');
  for (const f of fs.readdirSync(path.join(ROOT, 'web'))) fs.copyFileSync(path.join(ROOT, 'web', f), path.join(out, f));
  // Browsers keep audio worklets for https. Without one the engine would stop at start; let it play sound the plain way instead.
  const p = path.join(out, 'index.js');
  let s = fs.readFileSync(p, 'utf8');
  const swap = (from, to) => {
    const n = s.match(new RegExp(from, 'g'))?.length;
    if (n !== 1) { console.error('Engine changed: expected one match for', from, 'and found', n || 0); process.exit(1); }
    s = s.replace(new RegExp(from), to);
  };
  swap('audioPositionWorkletPromise\\s*=\\s*ctx\\.audioWorklet\\.addModule\\(path\\)', () => 'audioPositionWorkletPromise=ctx.audioWorklet?ctx.audioWorklet.addModule(path):Promise.resolve()');
  swap('this\\._source\\.connect\\(this\\.getPositionWorklet\\(\\)\\)', () => '(GodotAudio.ctx.audioWorklet&&this._source.connect(this.getPositionWorklet()))');
  fs.writeFileSync(p, s);
  fs.writeFileSync(path.join(out, 'build.json'), JSON.stringify({ debug: debug || quick }) + '\n');
  const total = squeeze(out, !debug && !quick);
  console.log(`web built in ${((Date.now() - t) / 1000).toFixed(0)} s${total ? `, download ${(total / 1048576).toFixed(1)} MB` : ''}`);
}
if (what !== 'web') {
  const out = path.join(ROOT, 'build/windows'), t = Date.now();
  fs.mkdirSync(out, { recursive: true });
  godot('Windows');
  fs.copyFileSync(path.join(ROOT, 'web/licenses.txt'), path.join(out, 'licenses.txt'));
  console.log(`windows built in ${((Date.now() - t) / 1000).toFixed(0)} s, ${(fs.statSync(path.join(out, 'CoasterWorld.exe')).size / 1048576).toFixed(0)} MB`);
}
