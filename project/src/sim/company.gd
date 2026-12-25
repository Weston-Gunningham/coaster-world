class_name Company
extends RefCounted
## You, the owner. Money, what you have invented, your crews, your parks, and how far you have come from one field to a franchise.

signal news(text: String, kind: String)
signal ranked(rank: int)
signal goal_done(g: Dictionary)

const RANKS := [
	{ name = "Roadside Attraction", say = "One field, one gate, big dreams." },
	{ name = "Local Favorite", say = "People in town have started to talk.", guests = 60, stars = 1.2, cash = 2500, hammers = 3 },
	{ name = "Theme Park", say = "It is on the road signs now. You may open a second park.", guests = 150, stars = 2.2, cash = 8000, hammers = 4 },
	{ name = "Big Day Out", say = "Coaches bring people from far away.", guests = 240, stars = 2.9, cash = 12000, hammers = 5 },
	{ name = "Two-Park Company", say = "Your name is over two gates. A third site is yours to open.", parks = 2, each = 2.2, all = 350, cash = 20000, hammers = 6 },
	{ name = "Franchise", say = "Three parks, one name. You are not a park any more. You are a franchise.", parks = 3, each = 2.8, all = 650, cash = 50000, hammers = 12 },
	{ name = "National Franchise", say = "A park for every kind of weather.", parks = 4, each = 3.2, all = 1100, cash = 90000, hammers = 15 },
	{ name = "World Franchise", say = "Children in other countries draw your coasters.", parks = 6, each = 3.6, all = 1800, cash = 200000, hammers = 25 },
]
# where parks can be. rank: needed before you can buy it
const SITES := { meadow = { cost = 0, rank = 0, say = "Soft meadows and groves of old trees. A fine place to begin." }, maple = { cost = 30000, rank = 2, say = "Red woods and golden grass. Autumn all year." }, coast = { cost = 60000, rank = 2, say = "Warm sand, palms and a sea breeze. Made for water rides." }, mesa = { cost = 110000, rank = 4, say = "Red earth, cactus and big skies. Mine trains feel at home." }, alpine = { cost = 200000, rank = 5, say = "White, bright and quiet, until the coasters come." }, ember = { cost = 360000, rank = 5, say = "Purple ash round an old volcano. Not for the timid." } }
# once you are a franchise, others pay to use your name
const PARTNERS := [["Harbor City", 60000, 5400, 260], ["Lake Pellworm", 90000, 9000, 390], ["Old Quarry Town", 130000, 14400, 560], ["Sunset Strip", 190000, 21600, 810], ["Northgate", 280000, 28800, 1180], ["Isla Bonanza", 400000, 43200, 1650]]

