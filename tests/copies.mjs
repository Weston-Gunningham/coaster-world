// Real copies of the game for the tests, each a program of its own. Needs Godot.
import { after } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';

const RUN = process.pid.toString(36);
export const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'cwo-'));
export const nap = (ms) => new Promise((ok) => setTimeout(ok, ms));

export class Copy {
  constructor(role, port, ...more) {
    this.role = role;
    this.file = path.join(dir, role + '.txt');
    fs.writeFileSync(this.file, '');
    this.out = [];
    this.wants = [];
    this.errors = [];
    this.p = spawn('sh', ['g.sh', '--headless', '--audio-driver', 'Dummy', '--path', 'project', '-s', 'res://tests/online.gd', '--', `server=http://localhost:${port}`, `role=${role}`, `run=${RUN}`, ...more, `file=${this.file.replaceAll('\\', '/')}`]);
    let rest = '';
    const read = (d) => {
      rest += d;
      const l = rest.split(/\r?\n/);
      rest = l.pop();
      for (const s of l) { if (s.startsWith('> ')) { this.out.push(s.slice(2)); this.wants.shift()?.(); } else if (/SCRIPT ERROR|Parse Error|^\s+at: .*res:\/\//.test(s)) this.errors.push(s.trim()); }
    };
    this.p.stdout.on('data', read);
    this.p.stderr.on('data', read);
    this.gone = new Promise((ok) => this.p.on('exit', ok));
  }
  /** The next thing it says. Until its first word it is starting, and that takes a minute on a computer without much memory left. */
  async line() { if (!this.out.length) await new Promise((ok, bad) => { this.wants.push(ok); setTimeout(() => bad(new Error(`${this.role} is silent. ${this.errors.slice(0, 4).join(' | ')}`)), this.up ? 60000 : 180000).unref(); }); this.up = true; return this.out.shift(); }
  async say(...l) { let r; for (const c of l) { fs.appendFileSync(this.file, c + '\n'); r = await this.line(); } return r; }
  async act(d) { return JSON.parse(await this.say('do ' + JSON.stringify(d))); }
  async others() { return JSON.parse(await this.say('others')); }
  /** Waits until this copy sees the first of the others like that. */
  async sees(what, f, ms = 12000) { const t = Date.now(); let s; while (Date.now() - t < ms) { s = await this.others(); if (s.friends.length && f(s.friends[0], s)) return s; await nap(100); } assert.fail(`${this.role}: never saw ${what}: ${JSON.stringify(s)}`); }
  async state() { return JSON.parse(await this.say('state')); }
  async until(what, f, ms = 12000) { const t = Date.now(); let s; while (Date.now() - t < ms) { s = await this.state(); if (f(s)) return s; await nap(120); } assert.fail(`${this.role}: never ${what}: ${JSON.stringify(s)} ${this.errors.slice(0, 4).join(' | ')}`); }
  async quit() { await this.say('quit').catch(() => {}); await Promise.race([this.gone, nap(4000)]); this.kill(); }
  kill() { if (this.p.exitCode !== null) return; if (process.platform === 'win32') spawnSync('taskkill', ['/PID', String(this.p.pid), '/T', '/F']); else this.p.kill('SIGKILL'); }
}
export const same = async (a, b, what) => { // both have settled on the same park
  for (let i = 0; i < 60; i++) { const [x, y] = await Promise.all([a.state(), b.state()]); if (x.mark === y.mark && !x.sent && !y.sent && !x.asked && !y.asked) return [x, y]; await nap(150); }
  const [x, y] = await Promise.all([a.state(), b.state()]);
  assert.fail(`${what}: the copies differ\n${JSON.stringify(x)}\n${JSON.stringify(y)}`);
};

after(() => {
  const gone = { recursive: true, force: true, maxRetries: 20, retryDelay: 100 }; // a virus scanner may still have its hands on it
  fs.rmSync(dir, gone);
  const u = path.join(process.env.APPDATA || '', 'Godot/app_userdata/Coaster World', 'test_' + RUN);
  if (process.env.APPDATA && fs.existsSync(u)) fs.rmSync(u, gone);
});
