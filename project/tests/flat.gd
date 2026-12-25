extends SceneTree
## Makes old, hilly parks flat and looks whether everything is still there: rides, paths, lines, ways in and out, decor, people. ./t.sh flat 110. Options: -- on=meadow,coast  -- n=4 (parks for each place)  -- from=100 (first seed)  -- plain (parks as people build them, without a tangle of bridges)
var bad := 0
var plain := false
var R := RandomNumberGenerator.new()
func ok(what: String, v: bool, more := "") -> void:
	if not v:
		bad += 1
		print("  FAIL ", what, "  ", more)
func _init() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	plain = o.has("plain")
	var places: Array = str(o.get("on", ",".join(Biome.ALL.keys()))).split(",")
	var n := int(o.get("n", 2))
	var done := 0
	var sums := { rides = 0, up = 0, cells = 0, high = 0, parks = 0 }
	for k: String in places:
		for i in n:
			_one(k, int(o.get("from", 100)) + i * 17, sums)
			done += 1
	print("%d parks: %d of %d rides and %d of %d pieces of path are not on the ground. A tunnel below the gate in %d" % [sums.parks, sums.up, sums.rides, sums.high, sums.cells, int(sums.get("under", 0))])
	_new_parks()
	ok("every park was looked at", done == places.size() * n and sums.parks == done, "%d of %d" % [sums.parks, done])
	print("BAD " if bad else "ALL GOOD ", bad)
	quit()

func _old(k: String, s: int) -> Park:
	R.seed = s
	seed(s)
	var co := Company.new()
	co.begin("Old", true, 7)
	co.parks.clear()
	co.open_site(k, s, "Old", Land.HILLY)
	Demo.run(co, true)
	var p := co.park()
	var g := p.land.gate
	for i in 0 if plain else 60: # ground that somebody shaped, and ponds
		p.act({ a = "shape", x = g.x + R.randi_range(-46, 46), y = g.y - R.randi_range(3, 60), n = [2, 3, 5][R.randi() % 3], d = [-1, 1, -1][R.randi() % 3] })
	for i in 0 if plain else 12: p.act({ a = "water", x = g.x + R.randi_range(-46, 46), y = g.y - R.randi_range(3, 60), v = true })
	for i in 14: # more rides, wherever they fit
		var key: String = (Catalog.RIDES.keys() + Catalog.SHOPS.keys())[R.randi() % (Catalog.RIDES.size() + Catalog.SHOPS.size())]
		if i < 3: key = "paddle"
		var f := Planner.fit(p, key, Vector2i(g.x + R.randi_range(-46, 46), g.y - R.randi_range(6, 60)))
		if not f.is_empty(): p.act({ a = "build", k = key, x = f.x, y = f.y, r = f.r })
	for i in 5: # and tracks
		var d: Dictionary = Designs.LIST[R.randi() % Designs.LIST.size()]
		var f := Planner.fit_track(p, d.key, Track.words(d.list), Vector2i(g.x + R.randi_range(-40, 40), g.y - R.randi_range(10, 56)), R.randf() < 0.5, 10)
		if not f.is_empty(): p.act({ a = "build", k = d.key, s = f.s, l = d.list, flip = f.flip, n = d.name })
	p.finish_jobs()
	for r: Ride in p.rides.values(): if not Planner.walks_in(p, r): Planner.connect_ride(p, r, R.randi() % 4)
	var made := 0
	for i in 0 if plain else 160: # bridges and tunnels: up or down, straight on, and back
		var c: Vector3i = p.net.cell[R.randi() % p.net.size()]
		if c.x < 0: continue
		var d := R.randi() % 4
		var up := R.randf() < 0.7
		var steps := R.randi_range(2, 4)
		var cells := []
		var at := c
		var lv := c.z
		for j in steps * 2 + R.randi_range(1, 9):
			at += Vector3i(Land.DX[d], Land.DY[d], 0)
			if j < steps:
				cells.append_array([at.x, at.y, lv if up else lv - 1, d if up else (d + 2) % 4])
				lv += 1 if up else -1
			elif lv != c.z and R.randf() < 0.45:
				cells.append_array([at.x, at.y, lv - 1 if up else lv, (d + 2) % 4 if up else d])
				lv -= 1 if up else -1
			else: cells.append_array([at.x, at.y, lv, 255])
		if p.act({ a = "path", c = cells, s = R.randi() % 4, up = true, k = 1 }) == "": made += 1
	if not plain: # and a tunnel below the gate, which older versions allowed
		var cells := []
		var z := p.street
		for j in 11:
			if j < 3: z -= 1
			cells.append_array([g.x - 5 + j, g.y, z, 2 if j < 3 else (0 if j > 7 else 255)])
			if j > 7: z += 1
		p.act({ a = "path", c = cells, s = 0, up = true })
	for i in 150: p.act({ a = "decor", k = ["oak", "tulips", "fountain", "hedge", "flag", "birch"][R.randi() % 6], x = g.x + R.randi_range(-46, 46), y = g.y - R.randi_range(3, 60), q = R.randi() % 4, r = R.randi() % 4 })
	for i in 40 * 20: p.step(0.05)
	return p

