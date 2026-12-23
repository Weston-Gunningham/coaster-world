extends SceneTree
## Plays the game like a sensible owner, much faster than real time, and tells how long everything took.
## ./t.sh economy 60 -- hours=3 seed=7 fold=4   (fold: every minute of park life counts as this many: money and building go on, only the walking about is skipped)
var co: Company
var p: Park
var t := 0.0
var o := { hours = "3", seed = "7", fold = "4", every = "10", wall = "50" }
var log_ := []
var home: Vector2i
var R := RandomNumberGenerator.new()
var busy_wait := 0.0
var tick := 0
var in_sim := 0
var day := -1
var made := 0.0
var idle_poor := 0.0
var spent := { rides = 0.0, stalls = 0.0, land = 0.0, ideas = 0.0, crews = 0.0, sites = 0.0, looks = 0.0, better = 0.0 }
var failed := {}

func _init() -> void:
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	R.seed = int(o.seed)
	co = Company.new()
	co.begin("Bot Park", false, int(o.seed))
	co.ranked.connect(func(n: int) -> void: print("%s  *** %s" % [_t(), Company.RANKS[n].name]))
	_enter()
	var wall := Time.get_ticks_msec()
	var next := 0.0
	var show := 0.0
	print("  time     cash guests rides stalls stars mood  per min  crews lab    waiting(crew/money)")
	while t < float(o.hours) * 3600.0:
		var F := float(o.fold)
		co.skew += 0.25 * F
		t += 0.25 * F
		var u0 := Time.get_ticks_usec()
		p.step(0.25)
		in_sim += Time.get_ticks_usec() - u0
		tick += 1
		if tick % 4 == 0:
			co.tick()
			var b: Dictionary = p.books[-1]
			var now := p.visitors * 0.0 + float(b.gate) + float(b.rides) + float(b.stalls) - float(b.wages) - float(b.running)
			if int(b.day) == day: co.cash += (now - made) * (F - 1.0)
			day = int(b.day)
			made = now
		if co.park() != p: _enter()
		if t >= next:
			next = t + 5.0 * F
			_think()
		if t >= show:
			show += float(o.every) * 60.0
			_report()
			if Time.get_ticks_msec() - wall > float(o.wall) * 1000.0:
				print("(stopped: enough time spent)")
				break
	_report()
	var n := 0.0
	var each := []
	for r: Ride in p.rides.values():
		if r.sort == "shop" or not r.built: continue
		var mins := (p.clock - r.born) / 60.0
		each.append("%s %d%%/10min (%.1f fun, %.0f min)" % [r.def.name, roundi((r.earned / maxf(mins, 1.0)) * 10.0 / r.value() * 100.0), r.fun(), mins])
	print("pays back in ten minutes: ", ", ".join(each))
	print("spent: ", spent)
	print("gave up on: ", failed)
	print("goals done: ", co.goals_done.size(), " of ", Company.GOALS.size(), ", working on ", co.goals().map(func(g: Dictionary) -> String: return "%s %d/%d" % [g.text, co.progress(g), g.n]))
	print("%.0f simulated minutes in %.0f s, %.0f s of it the park itself" % [t / 60.0, (Time.get_ticks_msec() - wall) / 1000.0, in_sim / 1000000.0])
	quit()
func _t() -> String: return "%3d:%02d" % [int(t / 3600.0), int(t / 60.0) % 60]
func _report() -> void:
	var rides := 0
	var shops := 0
	for r: Ride in p.rides.values():
		if r.sort == "shop": shops += 1
		else: rides += 1
	var b: Dictionary = p.books[-2] if p.books.size() > 1 else p.books[-1]
	print("%s %8d %5d %5d %5d   %.1f  %3d  %7d   %d/%d  %-10s %d%% / %d%%   day: gate %d rides %d stalls %d wages %d running %d" % [_t(), co.cash, p.crowd.count, rides, shops, p.stars, p.crowd.last_mood, p.flow, co.crews_busy(), co.crews, co.lab.get("key", "-"), roundi(busy_wait / maxf(t, 1.0) * 100.0), roundi(idle_poor / maxf(t, 1.0) * 100.0), b.gate, b.rides, b.stalls, b.wages, b.running])
func _enter() -> void:
	p = co.park()
	home = Vector2i(p.land.gate.x, p.land.gate.y - 8)
	_road(Vector2i(p.land.gate.x, p.land.gate.y - 6), Vector2i(p.land.gate.x, p.land.gate.y - 12))
