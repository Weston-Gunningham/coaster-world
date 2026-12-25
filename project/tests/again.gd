extends SceneTree
## A park that is opened again is the park that was left. Everything one can do, at random, and after each step a copy goes through a save and is compared:
## ground, water, trees, what stands where, paths and how they join. Two people who play together compare their copies all the time, and a copy that cannot
## match would be fetched again and again. ./t.sh again 110. Options: -- secs=40 (for each kind of land), -- luck=3, -- on=hills or on=flat, -- stop (at the first mistake)
var bad := 0
var R := RandomNumberGenerator.new()
var did := {}                        # what was done -> how often
var no := 0
var last := ""
var kinds := {}                      # what differed after what -> how often
func ok(what: String, v: bool, more := "") -> void:
	if v: return
	bad += 1
	if bad < 14: print("  FAIL ", what, "  ", more)
func _init() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var secs := float(o.get("secs", 40))
	var parts := 0
	for land: String in ["flat", "hills"]:
		if str(o.get("on", land)) != land: continue
		R.seed = int(o.get("luck", 1)) * 77 + parts
		seed(R.seed)
		did.clear()
		no = 0
		var n := _play(land == "flat", secs, o.has("stop"))
		print("%s: %d steps, %d refused, done %s" % [land, n, no, did])
		ok("enough was tried", n > secs and did.size() > 13, "%d, %d kinds" % [n, did.size()])
		parts += 1
	ok("every part came to its end", parts == (1 if o.has("on") else 2))
	for k in kinds: print("    ", kinds[k], " x ", k)
	print("BAD " if bad else "ALL GOOD ", bad)
	quit()

func _begin(flat: bool, place: String) -> Company:
	var co := Company.new()
	co.begin("Again", false, 7)
	co.parks.clear()
	co.open_site(place, R.randi_range(100, 900), "Again", Land.FLAT_LAND if flat else Land.HILLY)
	co.cash = 1e8
	co.crews = 6
	co.rank = 5
	co.trust = true
	return co
func _again(co: Company) -> Company:
	var c := Company.new()
	c.skew = co.skew
	c.unpack(Save.from_bytes(Save.to_bytes(co)))
	c.skew = co.skew
	c.trust = true
	return c
func _play(flat: bool, secs: float, stop: bool) -> int:
	var t0 := Time.get_ticks_msec()
	var n := 0
	var co: Company = null
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if n % 260 == 0: # another park
			co = _begin(flat, Biome.ALL.keys()[(n / 260 + R.randi() % 3) % Biome.ALL.size()])
			Demo.run(co, true)
			if n % 520 == 0: co.park().finish_jobs()
		n += 1
		var p := co.park()
		var t1 := Time.get_ticks_msec()
		var what := _step(co, p)
		if Time.get_ticks_msec() - t1 > 1500: print("    slow: %d ms for %s" % [Time.get_ticks_msec() - t1, what if what != "" else last])
		if what == "": continue
		var c := _again(co)
		var d := differ(p, c.park())
		if d == "" and p.mark() == c.park().mark(): continue
		var k := what.get_slice(" ", 0) + ": " + d.get_slice(" ", 0)
		kinds[k] = int(kinds.get(k, 0)) + 1
		ok("after %s (%s, step %d)" % [what, "flat" if flat else "hills", n], false, d if d != "" else "another mark")
		if stop: break
		co = c # go on with the copy
	return n