func _way_in(p: Park) -> bool: return p.entrance() >= 0 and p.inside_gate() >= 0 and p.net.field(p.inside_gate()).far[p.entrance()] < 1 << 20
func _buried(p: Park) -> Array: # paths that lie in the earth instead of in a trench
	var o := []
	for c in p.net.cell: if c.x >= 0 and p.land.height(c.x, c.y) > c.z: o.append([c, "ground", p.land.height(c.x, c.y), p.busy.get(Vector2i(c.x, c.y)).map(func(e: Array) -> Array: return [e[0], e[1], (p.rides[e[2]] as Ride).key if e[2] > 0 else str(e[2])])])
	return o

## Everything that must not change, in the order of the save.
func _what(p: Park, o: Dictionary) -> Dictionary:
	var inn := p.entrance()
	var there := {} # everything one can walk to from the street, also through lines
	var todo := [inn]
	while not todo.is_empty():
		var i: int = todo.pop_back()
		if there.has(i): continue
		there[i] = true
		for d in 4: if p.net.link[i * 4 + d] >= 0: todo.append(p.net.link[i * 4 + d])
	p.crowd._new_paths()
	var rides := {}
	for r: Ride in p.rides.values(): rides[r.id] = [r.key, r.x, r.y, r.rot, r.built, r.level, r.title, r.gate >= 0 and there.has(r.gate), r.way_out >= 0 and there.has(r.way_out), r.lane.size(), r.list.size(), r.trains]
	return { rides = rides, decor = p.decor.keys(), paths = p.net.at.size(), staff = p.staff.size(), people = p.crowd.people.filter(func(g: Guest) -> bool: return g.kind == "" and g.cell >= 0).size(), plots = p.plots(), saved = o.net.size() }
func _overlaps(p: Park) -> Dictionary: # what stands in the same place, tile by tile
	var o := {}
	for k: Vector2i in p.busy:
		var l: Array = p.busy[k]
		for a in l.size(): for b in a: if l[a][2] != l[b][2] and l[a][0] < l[b][1] and l[a][1] > l[b][0]: o[k] = int(o.get(k, 0)) + 1
	return o
