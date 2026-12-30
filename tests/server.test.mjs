// What the server promises, checked with pretend players: node --test tests/
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import WebSocket from 'ws';
import { start } from '../server.mjs';
import { openStore, address } from '../store.mjs';
import { nap, watched } from './calm.mjs';

const park = (word) => Buffer.concat([Buffer.from('CWLD\x01'), Buffer.from(word.padEnd(40, '.'))]);
const word = (b) => b.toString('latin1', 5).replace(/\.+$/, '');

async function world(more = {}) {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'cw-')), root = path.join(dir, 'web');
  await fs.mkdir(root);
  await fs.writeFile(path.join(root, 'index.html'), '<html><head><title>Coaster World</title><meta property="og:title" content="x"><meta property="og:image" content="/share.png"></head></html>');
  await fs.writeFile(path.join(root, 'index.js'), 'let a = 1;');
  await fs.writeFile(path.join(dir, 'secret.txt'), 'no');
  const open = async () => watched(await start({ port: 0, root, store: await openStore(process.env.TEST_DATABASE_URL ? { DATABASE_URL: process.env.TEST_DATABASE_URL } : { DATA_DIR: path.join(dir, 'data') }), wait: 300, quiet: 500, linger: 200, flushEvery: 50, ...more }));
  const s = await open();
  return { dir, s, open, base: `http://localhost:${s.port}`, async end(q = s) { await q.stop(); await fs.rm(dir, { recursive: true, force: true }); } };
}
class Player {
  constructor(port, name) {
    this.name = name;
    this.got = [];
    this.wants = [];
    this.w = new WebSocket(`ws://localhost:${port}/ws`);
    this.w.on('message', (d, bin) => { this.got.push(bin ? { t: 'blob', d } : JSON.parse(d)); this.look(); });
    this.w.on('close', () => { this.got.push({ t: 'closed' }); this.look(); });
    this.up = new Promise((ok) => this.w.once('open', ok));
  }
  look() { for (const q of [...this.wants]) { const i = this.got.findIndex((m) => q.t.includes(m.t)); if (i >= 0) { this.wants.splice(this.wants.indexOf(q), 1); q.ok(this.got.splice(i, 1)[0]); } } }
  next(...t) { return new Promise((ok, bad) => { const q = { t, ok }; this.wants.push(q); this.look(); setTimeout(() => { if (this.wants.includes(q)) { this.wants.splice(this.wants.indexOf(q), 1); bad(new Error(`${this.name} never got ${t}`)); } }, 2500).unref(); }); }
  say(o) { this.w.send(JSON.stringify(o)); }
  blob(b) { this.w.send(b); }
  async make(b, title = 'Willow Bay') { await this.up; this.say({ t: 'make', name: this.name, info: { title, guests: 12, rank: 1, parks: 1 } }); this.blob(b); this.in = await this.next('in'); return this.in; }
  async join(code, more = {}) { await this.up; this.say({ t: 'join', code, name: this.name, ...more }); this.in = await this.next('in', 'no', 'yours'); if (this.in.blob) this.park = word((await this.next('blob')).d); return this.in; }
  /** Answers one request for a fresh state. */
  async hand(b, n = 0) { await this.next('snap?'); this.snap(b, n); }
  snap(b, n = 0) { this.say({ t: 'snap', n, info: { title: 'Willow Bay', guests: 20 } }); this.blob(b); }
  end() { this.w.close(); }
}

test('files: the game, its folder and nothing else', async () => {
  const W = await world();
  assert.equal(await (await fetch(W.base + '/health')).text(), 'ok');
  assert.match(await (await fetch(W.base + '/')).text(), /Coaster World/);
  const r = await fetch(W.base + '/index.js');
  assert.equal(r.headers.get('content-type'), 'text/javascript; charset=utf-8');
  const again = async (tag) => (await fetch(W.base + '/index.js', { headers: { 'if-none-match': tag } })).status;
  assert.equal(await again(r.headers.get('etag')), 304);
  assert.equal(await again('W/' + r.headers.get('etag')), 304); // a proxy marked it as weak
  await fs.utimes(path.join(W.dir, 'web/index.js'), 1e9, 1e9); // the same file in a new release
  assert.equal(await again(r.headers.get('etag')), 304);
  await fs.writeFile(path.join(W.dir, 'web/index.js'), 'let a = 2;');
  assert.equal(await again(r.headers.get('etag')), 200);
  for (const p of ['/nothing.js', '/%2e%2e/secret.txt', '/..%2fsecret.txt', '/..%5csecret.txt']) assert.ok((await fetch(W.base + p)).status >= 400, p);
  assert.equal((await fetch(W.base + '/index.js', { method: 'POST' })).status, 405);
  await W.end();
});

