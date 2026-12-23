# Status on 2026-12-23

The game is finished enough to play from the first field to a world franchise, in a browser and as a Windows program. Sharing by link works on this computer. **It is not on the internet yet**: that waits for the owner, see [ONLINE](ONLINE.md). Nothing has been committed or published.

## Checked

Everything here was run on the code and the builds of this day, unless a row says otherwise.

| What | Result |
|---|---|
| Server, and real copies of the game building one park together (`npm test`) | 26 of 26 |
| Server with a real Postgres database, earlier the same day | 12 of 12 |
| Rules of a park: paths, rides, crews, guests, breakdowns, saving | All good |
| Every piece of track joins smoothly, trains behave | No failures |
| 20 ready-made tracks | All run, none carries a warning, guests can walk to all of them |
| Room for ready-made tracks, from 12 places in the busy sample park | Found for 240 of 240 |
| "Finish it for me" in the busy sample park | 44 of 48. All of those run, none is too rough for people, guests can get in at 42 |
| Pretend owner, earlier the same day | Local Favorite after 5 minutes, Theme Park after 18 to 38 minutes, second park after 2:50 hours, third after 4:11, Franchise after 5:06 |
| First field on 104 maps, earlier the same day | Flat and dry on all |
| Sample park with 305 guests | 0.2 ms of rules a frame |
| A fresh copy with only the files that git would hold | Installs, compresses and serves the game, as a host would |
| Browser, this build | New park with a name, own coaster into a dead end, finish, undo, finish, build with its timer, make a link, open it as a second player with the same money, guests and timer, phone size. No errors in the console |
| Browser, earlier builds of the same day | Both players build at once, the keeper leaves and the other takes over, earnings while away, joining again by itself, save to a file and open it |
| Frames a second in the browser on this laptop, earlier the same day | 59 to 60, and 40 to 48 while the laptop had slowed itself down |
| Windows version, this build | Starts, a new park starts, 338 MB of memory |
| Menus at computer, tall phone and sideways phone sizes | Looked at in pictures, also with the longest names |

## Not checked

- A real phone or tablet: touch, heat, frame rate, sound, the share sheet, Add to Home Screen.
- Two people on two different networks, or more than two at once.
- The music and sounds, by ear.
- Any of the hosts in [ONLINE](ONLINE.md).
- Safari and Firefox.
