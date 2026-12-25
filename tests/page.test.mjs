// The page around the game, with a pretend browser: several tabs must never write over each other's parks. node --test tests/
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

const shell = fs.readFileSync(new URL('../project/shell.html', import.meta.url), 'utf8');
const script = shell.slice(shell.lastIndexOf('<script>') + 8, shell.lastIndexOf('</script>')).replace('$GODOT_CONFIG', '{}').replace('$GODOT_THREADS_ENABLED', 'false');

class Store { // localStorage or sessionStorage
  #kept = new Map();
  broken = false;
  full = false;
  #ask() { if (this.broken) throw new Error('no storage here'); }
  getItem(k) { this.#ask(); return this.#kept.get(k) ?? null; }
  setItem(k, v) { this.#ask(); if (this.full) throw new Error('full'); this.#kept.set(k, String(v)); this.told?.(k); }
  removeItem(k) { this.#ask(); this.#kept.delete(k); this.told?.(k); }
  key(i) { this.#ask(); return [...this.#kept.keys()][i] ?? null; }
  get length() { this.#ask(); return this.#kept.size; }
}
class Browser {
  time = 1e12;
  tabs = [];
  disk = { built: 0, saved: 0 }; // the files that all tabs share
  local = new Store();
  open(how = {}) { return new Tab(this, how); }
}
class Tab {
  constructor(browser, { asleep = false, prerendering = false, session = new Store() } = {}) {
    Object.assign(this, { browser, asleep, prerendering, session, hidden: false, loads: 0 });
    browser.tabs.push(this);
    this.load();
  }
  load() {
    const { browser } = this, el = (tag) => ({ tag, style: {}, kids: [], append(...k) { this.kids.push(...k); for (const q of k) q.parentNode = this; }, remove() { if (this.parentNode) this.parentNode.kids = this.parentNode.kids.filter((q) => q !== this); },
      addEventListener() {}, setAttribute() {}, focus() {} });
    const ids = Object.fromEntries(['canvas', 'edge', 'load', 'msg'].map((i) => [i, el(i)])), bar = el('i'), body = el('body');
    bar.parentNode = el('bar');
    ids.load.append(bar.parentNode);
    const hear = this.hear = {}, on = (n, f) => { (hear[n] ??= []).push(f); }, tab = this;
    class Engine {
      static getMissingFeatures() { return []; }
      startGame() { tab.begin(); return new Promise(() => {}); }
    }
    class Now extends Date { static now() { return browser.time; } }
    this.loads++;
    this.park = null;
    this.page = { ids, body, bar };
    const local = { get length() { return browser.local.length; }, key: (i) => browser.local.key(i), getItem: (k) => browser.local.getItem(k), removeItem: (k) => { browser.local.removeItem(k); this.tell(k); }, setItem: (k, v) => { browser.local.setItem(k, v); this.tell(k); } };
    this.w = vm.createContext({ Engine, Date: Now, console, location: { pathname: '/', hostname: 'somewhere', search: '', reload: () => this.reload() }, navigator: {}, performance, fetch: async () => ({}), matchMedia: () => ({ matches: false }),
      requestAnimationFrame() {}, localStorage: local, sessionStorage: this.session, addEventListener: on,
      document: { getElementById: (i) => ids[i], querySelector: () => bar, createElement: el, addEventListener: on, body, get hidden() { return tab.hidden; }, prerendering: this.prerendering } });
    this.w.window = this.w;
    vm.runInContext(script, this.w);
  }
  tell(k) { for (const t of this.browser.tabs) if (t !== this && !t.asleep) t.event('storage', { key: k }); } // the browser tells the other tabs
  event(n, e = {}) { for (const f of this.hear[n] ?? []) f(e); }
  reload() { this.event('pagehide'); this.load(); }
  // What the game does: it reads the files when it starts, and saves when it is told that the page is hidden or left.
  begin() {
    this.park = { ...this.browser.disk };
    const { w } = this; // a page that is being loaded again still hears the rest
    w.cwHidden = (on) => { if (on) this.save(w); };
    for (const n of ['pagehide', 'visibilitychange']) (this.hear[n] ??= []).push(() => w.cwHidden(n === 'pagehide' || this.hidden));
  }
  save(w = this.w) { if (w.cwMine()) this.browser.disk = { ...this.park, saved: this.browser.time }; }
  build() { this.park.built++; }
  hide(on) { this.hidden = on; this.event('visibilitychange'); }
  get button() { return this.page.ids.load.kids.find((q) => q.tag === 'button'); }
  get words() { return this.page.ids.msg.textContent ?? ''; }
}

test('every park has a copy of its own in the small store, and the one that is played gets the room', () => {
  const b = new Browser(), { w } = b.open(), kept = () => JSON.parse(w.cwKept());
  assert.deepEqual(kept(), []);
  w.cwKeep('a', 'first'); w.cwKeep('b', 'second'); w.cwKeep('a', 'third');
  assert.deepEqual(kept().sort(), ['second', 'third']);
  w.cwKeep('a', ''); // its owner has thrown it away
  assert.deepEqual(kept(), ['second']);
  w.cwKeep('c', 'x'.repeat(2.9e6));
  assert.equal(kept().length, 2);
  w.cwKeep('d', 'y'.repeat(2e5)); // no room for all of them
  assert.deepEqual(kept().map((q) => q.length), [2e5]);
  assert.ok(w.cwMine(), 'the tab still knows that it is the one that plays');
  b.local.full = true;
  w.cwKeep('e', 'z');
  assert.equal(kept().length, 1);
  b.local.full = false; b.local.broken = true;
  w.cwKeep('f', 'z');
  assert.deepEqual(kept(), []);
});
test('a second tab takes over with everything that the first one has', () => {
  const b = new Browser(), one = b.open();
  assert.ok(one.park, 'it plays');
  one.build(); one.build(); // not saved yet
  b.time += 60000;
  const two = b.open();
  assert.equal(two.park.built, 2, 'the last moment of the first tab');
  assert.equal(one.park, null, 'the first tab no longer plays');
  assert.equal(one.loads, 2);
  assert.match(one.words, /open in another tab/);
  assert.equal(one.button.textContent, 'Play here');
  assert.equal(two.loads, 1);
});

test('"Play here" brings the game back, and the other tab makes room', () => {
  const b = new Browser(), one = b.open(), two = b.open();
  two.build();
  b.time += 60000;
  one.button.onclick();
  assert.equal(one.park.built, 1);
  assert.equal(two.park, null);
  assert.equal(two.button.textContent, 'Play here');
  one.build(); one.save();
  assert.equal(b.disk.built, 2);
  two.event('focus'); two.hide(true); two.hide(false); // looking at the other one again does nothing
  assert.equal(two.loads, 2);
  assert.equal(b.disk.built, 2);
});

test('a tab that slept wakes up with an old park and keeps its hands off the files', () => {
  const b = new Browser(), one = b.open();
  one.build();
  one.hide(true); // saves, and then the phone puts it to sleep
  one.asleep = true;
  b.time += 3600000;
  const two = b.open();
  assert.equal(two.park.built, 1);
  for (let i = 0; i < 5; i++) two.build();
  two.hide(true);
  b.tabs.pop(); // closed
  assert.equal(b.disk.built, 6);
  b.time += 3600000;
  one.asleep = false;
  one.save(); // the game may be quicker than the page
  assert.equal(b.disk.built, 6);
  one.hide(false);
  assert.equal(b.disk.built, 6);
  assert.equal(one.park, null);
  one.button.onclick();
  assert.equal(one.park.built, 6);
});

test('news that comes late does not count as the last moment', () => {
  const b = new Browser(), one = b.open();
  one.asleep = true; // stands still although somebody could see it
  const two = b.open();
  two.build(); two.save();
  b.time += 10000;
  one.asleep = false;
  one.event('storage', { key: 'cwTab' });
  assert.equal(b.disk.built, 1);
  assert.equal(one.park, null);
});

test('three tabs opened quickly: the last one plays', () => {
  const b = new Browser(), all = [b.open(), b.open(), b.open()];
  assert.deepEqual(all.map((t) => !!t.park), [false, false, true]);
  assert.deepEqual(all.map((t) => t.loads), [2, 2, 1]);
  all[2].build(); all[2].save();
  assert.equal(b.disk.built, 1);
});

test('without room for its name, or without any storage, a tab still plays and saves', () => {
  for (const what of ['full', 'broken']) {
    const b = new Browser();
    b.open(); // has written its name
    b.tabs.pop();
    b.local[what] = true;
    const t = b.open();
    assert.ok(t.park, what);
    t.build(); t.save();
    t.event('focus');
    assert.equal(b.disk.built, 1, what);
    assert.equal(t.loads, 1, what);
  }
});

test('when a page from before the update writes, the tab leaves its park and waits', () => {
  const b = new Browser(), one = b.open();
  one.build();
  one.w.cwOther(); // the engine has seen it, see files.test.mjs
  assert.equal(one.loads, 2);
  assert.equal(b.disk.built, 1, 'the last moment is kept');
  assert.equal(one.park, null);
  assert.match(one.words, /from before the update/);
  one.w.cwOther(); one.event('focus'); one.hide(true); one.hide(false); // a waiting page has nothing to leave
  assert.equal(one.loads, 2);
  one.button.onclick();
  assert.equal(one.park.built, 1);
  assert.equal(b.open({ session: one.session }).words, '', 'and the next page does not wait');
});

test('a tab that cannot remember to wait says so and does not start again by itself', () => {
  const b = new Browser(), one = b.open({ session: Object.assign(new Store(), { broken: true }) }), two = b.open();
  assert.equal(one.loads, 1);
  assert.equal(one.page.body.kids[0].id, 'stop');
  assert.match(one.page.body.kids[0].kids[0].textContent, /another tab/);
  assert.ok(two.park);
  one.save();
  assert.equal(two.loads, 1);
});

test('a page that the browser only prepares does not take the game away', () => {
  const b = new Browser(), one = b.open(), two = b.open({ prerendering: true });
  assert.ok(one.park);
  assert.equal(two.park, null);
  two.event('prerenderingchange');
  assert.ok(two.park);
  assert.equal(one.park, null);
});
