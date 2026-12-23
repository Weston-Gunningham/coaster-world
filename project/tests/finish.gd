extends SceneTree
## How often, and how fast, "Finish it for me" finds the way home in a crowded park, and whether guests can then get in: ./t.sh finish 60
## Add -- plain=1 to see what happens when nobody thinks of the footpath.
func _init() -> void:
	var plain := "plain=1" in OS.get_cmdline_user_args()
	var co := Company.new()
	co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
	var p := co.park()
	var g := p.land.gate
	var R := RandomNumberGenerator.new()
	R.seed = 11
	var won := 0
	var all := 0
	var slowest := 0
	var walk := 0
	var turned := 0
	var could := 0
	var longest := 0
	var ends := {}
	var rough := 0
	var rougher := 0
	var shorter := 0
	for n in 600:
		if all >= 48: break
		var key: String = ["junior", "timber", "looper", "flume"][n % 4]
		var def: Dictionary = Catalog.TRACKS[key]
		var t := Vector2i(g.x + R.randi_range(-40, 40), g.y - R.randi_range(4, 50))
		var h := Track.Head.on(t, p.land.height(t.x, t.y) * 2 + 2, R.randi() % 4)
		var list := Track.words("stn stn stn stn " + ["u01+ u11+ u10+", "u01+ u12+ u22+ u21+ u10+", "u01+ u12+ u22+ u21+ u10+ st d01 d11 d10", "u01+ u11+ u10+ l2"][n % 4])
		var ln := Track.line(h, list)
		var cells := Track.cells(ln, list)
		if p.track_blocked(cells) != "": continue
		var back := h.tile() - Vector2i(Land.DX[h.way], Land.DY[h.way])
		if p.clash(back.x, back.y, h.y - 2, h.y + 4) != 0: continue
		var start := Ride.new().setup(key)
		start.lay(h, list, false)
		if p.platform_blocked(start) != "": continue
		all += 1
		var open := Planner.walks_in(p, start, Planner.room_of(start))
		if open: could += 1
		var t0 := Time.get_ticks_msec()
		var o := {}
		var since := Time.get_ticks_usec()
		if plain:
			var room := Planner.room_of(start)
			var last := list.size() - 1
			var blocked := func(cs: Array) -> bool:
				for c in cs:
					for e in room.get(Vector2i(c[0], c[1]), []): if e[2] < last and c[2] < e[1] and c[3] > e[0]: return true
				return p.track_blocked(cs) != ""
			var way := Track.finish(def, ln.heads[-1], h, blocked, 7000)
			o = { list = list + way if not way.is_empty() else way, flip = false, back = 0 }
		else:
			var job := Planner.WayHome.new(p, key, h, list, false)
			while not job.go(10000):
				longest = maxi(longest, Time.get_ticks_usec() - since)
				since = Time.get_ticks_usec()
			o = { list = job.list, flip = job.flip, back = job.back }
		var ms := Time.get_ticks_msec() - t0
		slowest = maxi(slowest, ms)
		var say := "NO WAY"
		if not o.list.is_empty():
			won += 1
			if o.back > 0: shorter += 1
			if o.flip: turned += 1
			var full: PackedStringArray = o.list
			var c := p.can_track(key, h, full, o.flip)
			var why: String = c.why if c.why != "" else "fits"
			ends[why] = ends.get(why, 0) + 1
			say = "home in %d pieces" % (full.size() - list.size() + o.back)
			if o.back > 0: say += " without the last %d" % o.back
			var bare := full.duplicate() # the same way without the last touches
			for i in range(list.size() - o.back, bare.size()): bare[i] = "st" if bare[i] == "brk" else bare[i].trim_suffix("~")
			var now := Physics.run(def, full, Track.line(h, full))
			var was := Physics.run(def, bare, Track.line(h, bare))
			if now.get("warn", "") != "": rough += 1
			if was.get("warn", "") != "" or not was.ok: rougher += 1
			say += ", side %.1f (%.1f)" % [now.get("lat", 0.0), was.get("lat", 0.0)]
			if Planner.walks_in(p, c.ride, Planner.room_of(c.ride)): walk += 1
			else: say += ", but nobody can get in" + ("" if open else " (nor before)")
		print(key, " ", say, ", ", ms, " ms")
	print("found a way %d of %d, slowest %d ms, then: %s" % [won, all, slowest, ends])
	print("guests can get in at %d of %d, doors moved %d times. Before finishing it was %d of %d" % [walk, won, turned, could, all])
	print("pieces of the player had to go at %d" % shorter)
	print("too rough for people: %d, and it would be %d without leaning and brakes" % [rough, rougher])
	print("longest single step %.1f ms" % (longest / 1000.0))
	quit()