test('a game that broke down leaves one line in the log: no code, no second line, and not too many', async () => {
  const W = await world(), was = console.error, got = [];
  console.error = (...a) => got.push(a.join(' '));
  try {
    const tell = (d) => fetch(W.base + '/oops', { method: 'POST', body: typeof d === 'string' ? d : JSON.stringify(d), headers: { 'user-agent': 'Test browser' } });
    assert.equal((await tell({ what: 'RuntimeError | remainder by zero\nstore: a made-up line at BCDF2345', was: 'first screen', age: 12 })).status, 204);
    assert.deepEqual(got, ['a game stopped: RuntimeError | remainder by zero store: a made-up line at ... [first screen; 12 s after its start; Test browser]']);
    for (const d of ['', 'no JSON', 'null', '7', {}, { what: '' }]) assert.equal((await tell(d)).status, 204);
    assert.equal(got.length, 1);
    await tell({ what: 'x'.repeat(3000), was: ['a', { b: 1 }], age: 'long' });
    assert.ok(got[1].length < 1300, got[1]);
    await tell('{"what":"' + 'x'.repeat(100000) + '"}'); // cut off, so it is no JSON any more
    for (let i = 0; i < 40; i++) await tell({ what: 'again' });
    assert.equal(got.length, 20);
    assert.equal((await fetch(W.base + '/oops')).status, 404);
  } finally { console.error = was; }
  await W.end();
});

test('a shared park opens for somebody else exactly as it was left', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  const { code, look, keeper, me } = await a.make(park('first'));
  assert.match(code, /^[2-9B-DF-HJ-NP-TV-XZ]{8}$/);
  assert.notEqual(code, look);
  assert.equal(keeper, me);
  a.snap(park('later'));
  a.say({ t: 'bye' });
  await a.next('closed');
  const b = new Player(W.s.port, 'Bo'), i = await b.join(code);
  assert.equal(b.park, 'later');
  assert.equal(i.keeper, i.me); // alone, so Bo keeps the clock
  b.end();
  await W.end();
});

test('a link names the park in its preview, safely', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  const { code, look } = await a.make(park('x'), 'A"<b>&Co');
  for (const c of [code, look, code.toLowerCase(), code.slice(0, 4) + '-' + code.slice(4)]) {
    const t = await (await fetch(`${W.base}/${c}`)).text();
    assert.match(t, /A&#34;&#60;b&#62;&#38;Co in Coaster World/);
    assert.equal(t.match(/og:title/g).length, 1);
    assert.ok(!t.includes(code), 'the page never repeats the code');
  }
  assert.match(await (await fetch(`${W.base}/ZZZZZZZZ`)).text(), /<title>Coaster World/);
  a.end();
  await W.end();
});

test('a damaged link still opens the game', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  const { code } = await a.make(park('x'), 'Fun Land');
  const see = async (p) => { const r = await fetch(W.base + p); return [r.status, (await r.text()).match(/<title>([^<]*)/)?.[1]]; };
  for (const p of ['.', ').', '/', '%20', '!', '%E2%80%A6']) assert.deepEqual(await see('/' + code + p), [200, 'Fun Land - Coaster World'], 'behind the code: ' + p);
  for (const p of [code.slice(0, 5), code + '23', 'park']) assert.deepEqual(await see('/' + p), [404, 'Coaster World'], p);
  for (const p of ['/server.mjs', '/nothing.js', '/a/b', '/index.pck', '/.env']) assert.deepEqual(await see(p), [404, undefined], p);
  a.end();
  await W.end();
});