const GOALS := [
	{ id = "path", text = "Lay 8 pieces of path", what = "path", n = 8, cash = 300 },
	{ id = "ride1", text = "Build your first ride", what = "build", n = 1, cash = 500, hammers = 1 },
	{ id = "drink", text = "Open a drinks stall", what = "open", key = "drink", n = 1, cash = 250 },
	{ id = "loo", text = "Open a Comfort Hut", what = "open", key = "loo", n = 1, cash = 250 },
	{ id = "g20", text = "Have 20 guests at once", what = "guests", n = 20, cash = 500, hammers = 1 },
	{ id = "queue", text = "Give a ride a queue line", what = "path", key = "queue", n = 3, cash = 400 },
	{ id = "coaster1", text = "Open a coaster you designed", what = "open", sort = "coaster", n = 1, cash = 1500, hammers = 2 },
	{ id = "sweeper", text = "Hire a sweeper", what = "hire", key = "sweeper", n = 1, cash = 300 },
	{ id = "idea", text = "Invent something in the Idea Lab", what = "idea", n = 1, cash = 500, hammers = 1 },
	{ id = "decor", text = "Place 12 pieces of scenery", what = "decor", n = 12, cash = 500 },
	{ id = "g60", text = "Have 60 guests at once", what = "guests", n = 60, cash = 1200, hammers = 1 },
	{ id = "mechanic", text = "Hire a mechanic", what = "hire", key = "mechanic", n = 1, cash = 400 },
	{ id = "land", text = "Buy another plot of land", what = "land", n = 1, cash = 800, hammers = 1 },
	{ id = "lake", text = "Build a lake of your own", what = "dig", key = "lake", n = 1, cash = 1500, hammers = 2, extra = true },
	{ id = "up1", text = "Upgrade a ride", what = "upgrade", n = 1, cash = 800, hammers = 1 },
	{ id = "stars2", text = "Reach 2 stars", what = "stars", n = 2, cash = 1500, hammers = 2 },
	{ id = "water1", text = "Open a water ride", what = "open", sort = "water", n = 1, cash = 1500, hammers = 2 },
	{ id = "rides8", text = "Run 8 rides in one park", what = "rides", n = 8, cash = 2000, hammers = 2 },
	{ id = "hill", text = "Build a hill", what = "dig", key = "hill", n = 1, cash = 1500, hammers = 1, extra = true },
	{ id = "g130", text = "Have 130 guests at once", what = "guests", n = 130, cash = 2500, hammers = 2 },
	{ id = "buzz6", text = "Open a coaster with 6 fun or more", what = "fun", n = 6, cash = 3000, hammers = 3 },
	{ id = "ad", text = "Run an advert", what = "ad", n = 1, cash = 600 },
	{ id = "stars3", text = "Reach 3 stars", what = "stars", n = 3, cash = 4000, hammers = 3 },
	{ id = "ideas8", text = "Invent 8 things", what = "idea", n = 8, cash = 3000, hammers = 3 },
	{ id = "loops", text = "Open a coaster with 3 upside-downs", what = "inv", n = 3, cash = 5000, hammers = 3 },
	{ id = "g240", text = "Have 240 guests at once", what = "guests", n = 240, cash = 5000, hammers = 3 },
	{ id = "park2", text = "Open a second park", what = "parks", n = 2, cash = 8000, hammers = 5 },
	{ id = "lvl4", text = "Get a ride to level 4", what = "level", n = 4, cash = 6000, hammers = 4 },
	{ id = "buzz8", text = "Open a coaster with 8 fun or more", what = "fun", n = 8, cash = 9000, hammers = 5 },
	{ id = "stars4", text = "Reach 4 stars", what = "stars", n = 4, cash = 12000, hammers = 6 },
	{ id = "g400", text = "Have 400 guests at once", what = "guests", n = 400, cash = 15000, hammers = 6 },
	{ id = "park3", text = "Open a third park", what = "parks", n = 3, cash = 20000, hammers = 8 },
]

var title := "Coaster World"
var cash := 12000.0
var hammers := 5
var loan := 0.0
var crews := 2
var unlocked := {}
var lab := {}                 # line, key, from, done
var rank := 0
var goals_done := {}
var tally := {}
var parks := {}               # id -> Park when open, or its saved form
var here := ""
var free := false             # playground: no costs, no waits, everything invented
var partners := []            # [index, done time]
var prints := []              # your saved coaster designs: name, key, list, flip, cols, numbers
var started := 0.0
var saved := 0.0
var skew := 0.0               # how far this device's clock is from the server's
var code := ""                # share code, once it is online
var visit := false            # just looking round somebody's park
var played := 0.0
var hands := {}                # device -> how much it has done here. Tells which of two copies of a shared park holds everything of the other
# playing together: one copy keeps the money and the clock, the others only show the crowd and are told the numbers
var puppet := false
var trust := false           # doing what somebody else has already been allowed to do

func now() -> float: return Time.get_unix_time_from_system() + skew
func park() -> Park: return parks.get(here) as Park
func begin(name: String, play_free: bool, seed_no := 0) -> void:
	title = name; free = play_free; started = now(); saved = started; cash = 12000.0 if not free else 1000000.0
	open_site("meadow", seed_no if seed_no else randi() % 90000 + 7, name)
