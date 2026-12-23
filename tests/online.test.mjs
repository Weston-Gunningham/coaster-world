// Real copies of the game play together through a real server. Needs Godot: node --test tests/online.test.mjs
import test, { after } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { start } from '../server.mjs';
import { openStore } from '../store.mjs';

const RUN = process.pid.toString(36);
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'cwo-'));
const nap = (ms) => new Promise((ok) => setTimeout(ok, ms));

class Copy {
  constructor(role, port) {
    this.role = role;
    this.file = path.join(dir, role + '.txt');
    fs.writeFileSync(this.file, '');
    this.out = [];
    this.wants = [];
    this.errors = [];
    this.p = spawn('sh', ['g.sh', '--headless', '--audio-driver', 'Dummy', '--path', 'project', '-s', 'res://tests/online.gd', '--', `server=http://localhost:${port}`, `role=${role}`, `run=${RUN}`, `file=${this.file.replaceAll('\\', '/')}`]);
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
  async line() { if (!this.out.length) await new Promise((ok, bad) => { this.wants.push(ok); setTimeout(() => bad(new Error(`${this.role} is silent. ${this.errors.slice(0, 4).join(' | ')}`)), 25000).unref(); }); return this.out.shift(); }
  async say(...l) { let r; for (const c of l) { fs.appendFileSync(this.file, c + '\n'); r = await this.line(); } return r; }
  async act(d) { return JSON.parse(await this.say('do ' + JSON.stringify(d))); }
  async state() { return JSON.parse(await this.say('state')); }
  async until(what, f, ms = 12000) { const t = Date.now(); let s; while (Date.now() - t < ms) { s = await this.state(); if (f(s)) return s; await nap(120); } assert.fail(`${this.role}: never ${what}: ${JSON.stringify(s)} ${this.errors.slice(0, 4).join(' | ')}`); }
  async quit() { await this.say('quit').catch(() => {}); await Promise.race([this.gone, nap(4000)]); this.kill(); }
  kill() { if (this.p.exitCode !== null) return; if (process.platform === 'win32') spawnSync('taskkill', ['/PID', String(this.p.pid), '/T', '/F']); else this.p.kill('SIGKILL'); }
}
const same = async (a, b, what) => { // both have settled on the same park
  for (let i = 0; i < 60; i++) { const [x, y] = await Promise.all([a.state(), b.state()]); if (x.mark === y.mark && !x.sent && !y.sent && !x.asked && !y.asked) return [x, y]; await nap(150); }
  const [x, y] = await Promise.all([a.state(), b.state()]);
  assert.fail(`${what}: the copies differ\n${JSON.stringify(x)}\n${JSON.stringify(y)}`);
};

after(() => {
  fs.rmSync(dir, { recursive: true, force: true });
  const u = path.join(process.env.APPDATA || '', 'Godot/app_userdata/Coaster World', 'test_' + RUN);
  if (process.env.APPDATA && fs.existsSync(u)) fs.rmSync(u, { recursive: true });
});

test('two people build one park together', { timeout: 100000 }, async (t) => {
  let s = await start({ port: 0, store: await openStore({ DATA_DIR: path.join(dir, 'data') }), wait: 1500, quiet: 5000, linger: 400, flushEvery: 200 });
  const port = s.port, copies = [];
  const copy = (r) => { const c = new Copy(r, port); copies.push(c); return c; };
  try {
    const a = copy('a'), b = copy('b');
    await Promise.all([a.line(), b.line()]);
    await a.say('begin Test Park', 'rich');
    const gate = 256; // the first land is 240 to 271 both ways, with the gate in the middle of its near side
    let r = await a.state();
    assert.equal(r.state, 'off');
    // Ann starts alone
    const find = async (c, k) => { for (let y = 264; y > 242; y -= 3) for (const x of [gate + 3, gate - 9, gate + 8]) { const w = await c.act({ a: 'build', k, x, y, r: 1 }); if (w === '') return [x, y]; if (/invent|crews|need/i.test(w)) assert.fail(w); } assert.fail('no room for ' + k); };
    await find(a, 'castle');
    await a.say('share');
    r = await a.until('online', (q) => q.state === 'on');
    assert.match(r.code, /^[A-Z0-9]{8}$/);
    const code = r.code, look = r.look;

    await t.test('the link opens the same park', async () => {
      await b.say('join ' + code);
      const q = await b.until('in', (z) => z.state === 'on' && z.playing);
      assert.equal(q.title, 'Test Park');
      assert.deepEqual(q.people, ['Ann', 'Bo']);
      assert.equal(q.keeper, 0);
      assert.equal(q.puppet, true);
      assert.equal(q.visit, false);
      assert.equal(q.rides.length, 1);
      await same(a, b, 'after joining');
    });
    await t.test('both see what the other builds, and pay from one purse', async () => {
      const before = (await a.state()).cash;
      assert.equal(await b.act({ a: 'decor', k: 'shrub', x: gate + 2, y: 268, q: 0, r: 0 }) || '', '');
      await find(b, 'drink');
      const [x, y] = await same(a, b, 'after building');
      assert.equal(x.rides.length, 2);
      assert.equal(y.rides.length, 2);
      assert.equal(new Set(x.rides.map((q) => q[0])).size, 2);
      assert.ok(x.cash < before, 'Ann pays for what Bo builds');
      await b.until('told the money', (q) => Math.abs(q.cash - x.cash) < 60);
    });
    await t.test('building at the very same moment never mixes up numbers', async () => {
      const spots = (c, dx) => Promise.all([0, 1, 2, 3, 4, 5].map((i) => c.act({ a: 'decor', k: 'shrub', x: gate + dx + i, y: 269, q: 1, r: 0 })));
      await Promise.all([spots(a, 3), spots(b, -9)]);
      const [x] = await same(a, b, 'after planting');
      assert.equal(x.decor, 13);
      await Promise.all([a.act({ a: 'hire', k: 'sweeper' }), b.act({ a: 'hire', k: 'sweeper' })]);
      const [p, q] = await same(a, b, 'after hiring');
      assert.deepEqual(p.staff.sort(), q.staff.sort());
      assert.equal(p.staff.length, 2);
    });
    await t.test('the same spot at the same time: they end up agreeing', async () => {
      const k = (c, kind) => c.act({ a: 'decor', k: kind, x: gate + 12, y: 266, q: 4, r: 0 });
      await Promise.all([k(a, 'shrub'), k(b, 'fern')]).catch(() => {});
      await same(a, b, 'after the clash');
    });
    await t.test('stopping the clock stops it for both', async () => {
      await b.say('pace 0');
      const x = await a.until('stopped', (q) => q.speed === 0);
      const y = await b.state();
      assert.ok(Math.abs(x.clock - y.clock) < 1.5, 'the two clocks run together');
      await nap(500);
      assert.equal((await a.state()).clock, x.clock);
      assert.equal((await b.state()).clock, y.clock);
      await a.say('pace 1');
      await b.until('running', (q) => q.speed === 1 && q.clock > y.clock);
    });
    await t.test('a page that slept does not hold up the others', async () => {
      await a.say('away 1'); // Ann, who keeps the clock, looks at another page
      await b.until('keeper', (q) => q.keeper === q.me && !q.puppet);
      await b.act({ a: 'decor', k: 'shrub', x: gate + 7, y: 270, q: 2, r: 0 });
      await a.say('slept 400', 'away 0');
      await a.until('told', (q) => q.keeper === 1 && q.puppet);
      const [p, q] = await same(a, b, 'after a nap');
      assert.ok(Math.abs(p.cash - q.cash) < 200, 'nobody is paid twice');
      await b.say('away 1');
      await a.until('keeper again', (z) => z.keeper === z.me);
      await b.say('away 0');
      await same(a, b, 'after both have slept');
    });
    await t.test('a copy that goes wrong is put right', async () => {
      await b.say('bend');
      assert.notEqual((await a.state()).mark, (await b.state()).mark);
      await same(a, b, 'after bending');
      assert.equal((await b.state()).state, 'on');
    });
    await t.test('a ride that breaks down is broken for both', async () => {
      const id = (await a.until('built', (q) => q.rides[0][2], 45000)).rides[0][0];
      await a.say('break ' + id);
      await b.until('broken', (q) => q.rides.find((z) => z[0] === id)[3]);
    });
    await t.test('a dropped line comes back with everything done meanwhile', async () => {
      await b.say('drop 1.5');
      assert.equal((await b.state()).state, 'lost');
      await a.act({ a: 'decor', k: 'shrub', x: gate + 4, y: 270, q: 2, r: 0 });
      await b.act({ a: 'decor', k: 'shrub', x: gate - 6, y: 270, q: 2, r: 0 });
      await b.until('back', (q) => q.state === 'on' && q.people.length === 2);
      await same(a, b, 'after the break');
    });
    await t.test('Ann goes home and Bo keeps the park going', async () => {
      await a.say('leave');
      const q = await b.until('keeper', (z) => z.keeper === z.me && z.people.length === 1);
      assert.equal(q.puppet, false);
      await b.act({ a: 'decor', k: 'shrub', x: gate + 5, y: 270, q: 2, r: 0 });
      const n = (await b.state()).decor;
      await b.say('leave');
      await nap(300);
      await a.say('reopen'); // Continue on her title screen
      const z = await a.until('in again', (w) => w.state === 'on' && w.playing);
      assert.equal(z.decor, n);
      assert.equal(z.code, code);
      assert.equal(z.saves, 1);
    });
    await t.test('the server starts anew and nobody notices much', async () => {
      const mark = (await a.state()).mark;
      await s.stop();
      await a.until('lost', (q) => q.state === 'lost');
      s = await start({ port, store: await openStore({ DATA_DIR: path.join(dir, 'data2') }), wait: 1500, quiet: 5000, linger: 400, flushEvery: 200 }); // with an empty disk, even
      const q = await a.until('back', (z) => z.state === 'on');
      assert.equal(q.code, code);
      assert.equal(q.mark, mark);
    });
    await t.test('a look round changes nothing', async () => {
      await b.say('join ' + look);
      const q = await b.until('looking', (z) => z.state === 'on' && z.playing);
      assert.equal(q.visit, true);
      assert.equal(q.saves, 1);
      assert.match(await b.act({ a: 'decor', k: 'shrub', x: gate + 6, y: 270, q: 2, r: 0 }), /looking/);
      await same(a, b, 'while looking');
      await b.say('leave');
    });
    await t.test('a wrong code says so', async () => {
      await b.say('join ZZZZ9999');
      const q = await b.until('refused', (z) => z.state === 'off');
      assert.match(q.error, /no park behind this code/);
    });
    await Promise.all([a.quit(), b.quit()]);
    for (const c of copies) assert.deepEqual(c.errors, [], c.role);
  } finally {
    for (const c of copies) c.kill();
    await s.stop();
  }
});

test('a server that is still waking up is waited for', { timeout: 60000 }, async () => {
  let rings = 0;
  const asleep = http.createServer((q, r) => r.writeHead(503).end());
  asleep.on('upgrade', (q, line) => { rings++; line.end('HTTP/1.1 503 Service Unavailable\r\nConnection: close\r\nContent-Length: 0\r\n\r\n'); });
  await new Promise((ok) => asleep.listen(0, ok));
  const port = asleep.address().port, d = new Copy('d', port);
  let s = null;
  try {
    await d.line();
    await d.say('begin Sleepy Park', 'share');
    await nap(15000);
    assert.ok(rings > 3, 'it keeps trying');
    assert.equal((await d.state()).state, 'busy');
    asleep.closeAllConnections();
    await new Promise((ok) => asleep.close(ok));
    s = await start({ port, store: await openStore({ DATA_DIR: path.join(dir, 'data3') }) });
    assert.match((await d.until('online', (q) => q.state === 'on')).code, /^[A-Z0-9]{8}$/);
    assert.deepEqual(d.errors, []);
    await d.quit();
  } finally {
    d.kill();
    asleep.close();
    await s?.stop();
  }
});
