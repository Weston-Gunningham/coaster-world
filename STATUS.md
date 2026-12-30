# Status on 2026-12-29

The game is live at https://coaster-world.onrender.com. It plays from the first field to a world franchise, in a browser and as a Windows program, and parks are shared by link through the site. What is committed to `main` is online, what is not committed is not.

Shared parks are kept in a free database on Render. **It ends on 2027-01-22.** After that day sharing still works, but the site forgets parks whenever it sleeps, until it has another database. [ONLINE](ONLINE.md) has the ways on.

## Newest work

Published on 2026-12-29. Players in one park see each other at work:

- **One sees what the others are doing while they do it.** Each has a colour. Their hand moves over the park with their name and what they are up to, like "drawing Comet Launch, 48 pieces".
- **Plans of the others are visible.** What somebody holds stands in the park, see-through and in their colour: a ride, a stall, scenery, a path, a queue line, a lake or hill, a plot of land, and a coaster piece by piece as it is drawn, with its station. It turns red where it does not fit.
- **The page Together.** A tap on a name opens it: what everybody is doing, **Go there**, **Watch** (the view goes along until one moves it), **Ride along**, and what the others have done lately.
- **Talking.** A wave, a heart, "Look!", a pin on a place, six ready-made phrases, or words of one's own. They show as bubbles over the hand. An arrow at the edge of the screen shows where somebody is who is out of sight.
- **Riding together.** Whoever sits in a ride can call the others. On the same ride they sit beside each other, each in a shirt of their colour, and can wave from the seat.
- Nothing of this goes into the park or its saves. A page from before this update still plays along, but shows nothing to the others and says so there.

## The update before

Published on 2026-12-25:

- **No dark screen any more when you sit down in a ride or get off.** The last picture of the park stays until the view from the seat is complete, then one melts into the other.
- **A ride sounds as fast as it goes.** The wheels growl and roar, the gaps between the rails knock, wind comes in with speed, tunnels echo, and brakes hiss. On a lift the chain clanks tooth by tooth, and one hears it take hold and let go. Wood, steel, karts and boats each sound different.
- **The train you sit in comes first.** It has sounds of its own that nothing else can take away. Then come trains with people in them, then empty ones. The faster you go, the further everything else steps back.
- **Sitting down and the sound of a lap can be measured.** See [RIDE-VIEW](RIDE-VIEW.md#measuring-it).

## Two updates before

Wishes of the owner after playing:

- **Ride it looks like a real park.** Sun and clouds, grass and leaves that move, people with faces, tunnels, a view under water, the inside of the haunted house, mountains and a volcano on the horizon. The train waits for you and then leaves within seconds. The game finds out by itself how much the device can do. [RIDE-VIEW](RIDE-VIEW.md) has the details.
- **Rides come with a queue line and paths.** The line is folded up beside the door, has room for what the ride takes along in 45 seconds, and ends at the nearest path. This also works in corners, where the only way in leads past the way out.
- **Coasters are offered where guests have it short.** The game looks for the place with the shortest ways in and out and room for the whole line, and keeps out from among other rides. The doors look to the nearer path by themselves, until **Side** is pressed. What the plan shows is exactly what gets built.
- **Queue lines are easy to change.** Take hold of one anywhere and draw, or press Longer, Shorter or Fold it. A line belongs to one ride and never joins another. The Park page gives all rides without a line one at once.
- **Sweepers share the park.** Each one has an area with about the same work, helps next door when there is nothing to do, and otherwise waits in the middle of it.
- **All land is flat and dry.** A park from before keeps its hills until its owner says yes to flat land, and a copy from before stays under **Your parks**.
- **Lakes and hills are something to build.** Twelve shapes or your own drawing, with a price, a crew and a time. A lake costs about as much as a coaster. Ready-made ones are offered where they fit in whole, beside the paths, and not behind something tall. Tracks go through hills and dive through lakes.

Mistakes, found by playing and while looking into them:

- **A ride finished with golden hammers stands up.** It was built, open and earning, but it looked pressed flat on the ground, like a plan, until the park was opened again. All 49 things one can build had this.
- **Closing the page no longer costs anything.** What was built in the last half minute was gone after closing or reloading the page.
- **Two tabs no longer wipe out each other's parks.** Now the tab opened last plays, and the other one says so and offers **Play here**. This also holds for a tab that fell asleep in the middle of saving. A page that was opened before this version does not know the rule. When it saves over newer parks, the game brings them back and keeps what that page had as well.
- **A track that is not finished is kept**, also after a reload.
- **Parks are harder to lose.** Which copy is newer no longer depends on the clock of the device. A damaged list of parks is made again from the parks. Two people who both built while apart no longer lose what one of them did: what does not fit is kept as a copy.
- **A park that is opened again is exactly the park that was left.** Before, a tunnel below a ride was filled in, with its people inside the earth. The games of two people playing together would have noticed the difference and fetched the park again and again.
- **A tunnel below the gate no longer shuts the park.** Nobody came in any more after one was dug there, and nothing in the game could repair it.
- **Plants no longer float over trenches.** They go when the ground below them is dug away. A trench closes again when its path is gone.
- **A tap no longer misses while the view glides.** After picking a ride the view moves to its place by itself, and went on moving under the finger. Now it stops there.
- **Picking a ride no longer makes the game stand still in a crammed park.** The search for a place took up to several seconds there. Now it knows early where nobody could get in.

## Checked

### The newest work

On this laptop, which was short of memory, so everything took many times longer than usual.

| What | Result |
|---|---|
| Server, page and real copies of the game (`npm test`) | 92 tests: 91 passed, none failed, 1 skipped because it needs a real Postgres database |
| Two real copies that look at each other (`tests/others.test.mjs`) | All 10: hands, a coaster piece by piece, everything else one can hold, waves, pins and words, a ride together, watching, what was done lately, leaving and coming back. Rubbish sent by a changed game does no harm |
| Two testers that tap everything at random in one shared park for a minute | No mistakes: 1,346 taps, and both have the same park at the end |
| Finished browser build, two connected phones of 375 x 812 with touches from a script | No mistakes. Each sees the other's hand, plan and words, **Watch** follows, and both are still there after 100 seconds |
| A friend in the next seat, finished browser build at phone size | There, in their colour. This was a pretend friend; a ride together over the line was tried with real copies only |
| Finished Windows program with a pretend friend | Starts and draws without a mistake |
| Sitting on every ride and getting off again (`./t.sh seat`, all three parts) | All good, 63 things tried. The haunted house took 8 to 15 seconds to come back after a change, in this version and in the one before, so the test now waits up to 60 |
| Moving parts, taps, sound, words, shaders (`rides`, `fingers`, `sound`, `words`, `./chk.sh paints`) | All good |

### The update before

On this laptop, while other programs kept it busy. So times are longer than usual, and only big differences count.

| What | Before | Now |
|---|---|---|
| Sitting down for the first time, in the browser build | 43 dark pictures over 11.5 seconds, two hard jumps | None dark, no hard jump, also at phone size. The wait itself is not known to be shorter: 5 to 20 seconds, by how busy the laptop was |
| The ride standing still once one sits, browser build | In 5 of 9 runs, for 0.7 to 6.4 seconds. The version before does it too, 4.5 seconds in the one run looked at | In none of 5 runs. Longest picture 0.3 seconds. The paints for riders, steam and painted cars were learned only when the first guests got in |
| Sitting down and getting off twice, every picture looked at (`board:looper:look`) | 51 and 20 dark pictures, biggest jump 0.41 of the whole range | None dark, biggest jump 0.06 |
| From the click to the seat, old and new in turns | 5.2 and 3.3 seconds, later 1.4 and 3.5 | 4.2 and 3.3 seconds, later 1.3 and 1.4 |
| Loudness from the seat, on the lift and at 55 to 80 km/h | -32 and -24 dB, deep part -56 and -44 dB | -25 and -17 dB, deep part -32 and -24 dB |
| Too loud for the loudspeaker | Not measured | Never on four coasters and in the browser. Loudest moment 0.84 of what fits |
| A tunnel | No sound of its own | It echoes inside and stops right behind it |

| What else | Result |
|---|---|
| Who is heard, and four rides from the seat (`./t.sh sound`) | All good. Eight empty trains fill the six voices, three with people in them always get one, and no voice changes hands for nothing |
| Sitting on every ride and getting off again (`./t.sh seat`, all three parts) | All good, 63 things tried |
| Server, page and real copies of the game (`npm test`) | 80 tests: 79 passed, none failed, 1 skipped because it needs a real Postgres database |
| Two testers that tap everything at random for a minute | No mistakes: 4,726 taps, 126 saves compared with the park |
| Every shader on the graphics chip (`./chk.sh paints`) | All 30 |
| Finished browser build, 1280 x 720 and phone size, and finished Windows program: sitting down in a coaster | None dark, no mistakes |

### Two updates before

Everything in the first table was run on the code and the builds of that version.

| What | Result |
|---|---|
| Server, the page with several tabs in a pretend browser, the engine's writing of files while tabs fall asleep, and real copies of the game building one park together (`npm test`) | 80 tests: 79 passed, none failed, 1 skipped because it needs a real Postgres database |
| Rules of a park: paths, rides, crews, guests, breakdowns, goals, saving | All good |
| Nothing gets lost (`./t.sh keep`): every change on the disk within seconds, the last moment of a page, a clock set back, a list cut in half, unfinished tracks, a park with hills made flat | All good |
| A park that is opened again is the park that was left (`./t.sh again`): everything one can do, at random, compared after each step | All good, 3,852 steps |
| Queue lines (`./t.sh lines`): every kind of ride, small full parks, changes by hand | All good. Random changes: 1,630 in the last round and 12,777 in the longest one were tried, and no line ever joined another |
| Rides in corners and along the edge of the land | All good. Of 126 rides 103 got a line, 7.8 pieces long on average, 4 a plain path, and 19 stood where nothing fits. None was left without a way where there was one |
| Sweepers in the sample park, 2, 8 and 20 of them | 12, 4 and 2 dirty spots at a time. The version before: 24, 29 and 28 |
| Lakes and hills (`./t.sh dig`) | All good: price, time, putting it back, what stays standing, and other players see the same. The twelve ready-made shapes are offered whole in 48 of 48 tries in a new park and in 140 of 144 in the busy one |
| Parks with hills made flat, 12 of them full of tangled rides (`./t.sh flat`) | All good |
| Sitting on every ride and getting off again (`./t.sh seat`) | All good: the park is as it was, also when somebody builds, sells or closes the ride meanwhile |
| Every moving part and every guest in its place, everything looks the same after finishing early, upgrading or painting as after loading, and the legs of tracks follow the ground (`./t.sh rides`) | All good: 435 places of moving parts, 906 seats, 245 changes compared with a ride that was just loaded |
| Taps, pushes, questions and lost fingers, on three sizes of screen (`./t.sh fingers`) | All good, 354 things tried |
| Testers that tap everything at random, also in the finished browser and Windows builds | No mistakes: 4,363 taps in the Windows program, 1,866 in the browser, and 5 minutes in test copies, which also compare every save with the park |
| Where ready-made tracks are offered, as on a phone (`./t.sh room`) | New park: half have at most 1 piece of path more than needed, nine of ten at most 5, and 54 of 60 find a place (two large coasters need more land first). Busy park: 7 and 18, and all 240 find one |
| The same ways before this version | New park: half had up to 21 pieces of path more than needed, nine of ten up to 34. Busy park: 17 and 41 |
| A ride or a track in the hand (`./t.sh sides`) | All good. 24 tracks built as shown, and in a new park at most 8 pieces of path more than needed |
| "Finish it for me" in the busy sample park | A way home for 46 of 48 unfinished tracks, and none too rough for people. Guests can get into 43 of these 46. For the other 3 the doors have to be moved with **Side** |
| Pretend owner, three parks | A theme park after 20, 22 and 41 minutes |
| Sample park with 300 guests | The rules of the park take 0.1 thousandths of a second for each picture |
| The version before saves a park in a browser, then the site gets this version | The files are the same, byte for byte, and **Continue** shows everything standing. **Make it flat** leaves the hilly park beside the flat one |
| A page of the version before stays open beside this one and saves over it, also after it slept. One game, and two | Every game comes back as it was left, and what the old page had is kept beside it. While both are open, this version stops writing and says why |
| A park is shared on the server of the version before, and that server gets this version | The link opens the park as it was, for its owner and for a guest. The page that is still open goes on alone. What is built there is in the shared park after **Continue** |
| The live site with this version, as a new player at phone size, on 2026-12-24 | No mistakes in the browser or in the log on Render: a coaster with its queue line, finished early, a seat on it, a lake under construction. Two phones build in one shared park and each sees what the other does. **Continue** at the plain address leads back into it |
| **Ride it** in a browser on this laptop, 1280 x 720 | 21 thousandths of a second for each picture on the graphics chip with the simplest look, 28 with the next one |
| Browser at phone size with touches from a script | No mistakes: a coaster finished early, a lake, unfinished tracks, turning the phone, two phones in one park, two tabs of which one sleeps, a dropped connection to the browser's store, a game that stops. New parks run at 60 pictures a second. The first screen comes after 6 to 14 seconds on this laptop |

Run on earlier versions of the last two days, and not touched since:

| What | Result |
|---|---|
| Server with a real Postgres database, also on its last day | 21 of 21 |
| Live site restarted with an empty disk | A park shared before opened for a player who never had it: ride, plants, staff and money as they were |
| Live site, three real copies of the game | One shares a park, one joins, both build at the same moment, both leave, and a third finds everything as it was left |
| Live site asleep, after 17 quiet minutes | The link of a shared park woke it up, and a player who never had the park was in it after 13 seconds |
| Live site, a park the server had forgotten | Back under the same link as soon as a browser that had played it opened it |
| Sound in the browser, its loudness measured | Silent before the first touch, then music and effects |

## Not checked

- A real phone or tablet: touch, heat, frame rate, sound, the share sheet, Add to Home Screen. **Ride it** asks the most of a phone.
- Two people on two different networks, or more than three at once. Seeing each other was tried with two at a time, on one computer.
- The music and sounds, by ear.
- Safari and Firefox.
