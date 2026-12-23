# Coaster World | Maintenance guide

**What:** an original retro theme park game in Godot 4.7.2 for browsers, phones and Windows. Players buy land, design coasters and water rides, wait for real building crews, open more parks and become a franchise. A Node server shares parks by link. Live at https://coaster-world.onrender.com: a push to `main` goes live, so ask the owner first. Start with [START-HERE](START-HERE.md).

## Where things are

| Area | Files | What they do |
|---|---|---|
| Start | `project/src/main.gd`, `game.gd` | Starts the game. `game.gd` joins park, picture, menus, tools, sound and network, and turns fingers, mouse and keys into actions |
| Rules | `project/src/sim/park.gd` | One park. Every change a player makes goes through `act()` |
| | `sim/company.gd` | Money, inventions, crews, ranks, goals, all parks of one owner |
| | `sim/catalog.gd` | Every ride, stall, track, path, scenery, invention: names, prices, times, numbers |
| | `sim/crowd.gd`, `guest.gd`, `thoughts.gd` | People: what they want, where they go, what they say |
| | `sim/ride.gd`, `pathnet.gd`, `planner.gd` | Rides at work, how paths join, where things fit, and a track's way home |
| Tracks | `rides/track.gd`, `physics.gd` | A track is a list of words. `physics.gd` runs a train round it and rates it |
| | `rides/designs.gd` | Ready-made tracks. Written by `tests/designs.gd` from `tests/designs.txt`: change the text file, then run `./t.sh designs 110`. `-- only=comet` tries one kind and writes nothing |
| Models | `models/`, `core/kit.gd` | Every shape is built from code |
| World | `world/land.gd`, `biome.gd` | The 512 x 512 ground, its 1024 plots, the six kinds of place |
| | `world/chunk.gd`, `world_view.gd`, `ride_view.gd`, `track_view.gd`, `people_view.gd`, `nature.gd`, `fx.gd`, `view.gd` | Everything drawn, and the camera |
| Tools | `tools/` | What the player holds: paths, placing, the track designer, land, scenery, clearing |
| Menus | `ui/ui.gd`, `hud.gd`, `page.gd` | The look, what lies over the park, one page |
| | `ui/pages.gd`, `office.gd`, `title.gd`, `floats.gd` | Building pages, company pages, first screen, floating labels |
| Online | `net/net.gd`, `../server.mjs`, `../store.mjs`, `../render.yaml` | See [ONLINE](ONLINE.md) |
| Saving | `save.gd` | Parks on this device and settings |
| Shaders | `project/shaders/` | One paint for everything solid, people on the graphics chip, outlines, the 164-colour palette |
| Pictures, letters, sound | `../tools/*.mjs` | Draw and write `project/art` and `project/audio`. No packages needed |
| Page around the game | `project/shell.html`, `../web/` | Loading bar, icons, share picture, licences. What the page says when the game stops. A faster first start: paint for lamps, which the game does not have, is left out |

## Rules

- A change to a park is a command dictionary given to `Park.act()`. It returns `""` or a sentence saying why not. The game calls it through `Game.act()` or asks first with `Game.act_why()`. Never change a park any other way: other players and saves would not know.
- `act()` must give the same result on every device: no clock of the device, no random numbers of its own, no picture.
- Times that a player waits for use `co.now()`. It is the device's time corrected by the server. `Park.clock` is the park's own time and stops when paused.
- A new thing to build needs an entry in `catalog.gd`, a model, a picture (`bake`, below) and, if it must be invented, a place in `IDEAS`.
- Never rename a key in `catalog.gd`, or a piece word in `track.gd`. Saved parks hold them.
- Raise `RECIPE` in `land.gd` when `make()` starts to give other land. Saved parks only store what differs from it, so a changed `make()` damages old parks. Prefer not to.
- The version byte in `save.gd` is 1, and nothing reads it yet. When a save changes shape, raise it and keep reading the old shape.
- The people sheet has 720 places: 0 to 679 for the crowd, 680 to 719 for building crews.
- Physics steps and shapes are precomputed. Keep per-frame work out of `crowd.gd` and `world_view.gd`. A long search runs in slices, like `Planner.WayHome` and its last touches, `Planner.Comfort`.
- All art, names and music are our own. Nothing is copied from another game.
- GDScript traps: code after `;` belongs to a one-line `if` or `for`, and `for a: for b:` on one line takes no block underneath. `node tools/lint.mjs` finds both.
- A finished build stops dead on `% 0` and `/ 0` with whole numbers, and may do so when something already freed is called. A test copy only prints an error and goes on. So never pick from a list that may be empty, and run `node tools/taps.mjs` after a change to menus, tools, sound or sharing.

## Tools

| Command | What it does |
|---|---|
| `./chk.sh` | Compiles every script and shader. Good is `loaded 64` |
| `./chk.sh import` | The same after new art. Do this after every bake |
| `./t.sh <test> [seconds] [-- options]` | Runs one test from `project/tests` |
| `./see.sh name "demo+page:rides"` | Pictures of menus and tools in `shots/`. Steps are listed in `project/src/dev_see.gd` |
| `./shot.sh name run=130 zoom=3` | A picture of the sample park |
| `./shot.sh bake "bake=1"` | Photographs every ride and stall for the menus. Use `RES=1100x620` |
| `node tools/peek.mjs`, `node tools/hear.mjs` | A closer look at a picture, or at a sound |
| `node tools/slim.mjs web/share.png` | Makes a picture with few colours smaller, every pixel the same. For the picture in link previews |
| `node tools/taps.mjs [seconds] [testers] [first seed] [together]` | Testers that tap everything at random. Every mistake is listed once with the way to it. The same seed gives nearly the same taps |
| `npm test` | The server and real copies of the game, about 45 seconds. `tests/copies.mjs` starts and steers the copies |

For a phone picture put `RES=270x585` in front and `phone=1 x2=1` behind (sideways `RES=585x270`).

## When something looks wrong

- Menu pictures scrambled: run `./chk.sh import`.
- The game stops in the browser: read [When a game stops](ONLINE.md#when-a-game-stops).
- A new lamp or spotlight is missing in the browser only: `shell.html` leaves out the paint that knows every kind of light. Take that part out.
- Slow: start with `prof=1` (in a browser on this computer `/?opt=prof=1`) and read the log. It says where each frame goes.
- A menu picture is missing or old after a new ride: bake, then `./chk.sh import`.
- Two players see different things: `Park.mark()` differs. Look for something in `act()` or in the keeper's beat that depends on the device.
- A page in a hidden browser tab does not run. That is the browser's doing. The server hands the clock to somebody else.
