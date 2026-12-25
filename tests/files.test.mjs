// How the engine writes its files into the browser's store, with the changes of tools/tune.mjs. The code comes from build/web, the store and the tabs are pretend ones,
// so that a tab can fall asleep at any step. node --test tests/
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

const code = fs.readFileSync(new URL('../build/web/index.js', import.meta.url), 'utf8');
const part = (name) => { // one of the engine's objects: up to the first brace where it reads as a whole
  const from = code.indexOf(`var ${name}={`) + name.length + 5;
  for (let to = code.indexOf('}', from); to > 0; to = code.indexOf('}', to + 1)) {
    const t = `var ${name}=${code.slice(from, to + 1)};`;
    try { new vm.Script(t); return t; } catch {}
  }
  throw new Error(name + ' is not there');
};
const engine = part('IDBFS') + part('GodotFS');

// Many may read at the same time, but whoever writes is alone, and everybody waits for those who came before.
class Disk {
  files = {};
  open = [];
  owner = null; // the tab that has the game
  turn(t) { return this.open.slice(0, this.open.indexOf(t)).every((q) => !q.write && !t.write); }
  step() { return this.open.some((t) => this.turn(t) && t.step()); }
  // The browser loses patience with a tab that sleeps while others wait.
  breakOff(tab) { for (const t of this.open.filter((q) => q.tab === tab)) t.end(new Error('broken off')); }
}
class Transaction {
  constructor(tab, write) { Object.assign(this, { tab, write, asked: [], told: 0, news: {} }); tab.disk.open.push(this); tab.tell(() => this.rest()); }
  rest() { if (!this.asked.length && !this.told) this.closed = true; } // after the last answer a tab that is awake says that it has no more questions
  ask(work, r = {}) {
    if (this.closed) throw new Error('This transaction is over');
    this.asked.push([r, work]);
    return r;
  }
  step() { // answers one question, or ends when there are no more
    if (this.asked.length) {
      const [r, work] = this.asked.shift(), result = work({ ...this.tab.disk.files, ...this.news });
      this.told++;
      this.tab.tell(() => { this.told--; r.onsuccess?.({ target: { result } }); this.rest(); });
      return true;
    }
    if (this.closed) this.end();
    return this.over;
  }
  end(error) {
    const { disk } = this.tab;
    this.over = true;
    disk.open = disk.open.filter((t) => t !== this);
    if (!error) for (const [k, v] of Object.entries(this.news)) if (v) disk.files[k] = v; else delete disk.files[k];
    const e = { target: { error }, preventDefault() {} };
    this.tab.tell(() => { // only now the tab knows, and until then it may have asked more
      this.closed = true;
      if (!error) return this.oncomplete?.(e);
      for (const [r] of this.asked) { r.onerror?.(e); this.onerror?.(e); }
      this.onabort?.(e);
    });
  }
  commit() { this.closed = true; }
  objectStore() {
    const seen = (r, i) => this.ask((files) => { const k = Object.keys(files)[i]; return k ? { primaryKey: k, key: files[k].timestamp, continue: () => seen(r, i + 1) } : null; }, r);
    const write = (k, v) => { if (!this.write) throw new Error('It may only read'); return this.ask(() => { this.news[k] = v; }); };
    return { get: (k) => this.ask((files) => files[k]), put: (v, k) => write(k, v), delete: (k) => write(k, null), index: () => ({ openKeyCursor: () => seen({}, 0) }) };
  }
}
let clock = 1e12;
const LIST = 'parks/index.json';
const all = []; // every tab there ever was
class Tab {
  constructor(disk) {
    Object.assign(this, { disk, files: {}, todo: [], asleep: false, said: [] });
    disk.owner = this;
    all.push(this);
    const { files } = this, there = (p) => { if (p !== '/u' && !files[p]) throw Object.assign(new Error('no ' + p), { errno: 44 }); return files[p] ?? { mode: 'd', mtime: new Date(0) }; };
    const FS = { stat: there, lookupPath: (p) => ({ node: there(p) }), isDir: (m) => m === 'd', isFile: (m) => m === 'f', readdir: () => ['.', '..', ...Object.keys(files).map((p) => p.slice(3))], mkdirTree() {}, mount() {}, chmod() {}, rmdir() {},
      writeFile: (p, contents) => { files[p] = { mode: 'f', contents, mtime: new Date(clock += 1000) }; }, utime: (p, _, t) => { files[p].mtime = t; }, unlink: (p) => { delete files[p]; },
      syncfs: (from, done) => { if (typeof from === 'function') [from, done] = [false, from]; this.w.IDBFS.syncfs({ mountpoint: '/u' }, from, done); } };
    this.w = vm.createContext({ FS, MEMFS: { getFileDataAsTypedArray: (n) => n.contents }, PATH: { join2: (a, b) => a + '/' + b }, GodotRuntime: { error: (t) => this.said.push(t), print: (t) => this.said.push(t) },
      window: { cwMine: () => disk.owner === this, cwOther: () => { this.others = (this.others ?? 0) + 1; } }, indexedDB: { open: () => { const r = {}; this.tell(() => r.onsuccess?.({ target: r })); r.result = { transaction: (_, how) => new Transaction(this, how === 'readwrite'), close() {} }; return r; } } });
    vm.runInContext(engine, this.w);
  }
  tell(f) { this.todo.push(f); }
  write(name, t) { this.w.FS.writeFile('/u/' + name, t); }
  start() { this.ready = false; this.w.GodotFS.init(['/u']).then(() => { this.ready = true; }); }
  save() { this.write(LIST, 'list'); this.saved = false; this.w.GodotFS.sync().then(() => { this.saved = true; }); } // the game writes its list of parks with every save
}
// Goes on until nothing moves any more, or until a moment has come.
const run = async (disk, tabs, until = () => false) => {
  for (let i = 0; i < 9999 && !until(); i++) {
    const t = tabs.find((q) => !q.asleep && q.todo.length);
    if (t) t.todo.shift()(); else if (!disk.step()) { await new Promise(setImmediate); if (!tabs.some((q) => !q.asleep && q.todo.length)) return; }
  }
  await new Promise(setImmediate);
};
const words = (disk) => Object.entries(disk.files).filter(([k]) => !k.endsWith(LIST)).map(([k, v]) => `${k.slice(3)} ${v.contents}`).sort().join(', ');
// One tab with a park that is on the disk, and more that is not yet.
const playing = async () => {
  const disk = new Disk(), one = new Tab(disk);
  one.start(); await run(disk, [one]);
  assert.ok(one.ready);
  one.write('a', 'old'); one.save(); await run(disk, [one]);
  assert.equal(words(disk), 'a old');
  one.write('a', 'one more ride'); one.save();
  return { disk, one };
};
// Another tab takes over, starts a second park, goes on with the first one, and is closed.
const another = async (disk, others) => {
  const two = new Tab(disk);
  two.start(); await run(disk, [two, ...others]);
  assert.ok(two.ready, 'it could start');
  two.write('a', 'much further'); two.write('b', 'new park'); two.save(); await run(disk, [two, ...others]);
  return two;
};