func open_site(site: String, seed_no: int, name: String, recipe := Land.FLAT_LAND) -> Park:
	var p := Park.new(); var key := site
	parks[key] = p; p.begin(self, key, site, seed_no, name, recipe); here = key; return p

func known(k: String) -> bool: return free or trust or k in Catalog.START or unlocked.has(k)
func pace() -> float: return 0.0 if free else 1.0
func fame() -> float: return 1.0 + rank * 0.06
func each_ride(f: Callable) -> void:
	for p in parks.values():
		if p is Park:
			for r in p.rides.values() + p.digs.values(): f.call(r.job, r.done_t)
		else:
			for r in p.rides + p.get("digs", []): f.call(str(r.job), float(r.done))
func crews_busy() -> int: var n := [0]; each_ride(func(job: String, done: float) -> void: if job != "" and done > now(): n[0] += 1); return n[0]
func crews_free() -> int: return 99 if free or trust else crews - crews_busy()
func crew_cost() -> float: return [0, 0, 3500, 9000, 24000, 60000][mini(crews, 5)]

func act(m: Dictionary) -> String:
	match str(m.get("do", "")):
		"idea":
			if not lab.is_empty(): return "The lab is busy with something else."
			var q := idea(str(m.line))
			if q.is_empty(): return "That line is finished."
			if _short(q[1]): return "You need %s." % UiText.money(q[1])
			_pay(q[1]); var t := float(m.get("t", now())); lab = { line = str(m.line), key = q[0], from = t, done = t + q[2] }; return ""
		"idea_hurry":
			if lab.is_empty(): return "The lab is resting."
			var n := maxi(1, ceili((float(lab.done) - float(m.get("t", now()))) / 600.0))
			if hammers < n and not trust: return "You need %s." % UiText.plural(n, "golden hammer")
			hammers = maxi(0, hammers - n); lab.done = 0.0; tick(); return ""
		"crew":
			if crews >= 6: return "Six crews is all the canteen can feed."
			if _short(crew_cost()): return "You need %s." % UiText.money(crew_cost())
			_pay(crew_cost()); crews += 1; return ""
		"loan":
			var v := float(m.v)
			if v > 0 and loan + v > limit() and not trust: return "The bank will not lend you more yet."
			if v < 0 and _short(-v): return "You do not have that much."
			v = maxf(v, -loan); loan += v; cash += v; return ""
		"goal":
			var g: Dictionary = {}
			for q in GOALS:
				if q.id == str(m.id): g = q
			if g.is_empty() or goals_done.has(g.id) or (progress(g) < g.n and not trust): return "Not finished yet."
			goals_done[g.id] = 1; cash += g.cash; hammers += int(g.get("hammers", 0)); goal_done.emit(g); return ""
		"site":
			var k := str(m.k)
			if not SITES.has(k) or parks.has(k): return "You already have a park there."
			if rank < SITES[k].rank and not free and not trust: return "Become a %s first." % RANKS[SITES[k].rank].name
			if _short(SITES[k].cost): return "You need %s." % UiText.money(SITES[k].cost)
			_pay(SITES[k].cost); stash(); open_site(k, int(m.get("seed", 77)), UiText.clean(str(m.get("n", Biome.ALL[k].name))), int(m.get("land", Land.HILLY))); did("parks", ""); return "" # an action from before there was flat land still opens a hilly park
		"go":
			if not parks.has(str(m.k)): return "You have no park there."
			visit_park(str(m.k)); return ""
		"flat": # a park from before there was flat land. It is packed like a save and opened again, so everybody ends up with the same
			if park().land.recipe == Land.FLAT_LAND: return "This land is flat already."
			var o := Flatten.of(park())
			if o.is_empty(): return "The crews found no way to do that here."
			var p := Park.new(); parks[here] = p; p.unpack(self, o); return ""
		"partner":
			if rank < 5 and not free and not trust: return "Become a franchise first."
			if partners.size() >= PARTNERS.size(): return "Your name is everywhere already."
			var q: Array = PARTNERS[partners.size()]
			if _short(q[1]): return "You need %s." % UiText.money(q[1])
			_pay(q[1]); partners.append([partners.size(), float(m.get("t", now())) + (0.0 if free else float(q[2]))]); return ""
		"title":
			var n := UiText.clean(str(m.n))
			if n == "": return "Give it a name."
			title = n; return ""
		"print":
			prints.append(m.p)
			if prints.size() > 40: prints.pop_front()
			return ""
		"unprint":
			if int(m.i) >= 0 and int(m.i) < prints.size(): prints.remove_at(int(m.i))
			return ""
	return "Unknown action."
