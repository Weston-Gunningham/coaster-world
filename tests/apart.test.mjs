// Two copies of one shared park that went different ways: nothing that somebody has built may get lost. Checked with pretend players.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import WebSocket from 'ws';
import { start } from '../server.mjs';
import { openStore } from '../store.mjs';
import { nap, watched } from './calm.mjs';

const bytes = (o) => Buffer.concat([Buffer.from('CWLD\x01'), Buffer.from(JSON.stringify(o).padEnd(20))]);
const read = (b) => JSON.parse(b.toString('utf8', 5));

async function world(more = {}) {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'cwa-'));
  const open = async (data = 'data', port = 0) => watched(await start({ port, root: dir, store: await openStore({ DATA_DIR: path.join(dir, data) }), wait: 300, quiet: 500, linger: 150, flushEvery: 60000, ...more }));
  const W = { s: await open(), async anew(data) { const { port } = W.s; await W.s.stop(); W.s = await open(data, port); }, async end() { await W.s.stop(); await fs.rm(dir, { recursive: true, force: true }); } };
  return W;
}

/** Behaves like the game in net.gd as far as copies go. Its park is only what has been built, in order, who built how much, and money that a keeper earns. */
class Game {
  constructor(W, id, old = false) { Object.assign(this, { W, id, old, park: { built: [], hands: {}, cash: 0 }, code: '', look: '', k: 0, open: [], did: [], line: null }); }
  get built() { return this.park.built.join(' '); }
  async ring() {
    const w = new WebSocket(`ws://localhost:${this.W.s.port}/ws`), l = { w, got: [], want: [] };
    w.on('message', (d, bin) => { l.got.push(bin ? { t: 'blob', d } : JSON.parse(d)); this.run(l); });
    w.on('close', () => { l.got.push({ t: 'closed' }); this.run(l); });
    w.on('error', () => {});
    await new Promise((ok) => w.once('open', ok));
    this.line = l;
  }
  run(l) { // everything in order, as the game reads its line
    while (l.got.length) {
      let m = l.got.shift();
      if (l !== this.line) return;
      if (l.in) { const i = l.in; l.in = null; this.enter(i, read(m.d)); m = { t: 'entered' }; } else if (m.t === 'in') { if (m.blob) l.in = m; else { this.enter(m, null); m = { t: 'entered' }; } } else if (m.t === 'act') { this.seen = m.n; this.do(m.d, m.h); } else if (m.t === 'ack') { this.seen = m.n; this.open = this.open.filter((e) => e.k !== m.k); } else if (m.t === 'yours') { this.open = []; this.snap(); this.yours = true; } else if (m.t === 'snap?') this.snap(); else if (m.t === 'wake') this.back(); else if (m.t === 'who') this.keeper = m.keeper; else if (m.t === 'no') { this.no = m.why; }
      for (const q of [...l.want]) if (q.f(m)) { l.want.splice(l.want.indexOf(q), 1); q.ok(m); }
    }
  }
  until(f, what) { const l = this.line; return new Promise((ok, bad) => { l.want.push({ f, ok }); setTimeout(() => bad(new Error(`${this.id}: never ${what}`)), 2500).unref(); }); }
  say(o) { this.line.w.send(JSON.stringify(o)); }
  who() { return this.old ? {} : { id: this.id, hands: this.park.hands }; }
  do(d, h) { if (!d.a) return; this.park.built.push(d.a); if (h) this.park.hands[h] = (this.park.hands[h] ?? 0) + 1; }
  enter(m, state) {
    const had = this.seen ?? 0;
    Object.assign(this, { me: m.me, epoch: m.epoch, code: m.code, look: m.look, seen: m.n, keeper: m.keeper, whole: !!state, away: false });
    if (state) {
      this.park = { ...state, hands: this.old ? {} : { ...state.hands } };
      for (const e of m.acts) this.do(e.d, e.h);
      const got = this.park.hands[this.id] ?? 0;
      for (const e of this.old ? this.open : this.did) if (this.old || e.i > got) { this.do(e.d, this.id); if (this.fresh) this.say({ t: 'act', k: e.k, d: e.d }); }
    } else for (const e of m.acts) if (e.n > had) { const mine = this.open.findIndex((q) => q.k === e.k); if (e.f === this.me && mine >= 0) this.open.splice(mine, 1); else this.do(e.d, e.h); }
    if (!state && this.fresh) for (const e of this.open) this.say({ t: 'act', k: e.k, d: e.d });
    this.fresh = false;
  }
  snap() { this.say({ t: 'snap', n: this.seen, info: { title: 'Willow Bay', guests: 1 }, ...this.who() }); this.line.w.send(bytes(this.park)); this.until_ = Date.now(); }
  async share() { await this.ring(); this.say({ t: 'make', name: this.id, info: { title: 'Willow Bay' }, ...this.who() }); this.line.w.send(bytes(this.park)); await this.until((m) => m.t === 'entered', 'shared'); }
  async build(...l) { for (const a of l) { const e = { k: ++this.k, d: { a }, i: 0 }; this.do(e.d, this.old ? '' : this.id); e.i = this.park.hands[this.id]; this.did.push(e); this.open.push(e); if (this.line) this.say({ t: 'act', k: e.k, d: e.d }); } if (this.line) await this.until((m) => m.t === 'ack' && m.k === this.k, 'heard'); }
  back() { this.say({ t: 'back', since: this.seen }); }
  /** The line goes dead without a word, on both sides or only here. */
  async cut(both = true) { const l = this.line; this.line = null; this.down = Date.now(); this.dead = l; if (both) { l.w.terminate(); await nap(30); } }
  async again(have = this.down + 3100) { this.yours = false; this.fresh = true; await this.ring(); this.say({ t: 'join', code: this.code, look: this.look, name: this.id, epoch: this.epoch, since: this.seen, me: this.me, have, ...this.who() }); await this.until((m) => m.t === 'entered' || m.t === 'no', 'back'); }
  /** Opens a park from the first screen. */
  async join(code, look = '', have = 0) { this.yours = false; this.seen = 0; this.epoch = ''; await this.ring(); this.say({ t: 'join', code, look, name: this.id, have, ...(have ? this.who() : { id: this.old ? undefined : this.id }) }); await this.until((m) => m.t === 'entered' || m.t === 'no', 'in'); }
  async leave() { this.snap(); this.say({ t: 'bye' }); await this.until((m) => m.t === 'closed', 'gone'); this.line = null; this.down = Date.now(); }
  hide() { this.away = true; this.say({ t: 'away' }); }
  async show() { this.back(); await this.until((m) => m.t === 'entered', 'back'); }
}

