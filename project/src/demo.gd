class_name Demo
extends RefCounted
## Builds a lively park by itself, using the same actions a player has. Shown behind the title, and used for pictures and tests.

static func run(co: Company, big := true) -> void:
	var p := co.park(); var L := p.land; var g := L.gate; var R := RandomNumberGenerator.new(); R.seed = 5
	var own := Vector2i(g.x / 16, g.y / 16)
	for pass_ in 3: # a block of land behind the gate
		for y in range(own.y - 4, own.y + 1): for x in range(own.x - 3, own.x + 4): p.act({ a = "land", p = y * Land.PN + x })
	var c := Vector2i(g.x, g.y - 6); var lv := p.net.cell[p.inside_gate()].z
	_road(p, c, Vector2i(c.x, c.y - 30), lv, 0)
	for q in [[-10, 0, -4, 1], [10, 0, -4, 1], [-16, 0, -14, 0], [16, 0, -14, 0], [-12, 0, -24, 1], [12, 0, -24, 1]]: _road(p, Vector2i(c.x, c.y + q[2]), Vector2i(c.x + q[0], c.y + q[2]), 0, q[3])
	_road(p, Vector2i(c.x - 10, c.y - 4), Vector2i(c.x - 10, c.y - 24), 0, 1); _road(p, Vector2i(c.x + 10, c.y - 4), Vector2i(c.x + 10, c.y - 24), 0, 1)
	var near := func(a: int, b: int) -> Vector2i: return Vector2i(c.x + a, c.y + b)
	for q in [["burger", 0, -3], ["drink", 0, -6], ["carousel", 0, -6], ["icecream", -4, -4], ["loo", 4, -4], ["swings", 10, -8], ["cups", -10, -8], ["wheel", 0, -20], ["popcorn", 3, -14], ["info", 0, -1], ["castle", 6, -4], ["lookout", -6, -4], ["galleon", 14, -14], ["kraken", -15, -14], ["balloon", -3, -14], ["fries", 10, -18], ["coffee", -10, -18], ["splashpad", 10, -22], ["bumper", -10, -22], ["loo", 0, -24], ["candy", 0, -12], ["plummet", 12, -24], ["manor", -12, -24], ["metronome", 0, -28], ["noodles", 5, -24], ["hats", -5, -24]]:
		var f := Planner.fit(p, q[0], near.call(q[1], q[2]))
		if not f.is_empty(): p.act({ a = "build", k = q[0], x = f.x, y = f.y, r = f.r })
	if big:
		for q in [["Loop Hound One", 4, -40], ["Sawmill Drop", -26, -18], ["Old Howler", 24, -10], ["Ladybug Loop", -20, -2]]:
			for d in Designs.LIST:
				if d.name != q[0]: continue
				var w := Track.words(d.list); var f := Planner.fit_track(p, d.key, w, near.call(q[1], q[2]), false, 14)
				if f.is_empty(): f = Planner.fit_track(p, d.key, w, near.call(q[1], q[2]), true, 14)
				if f.is_empty(): print("no room for ", d.name); continue
				p.act({ a = "build", k = d.key, s = f.s, l = d.list, flip = f.flip, n = d.name })
	p.finish_jobs(); var bits := ["lamp", "bench", "bin", "planter", "lamp", "bench"]; var n := 0
	for r: Ride in p.rides.values(): var no := Planner.connect_ride(p, r, 1); if no != "": print(r.title, ": ", no)
	if big and L.recipe == Land.FLAT_LAND: # a lake under the log ride, a pond in the middle and a mountain behind it all
		for q in [["grand", 20, 7, -21, -28], ["pond", 8, 0, -5, -19], ["peak", 19, 0, -9, -47]]:
			co.trust = true; var no := p.act(Dig.order(q[0], q[1], q[2], near.call(q[3], q[4]))); co.trust = false
			if no != "": print(q[0], ": ", no)
			for d: Dig in p.digs.values(): d.done_t = p.now()
			p.finish_jobs()
	for q: Vector3i in p.net.at.keys():
		if (q.x * 3 + q.y * 5) % 7 == 0 and q.y < g.y - 1: p.act({ a = "extra", x = q.x, y = q.y, z = q.z, k = bits[n % bits.size()], r = R.randi() % 4 }); n += 1
	for i in 260: # gardens beside the paths
		var q: Vector3i = p.net.cell[R.randi() % p.net.size()]; var x := q.x + R.randi_range(-3, 3); var y := q.y + R.randi_range(-3, 3); var k: String = ["tulips", "shrub", "birch", "oak", "tulips", "maple", "flag", "fountain", "hedge", "topiary", "jacaranda", "gnome", "pinwheel"][R.randi() % 13]
		if y > g.y - 2: continue
		p.act({ a = "decor", k = k, x = x, y = y, q = R.randi() % 4, r = R.randi() % 4, c = ["#e2574f", "#f2bc52", "#d1568e", "#fff6e2", "#7a4a9c"][R.randi() % 5] })
	for k in ["sweeper", "sweeper", "mechanic", "performer", "guard"]: p.act({ a = "hire", k = k })

static func _road(p: Park, a: Vector2i, b: Vector2i, lv: int, style: int) -> void:
	for l in p.net.columns.get(a, []): lv = l
	var c := Planner.slopes(p, Planner.corner(a, b), lv); p.act({ a = "path", c = c, s = style, q = false })
