// Where shared parks are kept: a folder (DATA_DIR) or a Postgres database (DATABASE_URL). Both know two things: find and put.
// A free database only lives for a while. DATABASE_UNTIL is its last day. After that, when it no longer answers, the folder takes its place.
// A record: { code, look, rev, saved, info, blob }. code lets people build, look only lets them look round.
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));

export async function openStore(env = process.env) {
  const near = () => folder(env.DATA_DIR || path.join(HERE, 'data'));
  return env.DATABASE_URL ? database(address(env.DATABASE_URL), env.DATABASE_UNTIL, near) : near();
}

/** The address of a database, also out of a pasted line like psql 'postgresql://...'. The database's certificate is always checked. */
export function address(text) {
  const url = /postgres(?:ql)?:\/\/[^\s'"`]+/.exec(text)?.[0];
  if (!url) throw new Error('DATABASE_URL holds no address. It should start with postgresql://');
  return url.replace(/sslmode=(require|prefer|verify-ca)\b/, 'sslmode=verify-full');
}

async function folder(dir) {
  await fs.mkdir(dir, { recursive: true });
  const looks = new Map();
  for (const f of await fs.readdir(dir)) {
    if (!f.endsWith('.json')) continue;
    try {
      const m = JSON.parse(await fs.readFile(path.join(dir, f), 'utf8'));
      looks.set(m.look, m.code);
    } catch { /* a half written note: the park beside it is still found by its code */ }
  }
  const swap = async (name, data) => { // never leaves a half written file under the real name
    const f = path.join(dir, name);
    await fs.writeFile(f + '.tmp', data);
    await fs.rename(f + '.tmp', f);
  };
  return {
    kind: 'folder ' + dir,
    async find(code) {
      const c = looks.get(code) ?? code;
      if (!/^[A-Z0-9]{4,16}$/.test(c)) return null;
      try {
        const [m, blob] = await Promise.all([fs.readFile(path.join(dir, c + '.json'), 'utf8'), fs.readFile(path.join(dir, c + '.park'))]);
        return { ...JSON.parse(m), blob };
      } catch (e) {
        if (e.code === 'ENOENT') return null;
        throw e;
      }
    },
    async put({ blob, code, look, rev, saved, info }) {
      await swap(code + '.park', blob);
      await swap(code + '.json', JSON.stringify({ code, look, rev, saved, info }));
      looks.set(look, code);
    },
    async close() {},
  };
}

async function database(url, until, near) {
  const { default: pg } = await import('pg');
  const pool = new pg.Pool({ connectionString: url, max: 4, idleTimeoutMillis: 30000, connectionTimeoutMillis: 10000 });
  pool.on('error', (e) => console.error('database:', e.message));
  // The game does not wait for the database, and is still there when the database is not. Only shared parks need it.
  let table = null;
  const ready = () => table ??= prepare().catch((e) => { table = null; throw e; });
  async function prepare() {
    for (let i = 1; ; i++) { // a database that has been idle may need a moment to wake up
      try {
        await pool.query(`create table if not exists coaster_parks (
          code text primary key, look text unique not null, rev integer not null, saved bigint not null, info jsonb not null, blob bytea not null)`);
        return;
      } catch (e) {
        if (i === 3 || over()) throw e;
        await new Promise((r) => setTimeout(r, i * 300));
      }
    }
  }
  // Before its last day a silent database is only a pause: nobody may bring back an older copy of a park meanwhile. After it, it is gone.
  const over = () => Date.now() > Date.parse(until);
  let moving = null;
  const leave = (e) => moving ??= near().then((f) => { now = f; console.error(`database: its time is over (${e.message}). Parks in ${f.kind} from now on.`); });
  const kept = {
    async find(code) {
      await ready();
      const { rows } = await pool.query('select code, look, rev, saved, info, blob from coaster_parks where code = $1 or look = $1 limit 1', [code]);
      return rows[0] ? { ...rows[0], saved: Number(rows[0].saved) } : null;
    },
    async put({ code, look, rev, saved, info, blob }) {
      await ready();
      await pool.query(`insert into coaster_parks (code, look, rev, saved, info, blob) values ($1, $2, $3, $4, $5, $6)
        on conflict (code) do update set rev = excluded.rev, saved = excluded.saved, info = excluded.info, blob = excluded.blob`, [code, look, rev, Math.round(saved), info, blob]);
    },
  };
  let now = kept;
  const ask = async (what, x) => {
    const who = now;
    try { return await who[what](x); } catch (e) {
      if (who !== kept || !over()) throw e;
      await leave(e);
      return now[what](x);
    }
  };
  ready().then(() => console.log(`database: ready${until ? ', until ' + until : ''}`), (e) => over() ? leave(e) : console.error('database: cannot be reached.', e.message));
  return { kind: 'database', find: (code) => ask('find', code), put: (rec) => ask('put', rec), async close() { await pool.end(); } };
}
