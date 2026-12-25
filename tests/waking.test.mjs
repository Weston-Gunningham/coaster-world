// A server that sleeps, and links that come too early, with real copies of the game. Needs Godot: node --test tests/waking.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import path from 'node:path';
import { start } from '../server.mjs';
import { openStore } from '../store.mjs';
import { Copy, dir, nap, same } from './copies.mjs';

test('a server that is still waking up is waited for', { timeout: 120000 }, async () => {
  let rings = 0;
  const asleep = http.createServer((q, r) => r.writeHead(503).end());
  asleep.on('upgrade', (q, line) => { rings++; line.end('HTTP/1.1 503 Service Unavailable\r\nConnection: close\r\nContent-Length: 0\r\n\r\n'); });
  await new Promise((ok) => asleep.listen(0, ok));
  const port = asleep.address().port, d = new Copy('d', port);
  let s = null;
  try {
    await d.line();
    await d.say('begin Sleepy Park', 'share');
    await nap(15000);
    assert.ok(rings > 3, 'it keeps trying');
    assert.equal((await d.state()).state, 'busy');
    asleep.closeAllConnections();
    await new Promise((ok) => asleep.close(ok));
    s = await start({ port, store: await openStore({ DATA_DIR: path.join(dir, 'data3') }) });
    assert.match((await d.until('online', (q) => q.state === 'on')).code, /^[A-Z0-9]{8}$/);
    assert.deepEqual(d.errors, []);
    await d.quit();
  } finally {
    d.kill();
    asleep.close();
    await s?.stop();
  }
});

test('a link that is opened too early works on the second try', { timeout: 120000 }, async () => {
  const quick = { wait: 1500, quiet: 5000, linger: 400, flushEvery: 200 };
  let s = await start({ port: 0, store: await openStore({ DATA_DIR: path.join(dir, 'data4') }), ...quick });
  const port = s.port, a = new Copy('a', port);
  let c = null;
  try {
    await a.line();
    await a.say('begin Test Park', 'share');
    const { code } = await a.until('online', (q) => q.state === 'on');
    await a.say('leave');
    await s.stop(); // it falls asleep and forgets everything
    s = await start({ port, store: await openStore({ DATA_DIR: path.join(dir, 'data5') }), ...quick });
    c = new Copy('c', port, 'join=' + code); // the link is the first thing this player ever opens
    await c.line();
    const q = await c.until('refused', (z) => z.state === 'off' && z.missed);
    assert.match(q.error, /no park behind this code right now/);
    assert.equal(q.missed, code);
    await a.say('reopen'); // whoever sent the link opens the park once
    await a.until('in again', (z) => z.state === 'on' && z.playing);
    await c.say('again');
    const z = await c.until('in', (y) => y.state === 'on' && y.playing && y.people.length === 2);
    assert.deepEqual([z.title, z.error, z.missed, z.people], ['Test Park', '', '', ['Ann', 'Cy']]);
    await same(a, c, 'after the second try');
    await Promise.all([a.quit(), c.quit()]);
    assert.deepEqual([...a.errors, ...c.errors], []);
  } finally {
    a.kill();
    c?.kill();
    await s.stop();
  }
});