for (const old of [false, true]) {
  const what = old ? ' (a page that was loaded before the update)' : '';
  for (const closed of [false, true]) test(`a computer that slept does not bring back its old park, room ${closed ? 'closed' : 'open'}${what}`, async () => {
    const W = await world(closed ? {} : { linger: 60000 }), ann = new Game(W, 'ANNA1111', old), bo = new Game(W, 'BOBO2222');
    await ann.share();
    await ann.build('castle', 'swing');
    ann.snap();
    await nap(30);
    await ann.cut();              // the lid is closed
    if (closed) await nap(400);
    await bo.join(ann.code);
    assert.equal(bo.built, 'castle swing');
    await bo.build('coaster', 'lake');
    bo.park.cash = 5000;          // and earns something
    await bo.leave();
    if (closed) await nap(400);
    await ann.again(old ? Date.now() + 60000 : undefined); // opened again hours later: the old game says that its copy is from now
    assert.equal(ann.built, 'castle swing coaster lake');
    assert.equal(ann.park.cash, 5000, 'with what Bo has earned');
    assert.equal(ann.keeper, ann.me);
    await ann.line.w.close();
    await W.end();
  });
}

test('a hidden page gets the whole park, not only what was built', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222');
  await ann.share();
  await ann.build('castle');
  ann.snap();
  ann.hide();
  await bo.join(ann.code);
  assert.equal(bo.keeper, bo.me);
  await bo.build('coaster');
  bo.park.cash = 7000;
  await bo.leave();
  await ann.show();
  assert.equal(ann.built, 'castle coaster');
  assert.equal(ann.park.cash, 7000);
  assert.equal(ann.keeper, ann.me);
  // nobody came this time: her own park goes on, although the server has not seen it since
  ann.park.cash = 9000;
  ann.hide();
  await nap(50);
  await ann.show();
  assert.deepEqual([ann.whole, ann.park.cash, ann.built], [false, 9000, 'castle coaster']);
  ann.line.w.close();
  await W.end();
});

