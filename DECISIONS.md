# Decisions

| Choice | Why |
|---|---|
| An original game, not a copy of RollerCoaster Tycoon | The owner asked for that feeling, but its art, names and music belong to others. Everything here is made new |
| Real 3D shapes drawn as small pixel pictures, 2:1 from above | The classic look, and coasters can go anywhere and be ridden. Every shape comes from code, so there is nothing to buy or license |
| 1024 plots on one map from the first minute | The owner did not want land limits. Any plot beside your own land is for sale. Each one costs a little more than the last |
| All land is flat and dry | The owner does not like dealing with slopes and rivers |
| A park from before keeps its hills until its owner says yes to flat land | Nobody's park changes without being asked. A copy from before is kept under **Your parks**. Rides, paths, scenery and people all stay |
| Lakes and hills are building jobs, with a price, a crew and a time. Ready-made lakes cost $4,300 to $8,000 and the grand one $19,300, ready-made tracks $2,550 to $24,350 | The owner's wish: one's own lake, at about the cost of a roller coaster |
| Building takes real time, with crews and golden hammers | The owner asked for waits as in Clash of Clans. A first ride takes 12 seconds, the biggest up to two hours. Hammers come from goals and ranks. Nothing is ever sold for real money |
| A closed game still earns a little, for up to 8 hours | Coming back feels good, but playing earns far more |
| Coasters are priced and timed by the piece | A small one is affordable in the first minutes, and a longer one is a real decision |
| The goals for a lake and a hill stand beside the three others | Goals come three at a time, and not everybody wants these. Among the three they held up the rest |
| Every ride gets a queue line, folded up beside its door | Without one, guests stood on the paths. It has room for what the ride takes along in 45 seconds, at least one full load. Longer lines were measured too: guests then stand more and ride less |
| Where the only way in leads past the way out, the line ends at the path from there. Where nobody can wait, plain paths lead to both doors | A ride in a corner still gets its guests |
| A ready-made track is offered where guests have the shortest ways, and not in among other rides | Simply the nearest free place often had its doors on the far side, and the way out ran around the whole track |
| A ready-made lake or hill is offered where it comes out whole, beside the paths, and not behind something tall | The nearest place often cut a piece out of it, or hid it behind a coaster |
| The doors of a track look to the nearer path, until somebody presses **Side** | Nobody should have to think about it, and whoever does knows better |
| A queue line belongs to one ride and is changed as one thing | Lines laid piece by piece joined whatever lay beside them |
| Every sweeper has a piece of the park | Before, all of them ran for the same rubbish. Twenty left 28 dirty spots in the sample park, now 2 or 3. The pieces are shared out by how much falls there, not by size |
| **Ride it** has a picture of its own | The owner wants to feel like being in a real park, and the toy picture cannot give that from a seat. From above the look stays |
| The last picture of the park stays until the seat is ready | The owner's wish. A dark screen for some seconds felt like a fault. The copy is made by the graphics chip, because reading a picture back costs a phone far more |
| Our own train has sound players of its own | The owner's wish: the ride one sits on comes first. Before, the six voices went to whatever was loudest, and our train could lose its own |
| The sounds of a ride are layers that only change in volume and pitch | A browser plays them by itself and lets nothing else change on the way. An effect on a sound bus would be heard in the Windows version only |
| **Ride it** finds out by itself how much a device can do | The same ride looks good on a computer and still runs on a phone. Settings has it by hand |
| The train waits for you, leaves soon after, and also goes on a closed or empty ride | You pressed **Ride it** to ride |
| "Finish it for me" in the designer | Closing the loop is the hardest part for newcomers. It keeps the footpath to the station free, thinks about the train's speed, leans the bends and brakes before tight ones. When the last pieces lead nowhere it may take back up to five. Undo returns them |
| Several parks, each on its own map, before "franchise" | The owner asked for park by park, then a franchise. A park you are not in keeps earning |
| A shared park has one keeper who runs the clock | Two copies of a busy park drift apart within minutes. One is the truth, the others are told |
| In a shared park everybody sees what the others are doing, also what they only hold in their hand | The owner's wish. Before, a coaster of somebody else appeared out of nothing when it was paid for |
| Everybody has a color, and the second player's is orange | Pink and red looked like a plan that does not fit |
| The view follows somebody only after **Watch**, and stops as soon as one moves it | Nobody likes to have their view taken away |
| Waves and ready words beside free writing | Typing on a phone takes both hands and hides the park |
| Words are kept in the server's memory only, 30 of them, until everybody has left | Nobody needs an archive, and what is not stored cannot get lost or be read later |
| Two people on one ride sit side by side, but each game drives its own train | To keep the trains of two devices in step would mean waiting for the slower line all the time |
| The code in a link is the only key to a park | No accounts, so sending a link is enough. Anyone who has it can change the park. There is a second link for looking only |
| Every player also keeps a copy | The park survives if the server loses it |
| Which copy is newer is found by counting commands, not by the clock | Clocks are wrong on many devices, and a wrong one could cost a park |
| Files or Postgres for storage | Files for this computer and for a host with a disk, Postgres for a free host without one |
| A free server that sleeps, with a free database beside it | It costs nothing and needs no other account. The price is up to a minute of waiting after a quiet spell, so the game keeps ringing for 100 seconds, and a database that ends after 30 days, so the server can go on without it |
| A game that breaks down says so, and leaves one line without names in the site's log | Nobody sees the screen of a player far away. The first mistake of this kind froze new parks, and was found only by chance |
| Browser first, Windows second | A link works on any phone. No app store needed |
| A playground beside the real game | For building without money and waiting |
| Phones: full picture, few buttons, fingers on the park itself | The owner's wish for phone games |
| Finished web build kept in git | The host has no Godot |
| The engine's own page code is changed after every export | On a phone the calls to the browser cost most, and most of the engine's calls change nothing. A new engine version that reads differently stops the build, so nothing breaks unseen |
| At most one picture in about 10 ms | Screens with 120 pictures a second would only make a phone hot. 60 look smooth here |
| One tab at a time | Each tab of a browser writes away all files of the game, so two would wipe out each other's parks. The one opened last plays, and the other says so and offers **Play here** |
| A page from before the update may still be open | It cannot be told to stop. If it has saved over a newer park, the next start keeps both versions: the one that was played longer stays where it was, the other one is under **Your parks** with "(other tab)" behind its name. Parks that the old page has deleted, because it did not know them, come back |
| A track that is not finished is kept, one of each kind | Drawing takes long, and on a phone the cross is beside Undo. More than one of a kind would need a page to manage them |
| The plan of a ride shows the ride at work, see-through and without people | You see what you buy, how much room it takes and which way it turns. Nobody sits in it, because it is not there yet |
