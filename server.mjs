// Serves the game and keeps shared parks. A park is a room: whoever has its code builds in it, one player's game keeps the clock,
// everybody's actions are numbered here and passed on, and the newest state is stored so that the next person carries on from it.
// The messages are described in ONLINE.md.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { randomInt, randomBytes, createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import { openStore } from './store.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ABC = '23456789BCDFGHJKMNPQRSTVWXZ'; // no letters or figures that look alike, and no vowels, so no words
const PEOPLE = 8;
const BLOB = 4 * 1024 * 1024;
const LOG = 600;
const HANDS = 4000; // devices that are counted in one park
const SHOWS = 7000; // letters: what somebody may show of themselves, a long coaster in the making above all
const TALK = 30; // the last words that were said in a park
const HI = ['wave', 'heart', 'wow', 'look', 'ride', 'say'], HI_LOOK = ['wave', 'heart', 'wow']; // and what those may do who only look round
const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.png': 'image/png',
  '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.wasm': 'application/wasm', '.webmanifest': 'application/manifest+json', '.pck': 'application/octet-stream', '.txt': 'text/plain; charset=utf-8',
};

/** Which game the page holds. The build writes it down (net.gd, GAME). */
function theGame(root) {
  try { return Number(JSON.parse(fs.readFileSync(path.join(root, 'build.json'), 'utf8')).game) || 0; } catch { return 0; }
}

