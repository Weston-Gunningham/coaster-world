extends SceneTree
## How long the search for a free place takes, and how often it finds one, in the busy sample park. Every ready-made track from 12 places.
func _init() -> void:
	var co := Company.new()
	co.unpack(Save.from_bytes(FileAccess.get_file_as_bytes("res://art/title.park")))
	var p := co.park()
	var g := p.land.gate
	var near := 0
	var far := 0
	var all := 0
	var worst := 0
	for d: Dictionary in Designs.LIST:
		var w := Track.words(d.list)
		for i in 12:
			var m := Vector2i(g.x + (i % 4) * 14 - 21, g.y - 6 - (i / 4) * 14)
			all += 1
			var t := Time.get_ticks_usec()
			var f := Planner.fit_track(p, d.key, w, m, d.get("flip", false), 9)
			if not f.is_empty(): near += 1
			else: f = Planner.fit_track(p, d.key, w, m, d.get("flip", false), 40)
			if not f.is_empty(): far += 1
			else: print("no place for ", d.name, " from ", m)
			worst = maxi(worst, Time.get_ticks_usec() - t)
	print("a place near by for %d of %d, near or far for %d, slowest %d ms" % [near, all, far, worst / 1000])
	quit()