test('the picture of a preview has a whole address, also behind a host with https', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  const { code } = await a.make(park('x'));
  const see = async (p) => (await (await fetch(W.base + p, { headers: { 'x-forwarded-proto': 'https' } })).text()).match(/og:image" content="([^"]+)"/g);
  const want = [`og:image" content="https://localhost:${W.s.port}/share.png"`];
  for (const p of ['/', '/index.html', '/' + code, '/ZZZZZZZZ']) assert.deepEqual(await see(p), want, p);
  a.end();
  await W.end();
});

test('two players build at once and see the same order', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann'), b = new Player(W.s.port, 'Bo');
  const { code } = await a.make(park('one'));
  const [i] = await Promise.all([b.join(code), a.hand(park('two'))]);
  assert.equal(b.park, 'two');
  assert.equal(i.keeper, 0);
  assert.equal(i.me, 1);
  assert.deepEqual((await a.next('who')).people.map((p) => p.n), ['Ann', 'Bo']);
  a.say({ t: 'act', k: 1, d: { a: 'build', k: 'castle' } });
  b.say({ t: 'act', k: 1, d: { a: 'path' } });
  const [aa, bb, ab, ba] = await Promise.all([a.next('ack'), b.next('ack'), b.next('act'), a.next('act')]);
  assert.deepEqual([ab.d.k, ab.f, ba.d.a, ba.f], ['castle', 0, 'path', 1]);
  assert.equal(aa.n, ab.n);
  assert.equal(bb.n, ba.n);
  assert.deepEqual([aa.n, bb.n].sort(), [1, 2]);
  a.say({ t: 'beat', d: { cash: 5 } });
  assert.equal((await b.next('beat')).d.cash, 5);
  b.say({ t: 'beat', d: { cash: 9 } }); // not the keeper: told so, and nobody hears it
  assert.equal((await b.next('who')).keeper, 0);
  b.say({ t: 'pace', v: 0 });
  assert.equal((await a.next('pace')).v, 0);
  a.end(); b.end();
  await W.end();
});

test('whoever arrives gets what happened while the state was on its way', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann'), b = new Player(W.s.port, 'Bo'), c = new Player(W.s.port, 'Cy');
  const { code } = await a.make(park('one'));
  await Promise.all([b.join(code), a.hand(park('two'))]);
  const j = c.join(code);
  await a.next('snap?');
  b.say({ t: 'act', k: 1, d: { a: 'late' } }); // Ann has not heard of this when she packs up her state
  await b.next('ack');
  a.say({ t: 'act', k: 1, d: { a: 'mine' } });  // and this is already in it
  a.snap(park('three'), 0);
  const i = await j;
  assert.equal(c.park, 'three');
  assert.deepEqual(i.acts.map((e) => e.d.a), ['late']);
  a.end(); b.end(); c.end();
  await W.end();
});

test('when the keeper goes, or falls asleep, the next one carries on', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann'), b = new Player(W.s.port, 'Bo');
  const { code } = await a.make(park('one'));
  await Promise.all([b.join(code), a.hand(park('two'))]);
  b.got = [];
  await nap(900); // Ann's game says nothing
  let w = await b.next('who');
  while (w.keeper !== 1) w = await b.next('who');
  a.got = [];
  a.say({ t: 'act', k: 1, d: { a: 'x' } }); // she wakes up: asked to catch up first
  await a.next('wake');
  a.say({ t: 'back', since: 0 });
  assert.equal((await a.next('in')).keeper, 1);
  b.end();
  w = await a.next('who');
  while (w.keeper !== 0) w = await a.next('who');
  a.end();
  await W.end();
});

test('a keeper that never answers does not lock the door', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann'), b = new Player(W.s.port, 'Bo');
  const { code } = await a.make(park('one'));
  const i = await b.join(code);
  assert.equal(b.park, 'one');
  assert.equal(i.keeper, i.me);
  a.end(); b.end();
  await W.end();
});

test('a short break in the line costs nothing', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann'), b = new Player(W.s.port, 'Bo');
  const { code } = await a.make(park('one'));
  const [i] = await Promise.all([b.join(code), a.hand(park('two'))]);
  a.say({ t: 'act', k: 1, d: { a: 'one' } });
  const e = await b.next('act');
  b.w.terminate();
  await a.next('who');
  a.say({ t: 'act', k: 2, d: { a: 'two' } });
  await a.next('ack');
  const b2 = new Player(W.s.port, 'Bo'), r = await b2.join(code, { epoch: i.epoch, since: e.n, me: i.me });
  assert.equal(r.blob, false);
  assert.equal(r.me, i.me);
  assert.deepEqual(r.acts.map((q) => q.d.a), ['two']);
  a.end(); b2.end();
  await W.end();
});