func _road(a: Vector2i, b: Vector2i) -> void:
	var lv := 0
	for l in p.net.columns.get(a, []): lv = l
	if lv == 0: lv = p.net.cell[p.inside_gate()].z
	_act({ a = "path", c = Planner.slopes(p, Planner.corner(a, b), lv), s = 0, q = false })
func _act(m: Dictionary, what := "") -> String:
	m.t = co.now()
	var was := co.cash
	var why := p.act(m)
	if what != "": spent[what] += was - co.cash
	return why

func _think() -> void:
	for g in co.goals():
		if co.progress(g) >= g.n: _act({ a = "co", do = "goal", id = g.id })
	# a new crew, when both are always busy
	if co.crews < 6 and co.cash > co.crew_cost() * 1.6: _act({ a = "co", do = "crew" }, "crews")
	_staff()
	saving = co.rank >= 2 and p.rides.size() > 26 and co.parks.size() < 6 and not _next_site().is_empty()
	if not saving: _idea()
	if co.crews_free() < 1:
		busy_wait += 5.0 * float(o.fold)
		return
	for r: Ride in p.rides.values(): # use hammers on what takes long, but keep some
		if r.job != "" and co.hammers > 8 and p.hammers(r.left(co.now())) <= co.hammers - 6 and r.left(co.now()) > 240.0: _act({ a = "hurry", id = r.id })
	if saving: # for another park
		var k := _next_site()
		if co.cash > Company.SITES[k].cost + 14000.0:
			if _act({ a = "co", do = "site", k = k, seed = 77 + R.randi() % 100 }, "sites") == "": print("%s  +++ opened a park: %s" % [_t(), k])
			return
	if _needs(): return
	if saving:
		idle_poor += 5.0 * float(o.fold)
		return
	_ride()
	_pretty()
var saving := false
func _next_site() -> String:
	for k in Company.SITES: if not co.parks.has(k) and Company.SITES[k].rank <= co.rank: return k
	return ""
func _count(k: String) -> int:
	var n := 0
	for r: Ride in p.rides.values(): n += 1 if r.key == k else 0
	return n
func _staff() -> void:
	var n := { sweeper = 0, mechanic = 0, performer = 0, guard = 0 }
	for s in p.staff: n[s.kind] = n.get(s.kind, 0) + 1
	var rides := 0
	for r: Ride in p.rides.values(): rides += 1 if r.sort != "shop" else 0
	if p.flow < 40.0: return
	if n.sweeper < 1 + p.net.size() / 90: _act({ a = "hire", k = "sweeper" })
	elif n.mechanic < rides / 7 and rides > 2: _act({ a = "hire", k = "mechanic" })
	elif n.performer < p.crowd.count / 110: _act({ a = "hire", k = "performer" })
func _idea() -> void:
	if not co.lab.is_empty(): return
	var best := ""
	var low := 1e9
	for l in Catalog.IDEAS:
		var q := co.idea(l)
		if q.is_empty(): continue
		var c: float = q[1] * (1.0 if l in ["thrill", "coaster"] else (1.1 if l in ["gentle", "water"] else (2.0 if l == "food" else 3.0)))
		if c < low:
			low = c
			best = l
	if best != "" and co.cash > co.idea(best)[1] + 700.0: _act({ a = "co", do = "idea", line = best }, "ideas")
func _needs() -> bool: # food, drink and the rest before anything else
	var c := p.crowd.count
	for q in [["drink", 40], ["loo", 50], ["burger", 55], ["icecream", 80], ["info", 160], ["popcorn", 120], ["fries", 120], ["balloon", 130], ["coffee", 140], ["firstaid", 300], ["candy", 180], ["hats", 180], ["cash", 300], ["noodles", 180], ["plush", 200]]:
		if not co.known(q[0]): continue
		if _count(q[0]) >= int(c / float(q[1]) + (0.9 if q[1] < 60 else 0.35)) or _count(q[0]) >= 5: continue
		if co.cash < Catalog.SHOPS[q[0]].cost + 200: continue
		if _place(q[0], "stalls"): return true
	return false
func _place(k: String, what: String) -> bool:
	if failed.get(k, 0) > 6: return false
	var f := Planner.fit(p, k, home + Vector2i(R.randi_range(-12, 12), R.randi_range(-14, 4)))
	if f.is_empty():
		_grow()
		failed[k] = failed.get(k, 0) + 1
		return false
	if _act({ a = "build", k = k, x = f.x, y = f.y, r = f.r }, what) != "": return false
	Planner.connect_ride(p, p.rides.values()[-1])
	return true
