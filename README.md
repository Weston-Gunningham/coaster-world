# Coaster World

**Play it: https://coaster-world.onrender.com** in any browser, on a phone or a computer. After a quiet spell the free server is asleep, and the first visit waits about a minute.

An original theme park game with the look and feel of the classic management games of around 2000. Every ride, name, picture, sound and tune is made for this game. Nothing is copied from another one.

- One map has 1024 plots of land, flat and dry. You own four at the start and can buy the plots next to your land at any time.
- Want a lake or a mountain? Build it. Twelve ready-made shapes, or draw your own. A crew digs it, a pond costs about as much as a small coaster, and tracks may dive through both.
- Building takes real time, also while you are away. You have crews, and golden hammers that finish a job at once.
- Design your own tracks piece by piece: seven kinds of coaster, four water rides, a railway and go-karts. A train tests the track before you pay.
- **Ride it** puts you in the seat of any ride: sun and clouds, grass, leaves, people with faces, tunnels, the view under water, and the inside of the haunted house.
- A new ride gets a folded queue line and its paths by itself, and a ready-made track is offered where those are short. Take hold of a line anywhere to lay it another way. It never joins another line.
- 20 more rides, 16 stalls, six kinds of path, 56 pieces of scenery in ten sets, four kinds of staff, adverts, loans, an Idea Lab with 44 inventions.
- Guests have wishes, money, moods and thoughts. Tap one to read them.
- Six kinds of place. Start with one field, open a second park, and with three good parks you are a franchise.
- Share a park with a link. Whoever opens it carries on where you left off. Open it at the same time and you build together: you see each other's hands, and every coaster while it is being drawn. Wave, point, talk, watch each other, and sit side by side on a ride.
- A playground without money or waiting.

## Play it on this computer

```powershell
npm start
```

Open http://localhost:8792 on this computer. `localhost` never works from a phone. A phone on the same Wi-Fi needs this computer's network address instead, in the form `http://<address>:8792`, while the server is running. Find it with `ipconfig`, under IPv4. Windows may ask once whether to let Node through the firewall.

Without a browser: `build/windows/CoasterWorld.exe`. It is one file and needs no installing. It shares parks through the site, whose address is in `project/server.txt`. [ONLINE](ONLINE.md) says how sharing works and where the site runs.

## Controls

| | Phone | Mouse and keyboard |
|---|---|---|
| Move about | Slide one finger | Drag, or WASD or the arrows |
| Closer, farther | Pinch | Wheel, or + and - |
| Turn the view | Twist two fingers, or the ↻ button | Q and E, or the ↻ button |
| Look at a ride, a stall or a guest | Tap | Click. Point at it to see its name |
| Move about while a tool is out | Two fingers | Drag with the right or middle button |
| Look round on a ride | Slide one finger | Drag |
| Turn a ride before placing it | The ↻ button in the bar | R |
| Build it | The Build button | Click, or Enter |
| Put the tool away | The ✕ button | Esc or right click |
| Tools | The buttons at the bottom | 1 to 9 and 0 |
| Stop the clock | The pause button | Space |
| Say something to the others in a shared park | The speech bubble at the top | T |
| Hide the menus, full screen | | H, F11 |
| Designing a track | The piece buttons | Arrows for bends and slopes, Space for the same again, Backspace to undo |

## From a field to a franchise

| Rank | You need |
|---|---|
| Local Favorite | 60 guests and 1.2 stars |
| Theme Park, may open a second park | 150 guests and 2.2 stars |
| Big Day Out | 240 guests and 2.9 stars |
| Two-Park Company | Two parks of 2.2 stars, 350 guests together |
| Franchise | Three parks of 2.8 stars, 650 guests together |
| National Franchise | Four parks of 3.2 stars, 1100 guests together |
| World Franchise | Six parks of 3.6 stars, 1800 guests together |

## Change it