test('looking is not touching', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann'), v = new Player(W.s.port, 'Vi');
  const { code, look } = await a.make(park('one'));
  const [i] = await Promise.all([v.join(look), a.hand(park('two'))]);
  assert.equal(i.seeing, true);
  assert.equal(i.code, '');
  assert.ok(!JSON.stringify(i).includes(code));
  v.say({ t: 'act', k: 1, d: { a: 'scrap' } });
  v.say({ t: 'pace', v: 0 });
  v.snap(park('evil'));
  await nap(100);
  assert.ok(!a.got.some((m) => ['act', 'pace'].includes(m.t)));
  a.end();
  await v.next('who');
  await nap(50);
  v.end();
  await nap(100);
  const b = new Player(W.s.port, 'Bo');
  await b.join(code);
  assert.equal(b.park, 'two');
  b.end();
  await W.end();
});

/** Loses every stored park, as a host does that keeps no files. With TEST_DATABASE_URL set these tests run on that database: use an empty one. */
async function wipe(dir) {
  if (!process.env.TEST_DATABASE_URL) return fs.rm(path.join(dir, 'data'), { recursive: true });
  const { default: pg } = await import('pg'), c = new pg.Client({ connectionString: process.env.TEST_DATABASE_URL });
  await c.connect();
  await c.query('delete from coaster_parks');
  await c.end();
}
test('everybody sees what the others are doing just now', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  const { code } = await a.make(park('x'));
  a.say({ t: 'here', d: { a: ['tool', 'path'], p: [1, 2, 3], t: { k: 'path', c: [1, 2, 7] } } }); // nobody is there yet
  a.say({ t: 'here', d: { t: null, p: [4, 5, 6] } });
  const b = new Player(W.s.port, 'Bo');
  const come = b.join(code);
  await a.hand(park('x'));
  await come;
  assert.deepEqual(await b.next('here'), { t: 'here', f: a.in.me, d: { a: ['tool', 'path'], p: [4, 5, 6] } }, 'whoever comes in gets all of it, and nothing that is over');
  a.say({ t: 'here', d: { p: [7, 8, 9] } });
  assert.deepEqual(await b.next('here'), { t: 'here', f: a.in.me, d: { p: [7, 8, 9] } }, 'later only what has changed');
  b.say({ t: 'here', d: { a: ['look'] } });
  assert.deepEqual(await a.next('here'), { t: 'here', f: b.in.me, d: { a: ['look'] } });
  for (const d of [null, 7, [], {}, 'x', { long: 1 }, { __proto__: 1, constructor: 2 }, { A: 1 }, { t: 'x'.repeat(8000) }]) a.say({ t: 'here', d }); // rubbish goes no further
  a.say({ t: 'here', d: { p: [0, 0, 0] } });
  assert.deepEqual((await b.next('here')).d, { p: [0, 0, 0] });
  for (let i = 0; i < 60; i++) a.say({ t: 'here', d: { p: [i, 0, 0] } }); // a game that has run wild
  await nap(150);
  const n = b.got.filter((m) => m.t === 'here').length;
  assert.ok(n >= 12 && n <= 50, 'so many went through: ' + n); // 25 in a second, and a second may end in between
  a.end(); b.end();
  await W.end();
});

