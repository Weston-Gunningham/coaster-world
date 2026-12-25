// Real copies of the game that go on with one shared park without knowing of each other. Needs Godot: node --test tests/both.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { start } from '../server.mjs';
import { openStore } from '../store.mjs';
import { Copy, dir, nap, same } from './copies.mjs';

test('two people take turns with one park', { timeout: 180000 }, async (t) => {
  const open = async (data, port = 0) => start({ port, store: await openStore({ DATA_DIR: path.join(dir, data) }), wait: 1500, quiet: 5000, linger: 300, flushEvery: 200 });
  let s = await open('turns');
  const { port } = s, copies = [], copy = (r) => { const c = new Copy(r, port); copies.push(c); return c; };
  const gate = 256, plant = (c, x, k = 'shrub') => c.act({ a: 'decor', k, x: gate + x, y: 269, q: 4, r: 0 });
  const kinds = (q) => q.rides.map((r) => r[1]).sort();
  /** Ann builds to the right of the way in, Bo to the left. */
  const build = async (c, k) => { for (let y = 264; y > 242; y -= 3) for (const x of c.role === 'a' ? [gate + 3, gate + 8] : [gate - 5, gate - 10]) { const w = await c.act({ a: 'build', k, x, y, r: 1 }); if (w === '') return [x, y]; if (/invent|crews|need/i.test(w)) assert.fail(w); } return assert.fail('no room for ' + k); };
  let going = true; // each step goes on where the last one ended
  const step = async (name, f) => { if (going) await t.test(name, async () => { going = false; await f(); going = true; }); };
  /** Opens the park with a link or from the first screen, does something, and goes home. */
  const visit = async (c, how, what) => { await c.say(how); await c.until('in', (q) => q.state === 'on' && q.playing); await what(); await c.say('leave'); await nap(700); };
  try {
    let a = copy('a');
    const b = copy('b');
    await Promise.all([a.line(), b.line()]);
    await a.say('begin Test Park', 'rich', 'rich');
    for (let i = 0; i < 4; i++) assert.equal(await a.act({ a: 'co', do: 'crew' }), '');
    await build(a, 'castle');
    await a.say('share');
    const { code } = await a.until('online', (q) => q.state === 'on');

    await step('a hidden page comes back to everything the other has built and earned', async () => {
      const { cash } = await a.say('away 1').then(() => a.state());
      await visit(b, 'join ' + code, async () => { await b.say('rich'); assert.equal(await plant(b, 3), ''); });
      await a.say('slept 400', 'away 0');
      const q = await a.until('up to date', (z) => z.decor === 1 && z.cash > cash + 90000);
      assert.deepEqual([q.keeper === q.me, q.saves, q.sent], [true, 1, 0]);
      assert.ok(q.cash < cash + 110000, 'and nobody is paid twice');
    });
    await step('a line that was dead for hours: both have built, and both see all of it', async () => {
      const { cash } = await a.say('drop 1000', 'slept 9000').then(() => a.state());
      assert.equal(await plant(a, 4), '');
      await build(a, 'drink');
      await visit(b, 'reopen', async () => { await b.say('rich'); assert.equal(await plant(b, 5), ''); await build(b, 'carousel'); });
      await a.say('line');
      const q = await a.until('back', (z) => z.state === 'on' && !z.sent);
      assert.deepEqual([q.decor, q.rides.length, q.saves], [3, 3, 1]);
      assert.ok(q.cash > cash + 80000 && q.cash < cash + 110000, `with what Bo has earned, once: ${cash}, ${q.cash}`);
      assert.equal(new Set(q.rides.map((r) => r[0])).size, 3);
      await b.say('reopen');
      await b.until('in', (z) => z.state === 'on' && z.playing);
      const [x, y] = await same(a, b, 'together again');
      assert.deepEqual(kinds(x), kinds(y));
      assert.deepEqual(x.hands, y.hands);
      await b.say('leave');
      await nap(500);
    });
    await step('a game that was closed without a line brings what it had when it is opened again', async () => {
      await a.say('drop 1000');
      assert.equal(await plant(a, 7), '');
      await build(a, 'swings');
      await a.say('away 1'); // the page is closed
      await a.quit();
      await visit(b, 'reopen', async () => assert.equal(await plant(b, 8), ''));
      a = copy('a');
      await a.line();
      await a.say('reopen');
      const q = await a.until('in', (z) => z.state === 'on' && z.playing && !z.sent);
      assert.deepEqual([q.decor, q.rides.length, q.saves], [5, 4, 1]);
    });
    await step('a lake dug without a line comes along with everything else, under a number of its own', async () => {
      const lake = (c, x) => c.act({ a: 'dig', k: 'lake', r: Array.from({ length: 6 }, (_, i) => [250 + i, gate + x, gate + x + 5]).flat() });
      await a.say('drop 1000', 'rich');
      assert.equal(await lake(a, 9), '');
      await visit(b, 'reopen', async () => { await b.say('rich'); assert.equal(await lake(b, -14), ''); });
      await a.say('line');
      const q = await a.until('back', (z) => z.state === 'on' && !z.sent && z.digs.length === 2);
      assert.equal(new Set(q.digs.map((d) => d[0])).size, 2);
      assert.deepEqual(q.digs.map((d) => d[3]), [36, 36]);
      assert.equal(q.saves, 1);
    });
    await step('two things in one place: the shared park has the one, and the other version stays as well', async () => {
      await a.say('drop 1000');
      assert.equal(await plant(a, 10, 'fern'), '');
      assert.equal(await plant(a, 11, 'fern'), '');
      await visit(b, 'reopen', async () => assert.equal(await plant(b, 10, 'shrub'), ''));
      await a.say('line');
      const q = await a.until('back', (z) => z.state === 'on' && !z.sent && z.saves === 2);
      assert.equal(q.decor, 7, 'the other fern found its place');
      assert.deepEqual(q.names, ['Test Park', 'Test Park (copy)']);
      await a.until('told', (z) => z.asked);
      await a.say('leave');
      await nap(500);
    });
    await step('a server that forgets: whoever comes first brings the park, and whoever comes next adds the rest', async () => {
      await visit(a, 'reopen', async () => assert.equal(await plant(a, 13), '')); // Bo has not seen this one
      await s.stop();
      s = await open('turns2', port);
      await visit(b, 'reopen', async () => assert.equal(await plant(b, 14), ''));
      await a.say('reopen');
      const q = await a.until('in', (z) => z.state === 'on' && z.playing && !z.sent);
      assert.equal(q.decor, 9);
      assert.equal(q.saves, 2, 'no further copy is needed');
      await s.stop();
      s = await open('turns3', port); // the fuller copy is asked for, although the other one is as young
      await a.until('back', (z) => z.state === 'on' && z.keeper === z.me);
      await a.say('leave');
      await visit(b, 'reopen', async () => assert.equal((await b.state()).decor, 9));
    });
    await Promise.all([a.quit(), b.quit()]);
    for (const c of copies) assert.deepEqual(c.errors, [], c.role);
  } finally {
    for (const c of copies) c.kill();
    await s.stop();
  }
});
