# Coaster World | Maintenance guide

**What:** an original retro theme park game in Godot 4.7.2 for browsers, phones and Windows. Players buy land, design coasters and water rides, dig lakes, wait for real building crews, ride along, open more parks and become a franchise. A Node server shares parks by link. Live at https://coaster-world.onrender.com: a push to `main` goes live, so ask the owner first. Start with [START-HERE](START-HERE.md).

## Where things are

| Area | Files | What they do |
|---|---|---|
| Start | `project/src/main.gd`, `game.gd` | Starts the game. `game.gd` joins park, picture, menus, tools, sound and network, and turns fingers, mouse and keys into actions |
| Rules | `project/src/sim/park.gd` | One park. Every change a player makes goes through `act()` |
| | `sim/company.gd` | Money, inventions, crews, ranks, goals, all parks of one owner |
| | `sim/catalog.gd` | Every ride, stall, track, path, scenery, invention: names, prices, times, numbers |
| | `sim/crowd.gd`, `guest.gd`, `thoughts.gd` | People: what they want, where they go, what they say |
| | `sim/sweepers.gd` | Shares the paths out among the sweepers |
| | `sim/ride.gd`, `pathnet.gd`, `planner.gd` | Rides at work, how paths join, where things fit, and a track's way home |
| | `sim/approach.gd` | The queue line and the paths of a new ride |
| | `sim/dig.gd` | One lake or hill: shape, price, time, how far the diggers are |
| | `sim/flatten.gd` | Makes a hilly park from before flat and dry |
| Tracks | `rides/track.gd`, `physics.gd` | A track is a list of words. `physics.gd` runs a train round it and rates it |
| | `rides/designs.gd` | Ready-made tracks. Written by `tests/designs.gd` from `tests/designs.txt`: change the text file, then run `./t.sh designs 110`. `-- only=comet` tries one kind and writes nothing |
| Models | `models/`, `core/kit.gd` | Every shape is built from code |
| | `core/paints.gd` | Hands out the shaders and keeps them. Never `load()` one |
| World | `world/land.gd`, `biome.gd` | The 512 x 512 ground, its 1024 plots, the six kinds of place |
| | `world/chunk.gd`, `world_view.gd`, `ride_view.gd`, `track_view.gd`, `people_view.gd`, `dig_view.gd`, `nature.gd`, `fx.gd`, `view.gd` | Everything drawn, and the camera |
| Ride it | `world/real.gd` and what it calls | The picture from a seat. Read [RIDE-VIEW](RIDE-VIEW.md) first |
| Sound | `sound.gd`, `aboard.gd` | What the park sounds like where one looks, and our own ride from the seat |
| Tools | `tools/` | What the player holds: paths, queue lines, placing, the track designer, lakes and hills, scenery, clearing |
| Menus | `ui/ui.gd`, `hud.gd`, `page.gd` | The look, what lies over the park, one page |
| | `ui/pages.gd`, `earth.gd`, `office.gd`, `title.gd`, `floats.gd` | Building pages, pages of lakes and hills, company pages, first screen, floating labels |
| Online | `net/net.gd`, `../server.mjs`, `../store.mjs`, `../render.yaml` | See [ONLINE](ONLINE.md) |
| | `net/others.gd`, `world/plan_view.gd`, `ui/friends.gd` | What players in one park see of each other. See [ONLINE](ONLINE.md#what-is-shown-to-the-others) |
| Saving | `save.gd` | Parks on this device and settings. See [Saving](#saving) |
| Shaders | `project/shaders/` | One paint for everything solid, people on the graphics chip, outlines, the 164-colour palette. `real/` is for the picture from a seat |
| Pictures, letters, sound | `../tools/*.mjs` | Draw and write `project/art` and `project/audio`. No packages needed |
| Page around the game | `project/shell.html`, `../web/` | Loading bar, icons, share picture, licences. What the page says when the game stops. Which tab plays, see [Saving](#saving). A faster first start: paint for lamps, which the game does not have, is left out |
| Engine in the browser | `../tools/tune.mjs`, `../tools/gl.js` | Changes to the engine's own page code after every export, so that a phone has less to do. See [Speed](#speed) |

## Rules

- A change to a park is a command dictionary given to `Park.act()`. It returns `""` or a sentence saying why not. The game calls it through `Game.act()` or asks first with `Game.act_why()`. Never change a park any other way: other players and saves would not know.
- `act()` must give the same result on every device: no clock of the device, no random numbers of its own, no picture.
- Times that a player waits for use `co.now()`. It is the device's time corrected by the server. `Park.clock` is the park's own time and stops when paused.
- A new thing to build needs an entry in `catalog.gd`, a model, a picture (`bake`, below) and, if it must be invented, a place in `IDEAS`.
- Never rename a key in `catalog.gd`, or a piece word in `track.gd`. Saved parks hold them.
- Land comes from a recipe (`HILLY` for parks from before, `FLAT_LAND` for all others), and a saved park only stores what differs from it. So never change what a recipe gives: add another one.
- A command keeps its meaning for ever. The server hands the last 600 to whoever comes back, and games do them again. New behaviour needs a new command or a new flag in one. When an older game could not play along, raise `GAME` in `net.gd`: see [ONLINE](ONLINE.md#old-and-new-games).
- `Park.busy` says who has a tile, and from which height to which: above 0 a ride, -2 scenery that fills it, -3 the gate, -4 diggers, -1000 and below a path. Ask `may_place()`, `may_track()` and `may_path()` when you look for a place, and `can_place()` and its brothers for a command that was already given.
- A park that is opened again has to be the park that was left. The games of two people compare their copies all the time (`Park.mark()`), and one that cannot match is fetched again and again. So the ground and what holds it flat follow from what stands there (`_ground_at()`, `_relock()`), never from the order of building. A save says `firm` when its ground is already as it was played. For one that does not, it is worked out again when it is opened. `./t.sh again` does everything at random and compares after each step.
- The street at the gate lies at `Park.street`. Never read that from the ground: a tunnel may run below it.
- Where a ready-made track is offered: `Planner.fit_track()` takes the place with the best `Approach.worth()`, the most hopeful first. `Planner.Steps` says how far a path is at the very least, and `Approach.survey()` knows the ground, so that each tile is looked at once. `Dig.spot()` looks for the place of a lake or a hill. Such places are only proposals of this device, sent as an ordinary `build` or `dig`, so the search may change at any time.
- What a tool shows is what gets laid: `connect_ride()` takes the plan from the screen when nothing has changed since.
- What a player holds, where they point and what they say never goes through `act()` and is never saved. A new tool tells the others about itself with `work()`, `held()` and `where()`. What comes from another player's game is checked before it is used, like in `Others.whole()`.
- A queue line belongs to one ride and is laid as a whole (`do_queue`), so it never joins another one. Paths laid one by one join as they always did.
- Digging is one command (`dig`), and every copy works out from the time how far it is.
- The version byte in `save.gd` is 1, and nothing reads it yet. When a save changes shape, raise it and keep reading the old shape.
- The people sheet has 720 places: 0 to 679 for the crowd, 680 to 719 for building crews.
- Physics steps and shapes are precomputed. Keep per-frame work out of `crowd.gd`, `world_view.gd` and the ride code, and tell the engine only what has changed. A long search runs in slices, like `Planner.WayHome` and its last touches, `Planner.Comfort`.
- All art, names and music are our own. Nothing is copied from another game.
- GDScript traps: code after `;` belongs to a one-line `if` or `for`, and `for a: for b:` on one line takes no block underneath. Nor may a second statement hide behind a `for` on one line: `for i in 8: k.box(...); parts.append(k)` appends eight times. `node tools/lint.mjs` finds all three. It does not find two more: an `else` after a line that ends in an `if` of its own belongs to that `if`, and `(d[k] as PackedFloat32Array).append(v)` changes a copy.
- A shape in `Kit` has four places for each face, in the order a, d, b, e, also for a face with three corners, where the first comes twice. `Kit.order()` makes the triangles from them. Code that writes corners itself has to keep to that.
- A copy (MultiMesh) that nobody puts anywhere shows torn shapes on a computer and nothing in a browser. So every copy starts at `AWAY`, and `Flat.pose` puts each one. `./t.sh rides` finds those left out.
- Fingers: `Game._input` knows all that are down. One that gives no sign for 15 seconds, or is down when another window comes to the front, is called off, and the engine is told. A tool hears of that through `let_go()` instead of `release()`. A view that glides somewhere stops under a finger, or the tap would miss. What a tap closes has to close when the finger goes up. Otherwise the rest of the tap goes on into the park. What a tap opens may lie under the finger, so the buttons of `Hud.ask()` ignore the first third of a second. In a browser the engine passes on a touch that the phone broke off like any other end: `shell.html` notes it in `cwOff`, and `Game._input` marks the event. `./t.sh fingers` tries all this.
- A ride that has just been finished, upgraded or painted looks like one that was just loaded. So `RideView.dress()` sets all of its look again, also what `_scaffold()` changes for a building site. `./t.sh rides` compares the two for everything one can build.
- What a player holds before it is built is a plan: `Tool.plan_paint()`, drawn after the outlines. Tiles that must show through it go into the second list of `WorldView.mark()`.
- A finished build stops dead on `% 0` and `/ 0` with whole numbers, and may do so when something already freed is called. A test copy only prints an error and goes on. So never pick from a list that may be empty, and run `node tools/taps.mjs` after a change to menus, tools, sound or sharing.

## Tools

| Command | What it does |
|---|---|
| `./chk.sh` | Compiles every script. Good is `loaded 108`, otherwise it ends with `BAD` |
| `./chk.sh paints` | Opens a small window and has the graphics chip compile every shader. Good is `painted with 30 shaders` |
| `./chk.sh import` | The same after new art. Do this after every bake |
| `./t.sh <test> [seconds] [-- options]` | Runs one test from `project/tests` |
| `./see.sh name "demo+page:rides"` | Pictures of menus and tools in `shots/`. Steps are listed in `project/src/dev_see.gd` |
| Steps `friend:` and `f...:` of `./see.sh` | Pretend players for a picture: `"demo+shut+friend:Robin:120:90+fhold:1:timber:120:90"` |
| `./shot.sh name run=130 zoom=3` | A picture of the sample park |
| `./shot.sh bake "bake=1"` | Photographs every ride and stall for the menus. Use `RES=1100x620` |
| `./t.sh title_pack 90` | Packs the sample park for the first screen. Do this when `demo.gd` changes |
| `node tools/peek.mjs`, `node tools/hear.mjs` | A closer look at a picture, or at a sound |
| Steps `board:` and `lap:` of `./see.sh` | Measure sitting down, getting off, and the sound of a lap. See [RIDE-VIEW](RIDE-VIEW.md#measuring-it) |
| `node tools/slim.mjs web/share.png` | Makes a picture with few colours smaller, every pixel the same. For the picture in link previews |
| `node tools/taps.mjs [seconds] [testers] [first seed] [together]` | Testers that tap everything at random, and now and then see whether the game still listens. Every mistake is listed once with the way to it. The same seed gives nearly the same taps |
| `npm test` | The server, the page around the game and real copies of the game, two at a time: 2 minutes, up to 9 on a busy laptop. `tests/copies.mjs` starts and steers the copies, `tests/calm.mjs` keeps pauses honest on a busy computer |

For a phone picture put `RES=270x585` in front and `phone=1 x2=1` behind (sideways `RES=585x270`).

## Saving

Losing a park is the worst this game can do. What guards it:

- `Game.act()` calls `save_soon()`, and seconds later the park is on the disk. Other things worth keeping have to call it too.
- A browser writes files away only after its next picture. A page that is closed has none, so `Game.save(true)` also leaves the park in the page's own store (`Save.leave()`), and the next start picks it up when it is newer than the file, or when the file is gone. Newer means a higher `turn`, not a later time: clocks are set back. Every park has a place of its own there, copies too.
- Each tab has all files in its memory and writes away every one of them. Two tabs would wipe out each other's parks, so only the one opened last plays. The others make room (`shell.html`). Whoever writes asks `Save.mine()` first, and the engine's own sync asks as well (`tools/tune.mjs`), when it begins and again right before it writes, because a tab may have slept in between. `tests/page.test.mjs` and `tests/files.test.mjs` try it.
- A page that was opened before there was all this knows nothing of it. It writes whenever it likes, and deletes the files of all parks that it does not know. The page's own store is out of its reach. Before each writing the engine's sync looks whether the list of parks is one that this tab has read or written itself. If it is not, it writes nothing and calls `cwOther()` in `shell.html`: the tab leaves its park and waits. Files of such a page have no `turn`, and `Save.pick_up()` keeps both versions then (`_apart()`). `first` in the list names the save of the old game that a park went on from.
- The list of parks (`index.json`) is made again from the parks when it is damaged.
- A track that is not finished lives in the list, under `drafts`, one for each kind. A tool that holds work of the player hands it over in `remember()`.
- A command may be done here before the server knows of it. So every copy carries `Company.hands`: how many commands of each device it holds. A copy that has all of another one's replaces it. Otherwise the server's stays, the game does its own missing commands again (`Net._redo`), and what does not fit is kept as a second park.
- `./t.sh keep` with `-- saves`, `-- tracks` and `-- hills` tries all of this, and `node tools/taps.mjs` compares each save with the park.

## Speed

On a phone the calls from the game to the browser cost most, then the scripts, then the graphics chip.

- `tools/tune.mjs` changes the engine's page code after every export. With `tools/gl.js` the page passes on only calls that change something: about 900 instead of 4400 for a picture of the busy sample park. It also draws straight on the page, lets the sound mixer speak up less often, and shows at most one picture in 9.5 ms, so a screen with 120 pictures a second gets 60.
- `tools/gl.js` also lets a browser learn large paints in the background. Without that the first **Ride it** stood still for 8 seconds. See [RIDE-VIEW](RIDE-VIEW.md#a-smooth-start-in-a-browser).
- Tools for making the game (`dev_*.gd`) are loaded by name in `main.gd`, so that players do not wait for them.
- With a new version of Godot the build may stop and say `Engine changed`. Then the engine's text reads differently. Look the place up in `build/web/index.js` and give the change its new text, or take it out: the game also runs without it. The calls in `tools/gl.js` belong together: to leave them out, take `...own,` out of `CHANGES`.
- There is no depth-first pass (`project.godot`): it drew everything twice. The room for the engine's global shader numbers is small on purpose, because all of it is sent for every picture.
- `RideView` finds places only for the first `wanted` seats, and only seats and litter in use are drawn (`visible_instance_count`). When everybody sits on one piece that moves as a whole, `Flat` calls `carry()`, which moves that piece alone. A train that stands is left alone until somebody gets in or out.
- Train speed and raised arms follow the park's clock, not the pictures, so that a slow phone looks the same.

## When something looks wrong

- Menu pictures scrambled: run `./chk.sh import`.
- The game stops in the browser: read [When a game stops](ONLINE.md#when-a-game-stops).
- A new lamp or spotlight is missing in the browser only: `shell.html` leaves out the paint that knows every kind of light. Take that part out.
- Something is missing for a moment during **Ride it**, in a browser only: its paint is not in `Real._list_paints()`.
- Slow: start with `prof=1` (in a browser on this computer `/?opt=prof=1`) and read the log. It says where each frame goes.
- Something is drawn wrong in the browser only: build once without the calls of `tools/gl.js`, as described under [Speed](#speed). If that helps, `tools/gl.js` remembers something that the browser has changed.
- A menu picture is missing or old after a new ride: bake, then `./chk.sh import`.
- Two players see different things: `Park.mark()` differs. Look for something in `act()` or in the keeper's beat that depends on the device.
- A page in a hidden browser tab does not run. That is the browser's doing. The server hands the clock to somebody else.
