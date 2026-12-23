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
const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.png': 'image/png',
  '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.wasm': 'application/wasm', '.webmanifest': 'application/manifest+json', '.pck': 'application/octet-stream', '.txt': 'text/plain; charset=utf-8',
};

export async function start({ port = Number(process.env.PORT) || 8792, root = path.join(HERE, 'build/web'), store = null, wait = 5000, quiet = 9000, linger = 60000, flushEvery = 15000 } = {}) {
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

  function openRoom(rec) {
    const R = { rec, people: new Map(), keeper: -1, n: 0, log: [], waiting: [], asked: 0, beat: Date.now(), pace: 1, epoch: randomBytes(6).toString('hex'), dirty: false, writing: null, last: 0, shut: null };
    rooms.set(rec.code, R);
    looks.set(rec.look, rec.code);
    return R;
  }
  const crowd = (R) => all(R).filter((w) => w.ready).map((w) => ({ i: w.slot, n: w.name, l: w.look ? 1 : 0, a: w.away ? 1 : 0 }));
  function who(R) { for (const w of here(R)) send(w, { t: 'who', people: crowd(R), keeper: R.keeper }); }
  /** Which of the numbered actions the stored state does not hold yet. */
  const missing = (R) => R.log.filter((e) => (e.n > R.rec.at && e.f !== R.rec.by) || e.n > R.rec.head);
  const strip = (l) => l.map(({ n, f, k, d }) => ({ n, f, k, d }));

  function choose(R) { // somebody else keeps the clock
    const old = R.keeper;
    R.keeper = here(R).find((w) => !w.look && w.slot !== old)?.slot ?? here(R).find((w) => !w.look)?.slot ?? -1;
    R.beat = Date.now();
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
    send(w, { t: 'in', me: w.slot, seeing: w.look, code: w.look ? '' : R.rec.code, look: R.rec.look, epoch: R.epoch, n: R.n, now: Date.now(), keeper: R.keeper, pace: R.pace, people: crowd(R), blob, acts });
    if (blob) w.send(R.rec.blob);
  }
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
    R.writing = store.put({ ...R.rec }).catch((e) => { R.dirty = true; console.error('store:', e.message); }).finally(() => { R.writing = null; });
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
  const SAY = {
    make(w, m) { // a park goes online
      if (w.room || w.making) return;
      if (often(w, 'makes', 30, 3600000)) { send(w, { t: 'no', why: 'often' }); return; }
      w.making = { name: name(m.name), info: about(m.info) };
    },
    async join(w, m) {
      if (w.room || w.joining) return;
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
        if (!R && rec) R = openRoom({ ...rec, at: 0, by: -1, head: 0 });
        // Lost here, but this player still has it: it comes back under the same code.
        if (!R && own > 0 && code.length === 8 && back.length === 8 && back !== code && !active(back)) R = openRoom({ code, look: back, rev: 0, saved: 0, info: {}, blob: null, at: 0, by: -1, head: 0 });
        if (!R) { send(w, { t: 'no', why: often(w, 'misses', 40, 600000) ? 'often' : 'missing' }); return; }
        if (R.people.size >= PEOPLE) { send(w, { t: 'no', why: 'full' }); return; }
        clearTimeout(R.shut);
        w.look = code === R.rec.look;
        w.name = name(m.name);
        const old = Number(m.me), free = [0, 1, 2, 3, 4, 5, 6, 7].filter((i) => !R.people.has(i));
        w.slot = free.includes(old) ? old : free[0];
        w.room = R;
        R.people.set(w.slot, w);
        // A short break in the line: only what was missed
        if (m.epoch === R.epoch && Number.isInteger(m.since) && (R.log[0]?.n ?? R.n + 1) <= m.since + 1) { enter(R, w, false, strip(R.log.filter((e) => e.n > m.since))); who(R); return; }
        const k = R.people.get(R.keeper);
        if (k && k !== w && !k.away && (k.ready || k.owes)) { R.waiting.push(w); if (k.ready) ask(R); else R.asked = Date.now(); return; }
        if (!w.look && own > R.rec.saved + 3000) { w.owes = true; R.keeper = w.slot; send(w, { t: 'yours' }); return; } // theirs is newer than ours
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
      if (!R || !w.ready || w.look || !m.d || typeof m.d !== 'object' || typeof m.d.a !== 'string') return;
      const e = { n: ++R.n, f: w.slot, k: Number(m.k) || 0, d: m.d };
      R.log.push(e);
      if (R.log.length > LOG) R.log.shift();
      for (const o of here(R)) send(o, o === w ? { t: 'ack', n: e.n, k: e.k } : { t: 'act', n: e.n, f: e.f, d: e.d });
    },
    beat(w, m) {
      const R = w.room;
      if (!R || !w.ready) return;
      if (R.keeper !== w.slot) { send(w, { t: 'who', people: crowd(R), keeper: R.keeper }); return; }
      R.beat = Date.now();
      for (const o of here(R)) if (o !== w) send(o, { t: 'beat', d: m.d });
    },
    snap(w, m) { w.brings = { n: Number(m.n) || 0, info: about(m.info) }; }, // the state itself follows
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
      const since = Number(m.since) || 0;
      if (R.keeper !== w.slot && (!R.people.get(R.keeper) || R.people.get(R.keeper).away) && !w.look) R.keeper = w.slot;
      if ((R.log[0]?.n ?? R.n + 1) <= since + 1) enter(R, w, false, strip(R.log.filter((e) => e.n > since)));
      else { w.ready = false; R.waiting.push(w); ask(R); }
      who(R);
    },
    bye(w) { drop(w); w.close(1000); },
  };
  function blob(w, data) {
    if (data.length < 20 || data.toString('latin1', 0, 4) !== 'CWLD') return;
    if (w.making && !w.room) { // the first state of a new shared park
      const { info } = w.making;
      let code = makeCode();
      while (active(code)) code = makeCode();
      const R = openRoom({ code, look: makeCode(), rev: 1, saved: Date.now(), info, blob: data, at: 0, by: 0, head: 0 });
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
    Object.assign(R.rec, { blob: data, saved: Date.now(), rev: R.rec.rev + 1, info: b.info, at: b.n, by: w.slot, head: R.n });
    R.dirty = true;
    if (w.owes) { // the newest copy came from a player
      w.owes = false;
      R.log = [];
      Object.assign(R.rec, { at: R.n, head: R.n });
      enter(R, w, false, []);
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
      if (w.away && w.ready && !['back', 'bye', 'snap'].includes(m.t)) { send(w, { t: 'wake' }); return; }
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
const whole = (v, most) => Math.max(0, Math.min(most, Math.round(Number(v) || 0)));
const about = (o) => ({ title: String(o?.title ?? '').replace(/[\u0000-\u001f\u007f]/g, '').slice(0, 30), rank: whole(o?.rank, 20), parks: whole(o?.parks, 20), guests: whole(o?.guests, 9999), free: !!o?.free });

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const s = await start();
  console.log(`Coaster World on http://localhost:${s.port}, parks in ${s.kind}`);
  for (const sig of ['SIGTERM', 'SIGINT']) process.on(sig, () => { s.stop().finally(() => process.exit(0)); setTimeout(() => process.exit(0), 8000).unref(); });
}