## The first things that are not the same in two copies of a park.
func differ(a: Park, b: Park) -> String:
	for k: String in ["h", "water", "tree", "kind", "own", "lock"]:
		var x: Variant = a.land.get(k)
		var y: Variant = b.land.get(k)
		if x == y: continue
		var o := ""
		var many := 0
		for i in x.size():
			if x[i] == y[i]: continue
			many += 1
			if many <= 3: o += " (%d, %d) is %d, opened again %d, there: %s" % [i % Land.N, i / Land.N, x[i], y[i], _there(a, Vector2i(i % Land.N, i / Land.N))]
		return k + " of %d tiles:%s" % [many, o]
	for k: Vector2i in a.busy.keys() + b.busy.keys():
		if a.busy.get(k) == b.busy.get(k): continue
		var x := _there(a, k)
		var y := _there(b, k)
		if x != y: return "busy %s: %s, opened again %s" % [k, x, y]
	if a.net.at.size() != b.net.at.size(): return "paths %d, opened again %d" % [a.net.at.size(), b.net.at.size()]
	for c: Vector3i in a.net.at:
		if not b.net.at.has(c): return "path %s is gone" % c
		var i: int = a.net.at[c]
		var j: int = b.net.at[c]
		for k: String in ["ramp", "style", "queue", "extra", "side"]:
			if a.net.get(k)[i] != b.net.get(k)[j]: return "path's_%s at %s: %d, opened again %d" % [k, c, a.net.get(k)[i], b.net.get(k)[j]]
		if a.net.mask(i) != b.net.mask(j): return "links of %s (ramp %d, queue %d): %d, opened again %d" % [c, a.net.ramp[i], a.net.queue[i], a.net.mask(i), b.net.mask(j)]
	if a.rides.keys() != b.rides.keys(): return "rides"
	for r: Ride in a.rides.values():
		var q: Ride = b.rides[r.id]
		for k: String in ["key", "x", "y", "z", "rot", "door", "out", "level", "title", "built", "open", "job", "trains"]: if r.get(k) != q.get(k): return "ride's_%s of %s: %s, opened again %s" % [k, r.title, r.get(k), q.get(k)]
		if a.line_of(r).size() != b.line_of(q).size(): return "line of %s: %d, opened again %d" % [r.title, a.line_of(r).size(), b.line_of(q).size()]
	if str(a.decor) != str(b.decor): return "decor"
	if a.dug != b.dug: return "digs"
	if a.street != b.street or a.entrance() < 0 or b.entrance() < 0: return "street %d, opened again %d" % [a.street, b.street]
	return ""
func _there(p: Park, k: Vector2i) -> String:
	var o := []
	for e: Array in p.busy.get(k, []): o.append("%d-%d %s" % [e[0], e[1], (p.rides[e[2]] as Ride).key if p.rides.has(e[2]) else str(e[2])])
	o.sort()
	return str(o)

# ---------------------------------------------------------------- one step
func _spot(p: Park) -> Vector2i: return Vector2i(p.land.gate.x + R.randi_range(-46, 46), p.land.gate.y - R.randi_range(0, 60))
func _ride(p: Park, sort := "") -> Ride:
	var all := p.rides.values().filter(func(r: Ride) -> bool: return sort == "" or (sort == "track") == (r.sort == "track"))
	return all[R.randi() % all.size()] if not all.is_empty() else null
func _step(co: Company, p: Park) -> String:
	var flat := p.land.recipe == Land.FLAT_LAND
	var what: String = ["ride", "ride", "track", "scrap", "scrap", "move", "path", "path", "path", "trench", "trench", "under", "unpath", "unpath", "decor", "decor", "clear", "join", "wait", "small", "land", "dig" if flat else "shape", "dig" if flat else "shape", "redig" if flat else "water", "undig" if flat else "soil"][R.randi() % 25]
	last = what
	var said := _do(what, co, p)
	if said == "-": return ""
	if said.begins_with("!"):
		no += 1
		return "" if R.randf() < 0.8 else what + " (refused: %s)" % said.substr(1) # a refusal must not change anything either
	did[what] = int(did.get(what, 0)) + 1
	return what + (" " + said if said != "" else "")
func _say(p: Park, m: Dictionary) -> String:
	var why := p.act(m)
	return "!" + why if why != "" else str(m).left(230)
