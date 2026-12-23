extends SceneTree
## Can guests walk to every ready-made track? Puts each one beside a path on flat land and joins it up, on both sides of the station. ./t.sh ways
func _init() -> void:
	var bad := 0
	for d: Dictionary in Designs.LIST:
		var said := []
		for flip in [false, true]:
			var co := Company.new()
			co.begin("Ways", true, 7)
			var p := co.park()
			var g := p.land.gate
			for y in range(g.y / 16 - 6, g.y / 16 + 1): for x in range(g.x / 16 - 4, g.x / 16 + 5): p.act({ a = "land", p = y * Land.PN + x })
			for y in range(g.y - 100, g.y - 1): # flat, empty land
				for x in range(g.x - 60, g.x + 60):
					if not Land.inside(x, y) or p.ours(x, y) != "": continue
					p.land.h[y * Land.N + x] = p.land.h[(g.y - 3) * Land.N + g.x]
					p.land.water[y * Land.N + x] = 0
			p.act({ a = "path", c = Planner.slopes(p, Planner.corner(Vector2i(g.x, g.y - 6), Vector2i(g.x, g.y - 14)), p.net.cell[p.inside_gate()].z), s = 0, q = false })
			var w := Track.words(d.list)
			var t0 := Time.get_ticks_msec()
			var f := Planner.fit_track(p, d.key, w, Vector2i(g.x + 8, g.y - 18), flip, 20)
			var fit := Time.get_ticks_msec() - t0
			if f.is_empty():
				said.append("no room")
				continue
			var why := p.act({ a = "build", k = d.key, s = f.s, l = d.list, flip = f.flip, n = d.name })
			if why != "":
				said.append(why)
				continue
			var r: Ride = p.rides.values()[-1]
			t0 = Time.get_ticks_msec()
			why = Planner.connect_ride(p, r)
			p.crowd.limit = 0
			var inside := p.net.find(r.door.x, r.door.y, r.door.z, 1) >= 0
			said.append("ok %s %d+%d ms" % ["in" if inside else "NO DOOR", fit, Time.get_ticks_msec() - t0] if why == "" else why)
		if not said.any(func(t: String) -> bool: return t.begins_with("ok in")): bad += 1
		print("%-22s %-9s left: %s | right: %s" % [d.name, d.key, said[0], said[1]])
	print("without any way in: ", bad)
	quit()
