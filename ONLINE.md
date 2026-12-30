# Sharing a park

A shared park is a room on the server. Whoever has the link builds in it. The newest state is stored, so the next person carries on from there, whether or not anybody else is online.

## For players

- **Make a link** (the chain button) puts the park online and gives a code of 8 letters and figures. The link is the site address with the code behind it.
- Anyone with that link can play **and change** the park. A second link only lets people look round.
- A link with a full stop or a bracket behind it still works. A link that was cut short opens the game, which says that it is not complete.
- When there is no park behind a link, the first screen says so and offers **Try again**. A park that the server has forgotten is back as soon as somebody who has played it opens it.
- Open it at the same time and you build together, live, from one purse. Up to 8 people.
- You see what the others are doing. See [What players see of each other](#what-players-see-of-each-other).
- Everybody's device keeps its own copy as well. If the server ever loses a park, the first player who still has it brings it back under the same code.
- Two people can also go on with one park without knowing of each other, for example when one of them has no connection for a while. What both have done is put together as soon as they meet again. If something no longer fits, nothing is thrown away: the shared park goes on, and the player's own version stays under **Your parks** with "(copy)" behind its name.
- **Save to a file** and **Open a file** work without any server.

### What players see of each other

- Everybody has a color: their hand in the park, their name, what they hold, and the shirt they wear on a ride.
- **Their hand** is where they point, with their name and what they are doing: "drawing Comet Launch, 23 pieces", "in the Idea Lab", "riding Old Howler".
- **What they hold is there before it is built**, see-through and in their color: a ride that looks for its place, a coaster that grows piece by piece, a path, a lake, land. It turns red where it does not fit.
- Whoever is out of sight has a button with an arrow at the rim of the screen. It leads there. The map shows everybody too.
- The names at the top open the page **Together**: what each one does, **Go there**, **Watch** (the view stays with them until you move it), **Ride along**, a few ready words, and what the others have done lately, with a way to each place.
- The speech bubble beside the names has a wave, a heart, "wow", a marker for "look here", and words of your own (T on a keyboard).
- On a ride, **Come along** asks the others, who then get a button. Whoever rides with you sits beside you. Each game drives its own trains, so the two of you do not see exactly the same moment of the ride.
- Words are gone when everybody has left the park. They are never stored. Whoever only looks round can wave, but neither write nor read.

## How it works

One player's game is the **keeper**. It runs the clock, the money, the breakdowns and the weather, and sends the numbers round about once a second. The others are puppets: they run the same park for the eye, and are told the numbers. When the keeper leaves or their page falls asleep, somebody else takes over.

Everything a player does is a small command (`Park.act`). The server numbers them, so everybody does the same things in the same order. A player's own action happens at once on their screen. If somebody else's action turns out to have come first, their copy is put right. The beat also carries a mark of the whole park (`Park.mark()`), and a copy whose mark is wrong asks for a fresh state.

| From a player | Meaning |
|---|---|
| `make {v, name, info, id, hands}` + state | Put this park online. `v` is the number of the game, `id` this device, `hands` see below |
| `join {v, code, name, id, hands, have, look, epoch, since, me}` | Open a shared park. `hands` and `have` say how new our own copy is. `epoch` and `since` ask only for what was missed |
| `act {k, d}` | One command |
| `beat {d}` | The keeper's numbers |
| `snap {n, info, hands}` + state | A fresh state, holding every command up to `n` |
| `here {d}` | What the others should see of me just now. Only what has changed, `null` for what is over |
| `hi {k, s, p, r}` | `wave`, `heart`, `wow`, `look` with a place, `ride` with a ride, `say` with words |
| `sync`, `pace {v}`, `name {name}`, `away`, `back {since}`, `bye` | Copy gone wrong, clock speed, new name, page hidden, page back, leaving |

| From the server | Meaning |
|---|---|
| `in {me, seeing, code, look, epoch, n, now, keeper, pace, people, blob, acts}` + state | You are in |
| `no {why}` | `missing`, `full`, `often`, `broken`, or `old`: this game is older than the page. See [Old and new games](#old-and-new-games) |
| `yours` | Your copy is newer: send it |
| `act {n, f, h, d}`, `ack {n, k}`, `beat {d}`, `pace {v, f}`, `who {people, keeper}`, `snap?`, `wake` | Passed on, or asked for |

| `here {f, d}`, `hi {f, k, ...}` | The same from somebody else. Whoever comes in gets all that is shown just now |
| `said {...}`, `talk {l}` | My own words, once the server has them, and the last 30 for whoever comes in |

### What is shown to the others

`Others` (`net/others.gd`) tells it and hears it, `PlanView` draws what they hold, `Friends` (`ui/friends.gd`) all that lies over the park. None of it is a command. It is not in the park, not in a save and not in `Park.mark()`, so a mistake in it cannot part two copies.

| Key in `d` | Holds |
|---|---|
| `a` | What one does: `["look"]`, `["page", "Lab"]`, `["tool", "track", "comet", 23]`, `["ride", 7]`. The game that hears it makes the words |
| `p` | Where the hand is, in tenths of a tile |
| `t`, `w` | What one holds (`held()` of each tool), and the pieces of a track. They are apart because they are long and stay the same while it is carried about |
| `s` | The ride one sits in, and which seat |
| `l` | What one looks like |

- It goes out at most eight times a second, and not at all when nobody else is there or nothing changes.
- Whatever comes in is somebody else's word: every number is limited, every name is looked up, and what makes no sense is not drawn. `tests/others.test.mjs` sends rubbish.
- A new tool needs `work()`, `held()` and, when it is about one place, `where()`.
- A server or a game from before does not know these messages and leaves them out. So `GAME` stayed as it was. When somebody shows nothing for 12 seconds, their name says that their page is from before the update.

### Which copy is newer

Clocks do not tell: they are wrong on many devices, and somebody can have built in one copy while somebody else earned money in the other. So every device has a name of its own, 8 random letters, and every park counts how many commands of each device it holds: `{ "KQ3F7H2M": 212, "X9C4LPRT": 48 }`. In the game that is `Company.hands`, and the server keeps it beside each state.

- A copy holds everything of another one when none of its counts is lower. Then the other one can go.
- When neither holds everything, the server's stays the shared one. The game that comes back does again what is missing, in the old order (`Net._redo()`). It remembers its last 800 commands for that, on the disk as well (`Save.keep_deeds()`).
- When something of that has no place any more, or a command is no longer known, the game keeps its own version as a second park (`Save.aside()`) and says so.
- A page that slept does not hand its state on before it knows what the others did meanwhile. The server also marks the moment: it numbers an empty command, and a state from before that number does not count.
- Parks from before this have no counts. For them the time of saving decides, as it used to.

`tests/apart.test.mjs` tries the server's side with pretend players, `tests/both.test.mjs` the whole of it with real copies of the game.

### Old and new games

A page that is still open after an update holds an older game than everybody else. Often that does no harm. When it does, because a command is new or the land is made in another way, raise `GAME` in `net.gd`. The build writes the number into `build.json`, the server reads it there and turns older games away with `no: old`. They ask the player to load the page again (`Net._outdated()`), and what they built alone in the meantime is put together as after any break.

### States and limits

A state is a park file: `CWLD`, a version byte, then the packed company. Nothing in it can run code. `project/src/net/net.gd` is the game's side, `server.mjs` the server's, `store.mjs` where parks are kept.

Limits: 8 people, 4 MB a state, 600 remembered commands, 30 new parks an hour from one address, 7000 letters of what one shows, 25 such messages a second, and 8 waves or words in 8 seconds.

## Where parks are kept

| Setting | Parks are in |
|---|---|
| nothing | the folder `data/` beside the server |
| `DATA_DIR=/path` | that folder |
| `DATABASE_URL=postgres://...` | a Postgres database, in the table `coaster_parks`, which it makes itself |
| `DATABASE_UNTIL=2027-01-22` as well | the database. When it no longer answers after that day, the folder |

Both ways pass the same tests. One more, about the last day of a database, runs only on a real one. To run them on a database: `TEST_DATABASE_URL=postgres://... node --test tests/server.test.mjs`. Use an empty one, the tests delete every park in it.

## Where it runs

Live since 2026-12-23 at https://coaster-world.onrender.com, a free web service on Render, in Ohio. It is built from the `main` branch of https://github.com/Weston-Gunningham/coaster-world. **Whatever is pushed to `main` goes live** about a minute later.

| Setting on Render | Value |
|---|---|
| Build | `npm ci && npm run squeeze` |
| Start | `npm start` |
| Health check | `/health` |
| `DATABASE_URL` | Comes from the database below, by itself |
| `DATABASE_UNTIL` | `2027-01-22` |

The free plan sleeps after 15 minutes without players. Render says it needs about a minute to wake up. Tried once, on 2026-12-23, it took 12 seconds. The game waits up to 100 seconds for it. The plan includes 5 GB of traffic a month, and a first visit takes about 11 MB, so that is about 450 first visits. Browsers keep the files afterwards, also after a new release, as long as a file is still the same.

### The database

A free server loses its disk whenever it sleeps. That is why shared parks are kept in a database: `coaster-world-parks`, a free Postgres on Render in Ohio, made on 2026-12-23. Only the site can reach it. `render.yaml` describes the site and the database, and Render hands the address with its password to the server by itself.

It works when the log on Render says `parks in database` and `database: ready, until 2027-01-22`. The server makes its table itself. It also serves the game when the database cannot be reached. Then shared parks do not open, and a park that is open stays in the server until the database takes it.

**The database ends on 2027-01-22.** Render keeps a free one for 30 days, then locks it, and deletes it 14 days later. There are no backups. The site goes on: parks are kept in the folder again, so the server forgets them whenever it sleeps, and a park is back as soon as somebody who has played it opens it. The ways on, best before that day:

| Way | What to do |
|---|---|
| Another free one, for 30 days | Delete `coaster-world-parks` on Render, since only one free database is allowed. In `render.yaml` give the database a new name in both places and a new last day. Push, then apply it. Parks come back when somebody who has played them opens them |
| Keep this one | Choose a paid plan for it on Render: $6 a month and $0.30 for each GB. This still works in the 14 days after its end. Write the same plan into `render.yaml` and take `DATABASE_UNTIL` out. Render's pages imply that the parks in it stay, but do not say so |
| A free one without a last day | The owner makes a free account at https://neon.com and a project in AWS US East 2 (Ohio), presses **Connect** and copies the address. In `render.yaml` the database and `DATABASE_UNTIL` go, and `sync: false` replaces `fromDatabase`. After applying it, the owner enters the address on Render as `DATABASE_URL` |

A change in `render.yaml` does not apply by itself. It is applied on Render under **Blueprints**, **Coaster World**, with a manual sync.

### When a game stops

When the game breaks down in a browser, or the device takes its picture away, the page says so and offers **Carry on**. That opens the page again. The park is as it was last saved, seconds earlier. The code for this is in `project/shell.html`.

The page also tells the site, and the server writes one line into its log on Render:

```
a game stopped: RuntimeError | remainder by zero | at ... [park of 1, 2 people, 0 rides, page none, tool none, speed 1, alone, 750 x 1624; 32 s after its start; Mozilla/5.0 ...]
```

The line holds the kind of error, its place in the engine, what was open, how long the page had run, and what the browser says about itself. It never holds a name, a code or an address. There are at most 20 such lines an hour. Nobody gets a message about it, so look there when somebody says that the game stopped. What was open is the best clue, and `node tools/taps.mjs` helps to find the way to the mistake.

### Other ways, and what they cost

Checked on the hosts' own pages on 2026-12-23.

| Way | A month | What it means |
|---|---|---|
| Render free web service + free Render database | $0 | The way chosen here. The database ends after 30 days |
| Render free web service + free Neon database | $0 | Needs a Neon account, no card. The database has no last day |
| Render paid web service with a 1 GB disk | $7.25 | Never sleeps, needs no database. Set `DATA_DIR` to the disk |
| Render free web service + paid Render database | about $6.30 | Sleeps |

A Windows copy for another address: `node tools/build.mjs windows server=https://...`. The address stays in `project/server.txt`.