func _pay(v: float) -> void: if not free: cash -= v
func _short(v: float) -> bool: return cash < v and not free and not trust
func limit() -> float: return 10000.0 + rank * 15000.0
func idea(l: String) -> Array: # the next idea in a line, or nothing
	for q in Catalog.IDEAS.get(l, { list = [] }).list: if not known(q[0]): return q
	return []

## Swaps the open park for another. The one you leave keeps running quietly at a manager's pace.
func stash() -> void:
	if not (parks.has(here) and parks[here] is Park): return
	var p: Park = parks[here]; var o := p.pack(); o.crowd_n = p.crowd.count; o.left = now(); parks[here] = o
func visit_park(k: String) -> void:
	if k == here and parks[k] is Park: return
	stash(); var o: Dictionary = parks[k]; var p := Park.new(); parks[k] = p; here = k; p.unpack(self, o)

func did(what: String, key: String, times := 1) -> void:
	tally[what] = int(tally.get(what, 0)) + times; if key != "": tally[what + ":" + key] = int(tally.get(what + ":" + key, 0)) + times
	if what == "open":
		var d := Catalog.find(key)
		if d.has("kind"): tally["sort:" + str(d.kind)] = int(tally.get("sort:" + str(d.kind), 0)) + 1
func progress(g: Dictionary) -> int:
	var p := park()
	match g.what:
		"guests": return maxi(p.best, p.crowd.count) if p else 0
		"stars": return int(tally.get("stars", 0))
		"parks": return parks.size()
		"rides":
			var n := 0
			if p:
				for r in p.rides.values(): n += 1 if r.built and r.sort != "shop" else 0
			return n
		"fun", "inv", "level": return int(tally.get(g.what, 0))
	if g.has("sort"): return int(tally.get("sort:" + g.sort, 0))
	return int(tally.get(g.what + (":" + g.key if g.has("key") else ""), 0))
func goals() -> Array: # the three you are working on
	var o := []
	for g in GOALS:
		if not goals_done.has(g.id) and not g.has("extra"): o.append(g)
		if o.size() == 3: break
	return o
func extras() -> Array: # not everybody wants a lake, so these take no place among the three
	return GOALS.filter(func(g: Dictionary) -> bool: return g.has("extra") and not goals_done.has(g.id))

var _t := 0.0
func tick() -> void: # about once a second
	var t := now(); var p := park()
	if not lab.is_empty() and t >= float(lab.done):
		var k := str(lab.key); unlocked[k] = 1; lab = {}; did("idea", k); news.emit("The Idea Lab has invented %s!" % Catalog.title(k), "idea")
	if p:
		tally.stars = maxi(int(tally.get("stars", 0)), int(p.stars))
		for r: Ride in p.rides.values():
			tally.level = maxi(int(tally.get("level", 0)), r.level)
			if r.built and r.sort == "track" and r.def.kind == "coaster":
				tally.fun = maxi(int(tally.get("fun", 0)), int(r.fun())); tally.inv = maxi(int(tally.get("inv", 0)), int(r.result.get("inv", 0)))
	if puppet: return
	if loan > 0.0: cash -= loan * 0.00004
	for q in partners: if t >= q[1]: cash += PARTNERS[q[0]][3] / 60.0
	if t - _t > 20.0: # parks run by managers
		var dt := clampf(t - _t, 0, 60) if _t > 0.0 else 0.0; _t = t
		for k in parks: if not (parks[k] is Park): cash += maxf(0.0, float(parks[k].get("flow", 0))) * dt / 60.0 * 0.5
	while rank + 1 < RANKS.size() and _earned(RANKS[rank + 1]): rank += 1; cash += RANKS[rank].cash; hammers += RANKS[rank].hammers; ranked.emit(rank)