func _one(k: String, s: int, sums: Dictionary) -> void:
	var p := _old(k, s)
	var co := p.co
	var o := p.pack()
	var was := _what(p, o)
	var hit := _overlaps(p)
	var name_ := "%s %d" % [k, s]
	var cells := []
	for i in range(0, o.net.size(), 8): cells.append([o.net[i], o.net[i + 1], o.net[i + 2], o.net[i + 3], o.net[i + 7], o.net[i + 4]])
	var swans := 0
	for r: Ride in p.rides.values(): if r.key == "paddle": swans += 1
	var near := {}
	for r: Ride in p.rides.values(): if r.key == "paddle": near[r.id] = _wet_near(p, r)
	var cash := co.cash
	var t := Time.get_ticks_msec()
	var no := p.act({ a = "co", do = "flat" })
	t = Time.get_ticks_msec() - t
	var q := co.park()
	ok(name_ + " goes flat", no == "" and q != p, no)
	if no != "" or q == p: return
	sums.parks += 1
	if p.net.has(Vector3i(p.land.gate.x, p.land.gate.y, p.street - 3)): sums.under = int(sums.get("under", 0)) + 1
	ok(name_ + ": people can come in", _way_in(p) and _way_in(q), "%s, now %s" % [_way_in(p), _way_in(q)])
	var deep := _buried(q)
	ok(name_ + ": no path runs inside the earth", deep.is_empty(), "%d pieces, %d before: %s" % [deep.size(), _buried(p).size(), deep.slice(0, 4)])
	var now := _what(q, q.pack())
	for id in was.rides:
		var a: Array = was.rides[id]
		var b: Array = now.rides.get(id, [])
		if b.is_empty(): ok(name_ + " has " + str(a), false); continue
		if a == b: continue
		var worse := false
		for i in a.size(): if a[i] != b[i] and not (i in [7, 8] and b[i]): worse = true # a way that was not there before is no harm
		ok(name_ + " keeps its rides", not worse, "%s\n        now %s" % [a, b])
	ok(name_ + " keeps its decor", was.decor == now.decor, "%d of %d" % [now.decor.size(), was.decor.size()])
	for e in ["paths", "staff", "people", "plots", "saved"]: ok(name_ + " keeps its " + e, was[e] == now[e], "%s, now %s" % [was[e], now[e]])
	ok(name_ + " costs nothing", co.cash == cash)
	var lost := 0
	for i in cells.size(): # the pieces of path are still in the same order
		var c: Array = cells[i]
		if q.net.cell[i].x != int(c[0]) or q.net.cell[i].y != int(c[1]) or (int(c[4]) & q.net.mask(i)) != int(c[4]) or (q.net.queue[i] == 1 and q.net.mask(i) != int(c[4])):
			lost += 1
			print("        ", c, "  now ", q.net.cell[i], " ramp ", q.net.ramp[i], " mask ", q.net.mask(i), "  here ", q.net.columns.get(Vector2i(int(c[0]), int(c[1]))), " was ", p.net.columns.get(Vector2i(int(c[0]), int(c[1]))))
			for d in 4:
				if not (int(c[4]) >> d) & 1: continue
				var j: int = p.net.link[p.net.at[Vector3i(int(c[0]), int(c[1]), int(c[2]))] * 4 + d]
				var e := p.net.cell[j]
				print("            to ", d, ": ", e, " ramp ", p.net.ramp[j], " tile ", p.net.columns.get(Vector2i(e.x, e.y)), "  now ", q.net.columns.get(Vector2i(e.x, e.y)).map(func(l: int) -> Array: return [l, q.net.ramp[q.net.at[Vector3i(e.x, e.y, l)]]]))
	ok(name_ + " keeps its links", lost == 0, "%d pieces" % lost)
	var clash := _overlaps(q)
	var more := 0
	for e in clash: if int(clash[e]) > int(hit.get(e, 0)): more += 1
	ok(name_ + ": nothing runs into anything", more == 0, "%d places" % more)
	for e: Vector2i in clash: if more > 0 and int(clash[e]) > int(hit.get(e, 0)): print("        ", e, " was ", p.busy[e], "  now ", q.busy[e])
	var c2 := Company.new()
	c2.unpack(bytes_to_var(var_to_bytes(co.pack())))
	ok(name_ + " comes back from a save as it is", c2.park().mark() == q.mark() and c2.park().land.recipe == Land.FLAT_LAND)
	ok(name_ + " is flat only once", q.act({ a = "co", do = "flat" }) != "" and co.park() == q)
	# the ground: ten everywhere, but for what stands on more, what a track cuts into, and the swans' water
	var up := 0
	var wet := 0
	for i in Land.N * Land.N:
		if q.land.water[i] > q.land.h[i]: wet += 1
		elif q.land.h[i] != Land.GROUND: up += 1
	for r: Ride in q.rides.values():
		sums.rides += 1
		if r.z != Land.GROUND: sums.up += 1
		if r.key == "paddle": ok(name_ + ": the swans have water", _wet_near(q, r) >= mini(24, near[r.id]), "%d tiles, had %d" % [_wet_near(q, r), near[r.id]])
	ok(name_ + " is dry", swans > 0 or wet == 0, str(wet))
	var mine := 0 # the swans' water is a lake like one that somebody has built
	for d: Dig in q.digs.values():
		mine += d.bed.size()
		ok(name_ + ": a lake is finished and wet", d.job == "" and d.kind == "lake" and d.bed.keys().all(func(i: int) -> bool: return q.land.water[i] > q.land.h[i] and q.dug.get(i) == d.id), d.title)
		ok(name_ + ": the swans keep it", q.act({ a = "scrap", id = d.id }).ends_with("needs this water."))
		var more_ := {}
		for i: int in d.bed: for e: int in Dig.AROUND + [0]: more_[i + e] = true
		var free_ := co.trust
		co.trust = true
		var said := q.act({ a = "dig", id = d.id, r = Dig.rows(Dig.sorted(more_)), t = q.now() })
		co.trust = free_
		if said == "": # it can grow
			d.done_t = q.now()
			q.finish_jobs()
			ok(name_ + ": a swans' lake grows", d.job == "" and d.bed.size() >= mini(more_.size(), 24))
		else: ok(name_ + ": a swans' lake that cannot grow says why", said == "It already has that shape." or said.contains("room") or said.contains("big"), said)
	ok(name_ + ": all water belongs to a lake", mine == wet, "%d of %d" % [mine, wet])
	for c in q.net.cell:
		sums.cells += 1
		if c.z != Land.GROUND: sums.high += 1
	for i in 30 * 20: q.step(0.05)
	print("%-12s %4d ms  %2d rides  %4d pieces of path  %3d decor  %4d tiles not level  %3d wet, %d swans  save %d KB" % [name_, t, q.rides.size(), q.net.at.size(), q.decor.size(), up, wet, swans, Save.to_bytes(co).size() / 1024])

func _wet_near(p: Park, r: Ride) -> int:
	var n := 0
	for y in range(r.y - 5, r.y + r.d + 5): for x in range(r.x - 5, r.x + r.w + 5): if p.land.wet(x, y): n += 1
	return n
func _new_parks() -> void:
	for k: String in Biome.ALL:
		var co := Company.new()
		co.begin("New", false, 7)
		co.parks.clear()
		var p := co.open_site(k, 31, "New")
		var odd := 0
		for i in Land.N * Land.N: if p.land.h[i] != Land.GROUND or p.land.water[i] != 0: odd += 1
		ok("a new %s is flat and dry" % k, odd == 0 and p.land.recipe == Land.FLAT_LAND, str(odd))
