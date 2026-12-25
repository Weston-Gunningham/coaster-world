extends SceneTree
## Lakes and hills: whether what stands stays as it is, whether every copy of a park digs the same hole at the same time, and whether the lawn is as before
## when somebody thinks better of it. ./t.sh dig 80. Options: -- luck=N (another run)  -- parks=2  -- prices (what the ready-made shapes cost next to tracks)
var bad := 0
var R := RandomNumberGenerator.new()
var sums := { asked = 0, done = 0, cut = 0, bridges = 0, over = 0 }
var parts := 0
func ok(what: String, v: bool, more := "") -> void:
	if v: return
	bad += 1
	if bad < 30: print("  WRONG ", what, "  ", more)
func _init() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if o.has("prices"):
		_prices()
		quit()
		return
	var n := int(o.get("parks", 2))
	var t0 := Time.get_ticks_msec()
	for i in n:
		R.seed = int(o.get("luck", 1)) * 100 + i
		seed(R.seed)
		_many(Biome.ALL.keys()[(i + int(o.get("luck", 1))) % Biome.ALL.size()])
		print("  a park in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		t0 = Time.get_ticks_msec()
	_little()
	_swans()
	_built_on()
	_offered()
	print("%d lakes and hills asked for, %d were built. %d tiles left out, %d bridges, %d tracks over them" % [sums.asked, sums.done, sums.cut, sums.bridges, sums.over])
	ok("all parts came to their end", parts == n + 4, str(parts))
	ok("enough was tried", sums.done > n * 8, str(sums.done))
	print("BAD " if bad else "ALL GOOD ", bad)
	quit()

func _prices() -> void:
	var co := _co("meadow", 5)
	var p := co.park()
	for y in range(8, 16): for x in range(8, 24): p.land.own[y * Land.PN + x] = 1
	print("tracks")
	for d: Dictionary in Designs.LIST:
		var w := Track.words(d.list)
		print("  %-22s %8s %s" % [d.name, UiText.money(Track.cost(Catalog.TRACKS[d.key], w)), UiText.time(Track.time(Catalog.TRACKS[d.key], w))])
	print("lakes and hills")
	for k: String in Dig.SHAPES:
		var s: Dictionary = Dig.SHAPES[k]
		for wide: int in [roundi(s.size * 0.6), s.size, roundi(s.size * 1.6)]:
			var q := Dig.draw(p, s.kind, _at(Dig.stamp(k, wide, 0), Vector2i(250, 200)), s.get("style", "round"), s.get("top", 4))
			var w := Dig.work({}, q.bed, true)
			print("  %-14s %2d wide %5d tiles %8s %s  %s" % [s.name, wide, q.bed.size(), UiText.money(w[0]), UiText.time(w[1]), q.why])

# ---------------------------------------------------------------- helpers
func _co(place: String, s: int) -> Company:
	var co := Company.new()
	co.begin("Digs", false, s)
	co.parks.clear()
	co.open_site(place, s, "Digs")
	co.cash = 1e8
	co.crews = 6
	co.hammers = 100000
	co.rank = 5
	return co
func _at(all: Array[Vector2i], m: Vector2i) -> PackedInt32Array:
	var o := {}
	for q in all: if Land.inside(q.x + m.x, q.y + m.y): o[Dig.number(q.x + m.x, q.y + m.y)] = true
	return Dig.sorted(o)
## As it goes over the line, there and back.
func _send(p: Park, m: Dictionary) -> String: return p.act(JSON.parse_string(JSON.stringify(m, "", false, true)))
func _copy(co: Company) -> Company:
	var o := Save.from_bytes(Save.to_bytes(co))
	var c := Company.new()
	c.skew = co.skew
	c.unpack(o)
	c.skew = co.skew
	return c
func _later(all: Array, secs: float) -> void: for co: Company in all: co.skew += secs
func _tick(all: Array) -> void: for co: Company in all: co.park().finish_jobs()

## What has to stay as it is, whatever happens to the ground around it.
func _stand(p: Park) -> Dictionary:
	var o := { rides = {}, paths = {}, links = p.net.link.duplicate(), tracks = {}, decor = p.decor.size(), free = {} }
	for i: int in Dig.standing(p): o.rides[i] = p.land.h[i]
	for c: Vector3i in p.net.at:
		o.paths[c] = p.land.height(c.x, c.y)
	for k: Vector2i in p.busy:
		for e: Array in p.busy[k]:
			if e[2] <= 0 or o.rides.has(Dig.number(k.x, k.y)): continue
			var h := p.land.height(k.x, k.y) * 2
			o.tracks[[k, e[2], e[0]]] = 1 if e[0] >= h else (2 if e[1] <= h - 1 else 0) # above the ground, below it, or somewhere in it
	return o
func _same(p: Park, was: Dictionary, what: String) -> void:
	var now := _stand(p)
	ok(what + ": rides stand as before", now.rides == was.rides)
	ok(what + ": paths are all there", now.paths.keys() == was.paths.keys() and now.links == was.links)
	for c: Vector3i in was.paths:
		var h: int = now.paths.get(c, 99)
		if h > c.z: ok(what + ": a path is under the ground", was.paths[c] > c.z, str(c))
		if h < c.z and was.paths[c] == c.z: sums.bridges += 1 if p.land.wet(c.x, c.y) else 0; ok(what + ": a path hangs in the air", p.land.wet(c.x, c.y) or p.dug.has(Dig.number(c.x, c.y)), str(c))
	for q: Array in was.tracks:
		if was.tracks[q] == 0: continue
		ok(what + ": the ground is in the way of a track", now.tracks.get(q, 9) == was.tracks[q], str(q) + " " + str(was.tracks[q]) + " " + str(now.tracks.get(q)))
		if was.tracks[q] == 1 and p.dug.has(Dig.number(q[0].x, q[0].y)): sums.over += 1
func _differ(a: Park, b: Park) -> String:
	var o := ""
	for k: String in ["h", "water", "kind", "own"]:
		for i in a.land.get(k).size():
			if a.land.get(k)[i] == b.land.get(k)[i]: continue
			o += "%s at %d,%d: %d here, %d there, %s. " % [k, i % Land.N, i / Land.N, a.land.get(k)[i], b.land.get(k)[i], str(a.busy.get(Vector2i(i % Land.N, i / Land.N), []))]
			if o.length() > 400: return o
	if a.net.at.size() != b.net.at.size(): o += "%d paths, %d paths" % [a.net.at.size(), b.net.at.size()]
	return o
## Things that always have to be true.
func _look(p: Park, what: String) -> void:
	var N := Land.N
	var seen := {}
	for d: Dig in p.digs.values():
		for all: Dictionary in [d.bed, d.plan]: for i: int in all: ok(what + ": a tile has two owners", p.dug.get(i, 0) == d.id); seen[i] = true
		ok(what + ": it has a shape", d.shape().size() >= Dig.LEAST or d.job == "more")
		for i: int in d.shape():
			var fat := false
			for q: Array in [[1, N], [-1, N], [1, -N], [-1, -N]]: fat = fat or (d.shape().has(i + q[0]) and d.shape().has(i + q[1]) and d.shape().has(i + q[0] + q[1]))
			if not fat and d.kind == "lake": ok(what + ": a strip of one tile", false)
			var lv: int = d.shape()[i]
			if d.kind == "lake":
				ok(what + ": a lake is below the lawn", lv < Land.GROUND and lv >= Land.GROUND - Dig.DEEP)
				for q: int in Dig.AROUND: ok(what + ": the bank is a slope", absi(int(d.shape().get(i + q, Land.GROUND)) - lv) <= 1, "%d %d" % [lv, d.shape().get(i + q, Land.GROUND)])
			if d.job == "":
				ok(what + ": the ground is as it was drawn", p.land.h[i] == lv or p.busy.has(Vector2i(i % N, i / N)), "%d %d" % [p.land.h[i], lv])
				ok(what + ": water in the lake and nowhere else", p.land.water[i] == (Land.GROUND if d.kind == "lake" else 0))
		var site := {}
		if d.job != "": for i in d.changes(): site[i] = true
		for i: int in d.bed: ok(what + ": nobody builds where the crew is", (p.clash(i % N, i / N, 0, 1, 0) == Dig.SITE) == site.has(i))
		for i: int in d.plan: ok(what + ": nobody builds where the crew is", (p.clash(i % N, i / N, 0, 1, 0) == Dig.SITE) == site.has(i))
	ok(what + ": tiles of lakes that are gone", p.dug.size() == seen.size(), "%d %d" % [p.dug.size(), seen.size()])
	for k: Vector2i in p.busy:
		if p.clash(k.x, k.y, 0, 1) == Dig.SITE: ok(what + ": a site without a job", p.dug.has(Dig.number(k.x, k.y)))
	var wet := 0
	for i: int in p.dug: wet += 1 if p.land.water[i] > 0 else 0
	ok(what + ": no water outside a lake", p.land.water.count(0) == N * N - wet)
	for c: Vector3i in p.net.at:
		var l := p.land.lock[c.y * N + c.x]
		if p.land.height(c.x, c.y) == c.z: ok(what + ": the ground fits under the path", l == (Land.FLAT if p.net.ramp[p.net.at[c]] > 3 else Land.RAMP0 + p.net.ramp[p.net.at[c]]), str(c))

func _wish(p: Park) -> Dictionary:
	var k: String = Dig.SHAPES.keys()[R.randi() % Dig.SHAPES.size()]
	var s: Dictionary = Dig.SHAPES[k]
	var g := p.land.gate
	var m := Vector2i(g.x + R.randi_range(-40, 40), g.y - R.randi_range(4, 56))
	var o := { a = "dig", k = s.kind, r = Dig.rows(_at(Dig.stamp(k, R.randi_range(5, 22), R.randi() % 8), m)), t = p.now(), i = p.free_id(1) }
	if s.kind == "hill": o.merge({ style = Dig.STYLES[R.randi() % 3], top = R.randi_range(1, 12) })
	return o

# ---------------------------------------------------------------- a busy park with lakes and hills all over the place
func _many(place: String) -> void:
	var co := _co(place, R.randi_range(100, 900))
	var p := co.park()
	co.trust = true
	Demo.run(co, true)
	var g := p.land.gate
	for i in 7: # and tracks high above everything
		var d: Dictionary = Designs.LIST[R.randi() % Designs.LIST.size()]
		var f := Planner.fit_track(p, d.key, Track.words(d.list), Vector2i(g.x + R.randi_range(-40, 40), g.y - R.randi_range(10, 56)), R.randf() < 0.5, 10)
		if not f.is_empty(): p.act({ a = "build", k = d.key, s = f.s, l = d.list, flip = f.flip, n = d.name })
	_later([co], 1e6)
	_tick([co])
	for i in 60: # bridges
		var c: Vector3i = p.net.cell[R.randi() % p.net.size()]
		var d := R.randi() % 4
		var lv := c.z
		var l := []
		for j in 9:
			c += Vector3i(Land.DX[d], Land.DY[d], 0)
			if j < 3: l.append_array([c.x, c.y, lv, d]); lv += 1
			elif j < 6: l.append_array([c.x, c.y, lv, 255])
			else: lv -= 1; l.append_array([c.x, c.y, lv, (d + 2) % 4])
		p.act({ a = "path", c = l, s = 1, up = true, k = 1 })
	co.trust = false
	_look(p, "at first")
	var twin := _copy(co)
	ok("a copy is the same", twin.park().mark() == p.mark())
	for round_ in 14:
		var was := _stand(p)
		var soil := p.land.kind.duplicate()
		var h := p.land.h.duplicate()
		var water := p.land.water.duplicate()
		var m := _wish(p)
		var cash := co.cash
		sums.asked += 1
		var no := _send(p, m)
		var no2 := _send(twin.park(), m)
		ok("both say the same", no == no2, no + " / " + no2)
		if no != "":
			ok("a refusal changes nothing", co.cash == cash and p.land.h == h and p.land.water == water, no)
			ok("the reason makes sense", no.begins_with("There is no room") or no.begins_with("Make it bigger") or no.begins_with("That is too big"), no)
			continue
		var d: Dig = p.digs.values()[-1]
		sums.cut += Dig.cells(m.r).size() - d.plan.size()
		ok("it costs what was said", is_equal_approx(cash - co.cash, d.bill) and d.bill > 1500.0, "%s %s" % [cash - co.cash, d.bill])
		_look(p, "at the start")
		var how := R.randf()
		var stages := {}
		for i in 9:
			_later([co, twin], (d.done_t - d.from_t) / 10.0)
			_tick([co, twin])
			stages[hash(p.land.h) + hash(p.land.water)] = true
			ok("both dig the same hole", twin.park().mark() == p.mark(), "%d%%" % (i * 10 + 10))
			if i == 4:
				_look(p, "half way")
				twin = _copy(co)
				_tick([twin])
				ok("saved half way and opened again", twin.park().mark() == p.mark(), _differ(p, twin.park()))
				if how < 0.2: break
		if how < 0.2: # stopped
			var before := co.cash
			ok("stopping works", _send(p, { a = "scrap", id = d.id }) == "" and _send(twin.park(), { a = "scrap", id = d.id }) == "")
			ok("most of the money comes back", is_equal_approx(co.cash - before, d.bill * 0.9))
			ok("stopped: the lawn is as before", p.land.h == h and p.land.water == water and p.land.kind == soil)
			_same(p, was, "stopped")
			_look(p, "stopped")
			ok("both stopped", twin.park().mark() == p.mark())
			continue
		ok("one sees them at work", stages.size() >= mini(3, d._steps + 1), "%d %s %d" % [stages.size(), d.kind, d.plan.size()])
		_later([co, twin], (d.done_t - d.from_t) * 0.11 + 1.0)
		_tick([co, twin])
		ok("it gets done", d.job == "" and d.plan.is_empty() and not d.bed.is_empty())
		sums.done += 1
		_same(p, was, "done " + d.kind)
		_look(p, "done")
		ok("both are done", twin.park().mark() == p.mark())
		if how < 0.6: # another shape
			var set_ := {}
			for i: int in d.bed: set_[i] = true
			var all := Dig.sorted(set_)
			for i in all: if (i % Land.N) % 9 < 3: set_.erase(i)
			for i in all: if i / Land.N % 5 == 0: set_[i + 1] = true; set_[i + 2] = true; set_[i + 1 + Land.N] = true; set_[i + 2 + Land.N] = true
			var q := { a = "dig", id = d.id, r = Dig.rows(Dig.sorted(set_)), t = p.now() }
			var bed := d.bed.duplicate()
			var spent := d.spent
			h = p.land.h.duplicate()
			water = p.land.water.duplicate()
			no = _send(p, q)
			ok("both change it", no == _send(twin.park(), q), no)
			if no == "":
				ok("a change costs less than a new one", d.bill < spent + 1500.0 and d.bill > 0.0, "%s %s" % [d.bill, spent])
				_look(p, "changing")
				_later([co, twin], (d.done_t - d.from_t) * 0.5)
				_tick([co, twin])
				ok("both dig the same change", twin.park().mark() == p.mark())
				_look(p, "changing half way")
				twin = _copy(co)
				_tick([twin])
				ok("saved during a change and opened again", twin.park().mark() == p.mark())
				if R.randf() < 0.4:
					ok("stopping a change works", _send(p, { a = "scrap", id = d.id }) == "" and _send(twin.park(), { a = "scrap", id = d.id }) == "")
					ok("it is as it was", d.bed == bed and p.land.h == h and p.land.water == water and is_equal_approx(d.spent, spent))
				else:
					ok("hammers finish it", _send(p, { a = "hurry", id = d.id }) == "" and _send(twin.park(), { a = "hurry", id = d.id }) == "" and d.job == "")
				_same(p, was, "changed")
				_look(p, "changed")
				ok("both changed", twin.park().mark() == p.mark())
		if how > 0.8: # taken away
			no = _send(p, { a = "scrap", id = d.id })
			ok("both take it away", no == _send(twin.park(), { a = "scrap", id = d.id }), no)
			if no == "": _same(p, was, "gone")
			_look(p, "gone")
			ok("both are rid of it", twin.park().mark() == p.mark())
	# somebody builds and clears all over the park, and in the end everything goes
	for i in 60:
		var x := g.x + R.randi_range(-40, 40)
		var y := g.y - R.randi_range(4, 56)
		match R.randi() % 4:
			0: p.act({ a = "decor", k = ["oak", "tulips", "fountain"][R.randi() % 3], x = x, y = y, q = 1, i = p.free_id(1) })
			1:
				var f := Planner.fit(p, ["burger", "carousel", "castle"][R.randi() % 3], Vector2i(x, y))
				if not f.is_empty(): p.act({ a = "build", k = "carousel", x = f.x, y = f.y, r = f.r, t = p.now(), i = p.free_id(1) })
			2: p.act({ a = "path", c = [x, y, Planner.level_of(p, x, y), 255, x + 1, y, Planner.level_of(p, x + 1, y), 255], s = 1 })
			3: p.act({ a = "clear", x = x, y = y, n = 3 })
		co.skew += 3000.0
		p.finish_jobs()
	_look(p, "lived in")
	for c: Vector3i in p.net.at.keys(): p.act({ a = "unpath", x = c.x, y = c.y, z = c.z })
	for id: int in p.rides.keys(): p.act({ a = "scrap", id = id })
	for id: int in p.digs.keys(): var why := p.act({ a = "scrap", id = id }); ok("everything can go", why == "" or not p.net.at.is_empty(), why)
	p.act({ a = "clear", x = g.x, y = g.y - 28, n = 32 })
	var odd := 0
	for i in Land.N * Land.N: if p.land.h[i] != Land.GROUND and not p.busy.has(Vector2i(i % Land.N, i / Land.N)): odd += 1
	ok("the lawn has closed over everything", odd == 0 and p.land.water.count(0) == Land.N * Land.N, "%d tiles" % odd)
	parts += 1

# ---------------------------------------------------------------- one after another, on an empty lawn
func _little() -> void:
	var co := _co("meadow", 77)
	var p := co.park()
	var g := p.land.gate
	var m := Vector2i(g.x + 2, g.y - 18)
	var pond := Dig.rows(_at(Dig.stamp("pond", 9, 0), m))
	ok("land that is not ours", p.act({ a = "dig", k = "lake", r = Dig.rows(_at(Dig.stamp("pond", 9, 0), Vector2i(20, 20))) }) == "There is no room for it here.")
	ok("too small", p.act({ a = "dig", k = "lake", r = [m.y, m.x, m.x + 1] }) == "Make it bigger.")
	ok("nothing at all", p.act({ a = "dig", k = "lake" }) == "Make it bigger.")
	ok("nonsense", p.act({ a = "dig", k = "lake", r = ["x", -5, 99999, 1e9, 3, 4, 200] }) != "" and p.act({ a = "dig", k = "sea", r = pond }) != "" and p.act({ a = "dig", id = 5, r = pond }) != "")
	co.cash = 100.0
	ok("no money", p.act({ a = "dig", k = "lake", r = pond }).begins_with("You need"))
	co.cash = 1e6
	co.crews = 1
	ok("a pond", p.act({ a = "dig", k = "lake", r = pond, n = "My Pond" }) == "")
	var d: Dig = p.digs.values()[0]
	ok("its name", d.title == "My Pond")
	ok("the crew is busy", co.crews_free() == 0 and p.act({ a = "dig", k = "hill", r = Dig.rows(_at(Dig.stamp("knoll", 9, 0), m - Vector2i(12, 0))) }).begins_with("All your crews"))
	ok("nobody builds on the site", p.can_place("burger", m.x, m.y, 0).why == "The diggers are at work there." and p.can_path(Vector3i(m.x, m.y, Land.GROUND), 255) == "The diggers are at work there.")
	var n := p.hammers(d.left(p.now()))
	var had := co.hammers
	ok("hammers", p.act({ a = "hurry", id = d.id }) == "" and co.hammers == had - n and d.job == "" and co.crews_free() == 1)
	ok("a goal", co.progress({ what = "dig", key = "lake" }) == 1)
	ok("water", p.land.wet(m.x, m.y) and p.land.height(m.x, m.y) == Land.GROUND - mini(Dig.DEEP, 4), str(p.land.height(m.x, m.y)))
	ok("nothing is built in the water", p.can_place("burger", m.x, m.y, 0).why == "Too wet to build on.")
	var across := []
	for x in range(m.x - 7, m.x + 8): across.append_array([x, m.y, Planner.level_of(p, x, m.y), 255])
	ok("a path goes straight across", p.act({ a = "path", c = across, s = 1 }) == "" and p.net.at.size() >= 15 and p.net.line_with(p.net.at[Vector3i(m.x, m.y, Land.GROUND)]) != null)
	var linked := true
	for x in range(m.x - 6, m.x + 7): linked = linked and p.net.link[p.net.at[Vector3i(x, m.y, Land.GROUND)] * 4] >= 0
	ok("and is one path", linked)
	ok("a pretty one", p.net.nice[p.net.at[Vector3i(m.x, m.y, Land.GROUND)]] > 60, str(p.net.nice[p.net.at[Vector3i(m.x, m.y, Land.GROUND)]]))
	ok("the pond goes, the path stays", p.act({ a = "scrap", id = d.id }) == "" and p.net.at.has(Vector3i(m.x, m.y, Land.GROUND)) and p.land.height(m.x, m.y) == Land.GROUND and p.land.lock[m.y * Land.N + m.x] == Land.FLAT)
	ok("a lake under a path that crosses it", p.act({ a = "dig", k = "lake", r = pond }) == "" and p.act({ a = "hurry", id = p.digs.keys()[0] }) == "")
	ok("the middle is water, the ends are not", p.land.wet(m.x, m.y) and p.net.at.has(Vector3i(m.x, m.y, Land.GROUND)) and not p.land.wet(m.x - 4, m.y), "%s %s" % [p.land.wet(m.x, m.y), p.land.wet(m.x - 4, m.y)])
	ok("a name of its own", p.digs.values()[0].title in Dig.LAKES)
	ok("another name", p.act({ a = "name", id = p.digs.keys()[0], n = "Lake Two" }) == "" and p.digs.values()[0].title == "Lake Two")
	# a park that is left alone gets on with it
	co.crews = 3
	ok("a hill", p.act({ a = "dig", k = "hill", r = Dig.rows(_at(Dig.stamp("knoll", 10, 0), m - Vector2i(13, 2))), top = 3 }) == "")
	ok("a crew is out", co.crews_busy() == 1)
	var o := Save.from_bytes(Save.to_bytes(co))
	var c := Company.new()
	c.skew = 86400.0
	var news := c.unpack(o)
	c.park().finish_jobs()
	ok("done while away", news.done.size() == 1 and c.park().digs.values()[-1].job == "" and c.crews_busy() == 0, str(news.done))
	co.open_site("alpine", 5, "Elsewhere")
	ok("the crew is still out when we are elsewhere", co.crews_busy() == 1)
	var hilly := Company.new()
	hilly.begin("Old", true, 7)
	hilly.parks.clear()
	hilly.open_site("meadow", 7, "Old", Land.HILLY)
	ok("not in old, hilly land", hilly.park().act({ a = "dig", k = "lake", r = pond }).begins_with("Lakes and hills are built on flat land"))
	parts += 1

func _swans() -> void:
	var co := _co("meadow", 78)
	var p := co.park()
	co.trust = true
	co.unlocked.paddle = 1
	var g := p.land.gate
	var m := Vector2i(g.x - 6, g.y - 18)
	ok("no swans on a lawn", p.can_place("paddle", m.x + 7, m.y, 1).why == "Swans need a lake. Build one beside it first.")
	p.act({ a = "dig", k = "lake", r = Dig.rows(_at(Dig.stamp("pond", 11, 0), m)) })
	var d: Dig = p.digs.values()[0]
	p.act({ a = "hurry", id = d.id })
	ok("swans beside a lake", p.act({ a = "build", k = "paddle", x = m.x + 6, y = m.y, r = 1, t = p.now() }) == "")
	var r: Ride = p.rides.values()[0]
	p.act({ a = "hurry", id = r.id })
	ok("they need it", p.act({ a = "scrap", id = d.id }) == "%s needs this water." % r.title)
	ok("most of it", p.act({ a = "dig", id = d.id, r = Dig.rows(_at(Dig.stamp("pond", 4, 0), m - Vector2i(3, 0))) }) == "%s needs this water." % r.title)
	ok("a bigger one is fine", p.act({ a = "dig", id = d.id, r = Dig.rows(_at(Dig.stamp("pond", 13, 0), m - Vector2i(1, 0))) }) == "" and p.act({ a = "hurry", id = d.id }) == "")
	var firm := Dig.standing(p)
	for i: int in firm: ok("the boathouse stands on land", p.land.h[i] == r.z and p.land.water[i] == 0)
	p.act({ a = "scrap", id = r.id })
	ok("without them it can go", p.act({ a = "scrap", id = d.id }) == "")
	_look(p, "swans")
	parts += 1

## A flat-topped hill with something on it.
func _built_on() -> void:
	var co := _co("mesa", 79)
	var p := co.park()
	co.trust = true
	var g := p.land.gate
	var m := Vector2i(g.x, g.y - 18)
	var all := _at(Dig.stamp("mesa", 14, 0), m)
	ok("a table rock", p.act({ a = "dig", k = "hill", r = Dig.rows(all), style = "table", top = 5 }) == "")
	var d: Dig = p.digs.values()[0]
	p.act({ a = "hurry", id = d.id })
	for i: int in d.bed: ok("flat on top", p.land.h[i] == Land.GROUND + 5)
	ok("a ride on it", p.act({ a = "build", k = "carousel", x = m.x - 2, y = m.y - 1, r = 1, t = p.now() }) == "")
	var r: Ride = p.rides.values()[0]
	ok("up there", r.z == Land.GROUND + 5)
	ok("it carries a ride", p.act({ a = "scrap", id = d.id }) == "Something stands on it. Clear that first.")
	ok("another shape leaves the ride alone", p.act({ a = "dig", id = d.id, r = Dig.rows(_at(Dig.stamp("mesa", 8, 0), m + Vector2i(7, 0))), top = 3, style = "table" }) == "" and p.act({ a = "hurry", id = d.id }) == "")
	for i: int in Dig.standing(p): ok("the ride still stands on its rock", p.land.h[i] == r.z)
	_look(p, "with a ride on it")
	# a trench in a hill closes when the track is gone
	p.act({ a = "scrap", id = r.id })
	ok("a hill for a track", p.act({ a = "dig", id = d.id, r = Dig.rows(all), top = 3, style = "round" }) == "" and p.act({ a = "hurry", id = d.id }) == "")
	var h := p.land.h.duplicate()
	for x in range(m.x - 9, m.x + 10): p.act({ a = "path", c = [x, m.y, Land.GROUND, 255], s = 1 })
	ok("a path cuts through", p.land.h != h and p.land.height(m.x, m.y) == Land.GROUND, str(p.land.height(m.x, m.y)))
	for x in range(m.x - 9, m.x + 10): p.act({ a = "unpath", x = x, y = m.y, z = Land.GROUND })
	ok("and the hill closes again", p.land.h == h)
	_look(p, "after the path")
	parts += 1

## Where a ready-made shape is offered: whole, on our own land, beside the paths, and not behind something tall. In a new park, and in the busy sample park, where a phone may look farther than a computer.
func _offered() -> void:
	for busy: bool in [false, true]:
		var co := Company.new()
		if busy: co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
		else: co.begin("Digs", false, 4711)
		var p := co.park()
		var g := p.land.gate
		var looks: Array[Vector2i] = [Vector2i(g.x, g.y - 3), Vector2i(g.x, g.y - 7), Vector2i(g.x + 6, g.y - 12), Vector2i(g.x - 6, g.y - 12)]
		if busy: for r: Ride in p.rides.values(): if r.sort != "shop" and looks.size() < 12: looks.append(Vector2i(int(r.middle().x), int(r.middle().z)))
		var whole := 0
		var worst := 0.0
		var hid := 0.0
		var slow := 0.0
		for k: String in Dig.SHAPES:
			var s: Dictionary = Dig.SHAPES[k]
			var shape := Dig.stamp(k, s.size, 7)
			for m in looks:
				var t := Time.get_ticks_usec()
				var at := Dig.spot(p, shape, m, 16 if busy else 7, Vector2i(1, 1))
				slow = maxf(slow, (Time.get_ticks_usec() - t) / 1000.0)
				var plan := Dig.draw(p, s.kind, _at(shape, at), s.get("style", "round"), s.get("top", 4))
				var out: int = plan.out.values().count("thin") # tips of the shape itself
				var part: float = 100.0 * (plan.out.size() - out) / shape.size()
				ok("a %s is offered where it fits" % s.name, part < 3.0 and out < shape.size() * 0.06 and plan.why == "", "%s from %s: %d %% left out, %s" % [at, m, part, plan.why])
				ok("a %s is offered beside the paths" % s.name, not plan.bed.keys().any(func(i: int) -> bool: return p.net.columns.has(Vector2i(i % Land.N, i / Land.N))), "%s from %s" % [at, m])
				var behind := 0
				for i: int in plan.bed: if _hidden(p, i): behind += 1
				ok("a %s is offered where one sees it" % s.name, behind <= shape.size() * 0.3, "%s from %s: %d of %d tiles are hidden" % [at, m, behind, shape.size()])
				hid = maxf(hid, 100.0 * behind / shape.size())
				worst = maxf(worst, part)
				whole += 1 if part == 0.0 else 0
		print("  offered in %s: %d of %d whole, most left out %.1f %%, most hidden %d %%, slowest %.1f ms" % ["the busy park" if busy else "a new park", whole, looks.size() * Dig.SHAPES.size(), worst, hid, slow])
	parts += 1
func _hidden(p: Park, i: int) -> bool: # behind something tall, for whoever looks from the corner at the bottom
	for n in range(1, 24):
		for e: Array in p.busy.get(Vector2i(i % Land.N + n, i / Land.N + n), []):
			if (int(e[1]) * 0.5 - Land.GROUND) * Land.STEP * sqrt(3.0) >= n * sqrt(2.0): return true
	return false
