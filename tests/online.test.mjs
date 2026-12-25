// Real copies of the game play together through a real server. Needs Godot: node --test tests/online.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { start } from '../server.mjs';
import { openStore } from '../store.mjs';
import { Copy, dir, nap, same } from './copies.mjs';

test('two people build one park together', { timeout: 180000 }, async (t) => {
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
    await t.test('a lake that one of them digs is there for both, with one name and one shape', async () => {
      const rows = (x, y, n) => Array.from({ length: n }, (_, i) => [y + i, x, x + n - 1]).flat();
      await a.say('rich');
      for (let i = 0; i < 2; i++) assert.equal(await a.act({ a: 'co', do: 'crew' }), ''); // the others are still at work
      assert.equal(await a.act({ a: 'dig', k: 'lake', r: rows(gate - 9, 244, 7) }), '');
      const [x, y] = await same(a, b, 'while they dig');
      assert.deepEqual([x.digs.length, x.digs[0][2], x.digs[0][3]], [1, 'new', 49]);
      assert.deepEqual(y.digs, x.digs);
      const id = x.digs[0][0];
      assert.equal(await b.act({ a: 'hurry', id }), '');
      const [p, q] = await same(a, b, 'when it is full');
      assert.deepEqual([p.digs[0][2], q.digs[0][2]], ['', '']);
      assert.equal(await b.act({ a: 'dig', id, r: rows(gate - 9, 244, 6) }), '');
      const [v, w] = await same(a, b, 'while it changes');
      assert.deepEqual(v.digs, w.digs);
      assert.deepEqual(v.digs[0].slice(2), ['more', 36]);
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
      assert.equal(q.missed, 'ZZZZ9999');
    });
    await Promise.all([a.quit(), b.quit()]);
    for (const c of copies) assert.deepEqual(c.errors, [], c.role);
  } finally {
    for (const c of copies) c.kill();
    await s.stop();
  }
});

test('a park from before there was flat land goes flat for everybody who is in it', { timeout: 180000 }, async () => {
  const s = await start({ port: 0, store: await openStore({ DATA_DIR: path.join(dir, 'data3') }), wait: 1500, quiet: 5000, linger: 400, flushEvery: 200 });
  const copies = ['a', 'b'].map((r) => new Copy(r, s.port)), [a, b] = copies;
  try {
    await Promise.all([a.line(), b.line()]);
    await a.say('hills Old Park', 'rich');
    for (let i = 0; i < 2; i++) assert.equal(await a.act({ a: 'co', do: 'crew' }), '');
    const build = async (c, k, dx) => { for (let y = 264; y > 242; y -= 2) for (let x = 0; x < 6; x++) if (await c.act({ a: 'build', k, x: 256 + dx + x, y, r: 1 }) === '') return true; return false; };
    assert.ok(await build(a, 'castle', 3), 'a place for a ride among the hills');
    await a.say('share');
    const { code } = await a.until('online', (q) => q.state === 'on');
    await b.say('join ' + code);
    await b.until('in', (q) => q.state === 'on' && q.playing);
    let [x, y] = await same(a, b, 'with hills');
    assert.deepEqual([x.recipe, y.recipe], [1, 1]);
    const before = x.rides.map((r) => r[1]);
    assert.equal(await b.act({ a: 'co', do: 'flat' }), '');
    await Promise.all([a.until('flat', (q) => q.recipe === 2), b.until('flat', (q) => q.recipe === 2)]);
    [x, y] = await same(a, b, 'on flat land');
    assert.deepEqual([x.rides.map((r) => r[1]), y.rides.map((r) => r[1])], [before, before]);
    assert.equal(await a.act({ a: 'dig', k: 'lake', r: [250, 246, 251, 251, 246, 251, 252, 246, 251] }), '');
    [x, y] = await same(a, b, 'with the first lake');
    assert.equal(y.digs.length, 1);
    await Promise.all([a.quit(), b.quit()]);
    for (const c of copies) assert.deepEqual(c.errors, [], c.role);
  } finally {
    for (const c of copies) c.kill();
    await s.stop();
  }
});
