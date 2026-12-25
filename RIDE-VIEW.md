# The picture from a seat | "Ride it"

From above the park is a toy, drawn in small pixels. From a seat it is a place: sun and haze, grass, leaves, people with faces, water that mirrors. Sitting down gives everything other paint and finer shapes. Getting off gives it back. Nothing of it belongs to the park: every device does it by itself, and no save knows of it.

## Who does what

| File | What it does |
|---|---|
| `world/real.gd` | Begins and ends it. `prepare()` makes what every ride needs. `sit()` and `leave()` change paint and shapes and back: `_put()` remembers what was there. `work()` makes what is near, in slices, nearest first. `aim()` moves our head, `light()` knows the time of day |
| `world/us.gd`, `models/figure.gd` | Our own hands, knees and feet, and people as they look from close by |
| `world/bystanders.gd` | Everybody on foot |
| `world/green.gd` | Trees, grass, reeds, flower beds, hedges, planters |
| `world/drops.gd` | Rain, spray, the glow round lamps |
| `models/coaches.gd` | Trains and boats |
| `models/finery.gd` | What flat rides have besides: horses with manes, chains, a cockpit in the swan |
| `models/haunt.gd` | The inside of Creaky Manor. `grow()` makes it in slices |
| `world/still.gd` | The last picture, held in front while the next one is made |
| `aboard.gd` | What the ride sounds like from the seat |
| `ui/seat.gd` | Get off, other seat, speed, height, g, why nothing moves, and "Hold on tight!" |
| `project/shaders/real/` | The paint. `real.gdshaderinc` holds light, haze and surfaces for all of it. `sky` and `peaks` are the same but for the mountains |
| `tools/surfaces.mjs` | Draws the surfaces and the leaves. After a change: `node tools/surfaces.mjs shots/surfaces`, then `./t.sh surfaces 60` packs them into `project/art/*.pic` |

## What a device gets

`Real.LEVELS` has five steps, from no shadows at half size to everything at full size. On **Automatic** a computer starts with 3, a browser with 2, a phone with 1. `_watch()` goes down when a picture takes longer than 27 ms and up again when there is time to spare, and the next ride starts where the last one ended. Settings has **Ride it picture** for a fixed step. Whether there are shadows, and how many shadow pictures, stays the same for a whole ride: a change needs other programs, and a browser would stand still.

## Light

The engine turns every pass into colours of the screen before it adds them, and a sun with shadows is a pass of its own. Light added that way is wrong. So these shaders do it themselves:

- `#define LIT` before the include. `fragment()` ends with `EYE(light, way to it, how much sun)`, then `if (pupil.y < 0.5) rest += struck(...) * through;`, then `SHOW`. `light()` holds one line with `late(...)`. `struck()` says how the surface throws back the sun. Copy it from `solid.gdshader`.
- A paint without sunlight writes `ALBEDO = hand(screen(light))`.
- Never write light straight into `ALBEDO` or `EMISSION`, and never use `FOG`. The haze is in `EYE`.
- With `cull_disabled` the engine turns `NORMAL` round for the back. Write `NORMAL` yourself in `fragment()`.
- No lamps of the engine: `shell.html` leaves that paint out. Lamps are painted into the picture `near_light`.
- Speckles of shade on walls: `shadow_normal_bias` of 3.6 cures them. Walls thinner than that, like the inside of a car, say so with their number (below) and take no shadow.

## Shapes

`Kit.fine` is on while shapes for a seat are made. Round things get twice the sides then. Corners carry numbers for the paint:

| Where | Meaning |
|---|---|
| Alpha of the colour | 1 minus how much it glows |
| `UV2.y` 0 to 1.5 | Sways in the wind |
| `UV2.y` above 1.5 | A thin wire, 2.0 plus its radius (`Finery.WIRE`). It never gets thinner than a dot |
| `UV2.y` -0.15 to -0.45 | Inside of a car, and how deep |
| `UV2.y` below -0.5 | Has its own light, like the rooms of the manor |

- For people on rides `UV2.y` is how high somebody on their feet stands, and below 0 their legs walk.
- The mesh of a copy needs colours of its own, or the copy's colour does not show.
- Surfaces are numbered like the patterns of `Kit` (0 to 29), then grain, skin, grass, sand, earth, rock, snow, clover, pebbles and waves.

## Special places

| What | Where it is |
|---|---|
| Tunnels | `TrackMesh.bore()` says for every piece whether it runs free, in a cutting, under a roof or in the dark. `Real._dig()` takes the earth out of the land (`Chunk.carve()`) |
| Legs of a track | `TrackMesh.feet` asks whether a tile is free from one height to another. `_leg()` leans or bends a leg that would stand in something. When something is built below, `WorldView._beside()` makes the legs again |
| Under water | `_sunk` in `real.gd`, `deep` in the lens. A train that crosses the surface of a lake splashes, from above too (`TrackView.splashes`) |
| Creaky Manor | `Haunt.WAY` is the way through, `RideView.open_up()` opens the house in slices |
| Our own train | `Ride.mine` and `Ride.hold` let it wait for us and leave soon after, also when the ride is closed or nobody else is there. Only this device knows of them. When time stands still, `Game._time_was` lets it go on until we get off |

## A smooth start in a browser

A browser on Windows needs up to a second and a half to learn one large paint, and it learns it when something is drawn with it for the first time. So:

1. Every shader comes from `Paints.of("real/solid")`, never from `load()`. It then stays when we get off.
2. `tools/gl.js` lets the browser learn in the background and skips what is drawn with a paint it does not know yet. `cwLearning()` says how many are open.
3. While the last picture of the park stays on the screen, `Real._next_paint()` draws a patch of every paint there is, one in each picture. **A new paint has to be added to `Real._list_paints()`.** Otherwise it is missing when it comes into sight. It has to be drawn there in every form it is used in: one shape, copies, or copies with colours or numbers of their own. For a form it has not seen, the graphics chip learns the paint once more, and all stands still. That happened for up to 6 seconds, just when the first guests got in.
4. That picture stays until all is learned, everything near is made and a few complete pictures were drawn behind it. Then it melts into the view from the seat. When something is still missing after 15 seconds, it goes all the same, but never while patches are drawn: there is nothing else to see then.

## From the park to the seat and back

Nobody ever looks at an empty screen. `still.gd` keeps the last picture in front of what is being made:

1. `Game.ride_along()` changes nothing that one can see. What every ride needs is made in slices (`Real.prepare()`) while the park goes on.
2. `Still.take()` has the graphics chip copy the screen, and says true two pictures later. **Only then may anything change that the park is drawn with**: paints, shapes, the size of the picture. A copy that is asked for in the same picture as the change shows the change.
3. `Real.shut` goes from 1 to 0 when the seat is ready. The copy, the numbers on top and the sound all follow it.
4. `Game.get_off()` does the same the other way round. `Game.stop_riding()` gets off at once, for when the ride or the park is gone.

What is shown in the meantime may only use paints that the park uses as well, or a browser would have to learn them first.

## What it sounds like

`aboard.gd` is our own ride, `sound.gd` everything else. Speeds are in tiles a second: 1 is 14 km/h, a chain pulls with 1 to 2, the biggest drops end at 8 or 9.

| Layer | Follows |
|---|---|
| `roll`, the deep growl of the wheels | Speed, and how hard we are pressed into the seat. It fades where we float |
| `roar`: `steel`, `wood`, `stream` or `motor` | Speed. Which one depends on the ride (`TRAINS`) |
| `joint`, the gaps between the rails | One for every length of rail, so faster with speed |
| `lift`, the chain | On pieces with a chain, tooth by tooth at our speed. `catch` when it takes hold and when it lets go |
| `wind`, `rush` | Speed. The second one comes in from 45 km/h. Quieter in a tunnel, silent under water |
| `boom` | Tunnels |

- **Our own train comes first.** Its players belong to the seat, and nothing else can take them. Then come trains with people in them, then empty ones. The faster we go, the further the others, the crowd and the music step back (`Sound._back()`).
- The volumes of all layers together stay below `MOST`. A browser has no limiter, so what comes out must stay below 1 by itself. The loudest moment measured was 0.84.
- A browser plays these sounds by itself: only volume and pitch can change on the way, and each change costs time there. So changes that nobody would hear are left out, and there are at most 30 a second.
- A new sound is a recipe in `tools/audio.mjs`. One that goes on belongs into `LOOPS` as well, one for two ears into `WIDE`. Then `./chk.sh import`.

## Measuring it

Godot's own meters do the counting: `Performance`, the render times of the viewports, the peaks of the sound buses and a recorder on the master bus. `dev_board.gd` reads them.

| Command | What it says |
|---|---|
| `./see.sh x "demo+shut+board:looper::3" free=1 real=2` | From the click to the seat and back, twice: how long every picture took, and what the scripts, the engine and the graphics chip needed |
| `./see.sh x "demo+shut+board:looper:look:2" free=1 real=2` | The same, looking at every picture: how many are dark, and the biggest jump from one to the next. Some of them are in `shots/board_first.png` and `board_again.png`. Looking costs time, so take the times from the other one |
| `./see.sh x "demo+shut+lap:looper:45:name" free=1 real=1` | Records 45 seconds from the seat. `node tools/lap.mjs name other` says how loud they are at each speed, and how much of it is deep or high. `lap:mine:16:name:in:-0.05` begins shortly before the hill of `bored:` |

A test without a window (`./t.sh`) does not know where a seat is: its eyes stay in one corner of the map. So whatever depends on that, such as tunnels, needs `./see.sh`.

## Looking at it

`./see.sh name "demo+own:4+shut+rideon:looper+at:0.4+time:0.3" free=1 real=3` takes a picture from a seat. Steps are joined with `+`, pictures parted with `/`. For moments use `frames=1`.

| Step | What it does |
|---|---|
| `rideon:key`, `rideon:key:slow` | Sits down. `slow` watches the start instead of waiting for it |
| `at:0.4` | The train is at this part of its way. `time:` belongs behind it for tracks, before it for other rides |
| `have:key`, `have:key:mole`, `bored:mesa:7` | Builds a ride of this kind, a track that dives into the ground, a hill over it |
| `to:key:0.6` | From above: looks at this part of a track |
| `look:60:10`, `stand:0:4:60:9:0.9` | Turns the head, or stands somewhere on foot |
| `splash`, `slow:0.2` | Half a second before a boat hits the water, and slower |
| `stop`, `fault`, `garden`, `duck:20` | Time stands still, a breakdown, beds and hedges, a look at a duck from this side |
| `way:hide:leaves`, `way:shade:0`, `way:atlas:35` | Leaves something out, for finding out what costs time or looks wrong |
| `frames:10`, `weigh` | Prints the speed, or how many shapes there are of what |

- `./t.sh seat 200 -- rides`, `-- changes` and `-- alone` sit on everything, get off again, and compare the park with how it was before.
- `./chk.sh paints` opens a small window and has the graphics chip compile every shader. `./chk.sh` alone cannot see a mistake in one.
- With `prof=1` the log names every picture above 150 ms and what took so long.
- `./g.sh --rendering-driver opengl3_angle --path project` runs the game on the browser's own graphics layer. Good for mistakes that show only there.