func _straight(p: Park, at: Vector2i, lv: int, n: int, deep: int) -> Dictionary: # goes down (or up) so many levels, along, and back
	var d := R.randi() % 4
	var c := []
	var z := lv
	var steps := absi(deep)
	var down := deep < 0
	for j in n:
		var q := at + Vector2i(Land.DX[d], Land.DY[d]) * j
		if j < steps:
			if down: z -= 1
			c.append_array([q.x, q.y, z, (d + 2) % 4 if down else d])
			if not down: z += 1
		elif j >= n - steps:
			if not down: z -= 1
			c.append_array([q.x, q.y, z, d if down else (d + 2) % 4])
			if down: z += 1
		else: c.append_array([q.x, q.y, z, 255])
	var m := { a = "path", c = c, s = R.randi() % 4 }
	if R.randf() < 0.8: m.up = true
	if R.randf() < 0.8: m.k = 1
	return m
func _do(what: String, co: Company, p: Park) -> String:
	var q := _spot(p)
	match what:
		"ride":
			var all: Array = Catalog.RIDES.keys() + Catalog.SHOPS.keys()
			var key: String = all[R.randi() % all.size()]
			if R.randf() < 0.5: return _say(p, { a = "build", k = key, x = q.x, y = q.y, r = R.randi() % 4 })
			var f := Planner.fit(p, key, q)
			return _say(p, { a = "build", k = key, x = f.x, y = f.y, r = f.r }) if not f.is_empty() else "-"
		"track":
			var d: Dictionary = Designs.LIST[R.randi() % Designs.LIST.size()]
			var list: String = d.list
			var key: String = d.key
			if R.randf() < 0.4:
				key = DevSee.MOLES.keys()[R.randi() % DevSee.MOLES.size()]
				list = DevSee._mole(key)
			var f := Planner.fit_track(p, key, Track.words(list), q, R.randf() < 0.5, 10)
			if f.is_empty(): return "-"
			var s: Array = f.s.duplicate()
			if R.randf() < 0.3: s[2] += R.randi_range(-3, 6) * 2
			return _say(p, { a = "build", k = key, s = s, l = list, flip = f.flip })
		"scrap":
			var r := _ride(p, "track" if R.randf() < 0.4 else "")
			if r == null: return "-"
			var m := { a = "scrap", id = r.id }
			if R.randf() < 0.5: m.l = 1
			return r.key + " " + _say(p, m)
		"move":
			var r := _ride(p, "flat")
			if r == null: return "-"
			var f := Planner.fit(p, r.key, q)
			return r.key + " " + _say(p, { a = "move", id = r.id, x = f.x, y = f.y, r = f.r }) if not f.is_empty() and r.job == "" else "-"
		"path": # up to a bridge, or along the ground
			var c: Vector3i = p.net.cell[R.randi() % p.net.size()]
			if c.x < 0: return "-"
			return _say(p, _straight(p, Vector2i(c.x, c.y), c.z, R.randi_range(4, 14), [0, 0, 1, 2, 3, 4][R.randi() % 6]))
		"trench": return _say(p, _straight(p, q, Planner.level_of(p, q.x, q.y), R.randi_range(7, 14), -R.randi_range(1, 3)))
		"under": # right below something that stands there
			var r := _ride(p, "track" if R.randf() < 0.5 else "flat")
			if r == null: return "-"
			return r.key + " " + _say(p, _straight(p, Vector2i(r.x + R.randi_range(-3, r.w + 2), r.y + R.randi_range(-3, r.d + 2)), Planner.level_of(p, r.x, r.y), R.randi_range(8, 14), -3))
		"unpath":
			var i := R.randi() % p.net.size()
			var o := "-"
			for j in R.randi_range(1, 14): # several beside each other
				var c := p.net.cell[(i + j) % p.net.size()]
				if c.x >= 0:
					var a := _say(p, { a = "unpath", x = c.x, y = c.y, z = c.z, t = 1 })
					if o == "-" or not a.begins_with("!"): o = a
			return o
		"decor":
			var all: Array = Catalog.SCENERY.keys().filter(func(k: String) -> bool: return Catalog.SCENERY[k].on != "path")
			var o := "-"
			for j in 6:
				var a := _say(p, { a = "decor", k = all[R.randi() % all.size()], x = q.x + j % 3, y = q.y + j / 3, q = R.randi() % 4, r = R.randi() % 4 })
				if o == "-" or not a.begins_with("!"): o = a
			return o
		"clear": return _say(p, { a = "clear", x = q.x, y = q.y, n = R.randi_range(1, 6) })
		"join":
			var r := _ride(p)
			if r == null or r.sort == "shop": return "-"
			var why := Planner.connect_ride(p, r, R.randi() % 4)
			return "!" + why if why != "" else r.key
		"wait":
			co.skew += [30.0, 300.0, 4000.0][R.randi() % 3]
			p.finish_jobs()
			for i in 10: p.step(0.1)
			return "a while"
		"small":
			var r := _ride(p)
			if r == null: return "-"
			match R.randi() % 6:
				0: return _say(p, { a = "open", id = r.id, v = R.randf() < 0.7 })
				1: return _say(p, { a = "upgrade", id = r.id })
				2: return _say(p, { a = "price", id = r.id, v = R.randi_range(0, 9) })
				3: return _say(p, { a = "name", id = r.id, n = "Number %d" % (R.randi() % 99) })
				4: return _say(p, { a = "hurry", id = r.id })
				5:
					var c: Vector3i = p.net.cell[R.randi() % p.net.size()]
					return _say(p, { a = "extra", k = ["bench", "bin", "lamp", "planter"][R.randi() % 4], x = c.x, y = c.y, z = c.z, r = R.randi() % 4 })
			return "-"
		"land":
			var g := p.land.gate / Land.PLOT
			return _say(p, { a = "land", p = (g.y - R.randi_range(-1, 6)) * Land.PN + g.x + R.randi_range(-5, 4) })
		"dig":
			var k: String = Dig.SHAPES.keys()[R.randi() % Dig.SHAPES.size()]
			var s: Dictionary = Dig.SHAPES[k]
			var m := { a = "dig", k = s.kind, r = Dig.rows(_tiles(k, q)), t = p.now(), i = p.free_id(1) }
			if s.kind == "hill": m.merge({ style = Dig.STYLES[R.randi() % 3], top = R.randi_range(1, 12) })
			return _say(p, m)
		"redig":
			if p.digs.is_empty(): return "-"
			var d: Dig = p.digs.values()[R.randi() % p.digs.size()]
			var all := {}
			for i in d.shape(): all[i] = true
			var more := _tiles(Dig.SHAPES.keys()[R.randi() % Dig.SHAPES.size()], Vector2i(d.box().get_center()) + Vector2i(R.randi_range(-6, 6), R.randi_range(-6, 6)))
			var out := R.randf() < 0.5
			for i in more:
				if out: all.erase(i)
				else: all[i] = true
			return _say(p, { a = "dig", id = d.id, r = Dig.rows(Dig.sorted(all)), t = p.now() })
		"undig":
			if p.digs.is_empty(): return "-"
			var d: Dig = p.digs.values()[R.randi() % p.digs.size()]
			return d.kind + " " + _say(p, { a = "scrap", id = d.id })
		"shape": return _say(p, { a = "shape", x = q.x, y = q.y, n = R.randi_range(1, 6), d = [-1, 1][R.randi() % 2] })
		"water": return _say(p, { a = "water", x = q.x, y = q.y, v = R.randf() < 0.7 })
		"soil": return _say(p, { a = "soil", x = q.x, y = q.y, n = R.randi_range(1, 6), k = R.randi() % 8 })
	return "-"
func _tiles(k: String, m: Vector2i) -> PackedInt32Array:
	var o := {}
	for q in Dig.stamp(k, R.randi_range(5, 20), R.randi() % 8): if Land.inside(q.x + m.x, q.y + m.y): o[Dig.number(q.x + m.x, q.y + m.y)] = true
	return Dig.sorted(o)