func _earned(q: Dictionary) -> bool:
	var p := park()
	if q.has("guests"): return p != null and maxi(p.best, p.crowd.count) >= q.guests and p.stars >= q.stars
	var n := 0
	for k in parks: n += 1 if stars_of(k) >= q.each else 0
	return n >= q.parks and guests_all() >= q.all
func stars_of(k: String) -> float: return parks[k].stars if parks[k] is Park else float(parks[k].stars)
func guests_of(k: String) -> int: return parks[k].crowd.count if parks[k] is Park else int(parks[k].get("crowd_n", 0))
func guests_all() -> int:
	var n := 0
	for k in parks: n += guests_of(k)
	return n
func is_franchise() -> bool: return rank >= 5

func pack() -> Dictionary:
	var ps := {}
	for k in parks:
		if parks[k] is Park:
			var p: Park = parks[k]; var o := p.pack(); o.crowd_n = p.crowd.count; ps[k] = o
		else: ps[k] = parks[k]
	return { v = 1, title = title, cash = cash, hammers = hammers, loan = loan, crews = crews, unlocked = unlocked, lab = lab, rank = rank, goals = goals_done, tally = tally, parks = ps, here = here, free = free, partners = partners, prints = prints, started = started, saved = now(), played = played, hands = hands }
## Brings a saved company back. Returns what happened while nobody was looking.
func unpack(o: Dictionary) -> Dictionary:
	title = str(o.title); cash = float(o.cash); hammers = int(o.hammers); loan = float(o.loan); crews = int(o.crews); unlocked = o.unlocked; lab = o.lab; rank = int(o.rank); goals_done = o.goals; tally = o.tally; parks = o.parks.duplicate(); here = str(o.here); free = bool(o.free); partners = o.partners; prints = o.prints; started = float(o.started); saved = float(o.saved); played = float(o.get("played", 0)); hands = (o.get("hands", {}) as Dictionary).duplicate()
	var away := clampf(now() - saved, 0.0, 86400.0 * 30); var paid := earned(away); cash += paid; var p := Park.new(); var q: Dictionary = parks[here]; parks[here] = p; p.unpack(self, q); var done := []
	for r in p.rides.values() + p.digs.values():
		if r.job != "" and r.done_t <= now(): done.append(r.title)
	_t = now(); return { away = away, paid = paid, done = done }
## What the parks made while nobody was looking: managers do about an eighth of the business, for eight hours at most, so a night is worth an hour of looking after it yourself.
func earned(away: float) -> float:
	var paid := 0.0
	if away <= 60.0 or free: return paid
	for k in parks: paid += maxf(0.0, parks[k].flow if parks[k] is Park else float(parks[k].get("flow", 0))) * minf(away, 8.0 * 3600.0) / 60.0 * 0.12
	for q in partners: paid += clampf(now() - float(q[1]), 0.0, away) * PARTNERS[int(q[0])][3] / 60.0
	return roundf(paid)
## The page or the computer slept while the park was open.
func woke(away: float) -> Dictionary:
	var paid := earned(away); var done := []; cash += paid; _t = now()
	for r in park().rides.values() + park().digs.values(): if r.job != "" and r.done_t <= now(): done.append(r.title)
	return { away = away, paid = paid, done = done }
