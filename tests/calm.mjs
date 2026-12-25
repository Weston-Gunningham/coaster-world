// For tests with pretend players: pauses that also hold on a busy computer, and servers that close even when a test fails. An open one would keep the whole run from ending.
import { afterEach } from 'node:test';

const servers = new Set();

/** Waits, and then reads what has come meanwhile: after a hold-up the time is over before the program has looked. */
export const nap = async (ms) => { for (let i = 0; i < 12; i++) await new Promise((ok) => setTimeout(ok, i ? 1 : ms)); };

/** Hands on a server, and sees to it that it is closed after the test. */
export function watched(s) {
  const { stop } = s;
  servers.add(s);
  s.stop = () => { servers.delete(s); return stop.call(s); };
  return s;
}

afterEach(async () => { for (const s of [...servers]) await s.stop().catch(() => {}); });
