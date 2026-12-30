// What two people in one park see of each other, with real copies of the game. Needs Godot: node --test tests/others.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { start } from '../server.mjs';
import { openStore } from '../store.mjs';
import { Copy, dir, nap, same } from './copies.mjs';

test('two people see what the other one is doing', { timeout: 400000 }, async (t) => {
  const s = await start({ port: 0, store: await openStore({ DATA_DIR: path.join(dir, 'others') }), wait: 1500, quiet: 5000, linger: 400, flushEvery: 200 });
  const copies = ['a', 'b'].map((r) => new Copy(r, s.port)), [a, b] = copies;
  try {
    await Promise.all([a.line(), b.line()]);
    await a.say('begin Test Park', 'rich');
    let id = 0, why = '';
    for (let y = 264; !id && y > 242; y -= 3) for (const x of [259, 247, 264]) if (!id) { why = await a.act({ a: 'build', k: 'castle', x, y, r: 1 }); if (why === '') id = (await a.state()).rides[0][0]; }
    assert.ok(id, 'there is a ride: ' + why);
    await a.act({ a: 'hurry', id });
    await a.say('share');
    const { code } = await a.until('online', (q) => q.state === 'on');
    await b.say('join ' + code);
    await b.until('in', (z) => z.state === 'on' && z.playing);

    await t.test('that somebody is here, and where', async () => {
      await a.sees('Bo', (f, q) => f.name === 'Bo' && f.words === 'looking round' && f.at.length === 3 && q.chips === 1);
      await b.sees('Ann', (f) => f.name === 'Ann' && f.words === 'looking round' && f.at.length === 3);
    });
    await t.test('a coaster while it is drawn, piece by piece', async () => {
      await b.say('hold track comet');
      await a.sees('the station', (f) => /^drawing Comet Launch, 4 pieces$/.test(f.words) && /^track \d+ with a station/.test(f.plan));
      await b.say('add st,st,st,u01');
      await a.sees('more of it', (f) => f.words === 'drawing Comet Launch, 8 pieces');
      await b.say('down');
      await a.sees('nothing any more', (f) => f.plan === '' && f.words === 'looking round');
    });
    await t.test('everything else one can hold', async () => {
      for (const [what, words, plan] of [['made comet', 'finding a place for Comet Launch', 'track'], ['ride wheel', 'finding a place for Skyline Wheel', 'ride'], ['decor bench', /^placing /, ''], ['lake', 'drawing a lake', 'tiles'], ['path', 'laying a path', '']]) {
        await b.say('hold ' + what);
        await a.sees(what, (f) => (words.test ? words.test(f.words) : f.words === words) && f.plan.includes(plan));
      }
      await b.say('down', 'open lab');
      await a.sees('the page', (f) => f.words === 'in the Idea Lab' && f.plan === '');
      await b.say('shut');
    });
    await t.test('a wave, a place, and a few words', async () => {
      await b.say('hail wave');
      await a.sees('the wave', (f) => f.sign === 'wave');
      await b.say('hail look');
      await a.sees('the place', (f, q) => q.pins === 1);
      await a.say('tell Come over here');
      const q = await b.sees('the words', (f) => f.says === 'Come over here');
      assert.deepEqual(q.talk, [['Ann', 'Come over here']]);
      assert.deepEqual((await a.others()).talk, [['Ann', 'Come over here']], 'and Ann knows that it was said');
    });
    await t.test('a ride together', async () => {
      await b.say('hail ride');
      await a.sees('that Bo asks', (f, q) => q.invite === id);
      await b.say('ride');
      await a.sees('Bo in a seat', (f) => f.words.startsWith('riding ') && f.seat[0] === id && f.with_us);
      await a.say('ride');
      await b.sees('Ann beside Bo', (f) => f.seat[0] === id && f.with_us);
      await a.say('off');
      await b.say('off');
      await a.sees('Bo on their feet', (f) => !f.seat.length && !f.with_us);
    });
    await t.test('the view goes along with somebody, until one moves it', async () => {
      const far = async () => { const [p, q] = await Promise.all([a.others(), b.others()]); return Math.hypot(p.focus[0] - q.focus[0], p.focus[1] - q.focus[1]); };
      const near = async (what, f) => { for (let i = 0; i < 100; i++) { if (f(await far())) return; await nap(100); } assert.fail(what + ': ' + await far()); };
      await a.say('watch');
      assert.equal((await a.others()).watching, 'Bo');
      await b.say('look -30 -40');
      await near('Ann goes along', (d) => d < 12);
      await a.say('look 5 5');
      assert.equal((await a.others()).watching, '');
      await b.say('look 40 30');
      await nap(1200);
      assert.ok(await far() > 25, 'and stays where Ann has put it after that');
    });
    await t.test('what the other one has done', async () => {
      assert.equal(await b.act({ a: 'hire', k: 'sweeper' }) || '', '');
      assert.equal(await b.act({ a: 'hire', k: 'sweeper' }) || '', '');
      const q = await a.sees('that Bo hired two', (f, z) => z.deeds.length && z.deeds.at(-1)[2] === 2);
      assert.deepEqual(q.deeds, [['Bo', 'hired a sweeper', 2]]);
      assert.deepEqual((await b.others()).deeds, [], 'nobody is told what they did themselves');
    });
    await t.test('rubbish from somebody else does no harm', async () => {
      const bad = [null, 7, 'x', [], [[]], {}, { k: {} }, -1e300, 1e300, [null, {}, 'x'], { k: 'track', r: 'comet', h: ['x', {}, null, 1e40] }, { k: 'track', r: 'comet', h: [9e9, -9e9, 1e9, -7], c: [{}, 1, 'nothing'] }, { k: 'track', r: 'none', h: [1, 2, 3, 4] },
        { k: 'ride', r: 'wheel', x: 1e30, y: -5, q: 99, z: {} }, { k: 'ride', r: 7 }, { k: 'path', c: [1] }, { k: 'path', c: [{}, null, 'x', 1e12, 5, 5] }, { k: 'dig', r: [-1, 5, 9999999, 1, 2], d: [] }, { k: 'dig', r: 'x' }, { k: 'plot', p: -4 }, { k: 'area', x: -9, y: 1e9, n: 1e9 }, { k: 'decor', r: 'bench', c: 'x', q: 9, s: -3 }, { k: 'decor', r: {} }];
      for (const v of bad) for (const k of ['a', 'p', 't', 's', 'l', 'w']) await b.say('wild ' + JSON.stringify({ t: 'here', d: { [k]: v, w: k === 'w' ? v : 'stn stn xx u01 ' + 'st '.repeat(20) } }));
      for (const d of [{ k: 'look', p: [1, 2] }, { k: 'look' }, { k: 'ride', r: 1e15 }, { k: 'ride' }, { k: 'say', s: {} }]) await b.say('wild ' + JSON.stringify({ t: 'hi', ...d }));
      await b.say('hold track comet');
      await a.sees('Bo again', (f) => f.words.startsWith('drawing Comet Launch'), 20000);
      await b.say('down');
    });
    await t.test('whoever comes back sees everything again, and whoever goes is gone', async () => {
      await b.say('hold ride wheel');
      await a.sees('the wheel', (f) => f.plan.startsWith('ride'));
      await a.say('drop 0.3');
      await a.until('back', (q) => q.state === 'on');
      await a.sees('the wheel again', (f) => f.plan.startsWith('ride') && f.words === 'finding a place for Skyline Wheel');
      await b.say('down', 'away 1');
      await a.sees('that Bo looks elsewhere', (f) => f.away && f.words === 'looking at something else');
      await b.say('away 0');
      await a.sees('that Bo is back', (f) => !f.away);
      await same(a, b, 'none of this belongs to the park');
      await b.say('ride');
      await a.sees('Bo in a seat again', (f) => f.with_us);
      await b.say('leave');
      const q = await a.until('alone', (z) => z.people.length === 1);
      assert.ok(q.playing);
      const o = await a.others();
      assert.deepEqual([o.friends.length, o.plans, o.chips, o.aboard], [0, 0, 0, false]);
    });
    for (const c of copies) assert.deepEqual(c.errors, [], c.role + ' has no mistakes');
  } finally {
    for (const c of copies) await c.quit();
    await s.stop();
  }
});