export async function start({ port = Number(process.env.PORT) || 8792, root = path.join(HERE, 'build/web'), store = null, wait = 5000, quiet = 9000, linger = 60000, flushEvery = 15000, game = theGame(root) } = {}) {
  store ??= await openStore();
  const rooms = new Map(); // code -> room
  const looks = new Map(); // look code -> code, for rooms that are open
  const seen = new Map();  // address -> { makes: [], misses: [] }

  // ---------------------------------------------------------------- files
  const server = http.createServer((q, r) => {
    let p;
    try { p = decodeURIComponent(new URL(q.url, 'http://x').pathname); } catch { r.writeHead(400).end(); return; }
    if (q.method === 'POST' && p === '/oops') { oops(q, r); return; }
    if (q.method !== 'GET' && q.method !== 'HEAD') { r.writeHead(405).end(); return; }
    if (p === '/health') { r.writeHead(200, { 'content-type': 'text/plain' }).end('ok'); return; }
    if (p === '/' || p === '/index.html') { page(q, r, ''); return; }
    // A messenger may keep the full stop behind a link, or cut the link short. The game opens all the same and says what is wrong.
    const word = p.slice(1).replace(/[^\p{L}\p{N}]+$/u, ''), code = tidy(word);
    if (code.length === 8 && !/[./]/.test(word)) { page(q, r, code); return; }
    if (/^[\w-]{1,40}$/.test(word)) { page(q, r, '', 404); return; }
    if (p.endsWith('/')) p += 'index.html';
    const f = path.normalize(path.join(root, p));
    if (!f.startsWith(root + path.sep)) { r.writeHead(403).end(); return; }
    file(q, r, f);
  });

  /** A page says that its game broke down. That makes one line in the log, so that somebody can find the mistake: no address, no name, no code, and at most 20 an hour. */
  let told = [];
  function oops(q, r) {
    let s = '';
    q.on('data', (d) => { if (s.length < 4000) s += d; });
    q.on('end', () => {
      r.writeHead(204).end();
      told = told.filter((t) => Date.now() - t < 3600000);
      let d;
      try { d = JSON.parse(s); } catch { return; }
      if (told.length >= 20 || !d?.what) return;
      told.push(Date.now());
      const plain = (t, most) => String(t ?? '').replace(/[^\x20-\x7e]+/g, ' ').replace(new RegExp(`[${ABC}]{8,}`, 'g'), '...').slice(0, most);
      console.error(`a game stopped: ${plain(d.what, 900)} [${plain(d.was, 200)}; ${plain(Number(d.age), 9)} s after its start; ${plain(q.headers['user-agent'], 200)}]`);
    });
  }

  /** A mark for what a file holds, not for its date: after a new release nobody fetches 11 MB again for a file that is still the same. */
  const tags = new Map(); // file -> { key, tag }
  async function tagOf(f, s) {
    const key = `${s.size}-${s.mtimeMs}`;
    if (tags.get(f)?.key !== key) {
      const h = createHash('sha1');
      for await (const part of fs.createReadStream(fs.existsSync(f + '.br') ? f + '.br' : f)) h.update(part);
      tags.set(f, { key, tag: `"${h.digest('base64url').slice(0, 16)}"` });
    }
    return tags.get(f).tag;
  }

  async function file(q, r, f) {
    let s, tag;
    try {
      s = await fs.promises.stat(f);
      if (!s.isFile()) throw new Error('not a file');
      tag = await tagOf(f, s);
    } catch { r.writeHead(404, { 'content-type': 'text/plain' }).end('Not found'); return; }
    const h = { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream', etag: tag, 'cache-control': 'no-cache', 'x-content-type-options': 'nosniff', vary: 'accept-encoding' };
    // A proxy on the way may have put W/ before the mark.
    if (String(q.headers['if-none-match'] || '').split(',').some((t) => t.trim().replace(/^W\//, '') === tag)) { r.writeHead(304, h).end(); return; }
    // The big files are squeezed once, by tools/build.mjs, and sent as they are.
    const can = q.headers['accept-encoding'] || '';
    const end = /\bbr\b/.test(can) && fs.existsSync(f + '.br') ? '.br' : /\bgzip\b/.test(can) && fs.existsSync(f + '.gz') ? '.gz' : '';
    if (end) h['content-encoding'] = end === '.br' ? 'br' : 'gzip';
    h['content-length'] = end ? fs.statSync(f + end).size : s.size;
    r.writeHead(200, h);
    if (q.method === 'HEAD') { r.end(); return; }
    const st = fs.createReadStream(f + end);
    st.on('error', () => r.destroy());
    st.pipe(r);
  }

  /** The page, plain or behind a shared link. Then its preview names the park, so a message with the link says what it is. A slow store does not hold it up. */
  async function page(q, r, code, status = 200) {
    let html;
    try { html = await fs.promises.readFile(path.join(root, 'index.html'), 'utf8'); } catch { r.writeHead(404).end('Not found'); return; }
    const host = `${String(q.headers['x-forwarded-proto'] || 'http').split(',')[0].trim()}://${q.headers.host}`;
    html = html.replace('content="/share.png"', () => `content="${esc(host)}/share.png"`); // a preview only finds a whole address
    let info = null;
    if (code) try { info = (active(code)?.rec ?? await Promise.race([store.find(code), new Promise((ok) => setTimeout(ok, 2500, null).unref())]))?.info; } catch (e) { console.error('store:', e.message); }
    if (info?.title) {
      const say = `${info.guests} guests are inside right now. Open the link to look after the park together.`;
      const tags = `<meta property="og:title" content="${esc(info.title)} in Coaster World"><meta property="og:description" content="${esc(say)}"><meta property="og:image" content="${esc(host)}/share.png"><meta name="twitter:card" content="summary_large_image">`;
      html = html.replace(/<meta (property="og:|name="twitter:)[^>]*>\s*/g, '').replace(/<title>[^<]*<\/title>/, () => `<title>${esc(info.title)} - Coaster World</title>${tags}`);
    }
    r.writeHead(status, { 'content-type': TYPES['.html'], 'cache-control': 'no-cache', 'x-content-type-options': 'nosniff', 'referrer-policy': 'same-origin', ...(code ? { 'x-robots-tag': 'noindex' } : {}) }).end(q.method === 'HEAD' ? undefined : html);
  }

  // ---------------------------------------------------------------- rooms
  const wss = new WebSocketServer({ server, path: '/ws', maxPayload: BLOB, perMessageDeflate: false });
  const send = (w, o) => { if (w.readyState === 1 && w.bufferedAmount < 8e6) w.send(JSON.stringify(o)); };
  const active = (code) => rooms.get(looks.get(code) ?? code);
  const all = (R) => [...R.people.values()];
  const here = (R) => all(R).filter((w) => w.ready && !w.away); // they get everything that happens
  const makeCode = () => Array.from({ length: 8 }, () => ABC[randomInt(ABC.length)]).join('');

  /** A park as it was stored: its newest state, and what was done after that. from is the device that sent the state, which holds the actions up to number at, and that device's own ones up to head. */
  function openRoom({ info, from = '', ...rec }) {
    const { hands, acts = [], epoch: old = '', ...rest } = info ?? {}, epoch = randomBytes(6).toString('hex');
    const log = acts.map(({ d, h }, i) => ({ n: i + 1, f: -1, k: 0, d, h }));
    const R = { rec: { ...rec, info: rest, hands: counts(hands), epoch: old || (from && epoch), at: 0, from, head: 0 }, people: new Map(), keeper: -1, own: null, n: log.length, log, waiting: [], asked: 0, beat: Date.now(), pace: 1, epoch, dirty: false, writing: null, last: 0, shut: null, talk: [], said: 0 };
    rooms.set(rec.code, R);
    looks.set(rec.look, rec.code);
    return R;
  }
  const crowd = (R) => all(R).filter((w) => w.ready).map((w) => ({ i: w.slot, n: w.name, l: w.look ? 1 : 0, a: w.away ? 1 : 0 }));
  function who(R) { for (const w of here(R)) send(w, { t: 'who', people: crowd(R), keeper: R.keeper }); }
  /** Which of the numbered actions the stored state does not hold yet. */
  const missing = (R) => R.log.filter((e) => (e.n > R.rec.at && e.h !== R.rec.from) || e.n > R.rec.head);
  const strip = (l) => l.map(({ n, f, k, d, h }) => ({ n, f, k, d, h }));
  /** An action that does nothing. Whoever names its number later was there and awake. */
  function mark(R) {
    R.log.push({ n: ++R.n, f: -1, k: 0, d: {}, h: '' });
    if (R.log.length > LOG) R.log.shift();
    for (const w of here(R)) send(w, { t: 'act', n: R.n, f: -1, d: {} });
    return R.n;
  }
  /** Did this player's game look after the park last? Then nobody has a newer state, and what it missed is only what others did. */
  const last = (R, w, since) => R.rec.from === w.id || (R.own?.id === w.id && since >= R.own.n);
  /** Does the log still know everything after this number? */
  const reaches = (R, since) => (R.log[0]?.n ?? R.n + 1) <= since + 1;
  /** How much of whom is in our copy: in the stored state, and in what was done since. Null when a game made that state which did not count yet. */
  function ours(R) {
    if (!R.rec.hands) return null;
    const o = { ...R.rec.hands };
    for (const e of missing(R)) if (e.h) o[e.h] = (o[e.h] ?? 0) + 1;
    return o;
  }
  /** Whether a player has a newer copy than we do. It has to hold everything that ours holds. When both hold the same, the one that was looked after longer counts. */
  function newer(R, w, m) {
    const own = Number(m.have) || 0, late = own > R.rec.saved + 3000, mine = counts(m.hands), here_ = ours(R);
    if (!R.rec.blob) return own > 0;
    if (here_) return !!mine && holds(mine, here_) && (late || !holds(here_, mine));
    // Nobody counted: only the time can tell. A page from before the counting always says that its copy is from now. So it only has the newest one when nobody else has opened the park since.
    return late && !(m.epoch && !w.counts && R.rec.epoch && R.rec.epoch !== m.epoch);
  }

  function choose(R) { // somebody else keeps the clock
    const old = R.keeper;
    const k = here(R).find((w) => !w.look && w.slot !== old) ?? here(R).find((w) => !w.look);
    R.keeper = k?.slot ?? -1;
    R.beat = Date.now();
    if (k) R.own = { id: k.id, n: mark(R) };
    if (R.waiting.length) ask(R);
  }
  function ask(R) { // a fresh state for whoever is at the door
    const k = R.people.get(R.keeper);
    R.asked = Date.now();
    if (k && k.ready && !k.away) send(k, { t: 'snap?' }); else serve(R);
  }
  function serve(R) {
    const l = R.waiting;
    R.waiting = [];
    if (!R.rec.blob) { for (const w of l) { send(w, { t: 'no', why: 'missing' }); drop(w); } return; }
    for (const w of l) if (w.room === R && w.readyState === 1) enter(R, w, true, strip(missing(R)));
    who(R);
  }
  function enter(R, w, blob, acts) {
    w.ready = true;
    w.away = false;
    if (!w.look && (R.keeper < 0 || !R.people.get(R.keeper) || R.people.get(R.keeper).away)) { R.keeper = w.slot; R.beat = Date.now(); }
    if (R.keeper === w.slot) R.own = { id: w.id, n: R.n };
    send(w, { t: 'in', me: w.slot, seeing: w.look, code: w.look ? '' : R.rec.code, look: R.rec.look, epoch: R.epoch, n: R.n, now: Date.now(), keeper: R.keeper, pace: R.pace, people: crowd(R), blob, acts });
    if (blob) w.send(R.rec.blob);
    for (const o of here(R)) if (o !== w && o.shows) send(w, { t: 'here', f: o.slot, d: o.shows }); // what the others are doing just now
    if (R.talk.length && !w.look) send(w, { t: 'talk', l: R.talk });
    for (const m of w.later.splice(0)) SAY.act(w, m);
  }
  /** Somebody did this while they were not in, or were taken for asleep. It counts as soon as they have what they missed. */
  const later = (w, m) => { if (w.later.length < 200) w.later.push(m); };
  function drop(w) {
    const R = w.room;
    w.room = null;
    w.ready = false;
    if (!R || R.people.get(w.slot) !== w) return;
    R.people.delete(w.slot);
    R.waiting = R.waiting.filter((q) => q !== w);
    if (R.keeper === w.slot) choose(R); else if (R.waiting.length && !here(R).length) serve(R);
    who(R);
    if (!R.people.size) { flush(R); R.shut = setTimeout(() => close(R), linger); R.shut.unref(); }
  }
  async function close(R) {
    await flush(R, true);
    if (R.people.size || rooms.get(R.rec.code) !== R) return;
    if (R.dirty) { R.shut = setTimeout(() => close(R), linger); R.shut.unref(); return; } // the store did not take it: this is the newest copy, so it stays
    rooms.delete(R.rec.code);
    looks.delete(R.rec.look);
  }
  function flush(R, wait_ = false) { // writes the newest state away, one write at a time
    if (R.writing) return wait_ ? R.writing.then(() => flush(R, true)) : R.writing;
    if (!R.dirty || !R.rec.blob) return Promise.resolve();
    R.dirty = false;
    R.last = Date.now();
    const { code, look, rev, saved, info, hands, epoch, blob } = R.rec, acts = missing(R).filter((e) => e.h).map(({ d, h }) => ({ d, h }));
    R.writing = store.put({ code, look, rev, saved, blob, info: { ...info, epoch, ...(hands && { hands }), ...(acts.length && { acts }) } }).catch((e) => { R.dirty = true; console.error('store:', e.message); }).finally(() => { R.writing = null; });
    return R.writing;
  }

  // ---------------------------------------------------------------- what players say
  const often = (w, what, most, span) => { // true when somebody tries something too often
    const now = Date.now(), s = seen.get(w.ip) ?? {}, l = (s[what] ?? []).filter((t) => now - t < span);
    l.push(now);
    s[what] = l;
    seen.set(w.ip, s);
    return l.length > most;
  };
  /** Somebody who is in needs the whole park again. A state of theirs with a lower number was on its way before they had it. */
  function fetch(R, w) {
    w.ready = false;
    w.least = mark(R);
    R.waiting.push(w);
    ask(R);
  }
  /** A page that was opened before the last update. It would do something else with the same actions, so it has to be loaded again. */
  const outdated = (w, m) => { if ((Number(m.v) || 0) >= game) return false; send(w, { t: 'no', why: 'old' }); return true; };
  /** Counts for one line only: true when it says more of a kind than so many in this time. */
  const busy = (w, what, most, span) => {
    const now = Date.now(), c = w[what];
    if (!c || now - c.t > span) { w[what] = { t: now, n: 1 }; return false; }
    return ++c.n > most;
  };
  const SAY = {
    make(w, m) { // a park goes online
      if (w.room || w.making || outdated(w, m)) return;
      if (often(w, 'makes', 30, 3600000)) { send(w, { t: 'no', why: 'often' }); return; }
      w.making = { name: name(m.name), info: about(m.info), hands: m.hands, id: hand(m.id) };
    },
    async join(w, m) {
      if (w.room || w.joining || outdated(w, m)) return;
      const code = tidy(m.code);
      w.joining = true;
      try {
        let R = active(code), rec = null;
        if (!R) {
          rec = code.length === 8 ? await store.find(code) : null;
          if (w.readyState !== 1) return;
          R = active(code);
        }
        const own = Number(m.have) || 0, back = tidy(m.look);
        if (!R && rec) R = openRoom(rec);
        // Lost here, but this player still has it: it comes back under the same code.
        if (!R && own > 0 && code.length === 8 && back.length === 8 && back !== code && !active(back)) R = openRoom({ code, look: back, rev: 0, saved: 0, blob: null });
        if (!R) { send(w, { t: 'no', why: often(w, 'misses', 40, 600000) ? 'often' : 'missing' }); return; }
        const known = hand(m.id), same = known && m.epoch === R.epoch ? R.people.get(Number(m.me)) : null;
        if (same?.id === known) { // the same game on a new line. The old one is dead, even if nobody has noticed yet
          same.room = null;
          same.ready = false;
          R.people.delete(same.slot);
          R.waiting = R.waiting.filter((q) => q !== same);
          same.terminate();
        }
        if (R.people.size >= PEOPLE) { send(w, { t: 'no', why: 'full' }); return; }
        clearTimeout(R.shut);
        w.look = code === R.rec.look;
        w.name = name(m.name);
        const old = Number(m.me), free = [0, 1, 2, 3, 4, 5, 6, 7].filter((i) => !R.people.has(i));
        w.slot = free.includes(old) ? old : free[0];
        w.id = known || 'OLDHAND' + w.slot;
        w.counts = !!known;
        w.room = R;
        R.people.set(w.slot, w);
        const k = R.people.get(R.keeper), other = k && k !== w && !k.away;
        // A short break in the line: only what was missed. But when somebody else has looked after the park meanwhile and is gone again, their state counts, not only what they did.
        if (m.epoch === R.epoch && Number.isInteger(m.since) && reaches(R, m.since) && (other ? k.ready : last(R, w, m.since))) { enter(R, w, false, strip(R.log.filter((e) => e.n > m.since))); who(R); return; }
        if (other && (k.ready || k.owes)) { R.waiting.push(w); if (k.ready) ask(R); else R.asked = Date.now(); return; }
        if (!w.look && newer(R, w, m)) { w.owes = true; R.keeper = w.slot; send(w, { t: 'yours' }); return; }
        R.waiting.push(w);
        serve(R);
      } catch (e) {
        console.error('join:', e.message);
        send(w, { t: 'no', why: 'broken' });
        drop(w);
      } finally { w.joining = false; }
    },
    act(w, m) {
      const R = w.room;
      if (!R || w.look || !m.d || typeof m.d !== 'object' || typeof m.d.a !== 'string') return;
      if (!w.ready) { later(w, m); return; }
      const e = { n: ++R.n, f: w.slot, k: Number(m.k) || 0, d: m.d, h: w.id };
      R.log.push(e);
      if (R.log.length > LOG) R.log.shift();
      R.dirty = true; // stored with the state until the next one holds it
      for (const o of here(R)) send(o, o === w ? { t: 'ack', n: e.n, k: e.k } : { t: 'act', n: e.n, f: e.f, d: e.d, h: e.h });
    },
    beat(w, m) {
      const R = w.room;
      if (!R || !w.ready) return;
      if (R.keeper !== w.slot) { send(w, { t: 'who', people: crowd(R), keeper: R.keeper }); return; }
      R.beat = Date.now();
      for (const o of here(R)) if (o !== w) send(o, { t: 'beat', d: m.d });
    },
    snap(w, m) { w.brings = { n: Number(m.n) || 0, info: about(m.info), hands: counts(m.hands) }; }, // the state itself follows
    sync(w) { // somebody's copy has gone astray
      const R = w.room;
      if (!R || !w.ready || R.keeper === w.slot || R.waiting.includes(w)) return;
      w.ready = false;
      R.waiting.push(w);
      ask(R);
    },
    pace(w, m) {
      const R = w.room, v = Number(m.v);
      if (!R || !w.ready || w.look || ![0, 1, 2, 3, 4].includes(v)) return;
      R.pace = v;
      for (const o of here(R)) if (o !== w) send(o, { t: 'pace', v, f: w.slot });
    },
    /** Where somebody points and what they hold in their hand. Nobody but the others in the park hears of it, and it is never stored. */
    here(w, m) {
      const R = w.room, d = shown(m.d);
      if (!R || !w.ready || w.away || !d || busy(w, 'shows_', 25, 1000)) return;
      const all = { ...w.shows, ...d };
      for (const k in all) if (all[k] === null) delete all[k];
      if (JSON.stringify(all).length > SHOWS) return;
      w.shows = all;
      for (const o of here(R)) if (o !== w) send(o, { t: 'here', f: w.slot, d });
    },
    /** A wave, a heart, "look here", or a few words. */
    hi(w, m) {
      const R = w.room, k = String(m.k);
      if (!R || !w.ready || !HI.includes(k) || (w.look && !HI_LOOK.includes(k)) || busy(w, 'hi_', 8, 8000)) return;
      const o = { t: 'hi', f: w.slot, k };
      if (k === 'say') { o.s = words(m.s); if (!o.s) return; }
      if (Array.isArray(m.p) && m.p.length === 3 && m.p.every((v) => Number.isFinite(v) && Math.abs(v) < 2000)) o.p = m.p.map((v) => Math.round(v * 100) / 100);
      if (Number.isInteger(m.r) && m.r > 0) o.r = m.r;
      if (k === 'say') { // kept as long as the park is open, for those who come in or whose phone was asleep
        Object.assign(o, { n: ++R.said, w: w.name, at: Date.now() });
        R.talk.push({ n: o.n, f: o.f, w: o.w, s: o.s, at: o.at });
        if (R.talk.length > TALK) R.talk.shift();
        send(w, { ...o, t: 'said' });
      }
      for (const q of here(R)) if (q !== w && !(q.look && k === 'say')) send(q, o);
    },
    name(w, m) { w.name = name(m.name); if (w.room) who(w.room); },
    away(w) { // the page went to the background
      const R = w.room;
      if (!R || !w.ready) return;
      w.away = true;
      if (R.keeper === w.slot && here(R).some((o) => !o.look)) choose(R);
      who(R);
    },
    back(w, m) {
      const R = w.room;
      if (!R || !w.ready) return;
      w.away = false;
      const since = Number(m.since) || 0, k = R.people.get(R.keeper), other = k && k !== w && !k.away;
      if (!other && !w.look) { R.keeper = w.slot; R.beat = Date.now(); }
      if (reaches(R, since) && (other || last(R, w, since))) enter(R, w, false, strip(R.log.filter((e) => e.n > since))); // as in join
      else fetch(R, w);
      who(R);
    },
    bye(w) { drop(w); w.close(1000); },
  };
  function blob(w, data) {
    if (data.length < 20 || data.toString('latin1', 0, 4) !== 'CWLD') return;
    if (w.making && !w.room) { // the first state of a new shared park
      const { info, hands, id } = w.making;
      let code = makeCode();
      while (active(code)) code = makeCode();
      w.id = id || 'OLDHAND0';
      w.counts = !!id;
      const R = openRoom({ code, look: makeCode(), rev: 1, saved: Date.now(), info: { ...info, hands }, blob: data, from: w.id });
      w.name = w.making.name;
      w.making = null;
      w.look = false;
      w.slot = 0;
      w.room = R;
      R.people.set(0, w);
      R.dirty = true;
      flush(R);
      enter(R, w, false, []);
      return;
    }
    const R = w.room, b = w.brings;
    w.brings = null;
    if (!R || !b || w.look || (R.keeper !== w.slot && !w.owes)) return;
    if (!w.owes) {
      if (b.n < w.least) return;
      // Nothing that somebody did ever goes out of a park again. A copy without it is an old one, whatever the reason, and its player gets ours.
      if (R.rec.hands && b.hands && !holds(b.hands, R.rec.hands)) { fetch(R, w); return; }
    }
    Object.assign(R.rec, { blob: data, saved: Date.now(), rev: R.rec.rev + 1, info: b.info, hands: b.hands, epoch: R.epoch, at: b.n, from: w.id, head: R.n });
    R.dirty = true;
    if (w.owes) { // the newest copy came from a player. Everybody needs it, also whoever looks elsewhere just now: for them the log ends here
      w.owes = false;
      R.log = [];
      R.rec.at = R.rec.head = ++R.n;
      enter(R, w, false, []);
      for (const o of here(R)) if (o !== w) enter(R, o, true, []);
      who(R);
    }
    if (R.waiting.length) serve(R);
    if (Date.now() - R.last > flushEvery || !R.people.size) flush(R);
  }

  wss.on('connection', (w, q) => {
    if (wss.clients.size > 800) { w.close(1013); return; }
    // Render stands behind Cloudflare, which writes the visitor's address itself. The other header can be made up.
    w.ip = String(q.headers['cf-connecting-ip'] || q.headers['x-forwarded-for'] || q.socket.remoteAddress || '').split(',')[0].trim();
    w.alive = true;
    w.least = 0;
    w.later = [];
    w.count = 0;
    w.t0 = Date.now();
    setTimeout(() => { if (!w.room) w.terminate(); }, 30000).unref(); // no idle strangers
    w.on('pong', () => { w.alive = true; });
    w.on('error', () => {});
    w.on('close', () => drop(w));
    w.on('message', (data, binary) => {
      const now = Date.now();
      if (now - w.t0 > 1000) { w.t0 = now; w.count = 0; }
      if (++w.count > 240) return;
      if (binary) { blob(w, data); return; }
      if (data.length > 200000) return;
      let m;
      try { m = JSON.parse(data); } catch { return; }
      if (!m || typeof m !== 'object' || !Object.hasOwn(SAY, m.t)) return;
      if (w.away && w.ready && !['back', 'bye', 'snap'].includes(m.t)) {
        if (m.t === 'here') return; // the last picture before the page went away, and no sign that it is back
        if (m.t === 'act') later(w, m);
        send(w, { t: 'wake' });
        if (m.t !== 'hi') return;
      }
      SAY[m.t](w, m);
    });
  });

  const watch = setInterval(() => {
    const now = Date.now();
    for (const R of rooms.values()) {
      const k = R.people.get(R.keeper), others = here(R).filter((w) => w !== k && !w.look);
      const mute = k && k.ready && !k.away && others.length && now - R.beat > quiet; // its page may be asleep
      const late = R.waiting.length && now - R.asked > wait;
      if (k && (mute || late)) k.away = true;
      if (mute || late) { if (others.length) choose(R); else serve(R); who(R); }
      if (R.dirty && now - R.last > flushEvery) flush(R);
    }
  }, Math.min(1000, wait / 2));
  const pulse = setInterval(() => {
    for (const w of wss.clients) { if (!w.alive) { w.terminate(); continue; } w.alive = false; w.ping(); }
    for (const [ip, s] of seen) if (Object.values(s).every((l) => !l.length || Date.now() - l.at(-1) > 3600000)) seen.delete(ip);
  }, 25000);

  // Outlive the host's proxy connections, so it never sends a request down a closed one.
  server.keepAliveTimeout = 120000;
  server.headersTimeout = 125000;
  await new Promise((ok, bad) => { server.once('error', bad); server.listen(port, ok); });
  return {
    port: server.address().port,
    kind: store.kind,
    rooms,
    /** Everything is written away before this resolves. */
    async stop() {
      clearInterval(watch);
      clearInterval(pulse);
      server.close();
      for (const w of wss.clients) w.close(1012);
      await Promise.all([...rooms.values()].map((R) => flush(R, true)));
      for (const w of wss.clients) w.terminate();
      server.closeAllConnections?.();
      await store.close();
    },
  };
}

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const tidy = (s) => String(s ?? '').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 12);
const name = (s) => String(s ?? '').replace(/[\u0000-\u001f\u007f<>]/g, '').trim().slice(0, 16) || 'Guest';
/** The name of a device: random letters, made up by the game. */
const hand = (s) => typeof s === 'string' && /^[A-Z0-9]{4,16}$/.test(s) ? s : '';
/** How many actions of each device a copy of a park holds: { device: number }. Null when that is not said. */
function counts(o) {
  if (!o || typeof o !== 'object' || Array.isArray(o)) return null;
  const l = Object.entries(o).filter(([k, v]) => hand(k) && Number.isInteger(v) && v > 0);
  return l.length > HANDS ? null : Object.fromEntries(l);
}
/** Whether one copy holds everything that another does. */
const holds = (a, b) => Object.entries(b).every(([k, v]) => (a[k] ?? 0) >= v);
/** What somebody shows of themselves: a few short keys, and null for what is over. */
const shown = (d) => d && typeof d === 'object' && !Array.isArray(d) && Object.keys(d).length > 0 && Object.keys(d).every((k) => /^[a-z]$/.test(k)) ? d : null;
const words = (s) => String(s ?? '').replace(/[\u0000-\u001f\u007f<>[\]]/g, '').trim().slice(0, 80);
const whole = (v, most) => Math.max(0, Math.min(most, Math.round(Number(v) || 0)));
const about = (o) => ({ title: String(o?.title ?? '').replace(/[\u0000-\u001f\u007f]/g, '').slice(0, 30), rank: whole(o?.rank, 20), parks: whole(o?.parks, 20), guests: whole(o?.guests, 9999), free: !!o?.free });

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const s = await start();
  console.log(`Coaster World on http://localhost:${s.port}, parks in ${s.kind}`);
  for (const sig of ['SIGTERM', 'SIGINT']) process.on(sig, () => { s.stop().finally(() => process.exit(0)); setTimeout(() => process.exit(0), 8000).unref(); });
}