test('an old park that is on its way when somebody is told of the new one is not taken', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222'), cy = new Game(W, 'CYCY3333');
  await ann.share();
  ann.hide();
  await bo.join(ann.code);
  bo.park.cash = 7000; // he builds nothing
  await bo.leave();
  const l = ann.line;
  ann.back();
  ann.snap(); // her game saves before it has read the answer
  await ann.until((m) => m.t === 'entered', 'back');
  assert.equal(l, ann.line);
  assert.equal(ann.park.cash, 7000);
  await ann.cut();
  await nap(400);
  await cy.join(ann.code);
  assert.equal(cy.park.cash, 7000);
  cy.line.w.close();
  await W.end();
});

test('what two built at the same time without a line ends up in one park', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222');
  await ann.share();
  await ann.build('castle');
  ann.snap();
  await nap(30);
  await ann.cut();
  await ann.build('tunnel 1', 'tunnel 2'); // alone in a train
  await nap(400);
  await bo.join(ann.code);
  await bo.build('coaster');
  await bo.leave();
  await nap(400);
  await ann.again();
  assert.equal(ann.built, 'castle coaster tunnel 1 tunnel 2');
  await nap(60);
  ann.snap();
  await nap(30);
  await bo.join(ann.code);
  assert.equal(bo.built, ann.built);
  assert.deepEqual(bo.park.hands, { ANNA1111: 3, BOBO2222: 1 });
  bo.line.w.close(); ann.line.w.close();
  await W.end();
});

test('what the server has confirmed stays, even when everybody is gone before the next state', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222'), cy = new Game(W, 'CYCY3333');
  await ann.share();
  await ann.build('castle', 'swing');
  await ann.cut(); // her battery is empty
  await nap(400);
  await bo.join(ann.code);
  assert.equal(bo.built, 'castle swing');
  assert.deepEqual(bo.park.hands, { ANNA1111: 2 });
  await bo.build('coaster');
  await W.anew('data'); // the server starts anew
  await cy.join(ann.code);
  assert.equal(cy.built, 'castle swing coaster');
  cy.line.w.close();
  await W.end();
});

test('a park that the server forgot: the fuller copy wins, and one that went its own way does not push it aside', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222');
  await ann.share();
  const { code } = ann;
  await ann.build('castle');
  ann.snap();
  await nap(30);
  await bo.join(code);
  const { look } = bo;
  await bo.leave();                 // Bo's copy: a castle
  await ann.build('swing');
  await ann.leave();                // Ann's copy: a castle and a swing
  await W.anew('data2');            // the server has lost everything
  await bo.join(code, look, bo.down);
  assert.equal(bo.yours, true);
  assert.equal(bo.built, 'castle');
  bo.park.cash = 1;                 // he only looks after it for a while
  await bo.leave();
  await nap(400);
  await ann.join(code, look, ann.down);
  assert.equal(ann.yours, true, 'hers holds more, although his was looked after later');
  assert.equal(ann.built, 'castle swing');
  await ann.leave();
  await W.anew('data3');
  await bo.join(code, look, bo.down);
  await bo.build('coaster');        // now he goes on with the older copy
  await bo.leave();
  await nap(400);
  await ann.join(code, look, Date.now() + 60000);
  assert.equal(ann.yours, false, 'neither holds everything of the other: the shared one stays');
  assert.equal(ann.built, 'castle coaster swing', 'and her game does again what it lacks');
  await nap(60);
  ann.snap();
  await nap(30);
  await bo.join(code);
  assert.equal(bo.built, 'castle coaster swing');
  assert.deepEqual(bo.park.hands, { ANNA1111: 2, BOBO2222: 1 });
  bo.line.w.close();
  ann.line.w.close();
  await W.end();
});

