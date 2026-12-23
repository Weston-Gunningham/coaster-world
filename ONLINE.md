# Sharing a park

A shared park is a room on the server. Whoever has the link builds in it. The newest state is stored, so the next person carries on from there, whether or not anybody else is online.

## For players

- **Make a link** (the chain button) puts the park online and gives a code of 8 letters and figures. The link is the site address with the code behind it.
- Anyone with that link can play **and change** the park. A second link only lets people look round.
- Open it at the same time and you build together, live, from one purse. Up to 8 people.
- Everybody's device keeps its own copy as well. If the server ever loses a park, the first player who still has it brings it back under the same code.
- **Save to a file** and **Open a file** work without any server.

## How it works

One player's game is the **keeper**. It runs the clock, the money, the breakdowns and the weather, and sends the numbers round about once a second. The others are puppets: they run the same park for the eye, and are told the numbers. When the keeper leaves or their page falls asleep, somebody else takes over.

Everything a player does is a small command (`Park.act`). The server numbers them, so everybody does the same things in the same order. A player's own action happens at once on their screen. If somebody else's action turns out to have come first, their copy is put right. The beat also carries a mark of the whole park (`Park.mark()`), and a copy whose mark is wrong asks for a fresh state.

| From a player | Meaning |
|---|---|
| `make {name, info}` + state | Put this park online |
| `join {code, name, have, look, epoch, since, me}` | Open a shared park. `have` is when our own copy was saved. `epoch` and `since` ask only for what was missed |
| `act {k, d}` | One command |
| `beat {d}` | The keeper's numbers |
| `snap {n, info}` + state | A fresh state, holding every command up to `n` |
| `sync`, `pace {v}`, `name {name}`, `away`, `back {since}`, `bye` | Copy gone wrong, clock speed, new name, page hidden, page back, leaving |

| From the server | Meaning |
|---|---|
| `in {me, seeing, code, look, epoch, n, now, keeper, pace, people, blob, acts}` + state | You are in |
| `no {why}` | `missing`, `full`, `often` or `broken` |
| `yours` | Your copy is newer: send it |
| `act {n, f, d}`, `ack {n, k}`, `beat {d}`, `pace {v, f}`, `who {people, keeper}`, `snap?`, `wake` | Passed on, or asked for |

A state is a park file: `CWLD`, a version byte, then the packed company. Nothing in it can run code. `project/src/net/net.gd` is the game's side, `server.mjs` the server's, `store.mjs` where parks are kept.

Limits: 8 people, 4 MB a state, 600 remembered commands, 30 new parks an hour from one address.

## Where parks are kept

| Setting | Parks are in |
|---|---|
| nothing | the folder `data/` beside the server |
| `DATA_DIR=/path` | that folder |
| `DATABASE_URL=postgres://...` | a Postgres database, in the table `coaster_parks`, which it makes itself |

Both ways pass the same tests. To run them on a database: `TEST_DATABASE_URL=postgres://... node --test tests/server.test.mjs`. Use an empty one, the tests delete every park in it.

## Putting it online

Not done yet. It needs the owner's yes, and it needs somewhere that keeps the parks. Checked on the hosts' own pages on 2026-12-23:

| Way | A month | What it means |
|---|---|---|
| Render free web service + free Neon database | $0 | Parks are kept for good. After 15 quiet minutes the server sleeps, and the next visit waits about a minute. Needs a Neon account, no card |
| Render paid web service with a 1 GB disk | $7.25 | Parks are kept. Never sleeps |
| Render free web service + paid Render database | from $6 | Parks are kept. Sleeps |
| Render free web service + free Render database | $0 | The database is deleted after 30 days and a 14 day grace period |
| Render free web service alone | $0 | Stored parks vanish at every sleep. Links then only work after a player who has the park comes back first |

Steps: push the repo, with the release build in `build/web`, to GitHub. On Render make a web service from it: build `npm ci && npm run squeeze`, start `npm start`, health check `/health`. Set `DATABASE_URL`, or `DATA_DIR` to the disk. The owner enters the database address themself.

A download is about 11 MB. Render's free plan includes 5 GB of traffic a month, so about 450 first visits. Browsers keep the files afterwards.

For a Windows copy that can share parks, build it with the site's address: `node tools/build.mjs windows server=https://...`.
