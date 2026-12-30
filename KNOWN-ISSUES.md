# Known gaps

| Gap | Detail |
|---|---|
| The database for shared parks ends on 2027-01-22 | A free database on Render lives for 30 days. After that the site forgets shared parks when it sleeps, and a park comes back when somebody who has played it opens it. The ways on are in [ONLINE](ONLINE.md) |
| The first visit after a quiet spell waits longer | The free server is waking up. It took 12 seconds when tried, and Render says up to a minute |
| Never tried on a real phone | Checked at phone sizes on a computer. Touch feel, heat and frame rate are unknown, above all for **Ride it**, which asks much more of the graphics chip than the park does |
| Sound never heard by a person | It plays, and its loudness was measured. Whether it sounds good is unknown |
| Online tested from one computer only | Three copies at once through the live site, and a browser together with the Windows version. Two people on different networks are untested |
| Two people on one ride do not see the same moment | Each game drives its own trains. They sit beside each other all the same |
| No filter for what people write to each other | Only those with the full link can write and read. The server takes out control characters and brackets, nothing else |
| Sending a link with a phone's share sheet | Not tried on a phone |
| A browser may clear away parks that were never shared | The game asks the browser to keep them, and the browser decides. Safari removes what a site has kept after seven days of browsing without a visit, but not for a game on the Home Screen. A shared park is also kept by the site, and a park can be saved to a file |
| The same park open in two copies of the Windows version | The copy that saves last wins. In a browser this cannot happen |
| A page in a hidden tab stops | Browsers do that. Building time and earnings carry on, guests stand still. If somebody else is in the park, theirs carries on |
| The first **Ride it** takes some seconds until one sits | The graphics chip learns the paints for it: 5 to 20 seconds in a browser on this laptop, by how busy it is, and once more than 30 in the Windows version on its very first start. The park stays on the screen meanwhile, but it stands still for part of the wait. Later rides start within a second or two |
| Supports of a track go through trees | From a seat one can see it. Rides, paths, stalls and other tracks they avoid |
| A ride boxed in on all sides gets no queue line | The game says so. Moving something nearby and **Make queue lines** on the Park page help |
| "Finish it for me" sometimes finds no way | 2 of 48 tries in a crowded park found none, because the track was boxed in. The game then says so |
| Now and then guests cannot get to a finished track | 3 of 46. The card warns about it before you pay, and the station's doors can be moved with **Side** |
| Anyone with the full link can wreck a park | By design. A file saved before sharing brings the park back |
| First load is about 12 MB | The Godot engine is most of it. Browsers keep it afterwards. After the download a start takes 4 to 13 seconds on this laptop, depending on what else it is doing |
| Going back and forth between parks fills memory | About 3 MB each time, until the page is loaded again |
| The Windows version is not signed | Windows may warn the first time |
