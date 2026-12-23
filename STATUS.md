# Status on 2026-12-23

The game is live at https://coaster-world.onrender.com. It plays from the first field to a world franchise, in a browser and as a Windows program, and parks are shared by link through the site.

Shared parks are kept in a free database on Render. **It ends on 2027-01-22.** After that day sharing still works, but the site forgets parks whenever it sleeps, until it has another database. [ONLINE](ONLINE.md) has the ways on.

**New parks froze in the browser this morning. That is fixed.** The sound of a laugh was picked from a crowd that was still empty, and a finished build stops dead there. Afterwards testers tapped through the whole game at random. They found five smaller mistakes, all fixed too. If a game ever stops again, the page says so and leads back to the park, and the site's log keeps one line about it.

## Checked

Everything here was run on the code and the builds of this day, unless a row says otherwise.

| What | Result |
|---|---|
| Server, and real copies of the game building one park together (`npm test`) | 36 of 36, in under a minute |
| Server with a real Postgres database, also on its last day | 21 of 21 |
| Testers that tap everything at random (`node tools/taps.mjs`) | About 80,000 taps in more than 100 parks, alone and together in one shared park, also inside the finished browser and Windows builds. The last 10,000, on the code of this build, found nothing |
| Live site restarted with an empty disk | A park shared before opened for a player who never had it: ride, plants, staff and money as they were |
| Live site, three real copies of the game | One shares a park, one joins, both build at the same moment, both leave, and a third finds everything as it was left. What one builds the other sees after about a quarter of a second |
| Live site, a browser and the Windows version | A park shared in the browser opens in the Windows version |
| Live site asleep, after 17 quiet minutes | The link of a shared park woke it up. A player who never had the park was in it after 13 seconds and found everything as it was left |
| Live site, a park the server had forgotten | Back under the same link as soon as a browser that had played it opened it |
| Damaged links: cut short, or with a full stop behind | The game opens and says what is wrong, or opens the park |
| Live site, downloads and link previews | About 11 MB the first time, nothing twice for a file that is still the same. The preview has its picture |
| Rules of a park: paths, rides, crews, guests, breakdowns, saving | All good |
| Every piece of track joins smoothly, trains behave | No failures |
| 20 ready-made tracks | All run, none carries a warning, guests can walk to all of them |
| Room for ready-made tracks, from 12 places in the busy sample park | Found for 240 of 240 |
| "Finish it for me" in the busy sample park | 44 of 48. All of those run, none is too rough for people, guests can get in at 42 |
| Pretend owner, earlier the same day | Local Favorite after 5 minutes, Theme Park after 18 to 38 minutes, second park after 2:50 hours, third after 4:11, Franchise after 5:06 |
| First field on 104 maps, earlier the same day | Flat and dry on all |
| Sample park with 305 guests | 0.2 to 0.3 ms of rules a frame |
| Browser at phone size with touches from a script, this build | New park with a name, look round, place and build a ride, make a link. A second browser opens the link and is in the same park. Sound starts with the first touch |
| First visit in the browser on this laptop, without the download | 9 seconds to the first screen, 29 before. Later visits 7 |
| The game broken down on purpose, and its picture taken away | The page says so. **Carry on** leads back into the park, also into a shared one, and **First screen** to the first screen |
| Browser, earlier builds of the same day | New park, own coaster into a dead end, finish, undo, finish, build with its timer, make a link, open it as a second player with the same money, guests and timer. A park deleted. Both players build at once, the keeper leaves and the other takes over, earnings while away, joining again by itself, save to a file and open it |
| Frames a second in the browser on this laptop, earlier the same day | 59 to 60, and 40 to 48 while the laptop had slowed itself down |
| Windows version | Starts, a new park starts, a shared park opens, about 340 MB of memory |
| Menus at computer, tall phone and sideways phone sizes | Looked at in pictures, also with the longest names |

## Not checked

- A real phone or tablet: touch, heat, frame rate, sound, the share sheet, Add to Home Screen.
- Two people on two different networks, or more than two at once.
- The music and sounds, by ear.
- Safari and Firefox.
