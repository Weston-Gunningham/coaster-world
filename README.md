# Coaster World

**Play it: https://coaster-world.onrender.com** in any browser, on a phone or a computer. After a quiet spell the free server is asleep, and the first visit waits about a minute.

An original theme park game with the look and feel of the classic management games of around 2000. Every ride, name, picture, sound and tune is made for this game. Nothing is copied from another one.

- One map has 1024 plots of land. You own four at the start, one good field, and can buy the plots next to your land at any time.
- Building takes real time, also while you are away. You have crews, and golden hammers that finish a job at once.
- Design your own tracks piece by piece: seven kinds of coaster, four water rides, a railway and go-karts. A train tests the track before you pay. You can ride along.
- 20 more rides, 16 stalls, six kinds of path, 56 pieces of scenery in ten sets, four kinds of staff, adverts, loans, an Idea Lab with 44 inventions.
- Guests have wishes, money, moods and thoughts. Tap one to read them.
- Six kinds of place. Start with one field, open a second park, and with three good parks you are a franchise.
- Share a park with a link. Whoever opens it carries on where you left off. Open it at the same time and you build together.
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
| Turn a ride before placing it | The ↻ button in the bar | R |
| Build it | The Build button | Click, or Enter |
| Put the tool away | The ✕ button | Esc or right click |
| Tools | The buttons at the bottom | 1 to 9 and 0 |
| Stop the clock | The pause button | Space |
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
| `npm test` | The server, then real copies of the game that build one park together, and one that waits for a server to wake up | 1 minute |
| `./chk.sh` | Compiles every script and shader | 10 seconds |
| `node tools/taps.mjs 60 3` | Three testers tap everything at random, park after park, and list every mistake the game reports. With `together` behind it they play in one shared park | 80 seconds |
| `./t.sh park` | Builds a park from nothing: paths, rides, crews, guests, breakdowns, saving | 20 seconds |
| `./t.sh track` | Every piece of track joins smoothly, trains behave | 20 seconds |
| `./t.sh designs 110` | Runs and rates every ready-made track, and writes them for the game. A track with a warning counts as bad | 1 minute |
| `./t.sh ways 110` | Guests can walk to every ready-made track | 1 minute |
| `./t.sh room 100` | A place for every ready-made track, from 12 spots in the sample park | 1 minute |
| `./t.sh finish 90` | How well "Finish it for me" does in a crowded park | 1 minute |
| `./t.sh starts 58 -- from=1 n=40 biome=meadow` | The first field is flat and dry on many maps | 1 minute |
| `./t.sh economy 100 -- hours=0.75 seed=1 fold=1` | A pretend owner plays, and tells how long everything took | 1 minute |
| `./t.sh demo` | The busy sample park, and how much time a frame takes | 20 seconds |

See [START-HERE](START-HERE.md) to continue work. The game is made with the Godot Engine, see [licenses](web/licenses.txt).