test('nothing is dropped that somebody does before they know that they were asleep', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222');
  await ann.share();
  await bo.join(ann.code);
  await nap(1100);                  // Ann's game says nothing, so Bo looks after the park
  assert.equal(bo.keeper, bo.me);
  await ann.build('castle');        // she taps before her game has heard that it slept
  await nap(60);
  assert.equal(bo.built, 'castle');
  assert.equal(ann.built, 'castle');
  bo.line.w.close(); ann.line.w.close();
  await W.end();
});

test('a new line takes the place of the old one, although nobody knows yet that it is dead', async () => {
  const W = await world({ quiet: 60000, wait: 60000 }), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222');
  await ann.share();
  await bo.join(ann.code);
  const { me } = ann, l = bo.line, seen = [];
  l.w.on('message', (d, bin) => { if (!bin) seen.push(JSON.parse(d)); });
  await ann.cut(false);             // her phone changes from one network to another
  await ann.build('castle');
  await ann.again();
  assert.deepEqual([ann.me, ann.keeper], [me, me], 'the same place, and still the keeper');
  await nap(60);
  assert.equal(bo.built, 'castle');
  assert.ok(seen.filter((m) => m.t === 'who').every((m) => m.people.length === 2), 'and Bo is not told that she left');
  bo.line.w.close(); ann.line.w.close();
  await W.end();
});

test('whoever was hidden while a fuller copy came gets it', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222');
  await ann.share();
  const { code, look } = ann;
  await ann.build('castle');
  await ann.leave();
  await W.anew('data2');
  await bo.join(code);              // he has no copy: nothing here
  assert.equal(bo.no, 'missing');
  bo.line.w.close();
  await ann.join(code, look, ann.down);
  await bo.join(code);
  ann.snap();
  await nap(30);
  bo.hide();
  await ann.cut();
  await ann.build('swing');
  await ann.again();                // her copy holds more than the server's
  await ann.leave();
  await bo.show();
  assert.equal(bo.built, 'castle swing');
  bo.line.w.close();
  await W.end();
});

test('a page that nobody heard falling asleep does not go on from its old park', async () => {
  const W = await world({ quiet: 60000 }), ann = new Game(W, 'ANNA1111'), bo = new Game(W, 'BOBO2222');
  await ann.share();
  await bo.join(ann.code);
  const l = bo.line, had = bo.seen;
  bo.line = null;                   // Bo's page stands still. He does not keep the clock, so nobody can tell
  ann.park.cash = 7000;
  await ann.leave();                // now it would be his turn
  await nap(50);
  bo.line = l;
  l.got.length = 0;                 // it wakes up and first says that it is back
  bo.seen = had;
  await bo.show();
  assert.equal(bo.park.cash, 7000);
  l.w.close();
  await W.end();
});

test('people who only look round see it when a fuller copy comes', async () => {
  const W = await world(), ann = new Game(W, 'ANNA1111'), vi = new Game(W, 'VIVI4444');
  await ann.share();
  const { code, look } = ann;
  await ann.build('castle');
  ann.snap();
  await nap(30);
  await vi.join(look);
  await ann.cut();
  await ann.build('swing');
  ann.epoch = 'gone';               // the whole park comes, not only the swing
  const got = vi.until((m) => m.t === 'entered', 'told');
  await ann.again();
  assert.equal(ann.yours, true);
  await got;
  assert.equal(vi.built, 'castle swing');
  vi.line.w.close(); ann.line.w.close();
  await W.end();
});