test('a wave, a place to look at, and a few words', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann'), b = new Player(W.s.port, 'Bo'), c = new Player(W.s.port, 'Cy');
  const { code, look } = await a.make(park('x'));
  a.say({ t: 'hi', k: 'say', s: 'said to nobody' });
  assert.equal((await a.next('said')).s, 'said to nobody');
  let come = b.join(code);
  await a.hand(park('x'));
  await come;
  assert.deepEqual((await b.next('talk')).l.map((m) => [m.n, m.f, m.w, m.s]), [[1, a.in.me, 'Ann', 'said to nobody']], 'whoever comes in reads what was said');
  come = c.join(look);
  await a.hand(park('x'));
  await come;
  a.say({ t: 'hi', k: 'wave' });
  assert.deepEqual(await b.next('hi'), { t: 'hi', f: a.in.me, k: 'wave' });
  assert.deepEqual(await c.next('hi'), { t: 'hi', f: a.in.me, k: 'wave' });
  b.say({ t: 'hi', k: 'look', p: [10.123, 1, 20] });
  assert.deepEqual(await a.next('hi'), { t: 'hi', f: b.in.me, k: 'look', p: [10.12, 1, 20] });
  b.say({ t: 'hi', k: 'ride', r: 12, p: ['x', 1, 2], s: 'smuggled' });
  assert.deepEqual(await a.next('hi'), { t: 'hi', f: b.in.me, k: 'ride', r: 12 });
  await c.next('hi'); await c.next('hi');
  b.say({ t: 'hi', k: 'say', s: '  Come [b]over\n <i>here ' + 'x'.repeat(200) });
  const t = await a.next('hi');
  assert.match(t.s, /^Come bover i?here x+$/);
  assert.equal(t.s.length, 80);
  assert.equal(t.w, 'Bo');
  assert.equal((await b.next('said')).s, t.s, 'and whoever said it knows that it has arrived');
  c.say({ t: 'hi', k: 'say', s: 'may I?' }); // only looking round
  c.say({ t: 'hi', k: 'look', p: [1, 1, 1] });
  c.say({ t: 'hi', k: 'heart' });
  assert.equal((await a.next('hi')).k, 'heart');
  for (const k of ['', 'shout', null, {}, '__proto__']) b.say({ t: 'hi', k });
  b.say({ t: 'hi', k: 'say', s: ' <> ' });
  for (let i = 0; i < 30; i++) b.say({ t: 'hi', k: 'wow' });
  await nap(150);
  const n = a.got.filter((m) => m.t === 'hi').length;
  assert.ok(n >= 3 && n <= 8, 'nobody can ring all the time: ' + n);
  assert.ok(!c.got.some((m) => ['said', 'talk'].includes(m.t) || m.k === 'say'), 'what is said stays among those who build');
  for (const p of [a, b, c]) p.end();
  await W.end();
});

test('parks outlive the server, and a park it lost comes back from a player', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  const { code, look } = await a.make(park('kept'));
  a.snap(park('kept well'));
  await nap(60);
  await W.s.stop();
  let s = await W.open();
  const b = new Player(s.port, 'Bo');
  await b.join(code);
  assert.equal(b.park, 'kept well');
  b.end();
  await nap(50);
  await s.stop();
  await wipe(W.dir);
  s = await W.open(); // the disk was wiped
  const c = new Player(s.port, 'Cy');
  assert.deepEqual([(await c.join(code)).t, c.in.why], ['no', 'missing']);
  assert.equal((await c.join(code, { have: Date.now() - 9000, look })).t, 'yours');
  c.snap(park('brought back'));
  const i = await c.next('in');
  assert.deepEqual([i.code, i.look, i.keeper], [code, look, i.me]);
  c.end();
  await nap(60);
  const d = new Player(s.port, 'Di');
  await d.join(look);
  assert.equal(d.park, 'brought back');
  d.end();
  await W.end(s);
});

test('a pasted database address is understood, and rubbish is refused', () => {
  const u = 'postgresql://me:pass@ep-a-1-pooler.us-east-2.aws.example.tech/db?sslmode=verify-full&channel_binding=require';
  for (const t of [u, `  ${u}\n`, `psql '${u}'`, `"${u}"`, u.replace('verify-full', 'require')]) assert.equal(address(t), u);
  assert.equal(address('postgres://a:b@localhost:5/x?sslmode=disable'), 'postgres://a:b@localhost:5/x?sslmode=disable');
  for (const t of ['me', 'https://console.example.tech/app']) assert.throws(() => address(t), /should start with postgresql/);
});