func _ride() -> void: # something new first, cheapest first; then better versions of what there is; then a second one
	var want := []
	var again := []
	for k in Catalog.RIDES:
		if not co.known(k) or Catalog.RIDES[k].get("lake", false): continue
		(want if _count(k) == 0 else again).append([float(Catalog.RIDES[k].cost), k, {}])
	for k in Catalog.TRACKS:
		if not co.known(k): continue
		var ds := Designs.of(k)
		for i in ds.size():
			if _count(k) > i: continue
			(want if i == 0 else again).append([float(Track.cost(Catalog.TRACKS[k], Track.words(ds[i].list))), k, ds[i]])
	var f := func(x: Array, y: Array) -> bool: return x[0] < y[0]
	want.sort_custom(f)
	again.sort_custom(f)
	for q in want:
		if failed.get(q[1], 0) > 6: continue
		if q[0] > co.cash - 250.0:
			idle_poor += 5.0 * float(o.fold)
			return
		_put(q)
		return
	if co.lab.is_empty(): # nothing new to build: save for an idea
		idle_poor += 5.0 * float(o.fold)
		return
	# while the lab works: make things better
	var low := 1e9
	var up: Ride = null
	for r: Ride in p.rides.values():
		if r.sort == "shop" or r.job != "" or r.level > 3 or not r.built: continue
		if r.up_cost() < low:
			low = r.up_cost()
			up = r
	if up and low < co.cash - 1500.0:
		if _act({ a = "upgrade", id = up.id }, "better") != "": failed["upgrade"] = failed.get("upgrade", 0) + 1
		return
	for q in again:
		if _count(q[1]) > 1 or failed.get(q[1], 0) > 6 or q[0] > co.cash - 2500.0: continue
		_put(q)
		return
	idle_poor += 5.0 * float(o.fold)
func _put(q: Array) -> void:
	var k: String = q[1]
	var plan: Dictionary = q[2]
	if plan.is_empty():
		_place(k, "rides")
		return
	var w := Track.words(plan.list)
	for i in 3:
		var f := Planner.fit_track(p, k, w, home + Vector2i(R.randi_range(-26, 26), R.randi_range(-34, 0)), i % 2 == 1, 10)
		if f.is_empty(): continue
		if _act({ a = "build", k = k, s = f.s, l = plan.list, flip = f.flip, n = plan.name }, "rides") == "":
			var r: Ride = p.rides.values()[-1]
			var no := Planner.connect_ride(p, r)
			if no != "": failed["way to " + plan.name] = no
			return
	failed[k] = failed.get(k, 0) + 1
	_grow()
func _pretty() -> void:
	if co.cash < 1500.0 or p.decor.size() > p.net.size() * 1.2: return
	for i in 6:
		var q: Vector3i = p.net.cell[R.randi() % p.net.size()]
		if q.y > p.land.gate.y - 2: continue
		_act({ a = "decor", k = ["tulips", "shrub", "oak", "birch"][R.randi() % 4], x = q.x + R.randi_range(-2, 2), y = q.y + R.randi_range(-2, 2), q = R.randi() % 4, r = 0, c = "#e2574f" }, "looks")
	var e: Vector3i = p.net.cell[R.randi() % p.net.size()]
	_act({ a = "extra", x = e.x, y = e.y, z = e.z, k = ["bench", "bin", "lamp"][R.randi() % 3], r = 0 }, "looks")
func _grow() -> void: # more land next to what we have, behind the gate first, and a road into it
	var best := -1
	var low := 1e9
	for i in range(Land.PN, Land.PN * (Land.PN - 1)):
		var x := i % Land.PN
		var y := i / Land.PN
		if x == 0 or x == Land.PN - 1: continue
		if p.land.own[i] == 1 or (p.land.own[i - 1] + p.land.own[i + 1] + p.land.own[i - Land.PN] + p.land.own[i + Land.PN]) == 0: continue
		var m := Vector2(x * 16 + 8, y * 16 + 8)
		var c := p.plot_cost(i) + m.distance_to(Vector2(home)) * 30.0 + (4000.0 if m.y > p.land.gate.y else 0.0)
		if c < low:
			low = c
			best = i
	if best < 0 or co.cash < p.plot_cost(best) + 300.0: return
	if _act({ a = "land", p = best }, "land") != "": return
	var to := Vector2i(best % Land.PN * 16 + 8, best / Land.PN * 16 + 8)
	var near := Vector3i.ZERO
	var d := 1e9
	for q: Vector3i in p.net.at:
		if q.y > p.land.gate.y - 2: continue
		var e := Vector2(q.x - to.x, q.y - to.y).length()
		if e < d:
			d = e
			near = q
	if d < 40.0: _act({ a = "path", c = Planner.slopes(p, Planner.corner(Vector2i(near.x, near.y), to), near.z), s = 0, q = false })