Needs Godot 4.7.2 with its web and Windows export templates, and Node 20 or newer. `g.sh` runs the installed Godot. Set `GODOT` if yours is somewhere else. The `.sh` files run in Git Bash. Prices, times and numbers are all in `project/src/sim/catalog.gd` and `company.gd`.

```powershell
npm run build
```

```powershell
npm run build:windows
```

## Check it

| Command | What it does | Takes |
|---|---|---|
| `npm test` | The server, the page around the game with several tabs open, the engine's own writing of files while tabs fall asleep, real copies of the game that build one park together and see what the other one is doing, and one that waits for a server to wake up | 2 minutes, up to 9 on a busy laptop |
| `./chk.sh` | Compiles every script, and ends with `BAD` when one is wrong | 10 seconds |
| `./chk.sh paints` | Has the graphics chip compile every shader. Opens a small window | 10 seconds |
| `node tools/taps.mjs 60 3` | Three testers tap everything at random, park after park, and list every mistake the game reports. With `together` behind it they play in one shared park | 80 seconds |
| `./t.sh park` | Builds a park from nothing: paths, rides, crews, guests, breakdowns, saving | 20 seconds |
| `./t.sh track` | Every piece of track joins smoothly, trains behave | 20 seconds |
| `./t.sh rides` | Every moving part and every guest in a ride is in its place, also in the plan of a ride that is about to be built, the legs of tracks reach the ground, and a slow phone sees the same as a fast one | 10 seconds |
| `./t.sh fingers` | A tap counts and a push does not, with a finger and with a mouse. Also while the view glides, when a page closes in the middle of it, at a question, and after a touch that got lost or was broken off | 10 seconds |
| `./t.sh keep 100 -- saves` | Nothing gets lost: every change is saved in time, the last moment of a page counts, a damaged list is repaired. `-- tracks` for unfinished tracks, `-- hills` for a park made flat | 1 minute each |
| `./t.sh lines 110` | Queue lines: for every kind of ride in many places, and after changes by hand. No line joins another. `-- corners` for rides along the edge of the land | 1 minute |
| `./t.sh again 110` | Does everything one can do, at random. After each step a copy goes through a save and is compared: a park that is opened again is the park that was left | 1 to 2 minutes |
| `./t.sh sweep 110` | Sweepers spread out over the park, and how clean they keep it | 1 minute |
| `./t.sh dig 170` | Lakes and hills: price, time, what stays standing, putting it back, where ready-made ones are offered, and other players see the same | 2 minutes |
| `./t.sh seat 200 -- rides` | Sits on every ride and gets off again: the park is as it was. `-- changes` and `-- alone` for things that happen meanwhile | 1 to 3 minutes |
| `./t.sh sound 150` | Who is heard when too much sounds at once, and four rides from the seat: wheels and wind grow with speed, the chain sounds only on the chain, a tunnel echoes, and all is quiet after getting off. `-- looper` tries one of them | 1 to 2 minutes |
| `./t.sh designs 110` | Runs and rates every ready-made track, and writes them for the game. A track with a warning counts as bad | 1 minute |
| `./t.sh ways 110` | Guests can walk to every ready-made track | 1 minute |
| `./t.sh room 110` | Where the game puts a ready-made track by itself: near, with a whole queue line and short ways for guests, and not in among other rides. In a new park and in the sample park | 1 minute |
| `./t.sh sides 110` | A ride or a track in the hand: its doors look to the nearer path, what one sees is what gets built, and a side that somebody picked stays | 1 minute |
| `./t.sh finish 90` | How well "Finish it for me" does in a crowded park | 1 minute |
| `./t.sh flat 110 -- on=meadow,coast n=2` | Old, hilly parks made flat: nothing is lost, nothing runs into anything, and new places are flat and dry | 1 minute |
| `./t.sh economy 100 -- hours=0.75 seed=1 fold=1` | A pretend owner plays, and tells how long everything took | 1 minute |
| `./t.sh demo` | The busy sample park, and how much time a frame takes | 20 seconds |

See [START-HERE](START-HERE.md) to continue work. The game is made with the Godot Engine, see [licenses](web/licenses.txt).