test('files are written away, changed, taken away and read again', async () => {
  const { disk, one } = await playing();
  one.write('b', 'x'); await run(disk, [one]);
  assert.ok(one.saved);
  one.w.FS.unlink('/u/b'); one.write('c', 'y'); one.save(); await run(disk, [one]);
  assert.equal(words(disk), 'a one more ride, c y');
  const two = new Tab(disk);
  two.start(); await run(disk, [two]);
  assert.equal(two.files['/u/c'].contents, 'y');
  assert.equal(+two.files['/u/c'].mtime, +one.files['/u/c'].mtime);
});

test('a tab that fell asleep while it looked at the files does not write over those of another one', async () => {
  for (const steps of [1, 2, 3]) { // how far it had come
    const { disk, one } = await playing();
    let n = 0; const tell = one.tell; one.tell = function (f) { n++; tell.call(this, f); };
    await run(disk, [one], () => n >= steps || disk.open.some((t) => t.write));
    one.asleep = true;
    const two = await another(disk, [one]);
    if (!two.saved) { disk.breakOff(one); await run(disk, [two, one]); }
    assert.equal(words(disk), 'a much further, b new park');
    one.asleep = false; await run(disk, [one]);
    assert.equal(words(disk), 'a much further, b new park', `asleep after ${steps}`);
  }
});