test('the game is there while the database is not', async () => {
  const W = await world({ store: await openStore({ DATABASE_URL: 'postgres://a:b@127.0.0.1:1/x?sslmode=disable' }) });
  assert.equal(await (await fetch(W.base + '/health')).text(), 'ok');
  assert.match(await (await fetch(W.base + '/ZZZZZZZZ')).text(), /<title>Coaster World/);
  const a = new Player(W.s.port, 'Ann');
  assert.deepEqual(await a.join('ZZZZZZZZ'), { t: 'no', why: 'broken' });
  a.end();
  await W.end();
});

test('a database that never answers does not hold up the page', async () => {
  const lines = new Set(), mute = net.createServer((l) => { lines.add(l); l.on('error', () => {}); });
  await new Promise((ok) => mute.listen(0, '127.0.0.1', ok));
  const W = await world({ store: await openStore({ DATABASE_URL: `postgres://a:b@127.0.0.1:${mute.address().port}/x?sslmode=disable` }) }), t = Date.now();
  assert.match(await (await fetch(W.base + '/ZZZZZZZZ')).text(), /<title>Coaster World/);
  assert.ok(Date.now() - t < 4000, 'the page came in time');
  for (const l of lines) l.destroy();
  mute.close();
  await W.end();
});

test('when the time of a free database is over, the folder takes its place', async () => {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'cw-'));
  const over = { DATABASE_URL: 'postgres://a:b@127.0.0.1:1/x?sslmode=disable', DATABASE_UNTIL: '2001-01-01', DATA_DIR: dir };
  let W = await world({ store: await openStore(over) });
  const a = new Player(W.s.port, 'Ann'), { code } = await a.make(park('kept'));
  a.end();
  await W.end();
  W = await world({ store: await openStore(over) });
  const b = new Player(W.s.port, 'Bo');
  await b.join(code);
  assert.equal(b.park, 'kept');
  b.end();
  await W.end();
  W = await world({ store: await openStore({ ...over, DATABASE_UNTIL: '2999-01-01' }) }); // before that day it is only a pause
  const c = new Player(W.s.port, 'Cy');
  assert.deepEqual(await c.join(code), { t: 'no', why: 'broken' });
  c.end();
  await W.end();
  await fs.rm(dir, { recursive: true, force: true });
});

test('a park that is open when the database ends moves to the folder', { skip: !process.env.TEST_DATABASE_URL && 'needs a real database' }, async () => {
  const to = new URL(process.env.TEST_DATABASE_URL), real = [Number(to.port) || 5432, to.hostname], lines = new Set();
  const gate = net.createServer((l) => { // stands between the server and the database, so that it can be shut
    const r = net.connect(...real);
    for (const [a, b] of [[l, r], [r, l]]) { lines.add(a); a.on('error', () => {}); a.on('close', () => b.destroy()); a.pipe(b); }
  });
  await new Promise((ok) => gate.listen(0, '127.0.0.1', ok));
  to.host = `127.0.0.1:${gate.address().port}`;
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'cw-')), end = Date.now() + 1500;
  const env = { DATABASE_URL: to.href, DATABASE_UNTIL: new Date(end).toISOString(), DATA_DIR: dir };
  let W = await world({ store: await openStore(env) });
  const a = new Player(W.s.port, 'Ann'), { code } = await a.make(park('before the end'));
  await nap(end - Date.now() + 50);
  gate.close();
  for (const l of lines) l.destroy();
  a.snap(park('after the end'));
  await nap(400);
  a.end();
  await nap(60);
  await W.end();
  const direct = await openStore({ DATABASE_URL: process.env.TEST_DATABASE_URL });
  assert.equal(word((await direct.find(code)).blob), 'before the end');
  await direct.close();
  W = await world({ store: await openStore(env) }); // the next morning
  const b = new Player(W.s.port, 'Bo');
  await b.join(code);
  assert.equal(b.park, 'after the end');
  b.end();
  await W.end();
  await fs.rm(dir, { recursive: true, force: true });
});

test('a park stays in the server until its store takes it', async () => {
  const kept = new Map();
  let down = false;
  const up = () => { if (down) throw new Error('down for a moment, as the test wants'); };
  const store = {
    kind: 'test',
    async find(code) { up(); return [...kept.values()].find((r) => r.code === code || r.look === code) ?? null; },
    async put(rec) { up(); kept.set(rec.code, rec); },
    async close() {},
  };
  const W = await world({ store }), a = new Player(W.s.port, 'Ann'), { code } = await a.make(park('first'));
  await nap(60);
  down = true;
  a.snap(park('newest'));
  await nap(60);
  a.end();
  await nap(700); // far longer than an empty park stays open
  assert.equal(word(kept.get(code).blob), 'first');
  const b = new Player(W.s.port, 'Bo'); // still down
  await b.join(code);
  assert.equal(b.park, 'newest');
  b.end();
  down = false;
  await nap(700);
  assert.equal(word(kept.get(code).blob), 'newest');
  assert.equal(W.s.rooms.size, 0, 'and then it is closed');
  await W.end();
});

test('the newer copy wins', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  const { code, look } = await a.make(park('server'));
  a.end();
  await nap(50);
  const b = new Player(W.s.port, 'Bo');
  await b.join(code, { have: Date.now() - 60000, look }); // older than what is here
  assert.equal(b.park, 'server');
  b.end();
  await nap(50);
  const c = new Player(W.s.port, 'Cy');
  assert.equal((await c.join(code, { have: Date.now() + 5000, look })).t, 'yours');
  c.snap(park('mine'));
  await c.next('in');
  c.end();
  await nap(50);
  const d = new Player(W.s.port, 'Di');
  await d.join(code);
  assert.equal(d.park, 'mine');
  d.end();
  await W.end();
});

test('a game that is too old is told so, and newer ones are let in', async () => {
  const W = await world(), many = [];
  await fs.writeFile(path.join(W.dir, 'web/build.json'), '{"debug":false,"game":3}');
  const s = await W.open(), ask = async (m) => { const p = new Player(s.port, 'Ann'); many.push(p); await p.up; p.say(m); if (m.t === 'make') p.blob(park('x')); return [p, await p.next('no', 'in')]; };
  for (const v of [undefined, null, 0, 2, 'x', {}]) assert.deepEqual((await ask({ t: 'make', v, info: { title: 'Bay' } }))[1], { t: 'no', why: 'old' }, String(v));
  await nap(50);
  assert.equal(s.rooms.size, 0); // the park that came with it is not kept either
  const [a, here] = await ask({ t: 'make', v: 3, info: { title: 'Bay' } });
  assert.equal(here.t, 'in');
  assert.equal((await ask({ t: 'join', v: 2, code: here.code }))[1].why, 'old');
  const b = ask({ t: 'join', v: 4, code: here.code });
  await a.hand(park('x'));
  assert.equal((await b)[1].t, 'in');
  assert.equal((await ask({ t: 'join', v: 3, code: 'ZZZZZZZZ' }))[1].why, 'missing');
  for (const p of many) p.end();
  await s.stop();
  await W.end();
});

test('the page that goes with this server holds the game that the scripts say', async () => {
  const at = (p) => new URL('../' + p, import.meta.url), game = Number((await fs.readFile(at('project/src/net/net.gd'), 'utf8')).match(/^const GAME := (\d+)/m)[1]);
  assert.ok(game > 1);
  assert.equal(JSON.parse(await fs.readFile(at('build/web/build.json'), 'utf8')).game, game, 'build the page again: node tools/build.mjs web');
});

test('rubbish is ignored', async () => {
  const W = await world(), a = new Player(W.s.port, 'Ann');
  await a.up;
  for (const t of ['', '{', '[]', 'null', '{"t":"constructor"}', '{"t":"__proto__"}', '{"t":"act"}', '{"t":"join"}', '{"t":"back"}', '{"t":"sync"}']) a.w.send(t);
  assert.equal((await a.next('no')).why, 'missing');
  a.say({ t: 'make', name: 'x' });
  a.blob(Buffer.from('not a park at all, sorry about that'));
  await nap(80);
  assert.equal(W.s.rooms.size, 0);
  const { code } = await a.make(park('ok'));
  const l = Array.from({ length: 9 }, (_, i) => new Player(W.s.port, 'P' + i));
  const answers = Promise.all(l.map((p) => p.join(code)));
  for (let i = 0; i < 9; i++) a.snap(park('ok'), 0);
  const r = await answers;
  assert.equal(r.filter((m) => m.t === 'no' && m.why === 'full').length, 2);
  for (const p of l) p.end();
  a.end();
  await W.end();
});