test('a write that was broken off is done again, but not when another tab has played since', async () => {
  for (const taken of [false, true]) {
    const { disk, one } = await playing();
    await run(disk, [one], () => disk.open.some((t) => t.write));
    assert.ok(disk.open.some((t) => t.write), 'it is writing');
    one.asleep = true; disk.breakOff(one);
    if (taken) await another(disk, [one]);
    one.asleep = false; await run(disk, [one]);
    assert.equal(words(disk), taken ? 'a much further, b new park' : 'a one more ride');
    assert.ok(one.saved, 'and it can save again');
  }
});

test('a tab starts at once although another one sleeps with the files in its hands', async () => {
  const { disk, one } = await playing();
  await run(disk, [one], () => disk.open.length > 0);
  one.asleep = true;
  assert.equal(disk.open.length, 1, 'the files are in its hands');
  const two = new Tab(disk);
  two.start(); await run(disk, [two, one]);
  assert.ok(two.ready);
  assert.equal(two.files['/u/a'].contents, 'old');
});

test('what a tab has handed over gets written although it falls asleep', async () => {
  const { disk, one } = await playing();
  await run(disk, [one], () => disk.open.some((t) => t.write));
  one.asleep = true; await run(disk, [one]);
  assert.equal(words(disk), 'a one more ride');
  assert.equal(disk.open.length, 0);
});

test('no tab ever takes its own writing, or that of a tab before it, for somebody else', () => {
  assert.ok(all.length > 12);
  assert.ok(all.every((t) => !t.others));
});

test('a page from before all this writes too: that is noticed before anything is lost', async () => {
  const { disk, one } = await playing();
  await run(disk, [one]);
  // The old page only knows its own files, and does not ask anybody.
  const old = (t) => { const file = (contents) => ({ mode: 'f', contents, timestamp: new Date(clock += 1000) }); disk.files = { '/u/a': file(t), ['/u/' + LIST]: file('list') }; };
  one.write('b', 'new park'); one.save(); await run(disk, [one]);
  old('older park');
  one.write('a', 'one more ride'); one.save(); await run(disk, [one]);
  assert.equal(one.others, 1, 'the page is told');
  assert.equal(words(disk), 'a older park', 'and nothing is written over it');
  one.save(); await run(disk, [one]);
  assert.equal(words(disk), 'a older park');
  // The page loads again, sorts it out and goes on.
  const next = new Tab(disk);
  next.start(); await run(disk, [next]);
  assert.equal(next.files['/u/a'].contents, 'older park');
  next.write('a', 'one more ride'); next.write('c', 'older park'); next.save(); await run(disk, [next]);
  assert.equal(next.others, undefined);
  assert.equal(words(disk), 'a one more ride, c older park');
});

test('a first visit has no list yet, and an old page may bring one', async () => {
  const disk = new Disk(), one = new Tab(disk);
  one.start(); await run(disk, [one]);
  disk.files['/u/' + LIST] = { mode: 'f', contents: 'list', timestamp: new Date(clock += 1000) };
  one.write('a', 'x'); one.save(); await run(disk, [one]);
  assert.equal(one.others, 1);
  assert.equal(words(disk), '');
});
